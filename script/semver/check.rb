%w[parsers finding findings rule rules surface_change].each { |name| require_relative name }

module Semver
  # The PR check: the level the PR's own fragments declare, against the floor its diff sets.
  class Check
    DIR = "changelog.d" #: String

    #: (base: String, head: String, ?dir: String, ?rules: Array[Rule]) -> Check
    def self.between(base:, head:, dir: Dir.pwd, rules: Rule::ALL)
      surface = SurfaceChange.between(base: base, head: head, rules: rules, dir: dir)
      new(surface: surface, head: head, dir: dir, rules: rules)
    end

    #: (surface: SurfaceChange, head: String, dir: String, ?rules: Array[Rule]) -> void
    def initialize(surface:, head:, dir:, rules: Rule::ALL)
      @surface = surface
      @head = head
      @dir = dir
      @rules = rules
    end

    #: () -> Verdict
    def verdict
      @surface.check(declared, overrides: overrides)
    end

    #: () -> Level
    def declared
      (fragments.map(&:level) + [ Level::PATCH ]).max
    end

    #: () -> Array[Fragment]
    def fragments
      @fragments ||= added_paths.filter_map do |path|
        text = snapshot.read(path) or next
        Fragment.validate!(text, known_rules: @rules.map(&:id), path: path)
      end
    end

    # What the PR does to fragments that are already pending: deleting one or lowering its level lowers the next
    # release without a finding from the surface rules.
    #: () -> Array[String]
    def fragment_problems
      @surface.edited(DIR).filter_map do |path, before, after|
        next unless fragment_path?(path)
        next stray(path, after) unless path.end_with?(".md")

        invalid(path, after) || problem(path, before, after)
      end
    end

    private

    def added_paths
      paths = @surface.added_paths(DIR).select { |path| fragment_path?(path) }
      paths.each { |path| Fragment.refuse_nested!(path, DIR) }
      paths.each { |path| Fragment.refuse_unless_markdown!(path, DIR) }
    end

    # README.md and a dot-prefixed file that is not Markdown (such as .gitkeep) are no fragments.
    def fragment_path?(path)
      name = File.basename(path)
      path != "#{DIR}/README.md" && (path.end_with?(".md") || !name.start_with?("."))
    end

    def snapshot
      Snapshot.at(@head, dir: @dir)
    end

    def overrides
      all = {} #: Hash[String, String]
      fragments.each { |fragment| all.merge!(fragment.overrides) }
      all
    end

    # A file in the directory that is no fragment stops the release, so deleting it is the repair.
    def stray(path, after)
      Fragment.refuse_unless_markdown!(path, DIR) if after
      nil
    rescue ArgumentError => error
      error.message
    end

    # An edited fragment must stay valid, or the release run rejects it and nothing is published.
    def invalid(path, text)
      return unless text

      Fragment.validate!(text, known_rules: @rules.map(&:id), path: path)
      nil
    rescue ArgumentError => error
      error.message
    end

    # The base side is read for its level alone, so the PR that repairs a pending fragment can pass.
    def problem(path, before, after)
      return "#{path}: a fragment already pending on the base branch is deleted" unless after

      was = Fragment.level_in(before, path: path)
      now = Fragment.level_in(after, path: path)
      "#{path}: the level of a pending fragment is lowered from #{was} to #{now}" if now < was
    end
  end
end
