require_relative "semver_test_helper"

class CheckWorkflowTest < ActiveSupport::TestCase
  PATH = File.expand_path("../../.github/workflows/changelog-check.yml", __dir__)

  def workflow
    YAML.safe_load_file(PATH)
  end

  def test_check_workflow_starts_with_a_document_marker
    assert_equal "---", File.read(PATH).lines.first.chomp
  end

  def test_check_workflow_runs_on_pull_request
    check = workflow

    assert check[true].key?("pull_request")
    assert_equal "read", check["permissions"]["contents"]
  end

  def test_check_workflow_pins_third_party_actions_like_the_release_workflow
    steps = workflow.dig("jobs", "check", "steps")
    third_party = steps.filter_map { |step| step["uses"] }.reject { |use| use.start_with?("actions/") }

    assert_empty third_party.grep_v(/@\h{40}\z/)
  end

  def test_check_workflow_drops_the_checkout_credentials
    checkout = workflow.dig("jobs", "check", "steps", 0)

    assert_not checkout.dig("with", "persist-credentials")
  end

  def test_check_workflow_cancels_a_superseded_run
    concurrency = workflow["concurrency"]

    assert_equal "changelog-check-${{ github.ref }}", concurrency["group"]
    assert concurrency["cancel-in-progress"]
  end
end
