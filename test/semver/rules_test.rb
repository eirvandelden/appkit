require_relative "surface_test_helper"

# Per repository: the levels appkit's own rules give, and nothing else.
class RulesTest < ActiveSupport::TestCase
  TEMPLATES = "lib/generators/appkit/install/templates".freeze
  ROUTES = "config/routes.rb".freeze
  CONFIG = "lib/appkit/configuration.rb".freeze

  def levels(id, path, before, after)
    rule = Semver::Rules::ALL.find { |candidate| candidate.id == id }
    rule.findings(path: path, before: before, after: after).map { |finding| finding.level.to_s }.uniq
  end

  def routes(body)
    "Rails.application.routes.draw do\n#{body}end\n"
  end

  def test_the_rule_ids
    assert_equal %w[migrations templates config routes rbs gemspec workflow importmap locale],
                 Semver::Rules::ALL.map(&:id)
  end

  def test_an_added_migration_template_is_major
    assert_equal %w[major], levels("migrations", "#{TEMPLATES}/create_things.rb.tt", nil, "class CreateThings; end\n")
  end

  def test_a_removed_route_is_major
    assert_equal %w[major], levels("routes", ROUTES, routes("  resource :session\n"), routes(""))
  end

  def test_removing_a_resource_action_is_major
    before = routes("  resource :session, only: %i[new create destroy]\n")
    after = routes("  resource :session, only: %i[new create]\n")

    assert_equal %w[major], levels("routes", ROUTES, before, after)
  end

  def test_renaming_a_route_helper_is_major
    after = routes("  resource :session, as: :login\n")

    assert_includes levels("routes", ROUTES, routes("  resource :session\n"), after), "major"
  end

  def test_an_added_route_is_minor
    assert_equal %w[minor], levels("routes", ROUTES, routes("  resource :session\n"),
                                   routes("  resource :session\n  resource :other\n"))
  end

  def test_an_unparsed_marker_inside_a_qualified_key_is_major
    before = routes("  resource :session do\n    resources :transfers\n  end\n")
    after = routes("  resource :session do\n    scope path: \"auth\" do\n      resources :transfers\n    end\n  end\n")

    assert_includes levels("routes", ROUTES, before, after), "major"
  end

  def test_an_except_option_on_a_resource_is_major
    [ "%i(destroy)", "HIDDEN" ].each do |option|
      after = routes("  resource :session, except: #{option}\n")

      assert_includes levels("routes", ROUTES, routes("  resource :session\n"), after), "major", option
    end
  end

  def test_a_config_option_without_a_default_is_major
    assert_equal %w[major], levels("config", CONFIG, "", "attr_accessor :a\n")
  end

  def test_a_config_option_with_a_default_is_minor
    assert_equal %w[minor], levels("config", CONFIG, "", "attr_accessor :a\ndef initialize\n  @a = 1\nend\n")
  end

  def test_losing_a_config_default_is_major_and_gaining_one_is_not_detected
    with = "attr_accessor :a\ndef initialize\n  @a = 1\nend\n"
    without = "attr_accessor :a\ndef initialize\nend\n"

    assert_equal %w[major], levels("config", CONFIG, with, without)
    assert_empty levels("config", CONFIG, without, with)
  end

  def test_changing_an_rbs_signature_is_major
    before = "module Appkit\n  class A\n    def go: () -> void\n  end\nend\n"
    after = "module Appkit\n  class A\n    def go: (Integer) -> void\n  end\nend\n"

    assert_equal %w[major], levels("rbs", "sig/appkit/a.rbs", before, after)
  end

  def test_changing_a_workflow_input_type_is_major
    spec = lambda do |type|
      <<~YAML
        on:
          workflow_call:
            inputs:
              flag:
                type: #{type}
                default: true
      YAML
    end
    found = levels("workflow", ".github/workflows/rails-ci.yml", spec.call("boolean"), spec.call("string"))

    assert_includes found, "major"
  end

  def test_bin_surface_fails_a_patch_pr_that_adds_a_migration_template
    fixture = GitFixture.new
    fixture.branch("work")
    fixture.write("#{TEMPLATES}/create_things.rb.tt", "class CreateThings; end\n")
    fixture.write("changelog.d/work.md", fragment_text("patch", "### Fixed\n- x\n"))
    fixture.commit("Migration")
    bin = File.expand_path("../../script/semver/bin/surface", __dir__)
    out, _err, status = Open3.capture3(RbConfig.ruby, "--disable-gems", bin, "--base", "main", "--head", "work",
                                       chdir: fixture.dir)

    assert_equal 1, status.exitstatus
    assert_match(/FAIL #{Regexp.escape(TEMPLATES)}.*needs at least major/, out)
  ensure
    fixture&.cleanup
  end

  def test_the_migrations_override_in_a_fragment_passes
    fixture = GitFixture.new
    fixture.branch("work")
    fixture.write("#{TEMPLATES}/create_things.rb.tt", "class CreateThings; end\n")
    text = "---\nlevel: patch\noverrides:\n  migrations: not a table\n---\n### Fixed\n- x\n"
    fixture.write("changelog.d/work.md", text)
    fixture.commit("Override")

    assert_predicate Semver::Check.between(base: "main", head: "work", dir: fixture.dir).verdict, :passed?
  ensure
    fixture&.cleanup
  end
end
