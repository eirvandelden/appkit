module Semver
  # One PR's changelog entry: a level, optional overrides and the changelog text.
  class Fragment
    SECTIONS = %w[Added Changed Fixed Upgrading].freeze #: Array[String]
    FRONT_MATTER = /\A---\n(.*?)\n---\n?(.*)\z/m #: Regexp

    attr_reader :level #: Level
    attr_reader :overrides #: Hash[String, String]
    attr_reader :sections #: Hash[String, Array[String]]
    attr_reader :path #: String?

    #: (String, ?path: String?) -> Fragment
    def self.parse(text, path: nil)
      build(text, path)
    rescue ArgumentError => error
      raise if path.nil? || error.message.start_with?("#{path}: ")

      raise ArgumentError, "#{path}: #{error.message}"
    end

    #: (String, String?) -> Fragment
    def self.build(text, path)
      match = FRONT_MATTER.match(text) or raise ArgumentError, "fragment has no front matter"
      meta = front_matter(match[1])
      raise ArgumentError, "fragment has no level" unless meta.key?("level")

      new(level: Level.parse(meta["level"].to_s), overrides: meta["overrides"] || {},
          sections: parse_sections(match[2]), path: path)
    end

    #: (String) -> Hash[String, untyped]
    def self.front_matter(yaml)
      meta = YAML.safe_load(yaml) || {}
      raise ArgumentError, "fragment front matter must be a mapping" unless meta.is_a?(Hash)

      meta
    rescue Psych::Exception => error
      raise ArgumentError, "fragment front matter is not valid YAML: #{error.message}"
    end

    #: (String, ?known_rules: Array[String]?, ?path: String?) -> Fragment
    def self.validate!(text, known_rules: nil, path: nil)
      fragment = parse(text, path: path)
      fragment.validate!(known_rules: known_rules)
      fragment
    rescue ArgumentError => error
      raise if path.nil? || error.message.start_with?("#{path}: ")

      raise ArgumentError, "#{path}: #{error.message}"
    end

    # Raises for a nested file, or for a file that is not README.md, does not end in .md and does not start with a dot.
    #: (String) -> Array[Fragment]
    def self.pending(dir)
      files = Dir.glob(File.join(dir, "**", "*"), File::FNM_DOTMATCH).select { |file| File.file?(file) }
      files = files.reject { |file|
 file == File.join(dir, "README.md") || File.basename(file).start_with?(".") && !file.end_with?(".md") }
      files.each { |file| refuse_nested!(file, dir) }
      files.each { |file| refuse_unless_markdown!(file, dir) }
      files.map { |file| validate!(File.read(file), path: file) }
    end

    # Used by the release and by the PR check.
    #: (String, String) -> void
    def self.refuse_unless_markdown!(file, dir)
      return if file.end_with?(".md")

      raise ArgumentError, "#{file} is not a fragment: a fragment is #{dir}/<slug>.md"
    end

    # A fragment is a top-level file of the directory: the release reads nothing deeper.
    #: (String, String) -> void
    def self.refuse_nested!(file, dir)
      return if File.dirname(file) == dir

      raise ArgumentError, "#{file} is nested: a fragment is a top-level file, #{dir}/<slug>.md"
    end

    #: (String) -> Hash[String, Array[String]]
    def self.parse_sections(body)
      sections = {} #: Hash[String, Array[String]]
      current = nil #: Array[String]?
      body.each_line(chomp: true) do |line|
        if (heading = line[/\A### (.+)\z/, 1])
          raise ArgumentError, "unknown section #{heading.inspect}" unless SECTIONS.include?(heading)

          raise ArgumentError, "repeated section #{heading.inspect}" if sections.key?(heading)

          current = sections[heading] = []
        elsif line.start_with?("## ")
          raise ArgumentError, "only ### section headings are allowed: #{line.inspect}"
        elsif !line.strip.empty?
          raise ArgumentError, "text before the first section: #{line.inspect}" unless current

          current << line
        end
      end
      sections
    end

    private_class_method :parse_sections

    # The lines of one section; empty when the fragment has none.
    #: (String) -> Array[String]
    def lines(name)
      sections[name] || []
    end

    #: (level: Level, overrides: untyped, sections: Hash[String, Array[String]], ?path: String?) -> void
    def initialize(level:, overrides:, sections:, path: nil)
      @level = level
      @overrides = check_overrides(overrides)
      @sections = sections
      @path = path
    end

    #: (?known_rules: Array[String]?) -> void
    def validate!(known_rules: nil)
      raise ArgumentError, "a fragment with an Upgrading section must declare level major" if upgrading? && level < Level::MAJOR
      raise ArgumentError, "a fragment needs at least one section" if sections.empty?
      raise ArgumentError, "a major fragment needs at least one numbered Upgrading step" if level == Level::MAJOR && lines("Upgrading").none? { |line| line.match?(/\A\d+\.\s/) }
      raise ArgumentError, "an Upgrading section starts with a numbered step" unless numbered_start?
      raise ArgumentError, "an Upgrading line is a numbered step or indented by two spaces" if loose_line?
      raise ArgumentError, "an Upgrading step may not refer to another step by number" if step_reference?

      unknown = overrides.keys - (known_rules || overrides.keys)
      raise ArgumentError, "unknown override rule #{unknown.join(', ')}" unless unknown.empty?
    end

    private

    def check_overrides(overrides)
      raise ArgumentError, "overrides must be a mapping of rule id to reason" unless overrides.is_a?(Hash)

      overrides.each do |rule, reason|
        raise ArgumentError,
"override #{rule} needs a non-blank reason" unless reason.is_a?(String) && !reason.strip.empty?
      end
      overrides.transform_keys(&:to_s)
    end

    def upgrading?
      sections.fetch("Upgrading", []).any?
    end

    def numbered_start?
      first = sections.fetch("Upgrading", []).first
      first.nil? || first.match?(/\A\d+\.\s/)
    end

    def loose_line?
      sections.fetch("Upgrading", []).drop(1).any? { |line| !line.match?(/\A(\d+\.\s|\s{2})/) }
    end

    # The release numbers the steps again, so "as in step 2" would point at the wrong step.
    def step_reference?
      sections.fetch("Upgrading", []).any? { |line| line.match?(/\bsteps? \d/i) }
    end
  end
end
