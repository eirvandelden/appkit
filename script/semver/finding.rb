module Semver
  # What one Rule saw in one file.
  class Finding
    attr_reader :rule #: String
    attr_reader :path #: String
    attr_reader :level #: Level
    attr_reader :reason #: String

    #: (rule: String, path: String, level: Level, reason: String) -> void
    def initialize(rule:, path:, level:, reason:)
      @rule = rule
      @path = path
      @level = level
      @reason = reason
    end
  end
end
