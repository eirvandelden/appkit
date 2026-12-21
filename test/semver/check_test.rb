require_relative "surface_test_helper"

class CheckTest < ActiveSupport::TestCase
  TEMPLATE = "surface/things.rb".freeze

  def setup
    @fixture = GitFixture.new
    @fixture.branch("work")
  end

  def teardown
    @fixture.cleanup
  end

  def check
    Semver::Check.between(base: "main", head: "work", dir: @fixture.dir, rules: [ SURFACE_RULE ])
  end

  def breaking_pr(level)
    @fixture.write(TEMPLATE, "class CreateThings; end\n")
    @fixture.write("changelog.d/work.md", fragment_text(level)) if level
    @fixture.commit("Breaking")
  end

  def test_patch_fragment_below_floor_fails_with_file_and_level
    breaking_pr("patch")
    verdict = check.verdict

    assert_not_predicate verdict, :passed?
    assert_match(/#{Regexp.escape(TEMPLATE)}.*needs at least major/, verdict.lines.join)
  end

  def test_non_ascii_fragment_name_is_checked_like_any_other
    @fixture.write("changelog.d/café.md", "---\nlevel: patch\n---\n### Fixed\n- x\n### Upgrading\n1. Run y\n")
    @fixture.commit("Unicode fragment")

    assert_raises(ArgumentError) { check.verdict }
  end

  def test_major_fragment_passes
    breaking_pr("major")

    assert_predicate check.verdict, :passed?
  end

  def test_no_fragment_and_no_findings_passes
    @fixture.write("README.md", "docs\n")
    @fixture.commit("Docs")

    assert_predicate check.verdict, :passed?
    assert_equal Semver::Level::PATCH, check.declared
  end

  def test_pending_fragment_on_base_does_not_authorize_a_patch_pr
    @fixture.checkout("main")
    @fixture.write("changelog.d/old.md", fragment_text("major"))
    @fixture.commit("Pending major on main")
    @fixture.checkout("work")
    @fixture.git(@fixture.dir, "merge", "-q", "main")
    breaking_pr(nil)

    assert_not_predicate check.verdict, :passed?
  end

  def test_nested_fragment_path_is_refused
    @fixture.write(TEMPLATE, "class CreateThings; end\n")
    @fixture.write("changelog.d/feature/work.md", fragment_text("major"))
    @fixture.commit("Nested fragment")

    error = assert_raises(ArgumentError) { check.verdict }
    assert_match(%r{changelog\.d/feature/work\.md.*changelog\.d/<slug>\.md}, error.message)
  end

  def pending_on_main(path, text)
    @fixture.checkout("main")
    @fixture.write(path, text)
    @fixture.commit("Pending on main")
    @fixture.checkout("work")
    @fixture.git(@fixture.dir, "merge", "-q", "main")
  end

  def pending_major_on_main
    pending_on_main("changelog.d/old.md", fragment_text("major"))
  end

  def test_deleting_a_pending_fragment_is_a_problem
    pending_major_on_main
    @fixture.remove("changelog.d/old.md")
    @fixture.commit("Drop the pending fragment")

    assert_match(%r{changelog\.d/old\.md.*deleted}, check.fragment_problems.join)
  end

  def test_deleting_a_stray_non_markdown_file_is_no_problem
    pending_on_main("changelog.d/notes.txt", "notes\n")
    @fixture.remove("changelog.d/notes.txt")
    @fixture.commit("Drop the stray file")

    assert_empty check.fragment_problems
  end

  def test_editing_a_stray_non_markdown_file_is_a_problem
    pending_on_main("changelog.d/notes.txt", "notes\n")
    @fixture.write("changelog.d/notes.txt", "more notes\n")
    @fixture.commit("Edit the stray file")

    assert_equal [ "changelog.d/notes.txt is not a fragment: a fragment is changelog.d/<slug>.md" ],
                 check.fragment_problems
  end

  def test_repairing_a_pending_fragment_with_a_repeated_section_is_no_problem
    pending_on_main("changelog.d/old.md", "---\nlevel: minor\n---\n### Fixed\n- a\n\n### Fixed\n- b\n")
    @fixture.write("changelog.d/old.md", fragment_text("minor"))
    @fixture.commit("Repair the pending fragment")

    assert_empty check.fragment_problems
  end

  def test_lowering_a_pending_fragment_is_a_problem
    pending_major_on_main
    @fixture.write("changelog.d/old.md", fragment_text("patch"))
    @fixture.commit("Lower the pending fragment")

    assert_match(%r{changelog\.d/old\.md.*major.*patch}, check.fragment_problems.join)
  end

  def test_raising_a_pending_fragment_is_no_problem
    @fixture.checkout("main")
    @fixture.write("changelog.d/old.md", fragment_text("patch"))
    @fixture.commit("Pending patch on main")
    @fixture.checkout("work")
    @fixture.git(@fixture.dir, "merge", "-q", "main")
    @fixture.write("changelog.d/old.md", fragment_text("minor"))
    @fixture.commit("Raise the pending fragment")

    assert_empty check.fragment_problems
  end

  def test_upgrading_added_to_a_pending_minor_fragment_is_a_problem
    @fixture.checkout("main")
    @fixture.write("changelog.d/old.md", fragment_text("minor"))
    @fixture.commit("Pending minor on main")
    @fixture.checkout("work")
    @fixture.git(@fixture.dir, "merge", "-q", "main")
    @fixture.write("changelog.d/old.md", fragment_text("minor", "### Upgrading\n1. Run x\n"))
    @fixture.commit("Add upgrading steps")

    assert_match(%r{changelog\.d/old\.md.*Upgrading.*major}, check.fragment_problems.join)
  end

  def test_no_problem_without_touching_pending_fragments
    breaking_pr("major")

    assert_empty check.fragment_problems
  end

  def test_an_added_non_markdown_file_in_changelog_d_is_a_problem
    @fixture.write("changelog.d/notes.txt", "x\n")
    @fixture.commit("Misnamed fragment")

    error = assert_raises(ArgumentError) { check.verdict }
    assert_equal "changelog.d/notes.txt is not a fragment: a fragment is changelog.d/<slug>.md", error.message
  end

  def test_a_dot_prefixed_file_in_changelog_d_is_no_fragment
    @fixture.write("changelog.d/.gitkeep", "")
    @fixture.commit("Keep the folder")

    assert_empty check.fragments
  end

  def test_a_new_minor_fragment_with_upgrading_fails
    @fixture.write("changelog.d/work.md", fragment_text("minor", "### Upgrading\n1. Run x\n"))
    @fixture.commit("Minor with upgrading")

    error = assert_raises(ArgumentError) { check.verdict }
    assert_match(/must declare level major/, error.message)
  end

  def test_known_override_ids_come_from_the_injected_rules
    @fixture.write("changelog.d/work.md", "---\nlevel: patch\noverrides:\n  migrations: because\n---\n### Fixed\n- x\n")
    @fixture.commit("Override of a rule the repository lacks")

    error = assert_raises(ArgumentError) { check.verdict }
    assert_match(/unknown override rule migrations/, error.message)
  end

  def test_a_broken_fragment_names_its_path_once
    @fixture.write("changelog.d/work.md", "---\nlevel: [minor\n---\n### Fixed\n- x\n")
    @fixture.commit("Broken yaml")

    error = assert_raises(ArgumentError) { check.verdict }
    assert_equal 1, error.message.scan("changelog.d/work.md").size
  end

  def test_a_broken_pending_fragment_on_the_base_side_names_its_path
    @fixture.checkout("main")
    @fixture.write("changelog.d/old.md", "---\nlevel: [minor\n---\n### Fixed\n- x\n")
    @fixture.commit("Broken on main")
    @fixture.checkout("work")
    @fixture.git(@fixture.dir, "merge", "-q", "main")
    @fixture.write("changelog.d/old.md", fragment_text("minor"))
    @fixture.commit("Repair it")

    error = assert_raises(ArgumentError) { check.fragment_problems }
    assert_match(%r{\Achangelog\.d/old\.md: }, error.message)
  end

  def test_override_in_the_fragment_passes
    @fixture.write(TEMPLATE, "class CreateThings; end\n")
    text = "---\nlevel: patch\noverrides:\n  surface: not a surface\n---\n### Fixed\n- x\n"
    @fixture.write("changelog.d/work.md", text)
    @fixture.commit("Override")

    assert_predicate check.verdict, :passed?
  end
end
