# Delivery account: semver-releases

Behaviour delivered: appkit releases follow semver. Each PR declares its level in `changelog.d/<slug>.md`. A release workflow tags every merge to `main` as `X.Y.Z` with no `v` prefix, moves the major tag, stamps `CHANGELOG.md` and creates the GitHub Release. A PR check compares the diff with the public surface and fails when the declared level is too low. `AGENTS.md`, `README.md` and `GLOSSARY.md` carry the agent rules.

Evidence, on Ruby 4.0.10 at the delivered commit: the suite ran 414 times (1121 assertions) with no failures, errors or skips. RuboCop (151 files), `erb_lint`, `rbs:check` and `steep` report no problems. `brakeman-dummy` and `brakeman-gem` report no warnings. `bundler-audit` finds no vulnerabilities.

Review: 32 rounds. Odd rounds came from Codex, the rest from Claude, and each ended with every finding fixed or dismissed with a reason. The last Codex round (31) and the last Claude round (32) left no open finding. Between rounds 26 and 28 the release code was simplified to match mvpa.css, which closed the step-reference rewriting findings by removing that code.

Limitations: the retro has not run. `retro-table.md` is a draft that Etienne must review (Level column, three reworded steps in `retro-corrections.md`) and mark accepted, then `retro.rb apply` and `verify` run before this PR merges. Merging first makes the release fail with `NoBaseline`. Detection is a heuristic. The release workflow has run against a bare remote in tests only.
