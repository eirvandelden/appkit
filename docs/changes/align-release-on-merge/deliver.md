# Delivery account: align-release-on-merge

## Behaviour delivered

- `script/semver/bin/release` runs only when `GITHUB_ACTIONS` is `true`. Elsewhere it prints `semver release runs only in GitHub Actions: it resets and cleans the checkout`, exits 1 and leaves the checkout as it was. In Actions it prints `released X.Y.Z` or `nothing to release`.
- `stamp.rb` is data only: `Stamp::LINES` (stamped file to version-line template), `Stamp::CHANGELOG` and `Stamp.write_extra`. The new shared `Semver::Stamper` does the stamping. `Release#cut` calls `Stamper.check!` before `reconcile`, so a stamped file without its version line stops the release before anything reaches the remote.
- `push_atomic` retries only a lost race on `main` (`(fetch first)` or `(non-fast-forward)`). A push that a hook or ruleset declines fails at once with git's message.
- A new major tag points at the release commit (`<tag>^{commit}`), also when the release tag is annotated.
- Fragment errors name the file once, on both sides of the diff. A `Psych::Exception` from the front matter becomes that error, not a stack trace.
- The fragment rules refuse a file in `changelog.d` that is not `README.md` and does not end in `.md` (a dot-prefixed name is ignored), a major fragment without a numbered `### Upgrading` step, a loose Upgrading line, a fragment with no section and a repeated section. `Fragment.fragment_file?` decides which files are fragments for both the release and the PR check.
- The PR check reads only the level from the base side's front matter, so a PR can repair a pending fragment that a newer section rule refuses, and can delete a stray non-Markdown file.
- `Check` takes `rules:`. The code splits into a release half, which every repository copies, and a surface half, which only consumed repositories copy. Only `stamp.rb`, `rules.rb` and `rules_test.rb` differ per repository; `generic_files_test.rb` pins that no generic file names a stamped path or appkit.
- `parsers.rb` reads a multi-line `pin_all_from` with an expression path and ignores a trailing comment.
- The semver test helper clears every `GIT_*` variable and sets `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`, so a run from a git hook never touches the real repository.
- `changelog-check.yml` keeps no checkout credentials and cancels a superseded run. Both workflows start with `---`.
- `Steepfile` has a `target :semver` that type-checks `script/semver.rb` and `script/semver/`.
- AGENTS.md `## Releases and versions` states the new fragment rules and the release guard. GLOSSARY.md has **Major tag**, **Stamped file** and **Version line**.
- `changelog.d/align-release-on-merge.md` declares `level: patch`. Apps need no change.

## Commits

- `365311e` Guard the semver release run and stamp through one shared Stamper
- `7cc6e55` Tighten fragment rules and split the semver surface half
- `6b071cb` Check the semver tooling with Steep, tighten both workflows and document the rules
- `fc1c3f4` docs: glossary terms for align-release-on-merge
- `94beab3` Let a PR repair a pending fragment or delete a stray changelog.d file
- `38914a1` Assert the exact GitHub Release body in the release flow test
- `241674d` Tighten three semver test assertions and always clean up local fixtures
- `52b5bb1` Put split semver calls on readable lines
- `6053a2b` Decide which changelog.d files are fragments in one place

## Evidence

All entries were recorded with `delivery-evidence` at `6053a2b` (the audit entries at `dde7375`, which adds only `review.md`) and are fresh.

- In a scratch clone, `ruby script/semver/bin/release` with `GITHUB_ACTIONS` unset printed the refusal line, exited 1 and left HEAD unchanged.
- In a scratch clone, `ruby --disable-gems script/semver/bin/surface --base origin/main --head HEAD`:
  - clean branch: `Declared level: patch`, exit 0;
  - added `changelog.d/broken.md` with `level: [minor`: `semver check failed: changelog.d/broken.md: fragment front matter is not valid YAML: …`, exit 1;
  - added `changelog.d/notes.txt`: `changelog.d/notes.txt is not a fragment: a fragment is changelog.d/<slug>.md`, exit 1;
  - against a base holding `notes.txt`, a commit that deletes it: `Declared level: patch`, exit 0;
  - a major fragment with only `### Added`: `a major fragment needs at least one numbered Upgrading step`, exit 1.

## Check results

- Tests: `bundle exec rake test`, 483 runs, 1522 assertions, 0 failures, 0 errors, 0 skips.
- RuboCop: 157 files, no offences.
- erb_lint: no errors.
- `rake rbs:check` and `rake steep`: no type error on any target, `semver` included.
- Brakeman (dummy app and gem root): no warnings.
- bundler-audit: no vulnerabilities.

## Review outcome

- Round 1 (Claude `reviewer` agent, pane t2q3) at `fc1c3f4`: 3 Important, 5 Nit. All fixed in `94beab3` to `52b5bb1`.
- Round 2 (pane t2s2) at `52b5bb1`: 1 Nit, fixed in `6053a2b`.
- Round 3 (pane t2s4) at `6053a2b`: no findings. Committed as `dde7375`.
- The Codex round did not run: the plan records `Codex: no`.

## Limitations

- No real `release.yml` or `changelog-check.yml` run was made. The check runs on this PR; the release runs on merge.
- The candidate table compares copies at their last locally fetched refs. A copy fix merged later is not ported; each copy's re-pin plan diffs again.
- A pending fragment whose front matter is broken YAML on `main` still fails the PR that repairs it, as before this change. The plan keeps base-side front-matter errors as errors that name the path.
