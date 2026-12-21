---
level: patch
---
### Fixed
- appkit's own `bundle exec rake steep` check passes again. Newer signatures (`rbs` 4.3 and the `solid_cache` types in `ruby/gem_rbs_collection`) made two `# steep:ignore` comments redundant, so they are gone, and appkit's development `Gemfile` requires `steep ~> 2.2`. Apps need no change.
