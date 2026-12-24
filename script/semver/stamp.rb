module Semver
  # The repo-specific part of a release: which files carry the version, and the changelog. Data only.
  module Stamp
    # Each stamped file, with its version line; %s stands for the version.
    LINES = { "lib/appkit/version.rb" => 'VERSION = "%s"' }.freeze #: Hash[String, String]
    CHANGELOG = "CHANGELOG.md" #: String

    # Rewrites what is not a version line, such as a placeholder; returns the paths it wrote. appkit has nothing.
    #: (Version) -> Array[String]
    def self.write_extra(_version) = []
  end
end
