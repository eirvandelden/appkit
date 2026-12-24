require_relative "semver_test_helper"

class StampTest < ActiveSupport::TestCase
  def setup
    @dir = Dir.mktmpdir("stamp")
    @fragment = Semver::Fragment.parse(fragment_text("patch"), path: "changelog.d/x.md")
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def in_dir(&)
    Dir.chdir(@dir, &)
  end

  def seed(version, extra: "")
    Semver::Stamp::LINES.each do |path, template|
      FileUtils.mkdir_p(File.dirname(File.join(@dir, path)))
      File.write(File.join(@dir, path), "# #: String\n#{template % version} #: String\n#{extra}")
    end
    File.write(File.join(@dir, Semver::Stamp::CHANGELOG), "# Changelog\n\n## #{version} - 2026-01-01\n\n- Old.\n")
    FileUtils.mkdir_p(File.join(@dir, "changelog.d"))
    File.write(File.join(@dir, "changelog.d/x.md"), fragment_text("patch"))
  end

  def test_check_passes_when_every_stamped_file_holds_its_version_line
    seed("1.0.0")

    assert_nothing_raised { in_dir { Semver::Stamper.check! } }
  end

  def test_check_refuses_a_stamped_file_without_its_version_line
    seed("1.0.0")
    path = Semver::Stamp::LINES.keys.first
    File.write(File.join(@dir, path), "nothing\n")
    error = assert_raises(ArgumentError) { in_dir { Semver::Stamper.check! } }

    assert_includes error.message, path
  end

  def test_check_refuses_a_missing_stamped_file
    error = assert_raises(ArgumentError) { in_dir { Semver::Stamper.check! } }

    assert_includes error.message, Semver::Stamp::LINES.keys.first
  end

  def test_stamping_rewrites_only_the_version_and_keeps_the_rest_of_the_line
    seed("1.0.0")
    in_dir { Semver::Stamper.write_version(Semver::Version.parse("1.1.0")) }

    Semver::Stamp::LINES.each do |path, template|
      text = File.read(File.join(@dir, path))

      assert_includes text, "#{template % '1.1.0'} #: String\n"
      assert_includes text, "# #: String\n"
    end
  end

  def test_apply_puts_the_new_section_after_the_header_and_deletes_the_fragments
    seed("1.0.0")
    version = Semver::Version.parse("1.0.1")
    paths = in_dir { Semver::Stamper.apply(version: version, notes: "## 1.0.1 - 2026-02-01\n\n- New.\n", fragments: [ @fragment ]) }
    changelog = File.read(File.join(@dir, Semver::Stamp::CHANGELOG))

    assert_equal "# Changelog\n\n## 1.0.1 - 2026-02-01\n\n- New.\n\n## 1.0.0 - 2026-01-01\n\n- Old.\n", changelog
    refute_path_exists File.join(@dir, "changelog.d/x.md")
    expected = [ *Semver::Stamp::LINES.keys, Semver::Stamp::CHANGELOG, *Semver::Stamp.write_extra(version),
                 "changelog.d/x.md" ]

    assert_equal expected, paths
  end

  def test_apply_refuses_before_it_writes_when_a_version_line_is_missing
    seed("1.0.0")
    File.write(File.join(@dir, Semver::Stamp::LINES.keys.first), "nothing\n")

    assert_raises(ArgumentError) do
      in_dir { Semver::Stamper.apply(version: Semver::Version.parse("1.0.1"), notes: "n\n", fragments: []) }
    end
    assert_not_includes File.read(File.join(@dir, Semver::Stamp::CHANGELOG)), "1.0.1"
  end
end
