# Delivery account: fix-redundant-steep-ignores

## Behaviour delivered

- `bundle exec rake steep` is green again on both targets: `app/` and `lib/`, and the host check in `test/types/`.
- The redundant `# steep:ignore UnknownConstant` on the Solid Cache guard in `lib/appkit/engine.rb` is gone, with its stale reason comment. The okcomputer ignore below it stays.
- The redundant `# steep:ignore ArgumentTypeMismatch` on `source_root` in `lib/generators/appkit/install/install_generator.rb` is gone, with its reason comment.
- The development `Gemfile` requires `steep ~> 2.2`, with a reason comment. `steep` 2.2 requires `rbs ~> 4.3`, so no resolution loads the `rbs` 4.2 core signatures.
- `changelog.d/fix-redundant-steep-ignores.md` declares `level: patch`. Apps need no change.

## Commits

- `1fdb33a` Raise the steep floor to ~> 2.2
- `15af2ab` Remove two redundant steep:ignore comments
- `c757afd` Add changelog fragment for fix-redundant-steep-ignores

## Evidence

All entries were recorded with `delivery-evidence` at `c757afd` and are fresh.

- Before the fix, `bundle exec rake steep` failed with two `Ruby::RedundantIgnoreComment` warnings (implement stage).
- Fresh lock (`steep` 2.2.0, `rbs` 4.3.0): `bundle exec rake steep` prints "No type error detected" for both targets.
- Floor check: the `Gemfile` requirement `~> 2.2` refuses `steep` 2.1.0 (exit 0).
- Stale lock: the main checkout's `Gemfile.lock` (`steep` 2.1.0, `rbs` 4.2.0), copied into a scratch export of `HEAD`, re-resolved under `bundle exec` and loaded `rbs` 4.3.0 and `steep` 2.2.0.
- `script/semver/bin/surface --base origin/main --head HEAD`: `Declared level: patch`, exit 0.

## Check results

- Tests: `bundle exec rake test`, 422 runs, 1152 assertions, 0 failures, 0 errors, 0 skips.
- RuboCop: 150 files, no offences.
- erb_lint: no errors.
- `rake rbs:check`: exit 0, `sig/` unchanged.
- `rake steep`: no type error on both targets.
- Brakeman (dummy app and gem root): no warnings.
- bundler-audit: no vulnerabilities.

## Review outcome

- Round 1 (Claude `reviewer` agent, pane t2ns) at `c757afd`: no findings. Committed as `82ec001`.
- The Codex round did not run: the plan records `Codex: no`.

## Limitations

- Signatures still resolve fresh (`rbs` gem and `ruby/gem_rbs_collection` at `main`), by design. A future upstream signature change can turn `rake steep` red again with no appkit commit.
