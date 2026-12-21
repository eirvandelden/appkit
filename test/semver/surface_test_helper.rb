require_relative "semver_test_helper"
require "semver/check"

# A surface rule no repository ships: generic tests check mechanics, rules_test.rb checks levels.
SURFACE_RULE = Semver::Rule.new(id: "surface", glob: "surface/*", parser: Semver::Parsers.method(:template_files).to_proc,
                                added: Semver::Level::MAJOR, removed: Semver::Level::MAJOR,
                                changed: Semver::Level::MINOR)
