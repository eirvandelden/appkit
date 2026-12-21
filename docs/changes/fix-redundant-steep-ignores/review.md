# Review: fix-redundant-steep-ignores

## Round 1 — 2026-12-21T14:34:02Z — c757afd

No findings.

REVIEW.md is absent, so the reviewer's default passes ran (Bugs, Security, Compliance, Design). Base: `origin/main` (`0cb8402`).

Checks run in this worktree (`steep` 2.2.0, `rbs` 4.3.0 from a fresh lock):

- `bundle exec rake steep`: "No type error detected" for `app/` and `lib/`, and for `test/types/`.
- `bundle exec rake rbs:check`: exit 0, `sig/` unchanged.
- `bundle exec rubocop`: 150 files, no offences.
- `bundle exec erb_lint --lint-all`: no errors.
- `bin/rails test`: 422 runs, 0 failures, 0 errors, 0 skips.
- `script/semver/bin/surface --base origin/main --head HEAD`: `Declared level: patch`, exit 0.
- Floor check (Bundler DSL, `steep` 2.1.0 refused): exit 0. `steep` 2.2.0 requires `rbs (~> 4.3)`.

Compliance:

- Fresh lock, `rake steep` green on both targets → verified by the `rake steep` run above.
- A stale lock cannot load `rbs` 4.2 → the `~> 2.2` floor refuses `steep` 2.1.0 (floor check), and `steep` 2.2.0 requires `rbs ~> 4.3`.
- `sig/` unchanged → `rake rbs:check`.
- Generator and Solid Cache guard behave as before → `test/appkit/engine_test.rb` and `test/generators/appkit/install_generator_test.rb` pass in the full suite.
- RuboCop clean → verified.
- No test was weakened, skipped or deleted. No public method, call chain, query or glossary `Avoid:` term enters the diff.
