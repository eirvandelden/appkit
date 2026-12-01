require "test_helper"
require "open3"

class DependabotAutomergeWorkflowTest < ActiveSupport::TestCase
  test "merge_method input defaults to merge" do
    input = workflow.dig(true, "workflow_call", "inputs", "merge_method")

    assert_equal "merge", input["default"]
    assert_not input["required"]
  end

  test "job runs only for same-repo dependabot updates" do
    condition = workflow.dig("jobs", "automerge", "if")

    assert_includes condition, "github.event.pull_request.user.login == 'dependabot[bot]'"
    assert_includes condition, "github.event.pull_request.head.repo.full_name == github.repository"
  end

  test "eligibility filter accepts patch and minor, rejects major, sha and empty" do
    assert eligible?(updates("patch"))
    assert eligible?(updates("minor"))
    assert eligible?(updates("patch", "minor"))
    assert_not eligible?(updates("major"))
    assert_not eligible?(updates("minor", "major"))
    assert_not eligible?([ { "dependencyName" => "git-sha-bump" } ])
    assert_not eligible?([])
  end

  test "merge_method is validated in the first step, before the metadata fetch" do
    assert_equal "Validate merge_method", steps.first["name"]
    assert_operator step_index("Validate merge_method"), :<, step_index("Fetch Dependabot metadata")
  end

  test "validation accepts merge, squash and rebase and rejects anything else" do
    %w[merge squash rebase].each { |method| assert validates?(method), "#{method} should be valid" }
    %w[squahs MERGE].push("").each { |method| assert_not validates?(method), "#{method.inspect} should be rejected" }
  end

  test "auto-merge is enabled only for an eligible update, with the chosen merge method" do
    enable = steps.find { |step| step["name"] == "Enable auto-merge" }

    assert_equal "steps.eligible.outputs.result == 'true'", enable["if"]
    assert_equal "${{ inputs.merge_method }}", enable.dig("env", "MERGE_METHOD")
    assert_includes enable["run"], %(gh pr merge --auto "--$MERGE_METHOD")
  end

  private
    def steps
      workflow.dig("jobs", "automerge", "steps")
    end

    def workflow
      @workflow ||= YAML.safe_load_file(Appkit::Engine.root.join(".github/workflows/dependabot-automerge.yml"))
    end

    def step_index(name)
      steps.index { |step| step["name"] == name }
    end

    def validates?(method)
      script = steps.find { |step| step["name"] == "Validate merge_method" }["run"]
      _out, status = Open3.capture2({ "MERGE_METHOD" => method }, "bash", "-c", script)
      status.success?
    end

    def updates(*types)
      types.map { |type| { "updateType" => "version-update:semver-#{type}" } }
    end

    def eligible?(updates)
      _out, status = Open3.capture2("jq", "-e", filter, stdin_data: JSON.generate(updates))
      status.success?
    end

    def filter
      env_step = steps.find { |step| step["id"] == "eligible" }
      env_step["run"][/jq -e '(.*?)'/m, 1]
    end
end
