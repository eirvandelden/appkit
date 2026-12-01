# One-off, run by hand: bundle exec ruby -Itest docs/changes/semver-releases/retro_test.rb. Removed by `deliver`.
require_relative "../../../test/semver/semver_test_helper"
require_relative "retro"

class RetroTest < ActiveSupport::TestCase
  #: () -> void
  def setup
    @fixture = GitFixture.new
  end

  #: () -> void
  def teardown
    @fixture.cleanup
  end

  #: () -> void
  def test_a_later_edit_of_an_upgrading_step_stays_with_the_release_that_wrote_it
    @fixture.write("CHANGELOG.md", "# Changelog\n\n## Unreleased\n\n")
    baseline = @fixture.commit("Baseline")
    @fixture.write("CHANGELOG.md", "# Changelog\n\n## Unreleased\n\n### Upgrading\n1. Add the menu.\n2. Render it.\n")
    first = @fixture.commit("First change")
    @fixture.write("CHANGELOG.md",
                   "# Changelog\n\n## Unreleased\n\n### Upgrading\n1. Add the menu.\n2. Render the new menu.\n")
    second = @fixture.commit("Second change")

    sections = Dir.chdir(@fixture.dir) do
      Retro.changelog_sections(baseline, [ { sha: first }, { sha: second } ])
    end

    assert_equal [ "1. Add the menu.", "2. Render it." ], sections[1]["Upgrading"]
    assert_equal [ "2. Render the new menu." ], sections[2]["Upgrading"]
  end

  #: () -> void
  def test_unresolved_references_lists_the_lines_that_name_a_step
    notes = "### Upgrading\n1. Run it.\n2. Then repeat step 1.\n"
    entries = [ { version: Semver::Version.parse("6.0.0"), notes: notes } ]

    assert_equal [ "correct in 6.0.0: 2. Then repeat step 1." ], Retro.unresolved_references(entries)
  end

  #: () -> void
  def test_unresolved_references_is_empty_without_a_reference
    entries = [ { version: Semver::Version.parse("6.0.0"), notes: "### Upgrading\n1. Run it.\n" } ]

    assert_empty Retro.unresolved_references(entries)
  end

  #: () -> void
  def test_corrected_rewrites_the_notes_with_the_reviewed_corrections
    notes = "### Upgrading\n1. Run it.\n2. Then repeat it, as in step 1.\n"
    entries = [ { version: Semver::Version.parse("6.0.0"), notes: notes } ]

    corrected = Retro.corrected(entries, "as in step 1. => as in the first step.\n")

    assert_equal "### Upgrading\n1. Run it.\n2. Then repeat it, as in the first step.\n", corrected.first[:notes]
    assert_empty Retro.unresolved_references(corrected)
  end

  #: () -> void
  def test_corrected_raises_when_a_correction_matches_nothing
    entries = [ { version: Semver::Version.parse("6.0.0"), notes: "### Upgrading\n1. Run it.\n" } ]

    assert_raises(RuntimeError) { Retro.corrected(entries, "as in step 9. => as in the ninth step.\n") }
  end

  #: () -> void
  def test_corrected_ignores_lines_that_are_not_corrections
    entries = [ { version: Semver::Version.parse("6.0.0"), notes: "1. Run it.\n" } ]

    assert_equal entries, Retro.corrected(entries, "# Corrections\n\nSome prose.\n")
  end
end
