module Semver
  # The next release, cut from the pending fragments.
  class Release
    class NoBaseline < StandardError; end

    ATTEMPTS = 3 #: Integer

    #: (repository: Repository, ?dir: String, ?today: Date) -> Release
    def self.pending(repository:, dir: "changelog.d", today: Date.today)
      new(repository: repository, dir: dir, today: today)
    end

    #: (repository: Repository, dir: String, today: Date) -> void
    def initialize(repository:, dir:, today:)
      @repository = repository
      @dir = dir
      @today = today
      @last = repository.merged_versions.max or raise NoBaseline, "no X.Y.Z tag on this branch: run the retro first"
      @fragments = ordered(Fragment.pending(dir))
    end

    #: () -> Version
    def version
      @last.bump(level)
    end

    #: () -> bool
    def due?
      !@repository.head_is?(@last)
    end

    #: () -> String
    def notes
      "## #{version} - #{@today.strftime('%F')}\n\n#{body}\n"
    end

    # The published version, or nil when nothing was due.
    #: () -> Version?
    def cut
      @repository.refresh
      Stamper.check!
      @repository.reconcile(@repository.merged_versions)
      ATTEMPTS.times do
        published = attempt
        return published.first if published
      end
      raise Repository::CommandFailed, "release not published after #{ATTEMPTS} attempts: #{@rejection}"
    end

    protected

    # Rendered once, before the release commit exists, so the changelog and the GitHub Release agree.
    #: () -> String
    def body
      @body ||= render_body
    end

    # Only #cut calls this, on a Release it has just replanned from the tip of main.
    #: () -> Version
    def publish
      paths = Stamper.apply(version: version, notes: notes, fragments: @fragments)
      @repository.stage(version, paths: paths)
      @repository.publish
      @repository.ensure_release(version, body)
      version
    end

    private

    def ordered(fragments)
      order = @repository.in_added_order(fragments.map(&:path))
      fragments.sort_by { |fragment| order.index(fragment.path) }
    end

    def level
      @fragments.map(&:level).max || Level::PATCH
    end

    def render_body
      sections = Fragment::SECTIONS.filter_map { |name| section(name) }
      sections.empty? ? "### Changed\n#{subject_lines}" : sections.join("\n\n")
    end

    def section(name)
      lines = name == "Upgrading" ? upgrading_lines : plain_lines(name)
      "### #{name}\n#{lines.join("\n")}" if lines.any?
    end

    # One numbered list across the fragments, in the order they were added.
    def upgrading_lines
      steps = @fragments.flat_map { |fragment| fragment.lines("Upgrading").slice_before(/\A\d+\.\s/).to_a }
      steps.each_with_index.flat_map do |step, index|
        [ "#{index + 1}. #{step.first.sub(/\A\d+\.\s*/, '')}", *step.drop(1) ]
      end
    end

    def plain_lines(name)
      @fragments.flat_map { |fragment| fragment.lines(name) }
    end

    # A release with no fragment lists every commit since the last release.
    def subject_lines
      @repository.subjects_since(@last).map { |subject| "- #{subject}" }.join("\n")
    end

    # Replans from the tip of main. Returns [published version or nil] when done, nil after a lost race.
    def attempt
      @repository.refresh
      release = self.class.pending(repository: @repository, dir: @dir, today: @today)
      [ (release.publish if release.due?) ]
    rescue Repository::Rejected => error
      @rejection = error.message
      false
    end
  end
end
