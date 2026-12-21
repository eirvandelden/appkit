module Semver
  # The git and gh edge. Every external effect passes through here.
  class Repository
    class CommandFailed < StandardError; end

    # The atomic push of the release commit and its tag lost a race with another push to main.
    class Rejected < CommandFailed; end

    TAG_PATTERN = /\A\d+\.\d+\.\d+\z/ #: Regexp
    DEFAULT_RUNNER = lambda do |*cmd|
      out, err, status = Open3.capture3(*cmd)
      raise CommandFailed, "#{cmd.join(' ')} failed: #{err.strip}" unless status.success?

      out
    end #: ^(*String) -> String

    #: (?runner: ^(*String) -> String) -> void
    def initialize(runner: DEFAULT_RUNNER)
      @runner = runner
      @staged = nil
    end

    #: () -> Array[Version]
    def merged_versions
      git("tag", "--merged", "HEAD", "--list", "[0-9]*.[0-9]*.[0-9]*").split("\n").grep(TAG_PATTERN).map { |tag|
 Version.parse(tag) }.sort
    end

    #: (Version) -> bool
    def head_is?(version)
      git("rev-list", "-n1", "refs/tags/#{version.tag}").strip == git("rev-parse", "HEAD").strip
    end

    #: (Version?) -> Array[String]
    def subjects_since(version)
      range = [] #: Array[String]
      range << "refs/tags/#{version.tag}..HEAD" if version
      git("log", "--format=%s", *range).split("\n")
    end

    # The paths in the order their adding commits were made, then by path: the order of the upgrade steps.
    #: (Array[String]) -> Array[String]
    def in_added_order(paths)
      paths.sort_by { |path| [ git("log", "--diff-filter=A", "--format=%ct", "--", path).lines.first.to_i, path ] }
    end

    #: (Array[Version]) -> void
    def reconcile(versions)
      existing = @runner.call("gh", "release", "list", "--limit", "1000", "--json", "tagName", "--jq",
                              ".[].tagName").split
      versions.reject { |version|
 existing.include?(version.tag) }.each { |version| ensure_release(version, changelog_notes(version)) }
      versions.group_by(&:major).each_value { |group| move_major_tag(group.max) }
    end

    #: (Version, paths: Array[String]) -> void
    def stage(version, paths:)
      git("add", "-A", "--", *paths)
      @staged = version
    end

    #: () -> void
    def refresh
      git("fetch", "--force", "origin", "main", "--tags")
      git("reset", "--hard", "origin/main")
      git("clean", "-fdq")
      @staged = nil
    end

    #: () -> void
    def publish
      version = @staged or raise "nothing staged"
      git("commit", "-m", "Release #{version}")
      git("tag", version.tag)
      push_atomic(version)
      git("tag", "-f", version.major_tag, version.tag)
      git("push", "--force", "origin", "refs/tags/#{version.major_tag}")
      @staged = nil
    end

    #: (Version, String) -> void
    def ensure_release(version, notes)
      @runner.call("gh", "release", "view", version.tag)
    rescue CommandFailed => error
      raise unless error.message.match?(/not found/i)

      create_release(version, notes)
    end

    private

    def git(*args)
      @runner.call("git", *args)
    end

    def create_release(version, notes = changelog_notes(version))
      @runner.call("gh", "release", "create", version.tag, "--title", version.tag, "--notes", notes, "--verify-tag")
    end

    def changelog_notes(version)
      return "Release #{version}" unless File.exist?(Stamp::CHANGELOG)

      section = File.read(Stamp::CHANGELOG)[/^## #{Regexp.escape(version.to_s)} - .*?\n(.*?)(?=^## |\z)/m, 1].to_s.strip
      section.empty? ? "Release #{version}" : section
    end

    def move_major_tag(newest)
      return if remote_tag_commit(newest.major_tag) == git("rev-parse", "refs/tags/#{newest.tag}^{commit}").strip

      git("tag", "-f", newest.major_tag, "#{newest.tag}^{commit}")
      git("push", "--force", "origin", "refs/tags/#{newest.major_tag}")
    end

    def remote_tag_commit(tag)
      git("ls-remote", "origin", "refs/tags/#{tag}", "refs/tags/#{tag}^{}").lines.map { |line|
 line.split.first }.last.to_s
    end

    def push_atomic(version)
      git("push", "--atomic", "origin", "HEAD:refs/heads/main",
"refs/tags/#{version.tag}:refs/tags/#{version.tag}")
    rescue CommandFailed => error
      git("tag", "-d", version.tag)
      raise unless lost_race?(error.message)

      raise Rejected, error.message
    end

    # Only a push that lost a race on main is retried; a ruleset or a hook that declines it is not a race.
    def lost_race?(message)
      message.match?(/-> main\b.*\((fetch first|non-fast-forward)\)/)
    end
  end
end
