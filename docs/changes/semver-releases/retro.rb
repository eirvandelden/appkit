#!/usr/bin/env ruby
# One-off retro pass: gives the merged PRs their semver versions. Removed by `deliver`.
#
#   ruby docs/changes/semver-releases/retro.rb table                 writes retro-table.md
#   ruby docs/changes/semver-releases/retro.rb apply [--execute]     dry run by default
#   ruby docs/changes/semver-releases/retro.rb verify                compares tags and CHANGELOG.md with the table
#
# Run from the repository root. `apply` refuses until retro-table.md says `Status: accepted`.
require "json"
require "open3"
require_relative "../../../script/semver"

module Retro
  TABLE = File.expand_path("retro-table.md", __dir__)
  CORRECTIONS = File.expand_path("retro-corrections.md", __dir__)
  REF = "origin/main"
  #: (*untyped, **untyped) -> untyped
  def self.run(*command, allow_failure: false)
    out, err, status = Open3.capture3(*command)
    raise "#{command.join(' ')}: #{err}" unless status.success? || allow_failure

    status.success? ? out : ""
  end

  #: (*untyped, **untyped) -> untyped
  def self.git(*args, **options)
    run("git", *args, **options)
  end

  # [baseline sha, merges]: the first-parent chain, where everything before the first merge is the baseline.
  #: (*untyped, **untyped) -> untyped
  def self.history
    chain = git("log", "--first-parent", "--reverse", "--format=%H\t%P\t%cs\t%s", REF).lines.map { |line|
 line.chomp.split("\t", 4) }
    first = chain.index { |_sha, parents,| parents.split.size == 2 } or raise "no merge on #{REF}"
    titles = pull_titles
    merges = chain[first..].filter_map do |sha, parents, date, subject|
      merge(sha, parents.split, date, titles.fetch(subject[/#(\d+)/, 1].to_i, subject)) if parents.split.size == 2
    end
    [ chain[first - 1].first, merges ]
  end

  #: (*untyped, **untyped) -> untyped
  def self.pull_titles
    JSON.parse(run("gh", "pr", "list", "--state", "merged", "--limit", "200", "--json", "number,title")).to_h do |pr|
      [ pr["number"], pr["title"] ]
    end
  end

  #: (*untyped, **untyped) -> untyped
  def self.merge(sha, parents, date, title)
    findings = Semver::SurfaceChange.between(base: parents[0], head: parents[1]).findings
    reasons = findings.filter_map { |finding| "#{finding.rule}: #{finding.reason}" if finding.level == findings.floor }
    { sha: sha, date: date, title: title, floor: findings.floor, reasons: reasons.first(3) }
  end

  # CHANGELOG.md text per merge as it stood then: the lines each merge added to the file. A later edit belongs to
  # the merge that made it, so an app that reads only the sections up to one version finds the steps it needed.
  # Slot 0 is the baseline.
  #: (*untyped, **untyped) -> untyped
  def self.changelog_sections(baseline, merges)
    shas = [ baseline, *merges.map { |merge| merge[:sha] } ]
    shas.each_with_index.map { |sha, index| added_changelog(index.zero? ? nil : shas[index - 1], sha) }
  end

  #: (*untyped, **untyped) -> untyped
  def self.added_changelog(base, head)
    lines = git("show", "#{head}:CHANGELOG.md", allow_failure: true).lines
    added = added_indexes(base, head, lines.size)
    heading = nil
    lines.each_with_index.with_object(Hash.new { |hash, key| hash[key] = [] }) do |(line, index), section|
      heading = line[/\A### (.+)/, 1] || heading
      section[heading] << line.chomp if heading && added.include?(index) && !line.start_with?("#") && !line.strip.empty?
    end
  end

  # Zero-based line numbers of the head file that the base lacks. Without a base, every line.
  #: (*untyped, **untyped) -> untyped
  def self.added_indexes(base, head, size)
    return (0...size).to_a unless base

    diff = git("diff", "-U0", "--no-color", base, head, "--", "CHANGELOG.md")
    diff.scan(/^@@ -\S+ \+(\d+)(?:,(\d+))? @@/).flat_map { |start, count|
 (start.to_i - 1...start.to_i - 1 + (count || 1).to_i).to_a }
  end

  #: (*untyped, **untyped) -> untyped
  def self.rows(text)
    text.lines.grep(/\A\|\s*\d+\s*\|/).map { |line| line.split("|").map(&:strip) }
  end

  #: (*untyped, **untyped) -> untyped
  def self.versions(levels)
    levels.each_with_index.reduce([]) do |all, (level, index)|
      all << (index.zero? ? Semver::Version.parse("0.1.0") : all.last.bump(Semver::Level.parse(level)))
    end
  end

  #: (*untyped, **untyped) -> untyped
  def self.section_text(version, date, parts, title)
    parts = { "Changed" => [ "- #{title}" ] } if parts.empty?
    body = Semver::Fragment::SECTIONS.filter_map do |name|
      lines = parts.fetch(name, [])
      "### #{name}\n#{(name == 'Upgrading' ? number(lines) : lines).join("\n")}" if lines.any?
    end
    "## #{version} - #{date}\n\n#{body.join("\n\n")}\n"
  end

  # The split numbers the Upgrading steps again within each version.
  #: (*untyped, **untyped) -> untyped
  def self.number(lines)
    steps = lines.slice_before(/\A\d+\.\s/).map { |step|
 [ step.first.sub(/\A\d+\.\s*/, ""), *step.drop(1) ].join("\n") }
    steps.each_with_index.map { |step, index| "#{index + 1}. #{step}" }
  end

  #: (*untyped, **untyped) -> untyped
  def self.plan(text)
    baseline, merges = history
    levels = rows(text).map { |row| row[9] }
    raise "table has #{levels.size} rows, the history has #{merges.size + 1}" unless levels.size == merges.size + 1

    versions = versions(levels)
    sections = changelog_sections(baseline, merges)
    base = { sha: baseline, date: git("show", "-s", "--format=%cs", baseline).strip, title: "Baseline" }
    entries = [ base, *merges ].each_with_index.map do |entry, index|
      { sha: entry[:sha], version: versions[index], title: entry[:title],
        notes: section_text(versions[index], entry[:date], sections[index], entry[:title]) }
    end
    corrected(entries, File.exist?(CORRECTIONS) ? File.read(CORRECTIONS) : "")
  end

  # Reviewed rewrites of the generated notes, one `old text => new text` per line of retro-corrections.md.
  # A correction that matches nothing is a typo: it raises.
  #: (*untyped, **untyped) -> untyped
  def self.corrected(entries, text)
    text.lines.map(&:chomp).select { |line| line.include?(" => ") }.reduce(entries) do |all, line|
      old, new = line.split(" => ", 2)
      raise "correction matches nothing: #{old}" unless all.any? { |entry| entry[:notes].include?(old) }

      all.map { |entry| entry.merge(notes: entry[:notes].gsub(old, new)) }
    end
  end

  #: (*untyped, **untyped) -> untyped
  def self.table
    baseline, merges = history
    version = Semver::Version.parse("0.1.0")
    sections = changelog_sections(baseline, merges)
    lines = [ "# Retro table", "", "Status: draft", "", "Baseline SHA: #{git('rev-parse', REF).strip}", "",
              "Edit the Level column (patch, minor or major), then set `Status: accepted`.",
              "The Version column is recomputed from the Level column.", "",
              "| # | Version | PR | Merge | Date | Title | Detected | Notes | Level |",
              "|---|---|---|---|---|---|---|---|---|",
              "| 0 | #{version} | - | #{baseline[0, 7]} | | Baseline: before the first merge | - | | patch |" ]
    merges.each_with_index do |merge, index|
      upgrading = sections[index + 1].key?("Upgrading")
      level = upgrading ? Semver::Level::MAJOR : merge[:floor]
      note = [ ("changelog has Upgrading" if upgrading), *merge[:reasons] ].compact.join(" / ")
      lines << "| #{index + 1} | #{version = version.bump(level)} | | #{merge[:sha][0,
7]} | #{merge[:date]} | #{merge[:title]} " \
               "| #{merge[:floor]} | #{note} | #{level} |"
    end
    File.write(TABLE, "#{lines.join("\n")}\n")
    puts "wrote #{TABLE}"
  end

  #: (*untyped, **untyped) -> untyped
  def self.apply(execute)
    text = File.read(TABLE)
    abort "retro-table.md is not accepted" unless text.match?(/^Status: accepted/)
    abort "a merge happened since the table: run `table` again" unless text[/^Baseline SHA: (\h{40})/,
1] == git("rev-parse", REF).strip
    entries = plan(text)
    entries.each { |entry| puts "#{entry[:version]}  #{entry[:sha][0, 7]}  #{entry[:title]}" }
    unresolved = unresolved_references(entries)
    puts unresolved
    return puts("dry run: pass --execute to tag, release and rewrite CHANGELOG.md") unless execute

    abort "add a correction for each step reference listed above (retro-corrections.md)" if unresolved.any?

    publish(entries)
    rewrite_changelog(entries)
  end

  # The lines that name a step: the split numbers the steps again, so each one needs a reviewed correction.
  #: (*untyped, **untyped) -> untyped
  def self.unresolved_references(entries)
    entries.flat_map do |entry|
      entry[:notes].scan(/^.*\bsteps? \d.*$/).map { |line| "correct in #{entry[:version]}: #{line}" }
    end
  end

  # Resumable: a tag or a Release that exists is kept, so a retry after a partial failure finishes the work.
  #: (*untyped, **untyped) -> untyped
  def self.publish(entries)
    git("fetch", "origin", "--tags")
    entries.each { |entry| git("tag", entry[:version].to_s, entry[:sha]) if tag_commit(entry).empty? }
    git("push", "origin", *entries.map { |entry| "refs/tags/#{entry[:version]}" })
    entries.each do |entry|
      tag = entry[:version].to_s
      next unless run("gh", "release", "view", tag, allow_failure: true).empty?

      run("gh", "release", "create", tag, "--title", tag, "--verify-tag", "--notes",
entry[:notes].sub(/\A.*?\n\n/m, ""))
    end
    entries.group_by { |entry| entry[:version].major }.each_value { |group| move_major_tag(group.last[:version]) }
  end

  #: (*untyped, **untyped) -> untyped
  def self.move_major_tag(newest)
    git("tag", "-f", newest.major_tag, newest.to_s)
    git("push", "--force", "origin", "refs/tags/#{newest.major_tag}")
  end

  #: (*untyped, **untyped) -> untyped
  def self.rewrite_changelog(entries)
    current = File.read("CHANGELOG.md")
    header = current[0...(current.index(/^## /) || current.length)]
    File.write("CHANGELOG.md", header + entries.reverse.map { |entry| entry[:notes] }.join("\n"))
    git("add", "CHANGELOG.md")
    git("commit", "-m", "Split the changelog into one section per retro version")
  end

  #: (*untyped, **untyped) -> untyped
  def self.tag_commit(entry)
    git("rev-parse", "--verify", "-q", "refs/tags/#{entry[:version]}^{commit}", allow_failure: true).strip
  end

  #: (*untyped, **untyped) -> untyped
  def self.verify
    text = File.read(TABLE)
    entries = plan(text)
    problems = entries.reject { |entry|
 tag_commit(entry) == entry[:sha] }.map { |entry| "tag #{entry[:version]} is wrong" }
    changelog = File.read("CHANGELOG.md")
    problems += entries.reject { |entry|
 changelog.include?(entry[:notes]) }.map { |entry| "no section #{entry[:version]}" }
    majors = rows(text).count { |row| row[9] == "major" }
    major = entries.last[:version].major
    problems << "major number #{major} is not #{majors}" unless major == majors
    puts(problems.empty? ? "retro verified: #{entries.size} versions" : problems)
    exit(problems.empty? ? 0 : 1)
  end
end

if $PROGRAM_NAME == __FILE__
  Retro.git("fetch", "origin", "main")
  case ARGV.first
  when "table" then Retro.table
  when "apply" then Retro.apply(ARGV.include?("--execute"))
  when "verify" then Retro.verify
  else abort "usage: retro.rb table|apply|verify"
  end
end
