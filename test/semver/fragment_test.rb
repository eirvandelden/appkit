require_relative "semver_test_helper"

class FragmentTest < ActiveSupport::TestCase
  def test_parse_reads_level_and_sections
    fragment = Semver::Fragment.parse(fragment_text("major", "### Added\n- One.\n\n### Upgrading\n1. Run it.\n"))

    assert_equal Semver::Level::MAJOR, fragment.level
    assert_equal({ "Added" => [ "- One." ], "Upgrading" => [ "1. Run it." ] }, fragment.sections)
  end

  def test_parse_refuses_an_unknown_level
    assert_raises(ArgumentError) { Semver::Fragment.parse(fragment_text("huge")) }
  end

  def test_parse_refuses_a_missing_level
    assert_raises(ArgumentError) { Semver::Fragment.parse("---\nfoo: 1\n---\n### Added\n- x\n") }
  end

  def test_parse_refuses_an_unknown_section
    assert_raises(ArgumentError) { Semver::Fragment.parse(fragment_text("minor", "### Removed\n- x\n")) }
  end

  def test_parse_refuses_an_h2_heading
    assert_raises(ArgumentError) { Semver::Fragment.parse(fragment_text("patch", "## Upgrading\n1. Run x\n")) }
  end

  def test_parse_refuses_text_before_the_first_section
    assert_raises(ArgumentError) { Semver::Fragment.parse(fragment_text("patch", "Loose text.\n### Added\n- x\n")) }
  end

  def test_blank_override_reason_raises
    text = "---\nlevel: major\noverrides:\n  config: \"  \"\n---\n### Added\n- x\n"

    assert_raises(ArgumentError) { Semver::Fragment.parse(text) }
  end

  def test_patch_with_upgrading_is_refused
    error = assert_raises(ArgumentError) { Semver::Fragment.validate!(fragment_text("patch", "### Upgrading\n1. Do it.\n")) }

    assert_match(/must declare level major/, error.message)
  end

  def test_an_upgrading_step_may_not_refer_to_another_step_by_number
    text = fragment_text("major", "### Upgrading\n1. Add the key.\n2. Use the value from step 1.\n")

    assert_match(/refer to another step/, assert_raises(ArgumentError) { Semver::Fragment.validate!(text) }.message)
  end

  def test_unknown_override_rule_is_refused
    text = "---\nlevel: patch\noverrides:\n  nope: because\n---\n### Added\n- x\n"
    error = assert_raises(ArgumentError) { Semver::Fragment.validate!(text, known_rules: %w[config]) }

    assert_match(/unknown override rule nope/, error.message)
  end

  def test_valid_override_is_kept
    text = "---\nlevel: patch\noverrides:\n  config: optional option\n---\n### Added\n- x\n"

    assert_equal({ "config" => "optional option" }, Semver::Fragment.validate!(text, known_rules: %w[config]).overrides)
  end

  def test_pending_refuses_a_nested_fragment
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "feature"))
      File.write(File.join(dir, "feature", "work.md"), fragment_text("major"))

      assert_raises(ArgumentError) { Semver::Fragment.pending(dir) }
    end
  end

  def test_pending_reads_a_dot_prefixed_fragment
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".breaking.md"), fragment_text("major"))

      assert_equal 1, Semver::Fragment.pending(dir).size
    end
  end

  def test_a_comment_line_in_a_code_block_is_text
    body = "### Upgrading\n1. Add this:\n  ```ruby\n  # config/initializers/thing.rb\n  ```\n"
    fragment = Semver::Fragment.parse("---\nlevel: major\n---\n#{body}")

    assert_includes fragment.sections["Upgrading"], "  # config/initializers/thing.rb"
  end

  def test_upgrading_line_before_the_first_numbered_step_is_refused
    text = "---\nlevel: major\n---\n### Upgrading\n- Note first\n1. Run x\n"

    error = assert_raises(ArgumentError) { Semver::Fragment.validate!(text) }
    assert_match(/starts with a numbered step/, error.message)
  end

  def test_pending_refuses_a_file_that_is_not_markdown
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "README.md"), "docs\n")
      File.write(File.join(dir, ".gitkeep"), "")
      File.write(File.join(dir, ".DS_Store"), "junk")

      assert_empty Semver::Fragment.pending(dir)
      File.write(File.join(dir, "notes.txt"), "x\n")
      error = assert_raises(ArgumentError) { Semver::Fragment.pending(dir) }

      assert_equal "#{dir}/notes.txt is not a fragment: a fragment is #{dir}/<slug>.md", error.message
      File.delete(File.join(dir, "notes.txt"))
      File.write(File.join(dir, "fix.markdown"), "x\n")

      assert_raises(ArgumentError) { Semver::Fragment.pending(dir) }
    end
  end

  def test_a_yaml_error_names_the_fragment_path
    error = assert_raises(ArgumentError) { Semver::Fragment.parse("---\nlevel: [minor\n---\n### Fixed\n- x\n", path: "changelog.d/a.md") }

    assert_match(%r{\Achangelog\.d/a\.md: }, error.message)
  end

  def test_fragment_file_skips_the_readme_and_dot_files_that_are_not_markdown
    assert Semver::Fragment.fragment_file?("changelog.d/work.md", "changelog.d")
    assert Semver::Fragment.fragment_file?("changelog.d/notes.txt", "changelog.d")
    assert Semver::Fragment.fragment_file?("changelog.d/.hidden.md", "changelog.d")
    assert_not Semver::Fragment.fragment_file?("changelog.d/README.md", "changelog.d")
    assert_not Semver::Fragment.fragment_file?("changelog.d/.gitkeep", "changelog.d")
    assert_not Semver::Fragment.fragment_file?("changelog.d/.DS_Store", "changelog.d")
  end

  def test_level_in_reads_the_level_of_a_fragment_that_parse_refuses
    text = "---\nlevel: minor\n---\n### Fixed\n- a\n\n### Fixed\n- b\n"

    assert_equal Semver::Level::MINOR, Semver::Fragment.level_in(text)
  end

  def test_level_in_names_the_path_of_broken_front_matter
    text = "---\nlevel: [minor\n---\n### Fixed\n- x\n"
    error = assert_raises(ArgumentError) { Semver::Fragment.level_in(text, path: "changelog.d/a.md") }

    assert_match(%r{\Achangelog\.d/a\.md: fragment front matter is not valid YAML}, error.message)
  end

  def test_a_date_in_the_front_matter_names_the_fragment_path
    error = assert_raises(ArgumentError) { Semver::Fragment.parse("---\nlevel: patch\nwhen: 2026-01-01\n---\n### Fixed\n- x\n", path: "changelog.d/a.md") }

    assert_match(%r{\Achangelog\.d/a\.md: }, error.message)
  end

  def test_every_other_error_names_the_path_once
    error = assert_raises(ArgumentError) { Semver::Fragment.parse("no front matter", path: "changelog.d/a.md") }

    assert_equal 1, error.message.scan("changelog.d/a.md").size
  end

  def test_a_major_fragment_without_upgrading_steps_is_refused
    error = assert_raises(ArgumentError) { Semver::Fragment.validate!(fragment_text("major", "### Added\n- x\n")) }

    assert_match(/major fragment needs at least one numbered Upgrading step/, error.message)
  end

  def test_an_unindented_line_after_an_upgrading_step_is_refused
    text = fragment_text("major", "### Upgrading\n1. Add this:\n```ruby\nx = 1\n```\n")
    error = assert_raises(ArgumentError) { Semver::Fragment.validate!(text) }

    assert_match(/numbered step or indented/, error.message)
  end

  def test_an_indented_continuation_is_allowed
    text = fragment_text("major", "### Upgrading\n1. Add this:\n   ```ruby\n   x = 1\n   ```\n")

    assert_nothing_raised { Semver::Fragment.validate!(text) }
  end

  def test_a_fragment_without_a_section_is_refused
    error = assert_raises(ArgumentError) { Semver::Fragment.validate!("---\nlevel: patch\n---\n") }

    assert_match(/at least one section/, error.message)
  end

  def test_parse_refuses_a_repeated_section
    error = assert_raises(ArgumentError) { Semver::Fragment.parse(fragment_text("patch", "### Fixed\n- a\n### Fixed\n- b\n")) }

    assert_match(/repeated section "Fixed"/, error.message)
  end

  def test_every_pending_fragment_in_the_repository_is_valid
    dir = File.expand_path("../../changelog.d", __dir__)

    assert_nothing_raised { Semver::Fragment.pending(dir) } if File.directory?(dir)
  end
end
