require_relative "surface_test_helper"

class SurfaceCliTest < ActiveSupport::TestCase
  BIN = File.expand_path("../../script/semver/bin/surface", __dir__)

  def setup
    @fixture = GitFixture.new
  end

  def teardown
    @fixture.cleanup
  end

  def surface
    Open3.capture3(RbConfig.ruby, "--disable-gems", BIN, "--base", "main", "--head", "work", chdir: @fixture.dir)
  end

  def test_a_clean_branch_exits_zero
    @fixture.branch("work")
    @fixture.write("docs.md", "x\n")
    @fixture.commit("Docs")
    out, _err, status = surface

    assert_equal 0, status.exitstatus
    assert_includes out, "Declared level: patch"
  end

  def test_a_deleted_pending_fragment_exits_one
    @fixture.write("changelog.d/old.md", fragment_text("minor"))
    @fixture.commit("Pending minor")
    @fixture.branch("work")
    @fixture.remove("changelog.d/old.md")
    @fixture.commit("Drop it")
    out, _err, status = surface

    assert_equal 1, status.exitstatus
    assert_match(%r{FAIL changelog\.d/old\.md.*deleted}, out)
  end

  def test_a_fragment_with_broken_yaml_exits_one_and_names_it
    @fixture.branch("work")
    @fixture.write("changelog.d/broken.md", "---\nlevel: [minor\n---\n### Fixed\n- x\n")
    @fixture.commit("Broken yaml")
    _out, err, status = surface

    assert_equal 1, status.exitstatus
    assert_match(%r{\Asemver check failed: changelog\.d/broken\.md: }, err)
    assert_not_includes err, "from "
  end
end
