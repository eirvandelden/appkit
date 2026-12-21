require_relative "semver_test_helper"

class RepositoryTest < ActiveSupport::TestCase
  def setup
    @fixture = GitFixture.new
    @fixture.tag("1.0.0")
    @fixture.tag("1")
    @fixture.tag("v9.9.9")
    @runner = FakeRunner.new(@fixture.dir)
    @repository = Semver::Repository.new(runner: @runner)
  end

  def teardown
    @fixture.cleanup
  end

  def test_merged_versions_lists_only_plain_semver_tags
    assert_equal [ "1.0.0" ], @repository.merged_versions.map(&:to_s)
  end

  def test_runs_the_commands_through_the_injected_runner
    @repository.head_is?(Semver::Version.parse("1.0.0"))

    assert(@runner.calls.all? { |call| call.first == "git" })
    assert_includes @runner.calls, %w[git rev-parse HEAD]
  end

  def test_head_is_the_tagged_commit
    assert @repository.head_is?(Semver::Version.parse("1.0.0"))
    @fixture.write("a.md", "x\n")
    @fixture.commit("More")

    assert_not @repository.head_is?(Semver::Version.parse("1.0.0"))
    assert_equal [ "More" ], @repository.subjects_since(Semver::Version.parse("1.0.0"))
  end

  def test_in_added_order_sorts_by_the_commit_that_added_each_path_then_by_path
    @fixture.write("changelog.d/b.md", "x\n")
    commit_on("2020-01-02T00:00:00Z", "Add b")
    @fixture.write("changelog.d/c.md", "x\n")
    @fixture.write("changelog.d/a.md", "x\n")
    commit_on("2020-01-03T00:00:00Z", "Add a and c")

    ordered = @repository.in_added_order([ "changelog.d/c.md", "changelog.d/a.md", "changelog.d/b.md" ])

    assert_equal [ "changelog.d/b.md", "changelog.d/a.md", "changelog.d/c.md" ], ordered
  end

  def test_reconcile_creates_a_release_from_its_changelog_section
    @fixture.write("CHANGELOG.md",
                   "# Changelog\n\n## 1.0.0 - 2026-01-01\n\n### Added\n- Real.\n\n## 0.9.0 - 2025-01-01\n\n- Older.\n")
    Dir.chdir(@fixture.dir) { @repository.reconcile(@repository.merged_versions) }

    assert_equal "### Added\n- Real.", @runner.releases["1.0.0"]
  end

  def test_publish_uses_the_staged_version
    @fixture.write("a.md", "x\n")
    @repository.stage(Semver::Version.parse("1.1.0"), paths: [ "a.md" ])
    @repository.publish

    assert_includes @fixture.remote_tags, "1.1.0"
  end

  def test_publish_without_stage_raises
    assert_raises(RuntimeError) { @repository.publish }
  end

  def test_refresh_clears_staged_state
    @fixture.write("a.md", "x\n")
    @repository.stage(Semver::Version.parse("1.1.0"), paths: [ "a.md" ])
    @repository.refresh

    assert_raises(RuntimeError) { @repository.publish }
  end

  def test_refresh_moves_to_the_remote_main
    @fixture.push
    @fixture.advance_remote("b.md", "y\n", "Remote commit")
    @repository.refresh

    assert_equal [ "Remote commit" ], @repository.subjects_since(Semver::Version.parse("1.0.0"))
  end

  def test_reconcile_lists_releases_once_and_views_only_the_tags_the_list_lacks
    %w[1.0.1 1.0.2 1.0.3].each { |tag| @fixture.tag(tag) }
    @repository.reconcile(@repository.merged_versions)

    assert_equal 1, @runner.calls.count { |call| call[1..2] == %w[release list] }
    assert_equal 4, @runner.calls.count { |call| call[1..2] == %w[release create] }
    assert_equal 4, @runner.calls.count { |call| call[1..2] == %w[release view] }
  end

  def test_reconcile_does_not_recreate_a_release_the_list_omits
    @fixture.tag("1.0.1")
    @runner.releases["1.0.1"] = "notes"
    @runner.hide_from_list("1.0.1")
    @repository.reconcile(@repository.merged_versions)

    assert_equal 1, @runner.calls.count { |call| call[1..2] == %w[release create] }
  end

  def test_reconcile_creates_only_the_missing_releases
    @repository.ensure_release(Semver::Version.parse("1.0.0"), "notes")
    @fixture.tag("1.0.1")
    @repository.reconcile(@repository.merged_versions)

    assert_equal [ "1.0.0", "1.0.1" ], @runner.releases.keys.sort
  end

  def test_ensure_release_creates_only_when_missing
    version = Semver::Version.parse("1.0.0")
    @repository.ensure_release(version, "notes")
    @repository.ensure_release(version, "notes")

    assert_equal 1, @runner.calls.count { |call| call[1..2] == %w[release create] }
  end

  def test_ensure_release_reraises_other_failures
    @runner.fail_gh("view", "network down")

    assert_raises(Semver::Repository::CommandFailed) { @repository.ensure_release(Semver::Version.parse("1.0.0"), "n") }
  end

  def test_the_fixture_ignores_an_inherited_git_dir
    decoy = GitFixture.new
    before = [ decoy.head, decoy.git(decoy.dir, "status", "--porcelain") ]
    helper = File.expand_path("semver_test_helper.rb", __dir__)
    code = "require #{helper.inspect}; f = GitFixture.new; f.write('x.txt', 'x'); f.commit('inside'); f.cleanup"
    env = { "GIT_DIR" => File.join(decoy.dir, ".git"), "GIT_INDEX_FILE" => File.join(decoy.dir, ".git", "index") }
    _out, err, status = Open3.capture3(env, RbConfig.ruby, "-e", code)

    assert_predicate status, :success?, err
    assert_equal before, [ decoy.head, decoy.git(decoy.dir, "status", "--porcelain") ]
    decoy.cleanup
  end

  def test_the_default_runner_returns_stdout_only
    assert_equal "out\n", Semver::Repository::DEFAULT_RUNNER.call("sh", "-c", "echo out; echo noise >&2")
  end

  def test_the_default_runner_raises_with_stderr
    error = assert_raises(Semver::Repository::CommandFailed) do
      Semver::Repository::DEFAULT_RUNNER.call("sh", "-c", "echo boom >&2; exit 3")
    end

    assert_includes error.message, "boom"
  end

  def test_publish_pushes_main_and_the_tag_atomically_then_the_major_tag
    @fixture.write("a.md", "x\n")
    @repository.stage(Semver::Version.parse("1.1.0"), paths: [ "a.md" ])
    @repository.publish
    pushes = @runner.calls.select { |call| call[1] == "push" }

    assert_equal %w[git push --atomic origin HEAD:refs/heads/main refs/tags/1.1.0:refs/tags/1.1.0], pushes.first
    assert_equal %w[git push --force origin refs/tags/1], pushes.last
    assert_equal 2, pushes.size
  end

  private

  def commit_on(date, message)
    ENV["GIT_COMMITTER_DATE"] = date
    @fixture.commit(message)
  ensure
    ENV.delete("GIT_COMMITTER_DATE")
  end
end
