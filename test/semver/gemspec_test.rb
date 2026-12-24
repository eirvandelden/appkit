require_relative "semver_test_helper"

class GemspecTest < ActiveSupport::TestCase
  def specs
    Dir[File.expand_path("../../*.gemspec", __dir__)].map { |path| Gem::Specification.load(path) }
  end

  def test_gem_files_exclude_script
    specs.each { |spec| assert_empty spec.files.grep(%r{\Ascript/|\Achangelog\.d/}) }
  end

  def test_every_gem_holds_files_under_lib
    specs.each { |spec| assert_not_empty spec.files.grep(%r{\Alib/}), spec.name }
  end
end
