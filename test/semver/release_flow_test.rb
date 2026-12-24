require_relative "semver_test_helper"

class ReleaseFlowTest < ActiveSupport::TestCase
  def setup
    @fixture = GitFixture.new
    @runner = FakeRunner.new(@fixture.dir)
    @fixture.write_version("1.2.3", changelog: "# Changelog\n\n## 1.2.3 - 2026-01-01\n\n### Fixed\n- Old.\n")
    @fixture.commit("Baseline")
    @fixture.tag("1.2.3")
    @fixture.push
  end

  def teardown
    @fixture.cleanup
  end

  def test_minor_fragment_releases_next_minor_tag_and_release
    @fixture.branch("feature")
    @fixture.write("changelog.d/feature.md", fragment_text("minor", "### Added\n- Shiny.\n"))
    @fixture.commit("Add shiny")
    @fixture.checkout("main")
    @fixture.merge("feature")
    @fixture.push

    Dir.chdir(@fixture.dir) do
      Semver::Release.pending(repository: Semver::Repository.new(runner: @runner), today: Date.new(2026, 2, 3)).cut
    end

    assert_includes @fixture.remote_tags, "1.3.0"
    assert_equal "### Added\n- Shiny.", @runner.releases["1.3.0"]
    assert @fixture.stamped?("1.3.0")
    assert_includes @fixture.read("CHANGELOG.md"), "## 1.3.0 - 2026-02-03\n\n### Added\n- Shiny."
    refute_path_exists File.join(@fixture.dir, "changelog.d/feature.md")
  end

  BIN = File.expand_path("../../script/semver/bin/release", __dir__)
  FAKE_GH = <<~SH
    #!/bin/sh
    case "$2" in
      view) echo "release not found" >&2; exit 1 ;;
      *) exit 0 ;;
    esac
  SH

  def test_bin_release_refuses_outside_github_actions
    @fixture.write("untracked.txt", "mine\n")
    before = [ @fixture.head, @fixture.git(@fixture.dir, "status", "--porcelain") ]
    _out, err, status = run_bin(nil)

    assert_equal 1, status.exitstatus
    assert_includes err, "semver release runs only in GitHub Actions: it resets and cleans the checkout"
    assert_equal before, [ @fixture.head, @fixture.git(@fixture.dir, "status", "--porcelain") ]
    assert_path_exists File.join(@fixture.dir, "untracked.txt")
  end

  def test_bin_release_prints_released_then_nothing_to_release
    @fixture.write("docs.md", "x\n")
    @fixture.commit("Merge a change")
    @fixture.push

    assert_equal "released 1.2.4\n", run_bin("true").first
    assert_equal "nothing to release\n", run_bin("true").first
  end

  def test_a_version_file_without_its_line_pushes_nothing
    path = Semver::Stamp::LINES.keys.first
    @fixture.write(path, "# no version here\n")
    @fixture.commit("Lose the version line")
    @fixture.push
    before = [ @fixture.remote_head, @fixture.remote_tags.sort ]

    error = assert_raises(ArgumentError) do
      Dir.chdir(@fixture.dir) { Semver::Release.pending(repository: Semver::Repository.new(runner: @runner)).cut }
    end

    assert_includes error.message, path
    assert_equal before, [ @fixture.remote_head, @fixture.remote_tags.sort ]
    assert_empty @runner.releases
    assert_empty @runner.calls.select { |call| call[1] == "push" }
  end

  private

  def run_bin(github_actions)
    Dir.mktmpdir("gh") do |bin|
      gh = File.join(bin, "gh")
      File.write(gh, FAKE_GH)
      File.chmod(0o755, gh)
      env = { "PATH" => "#{bin}#{File::PATH_SEPARATOR}#{ENV.fetch('PATH')}", "GITHUB_ACTIONS" => github_actions,
              "GH_TOKEN" => nil, "GH_REPO" => nil, "GH_HOST" => nil }
      Open3.capture3(env, RbConfig.ruby, "--disable-gems", BIN, chdir: @fixture.dir)
    end
  end
end
