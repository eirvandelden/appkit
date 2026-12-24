require_relative "surface_test_helper"

class RuleTest < ActiveSupport::TestCase
  def rule(**levels)
    defaults = { added: Semver::Level::MINOR, removed: Semver::Level::MAJOR, changed: Semver::Level::PATCH }
    Semver::Rule.new(id: "local", glob: "config/*.rb", parser: Semver::Parsers.method(:importmap_pins).to_proc,
                     **defaults, **levels)
  end

  def levels(before, after)
    rule.findings(path: "config/importmap.rb", before: before, after: after).map { |finding| finding.level.to_s }
  end

  def test_findings_for_added_removed_and_changed_facts
    assert_equal %w[minor], levels(nil, "pin \"a\", to: \"a.js\"\n")
    assert_equal %w[major], levels("pin \"a\", to: \"a.js\"\n", nil)
    assert_equal %w[patch], levels("pin \"a\", to: \"a.js\"\n", "pin \"a\", to: \"b.js\"\n")
  end

  def test_a_nil_level_is_not_detected
    assert_empty rule(changed: nil).findings(path: "p", before: "pin \"a\", to: \"a\"\n",
                                             after: "pin \"a\", to: \"b\"\n")
  end

  def test_match_follows_the_glob
    assert_equal [ true, false ], [ "config/importmap.rb", "lib/config/importmap.rb" ].map { |path| rule.match?(path) }
  end

  def test_a_callable_level_sees_the_fact_value
    seen = []
    callable = lambda do |key, value|
      seen << [ key, value ]
      Semver::Level::MAJOR
    end
    after = "pin \"a\", to: \"a.js\"\n"
    findings = rule(added: callable).findings(path: "config/importmap.rb", before: "", after: after)

    assert_equal [ [ "a", "a.js" ] ], seen
    assert_equal "major", findings.first.level.to_s
  end

  def test_an_unparsed_fact_is_major_whatever_the_levels
    parser = ->(_text) { { "unparsed:line" => "" } }
    unparsed = Semver::Rule.new(id: "u", glob: "*", parser: parser,
                                added: Semver::Level::PATCH, removed: nil, changed: nil)

    assert_equal %w[major], unparsed.findings(path: "x", before: nil, after: "x").map { |f| f.level.to_s }
  end
end
