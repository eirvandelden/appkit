require_relative "surface_test_helper"

class SurfaceChangeTest < ActiveSupport::TestCase
  def setup
    @fixture = GitFixture.new
    @fixture.write("surface/a.rb", "a\n")
    @fixture.commit("Surface")
    @fixture.branch("work")
  end

  def teardown
    @fixture.cleanup
  end

  def change(base: "main")
    Semver::SurfaceChange.between(base: base, head: "work", rules: [ SURFACE_RULE ], dir: @fixture.dir)
  end

  def test_an_added_file_floor_follows_the_rule
    @fixture.write("surface/b.rb", "b\n")
    @fixture.commit("Add")

    assert_equal Semver::Level::MAJOR, change.findings.floor
    assert_equal "surface", change.findings.first.rule
  end

  def test_a_removed_file_floor_follows_the_rule
    @fixture.remove("surface/a.rb")
    @fixture.commit("Drop")

    assert_equal Semver::Level::MAJOR, change.findings.floor
  end

  def test_a_changed_file_floor_follows_the_rule
    @fixture.write("surface/a.rb", "changed\n")
    @fixture.commit("Change")

    assert_equal Semver::Level::MINOR, change.findings.floor
  end

  def test_added_paths_lists_files_the_branch_adds_under_a_prefix
    @fixture.write("changelog.d/new.md", "x\n")
    @fixture.write("other/new.md", "x\n")
    @fixture.commit("Add files")

    assert_equal [ "changelog.d/new.md" ], change.added_paths("changelog.d")
  end

  def test_rename_is_remove_plus_add
    @fixture.remove("surface/a.rb")
    @fixture.write("surface/b.rb", "a\n")
    @fixture.commit("Rename")

    assert_equal 2, change.findings.count
  end

  def test_ignores_changes_main_made_after_the_fork
    @fixture.checkout("main")
    @fixture.remove("surface/a.rb")
    @fixture.commit("Main drops a file")
    @fixture.checkout("work")
    @fixture.write("README.md", "docs\n")
    @fixture.commit("Docs")

    assert_equal Semver::Level::PATCH, change.findings.floor
  end

  def test_overridden_rule_line_shows_the_reason
    @fixture.remove("surface/a.rb")
    @fixture.commit("Drop")
    verdict = change.check(Semver::Level::PATCH, overrides: { "surface" => "internal file" })

    assert_predicate verdict, :passed?
    assert_match(/overridden: internal file/, verdict.lines.join)
  end

  def test_verdict_fails_and_names_the_file_and_level
    @fixture.remove("surface/a.rb")
    @fixture.commit("Drop")
    verdict = change.check(Semver::Level::PATCH)

    assert_not_predicate verdict, :passed?
    assert_match(%r{FAIL surface/a.rb.*needs at least major}, verdict.lines.join)
  end

  def test_snapshot_reads_paths_and_nil_for_an_absent_file
    snapshot = Semver::Snapshot.at("main", dir: @fixture.dir)

    assert_includes snapshot.paths, "surface/a.rb"
    assert_nil snapshot.read("nope.rb")
  end
end
