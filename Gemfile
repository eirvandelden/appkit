source "https://gem.coop"

gemspec

# mvpa-css can't be declared in the gemspec: it's sourced from a git branch, and
# gemspecs can't declare git dependencies (RubyGems requires released gem sources
# there). Consuming apps must add this same line to their own Gemfile too.
gem "mvpa-css", github: "eirvandelden/mvpa.css"

# rubocop-eirvandelden can't be declared in the gemspec either, for the same reason as
# mvpa-css above: it is sourced from git.
gem "rubocop-eirvandelden", github: "eirvandelden/rubocop-eirvandelden", require: false

# Without a committed Gemfile.lock a fresh resolve picks RuboCop 1.74, which does not know
# TargetRubyVersion 4.0. Keep the floor at a release that does.
gem "rubocop", "~> 1.92", require: false

gem "lefthook", require: false

# Type signatures: rbs-inline generates sig/ from the #: comments, steep checks it.
gem "rbs-inline", "~> 0.14", require: false
# steep 2.2 needs rbs ~> 4.3, whose core signatures type __dir__ as String (install_generator.rb source_root).
gem "steep", "~> 2.2", require: false
