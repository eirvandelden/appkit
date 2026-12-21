module Semver
  # Stamps a release into the files Stamp names. Shared: a copy never edits it.
  module Stamper
    # Raises ArgumentError "<path> has no line <template>" when a stamped file is missing or lacks its version line.
    #: () -> void
    def self.check!
      Stamp::LINES.each do |path, template|
        text = File.exist?(path) ? File.read(path) : nil
        raise ArgumentError, "#{path} has no line #{template}" unless text&.match?(pattern(template))
      end
    end

    # Calls check! first; returns Stamp::LINES.keys, Stamp::CHANGELOG, Stamp.write_extra's paths and the deleted
    # fragments.
    #: (version: Version, notes: String, fragments: Array[Fragment]) -> Array[String]
    def self.apply(version:, notes:, fragments:)
      check!
      write_version(version)
      write_changelog(notes)
      extra = Stamp.write_extra(version)
      removed = fragments.filter_map(&:path).each { |path| File.delete(path) }
      [ *Stamp::LINES.keys, Stamp::CHANGELOG, *extra, *removed ]
    end

    # Replaces the version inside every match of each stamped file's version line; the rest of the line stays.
    #: (Version) -> void
    def self.write_version(version)
      Stamp::LINES.each do |path, template|
        text = File.read(path).gsub(pattern(template)) { |line| line.sub(/\d+\.\d+\.\d+/, version.to_s) }
        File.write(path, text)
      end
    end

    # Inserts notes before the first "## " line, after the header.
    #: (String) -> void
    def self.write_changelog(notes)
      text = File.read(Stamp::CHANGELOG)
      index = text.index(/^## /) || text.length
      File.write(Stamp::CHANGELOG, "#{text[0...index]}#{notes}\n#{text[index..]}")
    end

    #: (String) -> Regexp
    def self.pattern(template)
      Regexp.new(Regexp.escape(template).sub("%s", '\d+\.\d+\.\d+'))
    end

    private_class_method :pattern
  end
end
