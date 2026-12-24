require_relative "semver_test_helper"

class ReleaseWorkflowTest < ActiveSupport::TestCase
  PATH = File.expand_path("../../.github/workflows/release.yml", __dir__)

  def workflow
    YAML.safe_load_file(PATH)
  end

  def test_release_workflow_starts_with_a_document_marker
    assert_equal "---", File.read(PATH).lines.first.chomp
  end

  def test_release_workflow_uses_concurrency_group_without_cancel
    release = workflow

    assert_equal "release", release["concurrency"]["group"]
    assert_not release["concurrency"]["cancel-in-progress"]
    assert_equal "write", release["permissions"]["contents"]
    assert_equal 0, release.dig("jobs", "release", "steps", 0, "with", "fetch-depth")
    assert release[true].key?("workflow_dispatch")
  end

  def test_release_workflow_pins_third_party_actions_and_keeps_the_token_to_one_step
    steps = workflow.dig("jobs", "release", "steps")
    third_party = steps.filter_map { |step| step["uses"] }.reject { |use| use.start_with?("actions/") }

    assert_empty third_party.grep_v(/@\h{40}\z/)
    assert steps.first["with"].key?("persist-credentials")
    assert_not steps.first.dig("with", "persist-credentials")
    assert_equal [ "Cut the release" ], steps.select { |step| step.key?("env") }.map { |step| step["name"] }
  end

  def test_release_workflow_keeps_the_token_out_of_workflow_and_job_env
    release = workflow

    assert_not release.key?("env")
    assert_not release.dig("jobs", "release").key?("env")
    assert_equal 1, File.read(PATH).scan("github.token").size
    assert_not_includes File.read(PATH), "secrets."
  end
end
