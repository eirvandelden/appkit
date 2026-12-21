# Plan: Port the copies' release fixes back into appkit's semver reference

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-21). Type: chore. Delivery: autonomous. Codex: no.

## Problem

appkit's `script/semver/`, its `test/semver/` and its two workflows (`release.yml`, `changelog-check.yml`) are the Ruby reference of the release-on-merge strategy at `0cb84023c87ea232c4c08da721861751e8a55812`. Six repositories copied that code, or wrote their own version of it, and then fixed things the reference still gets wrong. Examples: a release whose version file lost its `VERSION = "…"` line goes out with a stale version and no error. A run of `script/semver/bin/release` on a developer checkout runs `git reset --hard` and `git clean -fdq` on it. A test run from a git hook writes fixture commits into the real repository, because the hook's `GIT_DIR` wins over `git -C`. A fragment with broken YAML makes `bin/surface` crash with a stack trace that names no file.

The copies cannot copy the reference byte for byte today either. appkit's tests name `lib/appkit/version.rb` and appkit's own surface rules in files that every repository needs, so each copy edits them and drifts.

## Proposed outcome

appkit holds every fix a copy holds that is worth keeping, and it refuses the failure cases above. Every Ruby copy can then re-pin to the merge commit of this change and copy its files byte for byte. The code splits into two halves (see `### Halves`). Every repository copies the release half. Repositories that others consume (gems, `my-rails-template`) also copy the surface half; apps (activeplay, cityofbrass, ddicompendium) do not, per the alignment decision "Surface check: … None in apps". Only three files differ per repository: `script/semver/stamp.rb` (release half), `script/semver/rules.rb` and `test/semver/rules_test.rb` (surface half). `test/semver/gemspec_test.rb` loads every `*.gemspec` in the root, so an app with none copies it unchanged too.

## Affected users and systems

- appkit's release run (`release.yml`) and PR check (`changelog-check.yml`). They run the changed code on the first merge after this change.
- appkit contributors and agents who write `changelog.d/<branch-slug>.md` fragments: the fragment rules get stricter (see Acceptance criteria).
- The copies that re-pin to this change's merge commit afterwards: cozy-builder, rubocop-dragonruby, MVPA.css, ddicompendium, my-rails-template, cityofbrass, solunized, activeplay, rubocop-eirvandelden. Their own plans do the re-pin; this change touches none of them.
- Apps that use appkit: none. `script/` and `changelog.d/` never ship in the gem (`test/semver/gemspec_test.rb`), and neither workflow is the reusable `rails-ci.yml`.

## Constraints

- Settled on 2026-12-20 (campaign brainstorm `~/.agents/campaigns/align-release-on-merge/brainstorm/appkit.md`): one appkit change holds every port-back. Branch and slug `align-release-on-merge`. Type chore. Delivery autonomous, Codex no.
- `script/semver/` uses the Ruby standard library only (AGENTS.md `## Releases and versions`). The release job runs plain `ruby` with no bundle.
- Tests stay `ActiveSupport::TestCase` (settled).
- `parsers.rb` is copied whole into every repository (settled: only `stamp.rb`, `rules.rb` and the repository's own rules test differ).
- No dependency is added, removed or upgraded. The Steep target below uses standard-library signatures only (`library "date", "digest", "open3", "yaml"`).
- Workflow edits need Etienne's approval under playbook rule 13: `release.yml` (document marker only) and `changelog-check.yml` (document marker, `persist-credentials: false`, `concurrency`). Etienne approved them on 2026-12-20 (`## Decisions`). No other workflow edit is approved.
- The change releases as `level: patch`: nothing an app can see changes.
- Every copy releases from a branch called `main`. `repository.rb` and `release.yml` name `main`, and P5 matches `-> main`. ddicompendium renames `master` to `main` in its own PR before its release change (alignment decision, 2026-12-20), so no branch setting is needed.

## In scope

Every row marked **port back** in `## Candidates`, plus the seam that makes the copies byte-identical (rows P14 to P18), plus:

- AGENTS.md `## Releases and versions`: the new fragment rules (P9 to P12) and the release guard (P1).
- `changelog.d/align-release-on-merge.md` with `level: patch` and a `### Changed` section.
- `Steepfile`: a `target :semver` (P31).

## Out of scope

- Every row marked **drop** or **stays in the copy** in `## Candidates`.
- Any change in another repository. Each copy re-pins in its own plan after this change merges.
- The JS reference (herdr-space-finder). It is compared for behaviour only.
- A check job that gates the release job on a green test run (JS reference `release.yml`): a follow-up, see X17.
- `rails-ci.yml`, `dependabot-automerge.yml`, `ci.yml` and every other workflow.
- `lib/`, `app/`, `config/`, the gemspec and everything an app loads.
- The hardening of `Parsers.workflow_inputs` against YAML keys with no value (X3): a follow-up.

## Acceptance criteria

- Running `ruby script/semver/bin/release` on a laptop, where `GITHUB_ACTIONS` is not `true`, prints `semver release runs only in GitHub Actions: it resets and cleans the checkout`, exits 1, and leaves HEAD, the index and untracked files as they were.
- On a fixture repository tagged `1.2.3` with one merge and no fragment, `bin/release` (with `GITHUB_ACTIONS=true`) prints `released 1.2.4`; a second run prints `nothing to release`.
- A release whose `lib/appkit/version.rb` has no `VERSION = "…"` line stops with an error that names the file, before it creates a GitHub Release, moves a major tag or pushes anything.
- The semver tests run inside a git hook leave the real repository untouched: with `GIT_DIR` and `GIT_INDEX_FILE` of a decoy repository set, the decoy gets no commit and no index change.
- A release push that a branch ruleset or hook declines (`! [remote rejected] HEAD -> main (pre-receive hook declined)`) fails on the first attempt with git's message. A push that loses a race (`(fetch first)` or `(non-fast-forward)` on `main`) is retried, up to three attempts.
- A file `changelog.d/notes.txt` or `changelog.d/fix.markdown` stops the release and fails the PR check with `changelog.d/notes.txt is not a fragment: a fragment is changelog.d/<slug>.md`. `changelog.d/README.md` stays allowed.
- A fragment with `level: [minor` fails the PR check with exit 1 and the error line `semver check failed: changelog.d/<name>.md: …`, not with a stack trace. Every fragment error names the fragment's path once, on the base side of the diff too.
- A `level: major` fragment with only `### Added` is refused: a major fragment needs at least one numbered `### Upgrading` step.
- An Upgrading line that is not a numbered step and not indented by at least two spaces (for example an unindented code fence after `1. Add this:`) is refused.
- A fragment with front matter and no `###` section is refused. A fragment that repeats `### Fixed` is refused.
- `pin_all_from File.expand_path("../app/javascript/controllers", __dir__),\n  under: "controllers"` in `config/importmap.rb` is one importmap fact with the key `File.expand_path("../app/javascript/controllers", __dir__) under:controllers` (the raw path expression, whitespace collapsed) and the value `""`. A trailing `# under: "x"` comment on `pin "a", to: "a.js"` leaves the key `a`.
- A copy that replaces only `stamp.rb`, `rules.rb` and `rules_test.rb` with its own gets a green `test/semver` suite from appkit's other files unchanged. Proof inside appkit: no generic file under `script/semver` or `test/semver` names a `Stamp::LINES` path, `Appkit` or `appkit` (the generic-files test skips itself).
- When the newest release tag is annotated and no major tag exists yet, the first run puts the major tag on the release commit itself (`git cat-file -t refs/tags/7` prints `commit`).
- The PR check's checkout keeps no credentials, a newer push to the same PR cancels the older check run, and both workflows start with `---`.
- `bundle exec rake steep` type-checks `script/semver.rb` and `script/semver/` with no error.

## Decisions

- One appkit change ports back every fix a copy holds; every Ruby copy then re-pins to its merge commit and copies byte for byte; only `stamp.rb`, `rules.rb` and each repository's own rules test differ — Etienne, 2026-12-20, so the strategy has one source.
- `bin/release` refuses to run unless `GITHUB_ACTIONS` is `true`, with a test — Etienne, 2026-12-20: the release resets and cleans the checkout it runs in.
- `semver_test_helper.rb` clears `GIT_DIR` and the related `GIT_*` variables — Etienne, 2026-12-20: rubocop-dragonruby's lefthook pre-commit run broke without it.
- Tests stay `ActiveSupport::TestCase`; copies without ActiveSupport add it as a development dependency — Etienne, 2026-12-20, so the tests copy byte for byte.
- Every port-back candidate is decided once, in this plan: the recommendation in `## Candidates` stands unless Etienne flips a row before he types "accepted" — Etienne, 2026-12-20, via the campaign brainstorm.
- Every recommendation in `## Candidates` stands as written: P1 to P37 port back, X1 to X25 drop or stay in their copy, and X17 (the check job that gates the release) is a follow-up — Etienne, 2026-12-20, via the coordinator; no reason given.
- The workflow edits P27 to P29 are approved under playbook rule 13: `---` at the top of `release.yml` and `changelog-check.yml`, plus `persist-credentials: false` and `concurrency` in `changelog-check.yml` — Etienne, 2026-12-20, via the coordinator; no reason given.
- The code splits into a release half, which every repository copies, and a surface half, which only repositories that others consume copy (`### Halves`) — Etienne, 2026-12-20, via the coordinator, so apps with no surface check still copy byte for byte.

## Open questions

None.

## Candidates

Each row is one difference between a copy and appkit `0cb8402`, found by diffing the copy against appkit. Sources: C = cozy-builder `origin/main` `dbe0739` (`script/semver`), R = rubocop-dragonruby `origin/main` `bd78b89` (`tools/semver`), M = MVPA.css `origin/main` `5be8a4d` and my-rails-template `release-on-merge` `d2f1b00` (one lineage), D = ddicompendium `release-on-merge` `11d302d`, B = cityofbrass `release-on-merge` `965514f` (`lib/versioning`), J = herdr-space-finder `align-release-on-merge` `90c1ca3` (JS, behaviour only). `git fetch` failed on this machine, so the C, R and M refs are the last fetched ones (18 and 26 November, 18 December 2026); the copy plans name the same commits. "Settled" rows come from the Decisions above.

### Port back

| ID | Sources | What appkit gains | appkit today | Why |
|---|---|---|---|---|
| P1 | settled; B1, M11 | `bin/release` aborts unless `ENV["GITHUB_ACTIONS"] == "true"` | Runs anywhere | It runs `reset --hard` and `clean -fdq` on the checkout and pushes with the caller's credentials |
| P2 | settled; R8, B2, M12, JS fixture | `semver_test_helper.rb` deletes every `GIT_*` variable when it loads, as `rakelib/signatures.rake:56` already does for `rake steep`, then sets `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1` (as the JS fixture does), so no global `core.hooksPath`, signing or hook reaches any fixture repository, `advance_remote`'s clone included. The P5 hook test sets `core.hooksPath hooks` on its bare remote | Fixtures inherit the hook's environment and run the global hooks | `GIT_DIR` wins over `git -C`, so a hook run commits fixtures into the real repository; `GIT_CONFIG_*` from a hook would inject config. Tests that set `GIT_COMMITTER_DATE` do so after load |
| P3 | C1, M7, J2 | `Stamper.check!` and `Stamper.apply` (shared, see P15) raise `ArgumentError` naming the file when a stamped file is missing or lacks its version line | `sub` does nothing; the tag ships with a stale `VERSION` | A silent wrong release becomes a failed run |
| P4 | C2 | `Release#cut` calls `Stamper.check!` right after `refresh`, before `reconcile` | `reconcile` can create GitHub Releases and move major tags before anything refuses | Nothing reaches the remote from a broken tree |
| P5 | JS plan, J13, B5 | `push_atomic` raises `Rejected` (retry) only for `(fetch first)` or `(non-fast-forward)` on `-> main`; every other failure raises `CommandFailed` at once | Any message with `rejected` is retried three times and reported as a race | A ruleset or hook refusal is not a race; three retries hide git's reason |
| P6 | J12 | Tests of `Repository::DEFAULT_RUNNER`: returns stdout only, raises with stderr | No test | P5 parses stderr from the runner's message |
| P7 | JS plan | `Fragment.pending` and the PR check refuse any file in `changelog.d` that is not `README.md`, does not end in `.md` and does not start with a dot (a local `.DS_Store` stays ignored) | Silently ignored, so its level is lost | A misnamed fragment must not release at the wrong level |
| P8 | M1, B3, J6 | Every fragment error starts with `<path>:`; any `Psych::Exception` from the front matter (a syntax error, a disallowed class such as a date value, an alias) becomes that `ArgumentError`, as `parsers.rb:199` already rescues for locale files. `Check#invalid` drops its own path prefix, so the path shows once, and `Check#fragment_problems` passes `path:` when it parses the base side | No path; bad YAML crashes `bin/surface` with a stack trace | The failed run must name the bad file |
| P9 | M2, J9 | A `level: major` fragment needs at least one numbered `### Upgrading` step | Accepted | AGENTS.md already defines major as "apps must act", with an Upgrading section |
| P10 | M3, J10 | Every Upgrading line after the first is a numbered step or a continuation indented by at least two spaces | Loose lines glue onto the step before | An unindented line renders outside the numbered list |
| P11 | M4, J8 | A fragment needs at least one section | Accepted; the notes fall back to commit subjects while the level still counts | An entry with no text says nothing |
| P12 | M29, J7 | A repeated `### X` section is refused | Merged | Both other lineages refuse it; it is an authoring slip |
| P13 | M5 | `Parsers.importmap_pins` reads a `pin_all_from` that spans lines or has an expression path, and ignores trailing comments | Misses MVPA's real `pin_all_from File.expand_path(…),\n under: …`; reads `# under: "x"` as an option | Latent wrong floor; MVPA's file is the real case |
| P14 | M8, R11 | `Check.between(rules:)` and `Check.new(rules:)`, defaulting to `Rule::ALL`; known override ids come from the injected rules | Reads `Rule::ALL` directly | Generic tests inject a fixture rule, so they copy unchanged |
| P15 | D5, M9, R10 | `stamp.rb` becomes data only: `Stamp::LINES` (stamped file → version-line template, `%s` for the version) replaces `VERSION_FILE`, plus `Stamp.write_extra(version)` for anything that is not a version line (appkit: none). The stamping logic moves to a new shared `script/semver/stamper.rb` (`Semver::Stamper`). `GitFixture#write_version(version)` and `#stamped?(version)` seed and assert through `LINES` | Tests hard-code `lib/appkit/version.rb` and `module Appkit` | The three release test files then copy unchanged |
| P16 | M16 | `Repository#changelog_notes` reads `Stamp::CHANGELOG`; `generic_files_test.rb` asserts no file under `script/semver` or `test/semver`, other than `stamp.rb`, `rules.rb`, `rules_test.rb` and itself, names a `Stamp::LINES` path other than the shared names `README.md`, `Gemfile.lock` and `CHANGELOG.md`, or `Appkit` or `appkit`. The shared names are allowed: the generic helper writes `README.md`, and every copy uses `CHANGELOG.md` | Hard-codes `"CHANGELOG.md"` | Keeps the repository-specific part inside `stamp.rb` and `rules.rb` |
| P17 | R11 | Generic `rule_test.rb` with a local rule; appkit's `Rules::ALL` cases from `rule_test.rb`, `check_test.rb`, `surface_change_test.rb` and `parsers_test.rb` move to `test/semver/rules_test.rb` | Generic and rule-specific cases share files | `rules_test.rb` is the third per-repository file |
| P18 | R6, M6 | `surface_cli_test.rb` runs `bin/surface` with `--disable-gems`: a clean branch exits 0, a deleted pending fragment exits 1, a fragment with broken YAML exits 1 and names it; the rule-specific CLI case sits in `rules_test.rb` | No end-to-end test; the P8 crash went unseen | Covers option parsing, exit codes and the load path |
| P19 | R4, R5 | The two "standard library only" tests run `ruby --disable-gems` with `RUBYOPT` and every `BUNDLE_*` variable removed | Under `bin/rails test` the child inherits `-rbundler/setup`, so a stray `require "active_support"` passes | The release job runs plain `ruby` |
| P20 | R7, C17 | `release_flow_test` asserts the exact GitHub Release body | Only checks that the release exists; `remote_test` `test_the_moving_major_tag_follows_the_newest_release` already covers the major tag | The body is what apps read |
| P21 | R2 | A `repository_test` of the push order: one `push --atomic origin HEAD:refs/heads/main refs/tags/X:refs/tags/X`, then the major tag | Counted only | Pins how `publish` works |
| P22 | C18, R3 | `version_test`: a major bump of `0.4.2` gives `1.0.0` | No test | Most copies start at 0.x |
| P23 | C19 | `check_test`: a new `minor` fragment with `### Upgrading` fails | Only `patch` is tested | A `== PATCH` regression would pass |
| P24 | R9 | `gemspec_test` loads every `*.gemspec` in the root (none in an app, so it copies unchanged) and also asserts each gem holds files under `lib/` | Names `appkit.gemspec`; passes on an empty `spec.files` | A broken `Dir[…]` would pass |
| P25 | R12, M17 | `stamp_test.rb` (tests the shared `Stamper`): stamping rewrites only the version inside every version line and keeps the rest of the line (`#: String`) and file; `apply` puts the new section after the header and before the newest section, deletes the fragments and returns `Stamp::LINES.keys`, `Stamp::CHANGELOG`, the paths `Stamp.write_extra` returned and the deleted fragments | No test | A stamp that drops `#: String` breaks `rbs:check` after a release |
| P26 | D4, D4a | A `remote_test` with annotated release tags and no major tag; `move_major_tag` creates a new major tag on `<tag>^{commit}`. `publish` is unchanged: it tags lightweight. An existing major tag on a tag object, such as appkit's own `0`, stays as it is: `move_major_tag` compares peeled commits and returns early | A new major tag points at the tag object | Every retro made annotated tags; the major tag should name the commit |
| P27 | R1, M15 | `changelog-check.yml` checkout sets `persist-credentials: false`, with a `check_workflow_test` | Token stays in `.git/config` while PR code runs | Same protection as `release.yml` |
| P28 | M13, D1 | Both workflows start with `---`, with a test in `release_workflow_test` and in `check_workflow_test` | `yamllint --strict` exits 2 on both | MVPA runs strict yamllint and copies the files byte for byte |
| P29 | M14 | `changelog-check.yml` gets `concurrency: { group: changelog-check-${{ github.ref }}, cancel-in-progress: true }`, with a `check_workflow_test` | Superseded runs keep running | Cheap; both other lineages do it |
| P30 | B4 | `release_workflow_test` asserts no workflow-level or job-level `env` and no `secrets.` reference in `release.yml` | Only step-level `env` is checked | The write token stays in one step |
| P31 | C4–C12, C15 | `Steepfile` `target :semver` (`check "script/semver.rb"`, `check "script/semver"`, `inline: true`); the typing fixes C4–C11 from cozy, and for C12 only `Rules.build` taking `untyped` levels; new fixes for the three errors cozy never had (`parsers.rb` `route_action_list`, `workflow_inputs`, `importmap_pins`) | The `#:` comments in `script/` are never checked; Steep reports 26 errors | Unchecked signatures drift; cozy's Steep target needs a reference that passes |
| P32 | R13 | `Findings#each(...)` forwards with `...` | `each(&)`, a syntax error under Ruby 3.0 RuboCop targets | Same code passes RuboCop on every copy's Ruby target |
| P33 | J11 | `bin/release` prints `released X.Y.Z` or `nothing to release`; `Release#cut` returns the published `Version` or `nil` | Prints nothing | The Actions log shows the outcome; P1's bin test shares the setup |
| P34 | J19 | `fragment_test`: every pending fragment in the repository's own `changelog.d` is valid (passes when the folder is missing) | Only the PR check validates added or edited fragments | A rule change (P9 to P12) can break an untouched pending fragment, seen only when the release fails |
| P35 | R15 | `parsers_test`: invalid locale YAML gives an `unparsed:yaml` fact | No test | Pins the existing rescue |
| P36 | R16 | `rules.rb` comment points at AGENTS.md `## Releases and versions` | Cites a CLAUDE.md section that no longer exists | Comment only |
| P37 | R17 | `agent_rules_test` asserts AGENTS.md says never to edit `CHANGELOG.md` by hand, and names every `Stamp::LINES` path (a copy whose `LINES` holds `Gemfile.lock` gets no false hand-edit ban) | Names `lib/appkit/version.rb` | Generic, and covers the second hand-edit rule |

### Drop, or stays in the copy

| ID | Sources | What | Why not in appkit |
|---|---|---|---|
| X1 | J1, M21 | Release-commit checks: only version lines change, `HEAD^` equals `origin/main`, `verify_commit` | `refresh` resets to `origin/main` right before stamping, `stage` adds only the stamped paths, and the atomic push refuses a moved `main`. The JS draft plan proposes the `HEAD^` check; it is in no code |
| X2 | J3, J4, M19 | Refuse an existing `## X.Y.Z` heading, or a changelog with no `## ` heading | Reachable only by a hand edit, which AGENTS.md forbids and `agent_rules_test` pins; appkit's fixtures rely on appending to a bare header |
| X3 | R14 | `workflow_inputs` crashes on a key with no value or invalid YAML | No copy holds a fix for appkit's parser; the check already fails closed. Follow-up |
| X4 | M10, R19, C25 | Tests on `Minitest::Test` without ActiveSupport | Settled: tests stay `ActiveSupport::TestCase` |
| X5 | M18 | A PR may only add a fragment, never edit one | appkit allows an edit that keeps a fragment valid and its level (`check_test` `test_raising_a_pending_fragment_is_no_problem`) |
| X6 | M20 | `rake test` (and `gem build`) inside the release job | Needs the full Rails bundle with no committed lockfile; `ci.yml` tests every PR and every push to `main` |
| X7 | M22 | `repair` checks the remote tag before creating a Release | `reconcile` never creates a tag; `gh release create --verify-tag` refuses a missing one |
| X8 | M23 | Surface diff filtered to paths that exist at base | Rare; a rebase clears it |
| X9 | M24, J5, B6 | `[skip ci]` in the release commit | A push with the workflow's `GITHUB_TOKEN` starts no workflow run |
| X10 | M25 | Stamp the gem's own lines in `Gemfile.lock` | appkit ignores `Gemfile.lock`; rubocop-dragonruby already does it in its own `stamp.rb` |
| X11 | M26, J20 | Last release = max of the version file and the tags | `tag --merged HEAD` is the agreed baseline |
| X12 | M27 | A `fragments` executable | `bin/surface` and P34 validate fragments |
| X13 | M28, B6 | Added-order tie-break on the oldest adding commit | appkit's newest-add order is right for a reused slug (`d3e3477`) |
| X14 | D2 | `level: huge` and `### Removed` cases in `release_test` | `fragment_test` covers both refusals |
| X15 | D3 | `changelog_fragments_test.rb` | P34 does the same in a generic file |
| X16 | D6 | `### Upgrading` allowed below `major` | AGENTS.md: only a major fragment may have it |
| X17 | J16 | A read-only `check` job that the release job `needs:` | A real gap (a red `main` still gets tagged and moves `@7`), but it is a new design, not a fix a copy holds. Follow-up |
| X18 | J17 | Pin `actions/*` to a SHA too | Dependabot updates `actions/checkout@v7`; the tests exempt `actions/` on purpose |
| X19 | J18 | A test that no changelog heading is newer than the version file | The release writes both in one commit; P25 covers the stamp |
| X20 | J14 | `-c core.hooksPath=/dev/null` on every release git call | The CI checkout has no hooks, and P1 stops local runs |
| X21 | J21–J25 | Backfill of untagged versions, explicit tag-exists refusals, rollback, a blank line after headings, tracked-only fragments | The retro already ran; git refuses the same cases; the CI checkout is thrown away; format only; `clean -fdq` makes the working tree the tracked tree |
| X22 | B1 | A dedicated release variable instead of `GITHUB_ACTIONS` | Settled on `GITHUB_ACTIONS`; see Risks |
| X23 | B6 | cityofbrass's other guards (empty or repeated sections handled as P11/P12, indented lines as P10, heading guards as X2, max version as X11, `fetch-tags: true`, the token in the remote URL) | Covered by rows above, redundant with `fetch-depth: 0`, or weaker than the masked `extraheader` |
| X24 | C13, C20, C22, C23, C24, C26, C27 | cozy's refactors, split tests and weaker assertions | Refactor only, or weaker than appkit's assertions |
| X25 | C3, C14, C21, C29, R18, R20–R28, D (branch, version file) | Each copy's stamped files, rules, parsers it lacks, rule tests, README pin test, `tools/` paths, `master` branch and `config/version.rb` | Stamped files, rules and rule tests live in that copy's `stamp.rb`, `rules.rb` and `rules_test.rb`. Paths and branch do not: the generic files name `script/semver`, `test/semver` (`semver_test_helper.rb:9`, `release.yml:48`) and `main`. So every copy moves to `script/semver/` and `test/semver/` in its re-pin plan (rubocop-dragonruby's own draft plan already does), and ddicompendium renames `master` to `main` in its own PR first (alignment decision, 2026-12-20) |

## Design

### Domain terms

- **Fragment**, **Level**, **Floor**, **Public surface**, **Override**, **Last release** (GLOSSARY.md). No word from their avoid lists is used.
- **Major tag** (new): the bare major number, such as `7`, that points at the commit of the newest release of that major. Apps pin `@7`.
- **Stamped file** (new): a file that a release rewrites to hold the new version. `Stamp::LINES` lists each one. appkit has one, `lib/appkit/version.rb`. `CHANGELOG.md` is written too, but it is not a stamped file.
- **Version line** (new): the line in a stamped file that holds the version, written as a template in which `%s` stands for `X.Y.Z`. appkit's is `VERSION = "%s"`.
- "Reference" and "copy" are campaign words. The code does not use them.

### Diagrams

Before:

```mermaid
classDiagram
  class Release { +pending(repository, dir, today)$ +version() +due?() +notes() +cut() void }
  class Repository { +merged_versions() +head_is?(v) +reconcile(vs) +stage(v, paths) +refresh() +publish() +ensure_release(v, notes) -changelog_notes(v) -push_atomic(v) }
  class Stamp { <<module>> VERSION_FILE CHANGELOG +apply(version, notes, fragments)$ +write_version(v)$ +write_changelog(notes)$ }
  class Fragment { +parse(text, path)$ +validate!(text, known_rules, path)$ +pending(dir)$ +validate!(known_rules) }
  class Check { +between(base, head, dir)$ +verdict() +declared() +fragments() +fragment_problems() }
  class SurfaceChange { +between(base, head, rules, dir)$ +findings() +check(level) +added_paths(p) +edited(p) }
  class Rule { ALL +match?(path) +findings(path, before, after) }
  class Rules { <<module>> ALL }
  Release --> Repository : refresh, reconcile, publish
  Release --> Fragment : pending
  Release --> Stamp : apply
  Check --> SurfaceChange : between
  Check --> Fragment : validate!
  Check ..> Rule : reads Rule.ALL
  SurfaceChange --> Rule : default Rule.ALL
  Rules ..> Rule : fills Rule.ALL at load
  Repository ..> CHANGELOG_md : literal path
```

After (changed parts only):

```mermaid
classDiagram
  class Stamp { <<module, per repository, data>> LINES CHANGELOG +write_extra(v)$ }
  class Stamper { <<module, shared>> +check!()$ +apply(version, notes, fragments)$ +write_version(v)$ +write_changelog(notes)$ }
  class Release { +cut() Version? }
  class Repository { -changelog_notes(v) -push_atomic(v) raises Rejected only on a lost race on main }
  class Fragment { +pending(dir)$ refuses non-.md +parse(text, path)$ names path +validate!(known_rules) }
  class Check { +between(base, head, dir, rules)$ +new(surface, head, dir, rules) }
  Release --> Stamper : check! before reconcile, apply
  Stamper --> Stamp : LINES, CHANGELOG, write_extra
  Repository --> Stamp : CHANGELOG
  Check --> Rule : injected rules
  Check --> SurfaceChange : between with the same rules
```

`Release#cut` after the change:

```mermaid
sequenceDiagram
  participant Release
  participant Repository
  participant Stamper
  Release ->> Repository : refresh
  Release ->> Stamper : check!
  Stamper -->> Release : ArgumentError when a stamped file lacks its version line
  Release ->> Repository : reconcile(merged_versions)
  loop at most ATTEMPTS, only while the push lost a race on main
    Release ->> Repository : refresh
    Release ->> Stamper : apply(version, notes, fragments)
    Release ->> Repository : stage, publish, ensure_release
  end
  Release -->> Release : the published Version, or nil
```

### Halves

The alignment gives apps no surface check, so the code splits into two halves, each copied byte for byte:

- **Release half**, every repository: `script/semver.rb` (now loads only `level version fragment repository stamp stamper release`), `script/semver/{level,version,fragment,repository,stamp,stamper,release}.rb`, `script/semver/bin/release`, `.github/workflows/release.yml`, and the tests `semver_test_helper`, `release`, `release_flow`, `remote`, `repository`, `fragment`, `level`, `version`, `stamp`, `release_workflow`, `agent_rules`, `generic_files` and `gemspec`. Per repository: `stamp.rb`.
- **Surface half**, repositories that others consume: `script/semver/check.rb` (now requires `parsers finding findings rule rules surface_change` itself), those six files, `script/semver/bin/surface` (requires `semver` and `semver/check`), `.github/workflows/changelog-check.yml`, and the tests `surface_test_helper`, `check`, `surface_change`, `rule`, `findings`, `parsers`, `surface_cli` and `check_workflow`. Per repository: `rules.rb` and `rules_test.rb`.

`Fragment.validate!` takes `known_rules:` as an argument, so the release half never loads a rule. `generic_files_test` scans whichever generic files the repository holds.

### Signatures

`Semver::Stamp` (`script/semver/stamp.rb`, per repository, data only): which files carry the version, and the changelog.

```ruby
# Each stamped file, with its version line; %s stands for the version.
LINES = { "lib/appkit/version.rb" => 'VERSION = "%s"' }.freeze #: Hash[String, String]
CHANGELOG = "CHANGELOG.md" #: String

# Rewrites what is not a version line, such as a placeholder; returns the paths it wrote. appkit has nothing.
#: (Version) -> Array[String]
def self.write_extra(_version) = []
```

`Semver::Stamper` (`script/semver/stamper.rb`, shared): stamps a release into the files `Stamp` names.

```ruby
# Raises ArgumentError "<path> has no line <template>" when a stamped file is missing or lacks its version line.
#: () -> void
def self.check!
# Calls check! first; returns Stamp::LINES.keys, Stamp::CHANGELOG, Stamp.write_extra's paths and the deleted fragments.
#: (version: Version, notes: String, fragments: Array[Fragment]) -> Array[String]
def self.apply(version:, notes:, fragments:)
# Replaces the version inside every match of each stamped file's version line; the rest of the line stays.
#: (Version) -> void
def self.write_version(version)
# Inserts notes before the first "## " line, after the header.
#: (String) -> void
def self.write_changelog(notes)
```

A private `pattern(template)` (`#: (String) -> Regexp`) escapes the template and puts `\d+\.\d+\.\d+` where `%s` is. Every match is replaced (`gsub`): rubocop-dragonruby's `Gemfile.lock` holds its gem line twice. A copy's `write_extra` (rubocop-dragonruby's `<<next>>` cop placeholder) must tolerate a fixture without its file; its test goes in that copy's `rules_test.rb`. A future fix to the stamping logic lands in `stamper.rb` and so reaches every copy byte for byte.

`Semver::Release`: `#: () -> Version?` `def cut`, the published version or `nil` when nothing was due.

`Semver::Fragment`:

```ruby
# Raises for a nested file, or for a file that is not README.md, does not end in .md and does not start with a dot.
#: (String) -> Array[Fragment]
def self.pending(dir)
# Every ArgumentError starts with "<path>: " when path is given; any Psych::Exception becomes one.
#: (String, ?path: String?) -> Fragment
def self.parse(text, path: nil)
# Adds: a major fragment needs a numbered step; later Upgrading lines are steps or indented by 2+ spaces;
# at least one section. parse refuses a repeated section.
#: (?known_rules: Array[String]?) -> void
def validate!(known_rules: nil)
```

`Semver::Check`:

```ruby
#: (base: String, head: String, ?dir: String, ?rules: Array[Rule]) -> Check
def self.between(base:, head:, dir: Dir.pwd, rules: Rule::ALL)
#: (surface: SurfaceChange, head: String, dir: String, ?rules: Array[Rule]) -> void
def initialize(surface:, head:, dir:, rules: Rule::ALL)   # known override ids: @rules.map(&:id)
```

`Semver::Findings`: `#: () { (Finding) -> void } -> void` `def each(...)`. `Semver::Finding` becomes a class with typed readers and keyword construction (C4). `Semver::Rules.build` takes `untyped` levels, so `Rule.new` keeps its three keywords and C12's `levels:` rewrite is not needed.

Test helpers (`test/semver/semver_test_helper.rb` and, for the surface half, `test/semver/surface_test_helper.rb`; identical in every copy):

```ruby
# GitFixture: writes each stamped file holding only its version line at version, plus CHANGELOG.md.
#: (String, ?changelog: String) -> void
def write_version(version, changelog: "# Changelog\n")
# GitFixture: every stamped file holds its version line at version.
#: (String) -> bool
def stamped?(version)
# surface_test_helper.rb: a surface rule no repository ships; generic tests check mechanics, rules_test.rb checks levels.
SURFACE_RULE = Semver::Rule.new(id: "surface", glob: "surface/*", parser: Semver::Parsers.method(:template_files).to_proc,
                                added: Semver::Level::MAJOR, removed: Semver::Level::MAJOR, changed: Semver::Level::MINOR)
```

Test files after the change:

| File | Per copy | Change |
|---|---|---|
| `semver_test_helper.rb` | identical | P2, `write_version`, `stamped?`, a `FakeRunner` whose rejections are real lost races, a default Upgrading step in `fragment_text("major")` |
| `release_test.rb`, `release_flow_test.rb`, `remote_test.rb` | identical | seed with `write_version`, assert with `stamped?` |
| `check_test.rb` | identical | `Check.between(..., rules: [ SURFACE_RULE ])`; the template path becomes `surface/things.rb`, the override id `surface` |
| `surface_change_test.rb`, `rule_test.rb` | identical | mechanics only, with `SURFACE_RULE` or a local rule |
| `agent_rules_test.rb`, `gemspec_test.rb` | identical | read `Stamp::LINES` and `Dir["*.gemspec"]` |
| `parsers_test.rb`, `fragment_test.rb`, `findings_test.rb`, `level_test.rb`, `version_test.rb`, `repository_test.rb` | identical | the rows above; the standard-library-only test no longer names `Rules::ALL` |
| `workflows_test.rb` | split | into `release_workflow_test.rb` (release half) and `check_workflow_test.rb` (surface half), so an app with no `changelog-check.yml` copies only the first |
| `surface_test_helper.rb` | identical, new | requires `semver_test_helper` and `semver/check`; holds `SURFACE_RULE`; every surface-half test requires it |
| `stamp_test.rb`, `surface_cli_test.rb`, `generic_files_test.rb` | identical, new | P25, P18, P16 |
| `rules_test.rb` | per repository, new | appkit's level cases from `rule_test.rb` (config callable, config default, routes unparsed, `except:`), `surface_change_test.rb` (migration template, removed route, removed action, workflow input type, helper rename, added route, RBS change), `check_test.rb` (migrations override), the rule-specific `bin/surface` case, and the list of rule ids |

Checked by: steep check (new `target :semver`, P31).

### Complexity

- `Stamper.check!` reads each of F stamped files once per run, with one regex match each. F is 1 in appkit and at most 4 in the known copies. `apply` reads them again per attempt: at most `(1 + ATTEMPTS) × F` reads. No new git or gh call.
- `Fragment.pending` adds one glob of `changelog.d/*` per run.
- P5 adds one regex match per failed push.
- `Check` and `SurfaceChange` keep today's cost: one rule pass per changed path.

### Invariants

- Every stamped file holds its version line before the run touches the remote: `Stamper.check!` in `Release#cut` before `reconcile`, and again in `Stamper.apply` for a replanned tip.
- A push is retried only when it lost a race on `main`: `Repository#push_atomic`.
- Override ids are checked against the same rule list that produces the findings: `Check` holds one `@rules` and passes it to `SurfaceChange.between`.
- No generic file names a stamped path, `Appkit` or `appkit`: keeping those in `stamp.rb`, `rules.rb` and `rules_test.rb`, checked by `generic_files_test.rb`.
- The semver tests never touch the repository they run in: `semver_test_helper.rb`.

Each has a Proof line.

### Alternatives

1. **Chosen: a version-line table in `Stamp`, the logic in a shared `Stamper`, plus a `rules:` keyword on `Check`.** From architect A, with two changes from critique round 1 and this plan: the logic leaves the per-repository file, and the rule seam is an argument. `stamp.rb` is data: `LINES`, `CHANGELOG` and an optional `write_extra`. `Stamper`, `check!` and the test helper all derive from `LINES`, so a copy writes one table, and a later stamping fix reaches every copy. `Check` takes the rule list as an argument, the way `SurfaceChange` already does.
2. **Rejected: architect A's rule seam.** `check_test.rb` swaps the global `Rule::ALL` in `setup` and restores it in `teardown`, so `check.rb` stays unchanged. A crashed teardown leaks the fixture rule into later test classes, and the tests cannot run in parallel. Four lines in `check.rb` remove that global.
3. **Rejected: architect B's profile.** A `Semver::Profile` module holds `VERSION_LINES` (new `VersionLine` objects with pattern, value and sample) and `RULES`, a new `Changelog` class takes the changelog code from `Stamp` and `Repository`, and `Rule::ALL` goes away. It names fewer repository paths in shared code, but it adds two shared source files and two test files, reopens one module in two files, and makes every copy rewrite its `stamp.rb` as data. Too large for a chore whose aim is to make copying easy.
4. **Rejected: `Stamp.files_at(version)`** (this plan's first draft). Each copy writes a method that renders its sample files. The `LINES` table gives the same seam with no per-copy rendering code.

## Design decisions

- The seam is alternative 1 above. Interview defaults, not Etienne's decisions.
- The code splits into a release half and a surface half (`### Halves`), so apps, which get no surface check, still copy every file they hold byte for byte. Etienne confirmed the split (`## Decisions`).
- `gemspec_test.rb` stays a generic file: it loads every `*.gemspec` in the root, so an app with none passes it unchanged (architect A). Architect B moved it into `rules_test.rb`.
- The release guard uses `GITHUB_ACTIONS` (settled), not a dedicated variable (X22).
- P9 to P12 tighten the fragment rules for every repository. cityofbrass's draft recommended against P9, because some majors need no operator step. This plan follows AGENTS.md, where major means apps must act.
- Every candidate recommendation is a default for Etienne to confirm at acceptance (see `## Decisions`).

## Integration points

- `release.yml` runs `ruby script/semver/bin/release` with `GITHUB_ACTIONS=true` (set by Actions), so P1 does not block it.
- `changelog-check.yml` runs `bin/surface` on every PR, including this one; its diff touches no rule glob, so the floor is patch.
- `Steepfile` and `rake steep` (lefthook pre-push and the CI `types` job) gain the `semver` target.
- The copies' plans re-pin to this change's merge commit.

## Files that change

- `script/semver/bin/release` — P1 guard, P33 output.
- `script/semver/release.rb` — P4, P33 return value, P31 typing.
- `script/semver/stamp.rb` — P15: data only, `LINES` replacing `VERSION_FILE`, `write_extra`.
- `script/semver/stamper.rb` — new, shared: P3 `check!`, `apply`, `write_version`, `write_changelog`; `script/semver.rb` requires it.
- `script/semver.rb` — loads the release half only. `script/semver/check.rb` and `script/semver/bin/surface` — load the surface half themselves (`### Halves`).
- `script/semver/repository.rb` — P5 narrowed retry, P16 `Stamp::CHANGELOG`, P26 `^{commit}`, P31 typing.
- `script/semver/fragment.rb` — P7, P8, P9, P10, P11, P12, P31.
- `script/semver/check.rb` — P7, P14, P31.
- `script/semver/surface_change.rb`, `rule.rb`, `rules.rb`, `finding.rb`, `findings.rb`, `version.rb`, `level.rb` — P31 typing, P32, P36.
- `script/semver/parsers.rb` — P13, P31.
- `test/semver/semver_test_helper.rb` — P2, P15 seeding helper, P5 real rejection text in `FakeRunner`, a default Upgrading step for `fragment_text("major")`.
- `test/semver/{release,release_flow,remote,repository,fragment,check,rule,surface_change,parsers,version,workflows,agent_rules,gemspec}_test.rb` — the rows above.
- New: `test/semver/stamp_test.rb`, `test/semver/rules_test.rb`, `test/semver/surface_cli_test.rb`, `test/semver/generic_files_test.rb`, `test/semver/surface_test_helper.rb`, and `test/semver/release_workflow_test.rb` with `test/semver/check_workflow_test.rb` replacing `workflows_test.rb`.
- `.github/workflows/release.yml`, `.github/workflows/changelog-check.yml` — P27, P28, P29.
- `Steepfile` — P31.
- `AGENTS.md` — `## Releases and versions`: P1, P9 to P12.
- `GLOSSARY.md` — **Major tag**, **Stamped file** and **Version line**, written by the accepting session once Etienne agrees the terms (`glossary` skill: terms are written at acceptance, in their own commit).
- `changelog.d/align-release-on-merge.md` — new, `level: patch`.

## Order of work

Each step holds one commit per behaviour, test first, and ends green.

1. P2: write `repository_test` `test_the_fixture_ignores_an_inherited_git_dir`, which starts a child `ruby` with `GIT_DIR` and `GIT_INDEX_FILE` of a decoy repository, loads the helper and commits in a `GitFixture`; watch the decoy change; then clear every `GIT_*` at load and set `core.hooksPath`. First, so every later test run inside a hook is safe.
2. P15, P16, P25: `Stamp::LINES`, `Stamper`, `write_version` and `stamped?` in the helper, `stamp_test.rb`, `Stamp::CHANGELOG` in `Repository`; the release tests switch to the seam and stay green.
3. P3, P4: the missing-line tests fail, then `check!` and the early call.
4. P1, P33: the bin tests fail, then the guard and the output.
5. P14, P17, P18: `rules:` keyword, generic `rule_test`, `rules_test.rb`, `surface_cli_test.rb` without its broken-YAML case. The surface half moves out of `script/semver.rb` (see `### Halves`).
6. P8: path in errors and the `Psych::Exception` rescue, with `fragment_test` `test_a_yaml_error_names_the_fragment_path`, `test_a_date_in_the_front_matter_names_the_fragment_path` and the broken-YAML case of `surface_cli_test.rb`.
7. P7, P9, P10, P11, P12, P34, then AGENTS.md. In `fragment_test`: `test_a_comment_line_in_a_code_block_is_text` gets its fence indented by two spaces and a neutral path instead of `config/initializers/appkit.rb`; `test_unknown_override_rule_is_refused` moves to `level: patch` and asserts `/unknown override rule nope/`; every other refusal test that uses a major fragment asserts its own message, so P9 cannot make it pass for the wrong reason.
8. P5, P6, P21, P26: narrowed retry, runner and push-order tests, annotated tags. `FakeRunner` drops its canned `push_rejected?` message: each rejection runs `on_reject` → `advance_remote`, then the real `git push --atomic` fails with `(fetch first)`. `remote_test` `test_rejected_atomic_push_changes_nothing` and `test_run_fails_after_three_rejected_attempts` change that way, and the latter asserts git's `fetch first` text instead of `/remote has moved/`.
9. P19, P20, P22, P23, P24, P35, P37: test hardening.
10. P16: `generic_files_test.rb`, after `parsers_test` `test_pin_all_from_namespace_is_part_of_the_pin` swaps `app/javascript/appkit/controllers` and `appkit/controllers` for neutral names. Steps 5, 7 and 9 moved every other appkit name out of the generic files.
11. P13, P36: importmap parser.
12. P31, P32: Steep target and typing fixes; `bundle exec rake rbs:check` and `bundle exec rake steep` green.
13. P27, P28, P29, P30: workflows and their tests, within the edits Etienne approved under rule 13 (`## Decisions`).
14. The fragment `changelog.d/align-release-on-merge.md`.

## Risks

- P9 to P12 refuse fragments that pass today. A PR open at merge time with a major fragment and no step fails its check after a rebase. appkit has no pending fragment on `main`; P34 catches one that lands later.
- P5 matches git's message text. A git version that rewords it turns a lost race into a failed run, not a wrong release; a rerun recovers. P5's tests use real git output: `FakeRunner` advances the remote and lets the real `git push --atomic` fail with `(fetch first)`, and a bare remote's `hooks/pre-receive` declines a push. A git upgrade in CI that rewords either shows as a failing test.
- P31 changes `Finding` from `Data.define` to a class, which drops value equality, `to_h` and `with`. Nothing in appkit uses them (grep).
- The `GITHUB_ACTIONS` guard (P1) does not stop a different CI job that runs `bin/release`; only `release.yml` does. A dedicated variable (X22) would; it was not chosen.
- `git fetch` failed here, so a copy fix merged after the local refs is not in this table. The copy plans' re-pin step diffs again and reports any new difference.

## Proof

- Laptop run refuses → `test/semver/release_flow_test.rb` `test_bin_release_refuses_outside_github_actions`
- Release prints its outcome → `test/semver/release_flow_test.rb` `test_bin_release_prints_released_then_nothing_to_release`
- Missing version line pushes nothing → `test/semver/release_flow_test.rb` `test_a_version_file_without_its_line_pushes_nothing`
- Hook environment cannot reach the real repository → `test/semver/repository_test.rb` `test_the_fixture_ignores_an_inherited_git_dir`
- Declined push stops at once; lost race retries → `test/semver/remote_test.rb` `test_a_push_declined_by_a_hook_stops_on_the_first_attempt`, `test_rejected_push_replans_from_the_advanced_remote_tip`
- Non-markdown file refused → `test/semver/fragment_test.rb` `test_pending_refuses_a_file_that_is_not_markdown` (with `.gitkeep` and `.DS_Store` ignored); `test/semver/check_test.rb` `test_an_added_non_markdown_file_in_changelog_d_is_a_problem`
- Broken YAML names the fragment → `test/semver/surface_cli_test.rb` `test_a_fragment_with_broken_yaml_exits_one_and_names_it`; `test/semver/fragment_test.rb` `test_a_yaml_error_names_the_fragment_path`
- Major needs steps → `test/semver/fragment_test.rb` `test_a_major_fragment_without_upgrading_steps_is_refused`
- Unindented Upgrading line refused → `test/semver/fragment_test.rb` `test_an_unindented_line_after_an_upgrading_step_is_refused`
- No section, repeated section → `test/semver/fragment_test.rb` `test_a_fragment_without_a_section_is_refused`, `test_parse_refuses_a_repeated_section`
- importmap parsing → `test/semver/parsers_test.rb` `test_a_multi_line_pin_all_from_with_an_expression_path_is_read`, `test_a_trailing_comment_is_not_an_importmap_option`
- Copies need only three files → `test/semver/generic_files_test.rb` `test_generic_files_name_no_stamped_path_and_no_appkit`
- Annotated tags → `test/semver/remote_test.rb` `test_the_first_run_puts_the_major_tag_on_the_commit_of_an_annotated_release`
- Workflows → `test/semver/check_workflow_test.rb` `test_check_workflow_drops_the_checkout_credentials`, `test_check_workflow_cancels_a_superseded_run`, `test_check_workflow_starts_with_a_document_marker`; `test/semver/release_workflow_test.rb` `test_release_workflow_starts_with_a_document_marker`, `test_release_workflow_keeps_the_token_out_of_workflow_and_job_env`
- Steep → check: `bundle exec rake steep` exits 0 with the `semver` target.
- Invariant: no remote effect before `Stamper.check!`, enforced in `Release#cut` → `test/semver/release_flow_test.rb` `test_a_version_file_without_its_line_pushes_nothing`
- Invariant: retry only on a lost race, enforced in `Repository#push_atomic` → `test/semver/remote_test.rb` `test_a_push_declined_by_a_hook_stops_on_the_first_attempt`

Per changed file, the unit tests expected:

- `stamper.rb`: `Stamper.check!` refuses a stamped file without its version line, and a missing file; passes with it; stamping rewrites only the version inside every version line (keeps `#: String`); `apply` inserts after the header, deletes fragments, returns the paths built from `Stamp`.
- `release.rb`: `cut` returns the version; returns `nil` when not due.
- `repository.rb`: `DEFAULT_RUNNER` returns stdout only; raises with stderr; `publish` pushes main and the tag atomically, then the major tag; `changelog_notes` reads `Stamp::CHANGELOG`.
- `fragment.rb`: the P7 to P12 refusals above; `pending` names the file; every pending fragment in `changelog.d` is valid.
- `check.rb`: injected rules decide the floor and the known override ids; a new minor fragment with Upgrading fails.
- `version.rb`: major bump from `0.4.2` gives `1.0.0`.
- `parsers.rb`: P13 cases; invalid locale YAML is `unparsed:yaml`; the standard-library-only test under `--disable-gems`.
- `rules.rb`: `rules_test.rb` holds the moved appkit rule cases and lists the rule ids.

Test setup: `GitFixture` and `FakeRunner` from `semver_test_helper.rb`, with a bare origin. A lost race is real: `FakeRunner` calls `advance_remote`, then lets the real `git push --atomic` fail. Hook rejections use a bare remote with a `hooks/pre-receive` that exits 1. The bin tests run `bin/release` in a child process with a fake `gh` script first on `PATH`, with `GH_TOKEN`, `GH_REPO` and `GH_HOST` removed, and with `GITHUB_ACTIONS` set to `nil` (refusal) or `"true"` (release); `ci.yml` sets it to `true`, so the refusal test must remove it. Fixed commit dates through `GIT_COMMITTER_DATE`, set after the helper loads.

---
Domain skills applied: software-design, ruby-style, rails-testing, glossary, diagrams.

## Critique

### Round 1 (fresh Claude, opus, plan mode)

- ddicompendium releases from `master`, and `main` is hard-coded in `repository.rb`, `release.yml` and P5; X25 wrongly said the branch lives in the three per-repository files → fixed (Constraints now state that every copy releases from `main` and ddicompendium renames its branch first, per the alignment decision; X25 corrected)
- Shared stamping logic in the per-repository `stamp.rb` would let later fixes drift again, as cozy's `refuse_unless_line` did → fixed (P15, Signatures and Files: `stamp.rb` is data only, with `LINES`, `CHANGELOG` and `write_extra`; the logic moves to a shared `stamper.rb`)
- `stamp_test.rb` is called identical but asserted per-repository paths and first-match stamping → fixed (it tests the shared `Stamper`; expected paths derive from `Stamp`; every match is replaced, as rubocop-dragonruby's lock file needs)
- The generic-files check could not pass, because rule ids such as `routes` and `config` are method names in `parsers.rb` → fixed (the check forbids only `Stamp::LINES` paths, `Appkit` and `appkit`, and skips itself)
- P16, the criterion and the Proof disagreed on what the generic-files test forbids → fixed (one list everywhere; `CHANGELOG.md` is allowed because every copy uses it)
- Step 2 added the generic-files test before steps 5 and 9 moved appkit names out, so it could not be green → fixed (it is now step 10)
- The P2 test could not fail and then pass in-process, because the helper clears the variables only when it loads → fixed (the test starts a child `ruby` with a decoy `GIT_DIR` and `GIT_INDEX_FILE`)
- Six named variables miss `GIT_CONFIG_*`; `rakelib/signatures.rake:56` already clears every `GIT_*` → fixed (P2 clears every `GIT_*` at load; tests set `GIT_COMMITTER_DATE` after load)
- The bin tests would call the real `gh`, and `ci.yml` sets `GITHUB_ACTIONS=true` → fixed (Test setup: a fake `gh` first on `PATH`, `GH_*` removed, `GITHUB_ACTIONS` set explicitly to `nil` or `"true"`)
- The lost-race test used a hand-written message, so a git rewording would not show → fixed (`FakeRunner` advances the remote and lets the real push fail; Risks updated)
- The PR check would print the fragment path twice, and the base side had no path → fixed (P8: `Check#invalid` drops its prefix, base-side parse gets `path:`; criterion reworded to the real error line)
- The importmap criterion's expected key was not concrete → fixed (exact key and value stated)
- The "released 7.0.1" criterion described a post-merge run this change never makes → fixed (stated on a fixture tagged `1.2.3`, matching its Proof)
- `test_a_comment_line_in_a_code_block_is_text` documents an unindented fence that P10 refuses → fixed (Order of work step 7 indents its fence)
- P7 would fail on a local `.DS_Store` because `pending` globs dotfiles → fixed (P7 ignores names that start with a dot and do not end in `.md`)
- P20 claimed the major tag was untested, but `remote_test` already covers it → fixed (P20 narrowed to the release body)
- P26's `^{commit}` in `publish` does nothing, and existing major tags are never repaired → fixed (P26 changes only a newly created major tag in `move_major_tag`; existing tags stay)
- "Each step is one commit" contradicted "one commit per rule" → fixed (each step holds one commit per behaviour)
- Workflow approval under rule 13 had no record in `## Decisions` → fixed (the edits stay unapproved until Etienne answers the `Decision needed:` line; the accepting session records it; step 13 waits for it)

### Round 2 (fresh Claude, opus, plan mode)

- Apps get no surface check, so they cannot copy `changelog-check.yml` or a `workflows_test` that loads it → fixed (new `### Halves`: a release half every repository copies and a surface half only consumed repositories copy; `script/semver.rb` loads the release half, `check.rb` and `bin/surface` load the surface half; `workflows_test` splits into `release_workflow_test` and `check_workflow_test`; `SURFACE_RULE` moves to `surface_test_helper.rb`)
- X25 wrongly put rubocop-dragonruby's `tools/` paths in the per-repository files, but generic files name `script/semver` and `test/semver` → fixed (X25 states that every copy moves to `script/semver/` and `test/semver/` in its re-pin plan, as rubocop-dragonruby's draft already does)
- Reusing `Stamp::LINES` keys gives false hand-edit bans (`Gemfile.lock`) and fails the generic-files check on `README.md` → fixed (P37 asserts that AGENTS.md names each stamped path, not a ban; P16 allows the shared names `README.md`, `Gemfile.lock` and `CHANGELOG.md`)
- P8 rescued only `Psych::SyntaxError`, so a date value or an alias still crashes `bin/surface` → fixed (P8 rescues `Psych::Exception`, with a date-value test in step 6)
- Step 5 added the broken-YAML CLI case before step 6 made it pass → fixed (that case moves to step 6)
- After P9, `test_unknown_override_rule_is_refused` passes for the wrong reason → fixed (step 7 moves it to `level: patch`, asserts its message, and has every major-fragment refusal test assert its own message)
- The two existing retry tests break under P5, and the plan contradicted itself on canned rejection text → fixed (step 8 names both tests, drives every rejection through `advance_remote` and a real fetch-first rejection, and drops the canned message)
- `core.hooksPath` only on the work checkout leaves `advance_remote` and the hook test exposed to a global hooks path → fixed (P2 also sets `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`; the hook test sets `core.hooksPath hooks` on its bare remote)
- The `Fragment.pending` signature contradicted P7 on dotfiles → fixed (signature comment says dot-prefixed names are skipped)
- Step 10 would go red on appkit names left in `fragment_test` and `parsers_test` → fixed (step 7 and step 10 neutralise them)
- The new domain terms never reached GLOSSARY.md → fixed (Files that change lists GLOSSARY.md, written at acceptance once Etienne agrees the terms)
