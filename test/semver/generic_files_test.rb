require_relative "semver_test_helper"

# A copy replaces only stamp.rb, rules.rb and rules_test.rb: nothing else may name its files or its name.
class GenericFilesTest < ActiveSupport::TestCase
  ROOT = File.expand_path("../..", __dir__)
  PER_REPOSITORY = %w[script/semver/stamp.rb script/semver/rules.rb test/semver/rules_test.rb
                      test/semver/generic_files_test.rb].freeze
  SHARED = %w[README.md Gemfile.lock CHANGELOG.md].freeze

  def generic_files
    paths = Dir.glob("{script/semver.rb,script/semver/**/*,test/semver/**/*}", base: ROOT)
    paths.select { |path| File.file?(File.join(ROOT, path)) } - PER_REPOSITORY
  end

  def test_generic_files_name_no_stamped_path_and_no_appkit
    names = (Semver::Stamp::LINES.keys - SHARED) + %w[Appkit appkit]

    generic_files.each do |path|
      text = File.read(File.join(ROOT, path))

      names.each { |name| assert_not_includes text, name, "#{path} names #{name}" }
    end
  end
end
