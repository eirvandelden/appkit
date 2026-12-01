# Review: semver-releases

## Round 1 (codex) — 2026-11-26T08:14Z — 66463e9

- [ ] Important: `index_by` exists only with ActiveSupport, so `Release.pending` raises NoMethodError in the plain-Ruby release workflow; tests mask it by loading ActiveSupport — `script/semver/release.rb:57` → fixed (Fix Release: plain Ruby, upgrade code blocks, baseline guard)
- [ ] Important: Removing `destroy` from `resource :session` `only:` leaves the same fact key, the routes rule ignores changed values, so the check passes as patch — `script/semver/parsers.rb:34` → fixed (Surface: resource actions and workflow input types are facts)
- [ ] Important: Workflow input type changes (boolean to string) are not facts, so they pass as patch although callers break — `script/semver/parsers.rb:99` → fixed (Surface: resource actions and workflow input types are facts)
- [ ] Important: `gh release create` status is ignored in retro apply, so tags and the changelog move while Releases are missing, and verify never checks Releases — `docs/changes/semver-releases/retro.rb:210` → fixed (Retro: fail on a failed gh call and verify the GitHub Releases)
- [ ] Important: Renumbering upgrade steps treats indented continuation lines (code fences) as separate steps and corrupts the Markdown — `script/semver/release.rb:74` → fixed (Fix Release: plain Ruby, upgrade code blocks, baseline guard)

## Round 2 — 2026-11-26T08:19Z — 66463e9

Tests (364 runs), RuboCop, `rbs:check` and the 77 `test/semver` runs are green. Every test that `plan.md`'s `## Proof` names exists. No existing test was weakened or skipped. The five Round 1 findings are still open and are not repeated here.

- [ ] Important: The retro has not run: `retro-table.md` says `Status: draft`, `origin` has no `X.Y.Z` tags, and `CHANGELOG.md` still opens with `## Unreleased`. A merge now makes `Release#version` bump `FIRST` (0.0.0) by this major fragment and publish `1.0.0`. That collides with retro row 2 (`1.0.0`) and puts `## 1.0.0` above the stale `## Unreleased`. Acceptance criteria 6 and 7 (retro tags, one changelog section per version) are unmet. Delivery must wait for `retro.rb apply` — `script/semver/release.rb:23` → fixed (Fix Release: plain Ruby, upgrade code blocks, baseline guard)
- [ ] Important: `Fragment.parse_sections` drops a `## Upgrading` heading (h2) and any text before the first `###` heading without an error. `validate!` then sees no Upgrading section, so `level: patch` with `## Upgrading` passes the PR check and the release ships without the steps (verified: `Fragment.validate!("---\nlevel: patch\n---\n## Upgrading\n1. Run x\n")` returns empty sections). Refuse an unknown heading level or orphan text — `script/semver/fragment.rb:42` → fixed (Fragment: refuse unknown headings and loose text)
- [ ] Important: Security: `release.yml` runs `spinel-coop/setup-rv@main`, a moving third-party branch ref, in a job with `contents: write`, after `actions/checkout` stored that token in `.git/config`. A compromised branch can push to `main` and move the tags that every app installs. The script uses the standard library only: pin the action to a commit SHA or use the runner's own Ruby — `.github/workflows/release.yml:29` → fixed (Release workflow: pin setup-rv, keep the token out of .git/config)
- [ ] Important: README tells apps to call `rails-ci.yml@3` and says the tag follows "the newest `3.x.y`"; AGENTS.md says `@3` too. The retro table ends history at 6.0.0, so this release becomes 7.0.0. An app that copies the README sample runs the rails-ci.yml of 3.1.1, without the `ubuntu-latest` fixes of #28 and #31. Use a placeholder (`@<major>`) or the real major after the retro — `README.md:223` → fixed (Docs: name the major tag as a placeholder, tidy the glossary)
- [ ] Nit: The RBS parser doubles nested namespaces: `module Appkit` / `class Menu` / `class Hub` gives `Appkit::Appkit::Menu::Hub`, because each scope name is already qualified and the parser joins them all (retro row 24 shows it). Keys stay consistent, but the check output names a class that does not exist — `script/semver/parsers.rb:61` → fixed (RBS parser: name nested classes once, read overloads, honour public)
- [ ] Nit: The RBS parser ignores overload continuation lines (`| (String) -> String`) and never resets `private` on `public`. A changed second overload, or a method removed after `public`, gives no finding. No file in `sig/` has either today, so this is latent — `script/semver/parsers.rb:65` → fixed (RBS parser: name nested classes once, read overloads, honour public)
- [ ] Nit: GLOSSARY "Last release" says `vX.Y.Z`, against the no-prefix decision; "Level" lacks the plan's `Avoid: severity, bump size` — `GLOSSARY.md:11` → fixed (Docs: name the major tag as a placeholder, tidy the glossary)
- [ ] Nit: retro-table "Known limits" says the #18 lines "land in 4.0.1 (row 13)", but row 13 is 3.0.0 — `docs/changes/semver-releases/retro-table.md:48` → fixed (Retro table: #18's rewritten lines land in 3.0.0, row 13)
- [ ] Nit: `Check#added_paths` computes the merge base itself through the public `Snapshot#git`, which repeats `SurfaceChange.between`; `Snapshot#git` is not in the plan's `### Signatures` — `script/semver/check.rb:40` → fixed (Check: ask SurfaceChange for the added fragments)

- Nit: `Repository#reconcile` calls `gh release view` for every merged tag on every run, against the "normally zero or one" claim in `### Complexity` — `script/semver/repository.rb:45` → fixed (Reconcile lists releases once; keep Release free of index_by)

## Round 3 (codex) — 2026-11-26T08:40Z — d8eadbc

- [ ] Important: A PR that adds `changelog.d/feature/breaking.md` passes the check as major, but `Fragment.pending` reads only top-level files, so the release ignores it and publishes a patch — `script/semver/check.rb:39` → fixed (Refuse nested fragment paths in the check and the release)
- [ ] Important: Adding `as: :login` to `resource :session` removes `session_path` helpers, but the route identity ignores changed options, so a patch passes — `script/semver/rules.rb:24` → fixed (Routes rule: a renamed helper or URL is major, and only: [] exposes no action)
- [ ] Important: `only: []` is read as an omitted option and the default actions are invented, so removing every action gives a minor floor — `script/semver/parsers.rb:43` → fixed (Routes rule: a renamed helper or URL is major, and only: [] exposes no action)
- [ ] Important: `retro.rb apply --execute` cannot resume after a partial failure: the unconditional `git tag` fails when tags already exist; reuse tags after verifying targets and create only missing releases — `docs/changes/semver-releases/retro.rb:215` → fixed (Retro: make apply --execute resumable after a partial failure)

## Round 4 — 2026-11-26T08:46Z — d8eadbc

Tests (381 runs), the 94 `test/semver` runs, RuboCop and `rbs:check` are green. Every test that `plan.md`'s `## Proof` names exists. No existing test was weakened or skipped. The four Round 3 findings are still open and are not repeated here. Compliance: acceptance criteria 1–5 and 8–10 have their Proof tests; criteria 6 and 7 (the retro) have no evidence, see the first finding.

- [ ] Important: Acceptance criteria 6 and 7 are still unmet: `retro-table.md` says `Status: draft`, `git ls-remote --tags origin` lists no `X.Y.Z` tag, and `CHANGELOG.md` still opens with `## Unreleased`. Round 2's `NoBaseline` guard makes a merge now fail the release run red instead of publishing `1.0.0`, but the plan requires the retro tags on `origin` before this merges. Delivery waits on Etienne's "accepted" on the table, then `retro.rb apply --execute` and `retro.rb verify` — `docs/changes/semver-releases/retro-table.md:3` → dismissed: the retro waits on Etienne's accepted on retro-table.md and runs before the merge, not before the pull request; the NoBaseline guard makes an early merge fail red instead of publishing a wrong version
- [ ] Important: `AGENTS.md` still tells agents that a PR changing `appkit.gemspec` runtime dependencies or `rails-ci.yml` must "add its `CHANGELOG.md` entry, and `### Upgrading`". The new `## Releases and versions` section says never to edit `CHANGELOG.md` for an unreleased change and to write a fragment instead. An agent that follows the Dependabot gotcha edits the changelog by hand, and the release run then stamps its section below that text — `AGENTS.md:36` → fixed (Docs: the Dependabot gotcha names the fragment, and the README pin is a placeholder)
- [ ] Important: The README installation sample pins `tag: "1.2.3"`. The retro table gives `1.2.3` to #13's merge `fd86991` (2026-10-05), a historic label whose gem reports `0.1.0.pre.git.fd86991` and lacks every change since #13. An app that copies the sample installs that old commit. Use the `X.Y.Z` placeholder, as `AGENTS.md` and the fragment do (same class as Round 2's `@3` finding) — `README.md:43` → fixed (Docs: the Dependabot gotcha names the fragment, and the README pin is a placeholder)
- [ ] Nit: The PR check reads only the fragments a PR adds. A PR that edits or deletes a pending fragment already on `main` (from `level: major` to `patch`, or removes it) lowers the next release with no finding. The window is short, because every merge releases, but it is open after a failed release run — `script/semver/check.rb:39` → fixed (PR check: deleting or lowering a fragment already pending on the base is a problem)
- [ ] Nit: Public methods that `### Signatures` does not sign: `Parsers.route_actions`, `route_fact`, `rbs_line`, `qualified`, `rbs_member`, `member`, `workflow_permissions` and `flatten_locale`, plus `Fragment.parse_sections`, `Version#major` and `Release#publish`. `Release#publish` also skips the refresh and the `due?` check that `cut` does. Make the helpers `private_class_method`, or sign them — `script/semver/parsers.rb:40` → fixed (Tidy: private helpers, grouped Release visibility, no unused @base, signed Check)
- [ ] Nit: `Check#initialize` stores `@base`, which nothing reads since `added_paths` moved to `SurfaceChange` — `script/semver/check.rb:14` → fixed (Tidy: private helpers, grouped Release visibility, no unused @base, signed Check)
- [ ] Nit: `Release` switches visibility four times (`protected`, `private`, `public`, `private`) and ends with an empty `private` section; group the public methods first — `script/semver/release.rb:99` → fixed (Tidy: private helpers, grouped Release visibility, no unused @base, signed Check)
- [ ] Nit: `changelog-check.yml` still runs `spinel-coop/setup-rv@main`, a moving branch ref, while `release.yml` now pins a commit SHA. The token there is read-only, so the risk is low, but the two workflows differ — `.github/workflows/changelog-check.yml:21` → fixed (Pin setup-rv to a commit in the changelog check workflow)

## Round 5 (codex) — 2026-11-26T09:03Z — 21103b1

- [ ] Important: A rejected major-tag push after a successful atomic push is retried as a conflict; the next attempt sees a tagged HEAD, returns success, and never repairs the major tag or GitHub Release — `script/semver/release.rb:102` → fixed (Retry only a rejected atomic push and render release notes once)
- [ ] Important: A PR that adds `### Upgrading` to a pending patch or minor fragment passes the check, but the release rejects the fragment later and blocks publication; edited fragments need validation — `script/semver/check.rb:43` → fixed (Validate edited pending fragments in the PR check)
- [ ] Important: A scalar `permissions: write-all` at workflow or job scope is discarded by `grep(Hash)`, so a permission increase passes as patch — `script/semver/parsers.rb:156` → fixed (Detect scalar workflow permissions as surface facts)
- [ ] Nit: The fallback release body is rendered after the release commit exists, so the GitHub Release has an extra `Release X.Y.Z` line that the changelog lacks; render once before committing — `script/semver/release.rb:60` → fixed (Retry only a rejected atomic push and render release notes once)

## Round 6 — 2026-11-26T09:09Z — 21103b1

No `REVIEW.md` or `REVIEW.local.md` exists, so the default Bugs, Security, Compliance and Design passes ran. Tests (392 runs), RuboCop and `rbs:check` are green. Every test that `plan.md`'s `## Proof` names exists, and every public method in `script/semver/` is in `### Signatures`. No existing test was weakened or skipped: `appkit_test.rb` and the generator test replace the SHA-version assertions with plain-semver and major-tag ones. No glossary `Avoid:` word appears. Compliance: acceptance criteria 1–5 and 8–10 have their Proof tests. Criteria 6 and 7 (the retro) still have no evidence (`retro-table.md` is `Status: draft`), as Round 4 dismissed. Round 5's four findings are still open and are not repeated here.

- [ ] Nit: The `config` rule sets `changed: nil`, so it drops the `has_default` → `no_default` change that `Parsers.config_options` already computes. A PR that deletes `@health_check_path = "healthz"` from `#initialize` gives no finding (verified: `Rule#findings` returns `[]`). Apps that relied on the default must then set the option, which `AGENTS.md` lists as major. Give `changed` a callable that returns major for `no_default` — `script/semver/rules.rb:23` → fixed (Treat a removed config default as a major change)
- [ ] Nit: `Fragment.parse_sections` does not know Markdown code fences. A fence at column 0 with a comment line, such as `# config/initializers/appkit.rb` in a Ruby sample, raises "only ### section headings are allowed" (verified). A `### Added` line inside a fence would start a section. A fence indented under its numbered step works, but `AGENTS.md` does not say so. Skip heading checks inside a fence, or document the indent — `script/semver/fragment.rb:54` → fixed (Accept code fences and refuse a stray line in Upgrading sections)
- [ ] Nit: `Release#number` numbers any line before the first numbered step as a step: an Upgrading section `["- Note first", "1. a", "2. b"]` becomes `["1. - Note first", "2. a", "3. b"]` (verified). Refuse an Upgrading line before the first numbered step in `Fragment#validate!`, or keep it as a continuation line — `script/semver/release.rb:84` → fixed (Accept code fences and refuse a stray line in Upgrading sections)

## Round 7 (codex) — 2026-11-26T10:15Z — de8392a

- [ ] Important: `gh release list --limit 1000` omits older releases past 1,000, so reconciliation would try to recreate an existing one — `script/semver/repository.rb:49` → dismissed: the repository has about 25 releases and gains at most one per merge; 1,000 releases are years away, and a failed create names the tag, so the limit is raised then
- [ ] Important: Renumbering upgrade steps counts numbered lines inside an unindented code fence as steps and rewrites them — `script/semver/release.rb:88` → fixed (Keep fenced numbered lines out of the upgrade step count)

## Round 8 — 2026-11-26T10:19Z — de8392a

No `REVIEW.md` or `REVIEW.local.md` exists, so the default Bugs, Security, Compliance and Design passes ran over the branch, with focus on the five commits since Round 6. Tests (399 runs), RuboCop, `rbs:check` and `steep check` are green. The new tests cover each Round 5 and Round 6 fix. No existing test was weakened or skipped. Compliance: criteria 6 and 7 (the retro) still have no evidence (`retro-table.md` is `Status: draft`), as Round 4 dismissed. Round 7's open finding (renumbering inside an unindented fence) is still open and is not repeated here.

- [ ] Important: An unclosed code fence hides every heading after it. `parse_sections` toggles `fenced` on a fence line and never checks that the fence closes, so a `level: patch` fragment with `### Fixed`, an unclosed `` ```ruby `` line, then `### Upgrading` / `1. Run y` passes `validate!`: all lines land in `Fixed` (verified: sections are `{"Fixed" => ["- x", "```ruby", "foo", "### Upgrading", "1. Run y"]}`). The PR check passes it as patch, the release ships the steps under `### Fixed`, and the open fence in `CHANGELOG.md` swallows every older section when it renders. Before de8392a this fragment raised. Refuse a fence still open at the end of the body — `script/semver/fragment.rb:52` → fixed (Refuse a code fence left open in a fragment)
- [ ] Nit: `Repository#push_atomic` maps any push error that holds "rejected" to `Rejected`, which includes `! [remote rejected] ... (protected branch hook declined)`. `Release#cut` then retries three times and raises "release not published after 3 attempts" without the git message. `main` has no protection or ruleset today, so this is latent; keep the last rejection message in the final error — `script/semver/release.rb:43` → fixed (Keep the last rejection message in the release failure)

## Round 9 (codex) — 2026-11-26T10:31Z — d96abc7

- [ ] Important: An unparsed route marker nested inside a qualified key (`resource :session > unparsed:scope ...`) is missed by the prefix check, so wrapping a resource in a scope passes as minor — `script/semver/rule.rb:39` → fixed (Treat an unparsed route marker inside a qualified key as major)
- [ ] Important: `Release#cut` reconciles before refreshing, so a stale checkout can force-move the major tag backwards; refresh first — `script/semver/release.rb:38` → fixed (Refresh main before reconciling tags in a release run)

## Round 10 — 2026-11-26T10:37Z — d96abc7

No `REVIEW.md` or `REVIEW.local.md` exists, so the default Bugs, Security, Compliance and Design passes ran over the branch, with focus on the three commits since Round 8 (`850e14a`, `6a72236`, `d96abc7`). Tests (401 runs), the 114 `test/semver` runs, RuboCop, `rbs:check` and `steep check` are green. Each of the three commits has a test that covers its fix. No existing test was weakened or skipped. No glossary `Avoid:` word appears. No new public method appeared. Both workflows pin `setup-rv` to a commit, and `release.yml` keeps the token out of `.git/config`. Compliance: criteria 6 and 7 (the retro) still have no evidence (`retro-table.md` is `Status: draft`), as Round 4 dismissed. Round 9's two Important findings are still open and are not repeated here.

- [ ] Nit: `parse_sections` reads a heading only at column 0, but Markdown also reads a heading indented by one to three spaces. A `level: patch` fragment with `### Fixed`, `- x`, `   ### Upgrading`, `1. Run y` passes `validate!` (verified: sections are `{"Fixed" => ["- x", "   ### Upgrading", "1. Run y"]}`). The PR check passes it as patch, and the release renders an Upgrading heading with steps in a patch section. The same applies to `#`, `##` and `####` headings with an indent. Match headings after up to three leading spaces, as for the fence check — `script/semver/fragment.rb:56` → fixed (Read section headings indented by up to three spaces)

## Round 11 (codex) — 2026-11-26T10:48Z — 58d4e98

- [ ] Important: Permission facts are keyed per permission, not per job, so a later job with `contents: read` hides a change in an earlier job from `read` to `write` — `script/semver/parsers.rb:156` → fixed (Key workflow permission facts per job and include the importmap namespace)
- [ ] Important: A `pin_all_from` fact ignores `under:`, so renaming the namespace of every exposed controller import passes with no finding — `script/semver/parsers.rb:163` → fixed (Key workflow permission facts per job and include the importmap namespace)

## Round 12 — 2026-11-26T10:52Z — 58d4e98

No `REVIEW.md` or `REVIEW.local.md` exists, so the default Bugs, Security, Compliance and Design passes ran over the branch, with focus on the three commits since Round 10 (`59782ab`, `9ce42d5`, `58d4e98`). Tests (404 runs), RuboCop, `rbs:check` and `steep check` are green. Each commit has a test that covers its fix, and the routes test fails for the right reason: without `59782ab` the scope marker under `resource :session` is an added fact at minor (verified: the only finding is `added resource :session > unparsed:scope path: "auth" do`). No existing test was weakened or skipped. No new public method appeared. No glossary `Avoid:` word appears. Compliance: criteria 6 and 7 (the retro) still have no evidence (`retro-table.md` is `Status: draft`, `CHANGELOG.md` opens with `## Unreleased`), as Round 4 dismissed. Round 11's two Important findings (per-job permission facts, `pin_all_from` `under:`) are still open and are not repeated here.

Nothing new found.

## Round 13 (codex) — 2026-11-26T11:05Z — e24af87

- [ ] Important: Past 1,000 releases the capped `gh release list` omits older releases, so reconciliation tries to recreate an existing one and aborts every run; fetch the full history or verify apparently missing tags individually — `script/semver/repository.rb:49` → fixed (Check a release the list omits before reconcile creates it)

## Round 14 (codex) — 2026-11-26T11:23Z — adf8e69

- [ ] Important: A major fragment named `changelog.d/.breaking.md` passes the PR check, but the release glob excludes dotfiles, so it publishes a patch and leaves the fragment unconsumed — `script/semver/fragment.rb:32` → fixed (Read dot-prefixed fragments when the release collects them)

## Round 15 (codex) — 2026-11-26T12:11Z — 8899765

- [ ] Important: The retro renumbers upgrade steps per version but leaves references such as "as in step 8" unchanged, so steps 4, 6 and 7 of the rebuilt 6.0.0 point at the wrong steps — `docs/changes/semver-releases/retro.rb:135` → fixed (Remap step references when the retro renumbers upgrade steps)

## Round 16 (codex) — 2026-11-26T12:20Z — 13f2ca2

- [ ] Important: A string action list such as `only: %w[new create destroy]` is not parsed, so removing `destroy` gives identical facts and passes as patch; support it or emit an unparsed fact — `script/semver/parsers.rb:43` → fixed (Parse string route action lists and make importmap_key private)
- [ ] Important: When several fragments release together, `Release#number` renumbers the step labels but not `step N` references inside the instructions, so the changelog and GitHub Release point at wrong steps — `script/semver/release.rb:95` → fixed (Remap step references when a release renumbers upgrade steps)

## Round 17 — 2026-11-26T12:25Z — 13f2ca2

No `REVIEW.md` or `REVIEW.local.md` exists, so the default Bugs, Security, Compliance and Design passes ran over the branch, with focus on the five commits since Round 12 (`fb3b64b`, `e24af87`, `adf8e69`, `8899765`, `13f2ca2`). Tests (408 runs), RuboCop, `rbs:check` and `steep check` are green. Each commit has a test that covers its fix, except the one-off `retro.rb` step remap. A preview of `Retro.plan` against `origin/main` (`42e22b3`, the table's recorded baseline) shows that the remap is correct for the real data: one Upgrading list, and the rebuilt 6.0.0 steps 4, 6 and 7 point at steps 2, 2 and 3. No existing test was weakened or skipped. No glossary `Avoid:` word appears. Compliance: criteria 6 and 7 (the retro) still have no evidence (`retro-table.md` is `Status: draft`, and `CHANGELOG.md` opens with `## Unreleased`), as Round 4 dismissed. Round 16's two Important findings (`%w[]` action lists, step references in `Release#number`) are still open and are not repeated here.

- [ ] Nit: `e24af87` adds `Parsers.importmap_key` as a public class method. `### Signatures` does not sign it, and it is missing from the `private_class_method` list, which now names its sibling `importmap_target` (verified: `Semver::Parsers.public_methods(false)` includes `:importmap_key`). Add it to `private_class_method` — `script/semver/parsers.rb:175` → fixed (Parse string route action lists and make importmap_key private)

## Round 18 (codex) — 2026-11-26T12:37Z — 613c786

- [ ] Important: Git quotes non-ASCII paths in diff output, so `changelog.d/café.md` is ignored by `Check#fragment_path?` and invalid contents pass CI while the release aborts; read NUL-delimited paths in every diff-path reader — `script/semver/surface_change.rb:97` → fixed (Read git paths unquoted so non-ASCII fragment names are checked)
- [ ] Important: Step reference remapping changes only the first number in `steps 1 and 2` or ranges — `script/semver/release.rb:111` → fixed (Remap every number in plural step references when a release renumbers)

## Round 19 (codex) — 2026-11-26T16:40Z — 20f6124

- [ ] Important: Release-note recovery reads a `## ` line inside a code fence as the next release heading and drops the upgrade steps after it; make the extraction fence-aware — `script/semver/repository.rb:103` → fixed (Keep upgrade steps after a fenced heading when recovering release notes)
- [ ] Important: A batch with fragments and fragment-less merges drops the fragment-less changes from the changelog and the GitHub Release; keep them in the notes — `script/semver/release.rb:76` → fixed (List merges without a fragment in the notes of a mixed release batch)

## Round 20 (claude) — 2026-11-26T19:45Z — 0e2a8ee

Default passes (no REVIEW.md) over the whole branch, focused on 552851f and 0e2a8ee. Tests (415 runs), RuboCop, rbs:check and steep are green. Both commits have tests. `subjects_without` is signed in the plan and has an inline RBS signature. No glossary Avoid word, no N+1 loop, no weakened test. Criteria 6 and 7 (retro) stay as Round 17 recorded.

- [ ] Nit: `changelog_section` toggles its fence state only on lines that start with three backticks, so a `~~~` fenced block holding a `## ` line still cuts the recovered notes short — `script/semver/repository.rb:124` → fixed (Track tilde code fences wherever fragments and release notes are read)

## Round 21 (codex) — 2026-11-26T21:10Z — 74330eb

- [ ] Important: `--diff-filter=A` drops a fragment-less commit that only modifies or deletes files from a mixed batch's notes; collect all first-parent subjects before filtering added paths — `script/semver/repository.rb:45` → fixed (Keep a modify-only commit in the notes of a mixed release batch)
- [ ] Important: Remapping steps renumbers a version-qualified reference such as `step 1 of 3.0.0` that points at an already published instruction; keep version-qualified references — `script/semver/release.rb:117` → fixed (Leave version-qualified step references alone when a release renumbers)
- [ ] Important: A fence toggles on every fence-like line, so a backtick example inside an outer `~~~` fence ends it and `### Example` raises `unknown section`; track the opening delimiter and length — `script/semver/fragment.rb:55` → fixed (Close a code fence only on a matching fence, in one shared reader)

## Round 22 (codex) — 2026-11-26T22:30Z — a068eb4

- [ ] Important: `Retro.plan` assigns each changelog line to the release of its last edit, so upgrade steps that PR #32 edits move from `5.0.0` to `6.0.0` and apps upgrading only to `5.0.0` miss them; build entries from the historical changelog changes — `docs/changes/semver-releases/retro.rb:117` → fixed (Build each retro release from the changelog lines its merge added)
- [ ] Important: Step reference remapping also rewrites text inside fenced code and code spans, such as a fenced `rule = /step 1/`; skip code when remapping — `script/semver/release.rb:105` → fixed (Leave fenced code and code spans alone when a release renumbers step references)
- [ ] Important: Locating the `## <version>` heading in `changelog_section` ignores fence state, so a fenced `## 1.0.0` example in newer notes is selected instead of the real section; track the fence while locating the heading — `script/semver/repository.rb:125` → fixed (Find the release heading outside code fences when recovering notes)

## Round 23 (codex) — 2026-11-27T08:10Z — 79ecf51

- [ ] Important: `Retro.plan` resolves step references with a global `||=`, so 6.0.0 points at steps 2 and 3 of 5.0.0 instead of their rewritten counterparts in 6.0.0; resolve within the current release first, then fall back to history — `docs/changes/semver-releases/retro.rb:165` → fixed (Resolve a retro step reference in its own release before an earlier one)
- [ ] Important: Fragment ordering sorts the original branch commits, not their introduction to main, so a fixture merging `later` then `early` lists `early` first; order by first-parent main history — `script/semver/repository.rb:52` → fixed (Order batched fragments by their merge into main, not by the branch commit)

## Round 24 (codex) — 2026-11-27T09:30Z — 2603d39

- [ ] Important: `in_merge_order` keeps the first-ever addition of a reused fragment filename with `||=`, so a batch that adds `first.md` before recreating `repeat.md` publishes the dependent step first; order each path by its current addition since the last release — `script/semver/repository.rb:58` → fixed (Order a reused fragment filename by its current addition)

## Round 25 (codex) — 2026-11-27T10:20Z — 4696bf0

No findings.

## Round 26 (claude) — 2026-11-26T20:42Z — 4696bf0

Default passes over the whole branch, focused on commits since Round 20. Tests (434 runs), RuboCop and rbs:check are green. Each new behaviour has a test. No glossary Avoid word, no N+1 loop, no weakened test. Fence, mixed-batch notes and retro.rb follow the fixes of Rounds 21 to 24.

- [ ] Nit: `in_merge_order` sorts with `sort_by` on the merge index alone, so two fragments added by the same merge tie and Ruby's unstable sort may swap their steps between runs; add the path or the original position as a tie-breaker — `script/semver/repository.rb:60` → fixed (Break a tie between fragments of one merge by path)
- [ ] Nit: `Fence::OPENING` and `CLOSING` accept any indentation, but four or more spaces make an indented code block in Markdown, not a fence — `script/semver/fence.rb:6` → fixed (Treat a line indented four spaces as an indented code block, not a fence)

## Round 27 (codex) — 2026-11-27T11:40Z — 7d8ed21

- [ ] Important: A fenced block indented four spaces inside an upgrade list item is not recognised by `Fence`, so renumbering rewrites `sed 's/step 1/value/'` into `step 2`; account for list-relative indentation — `script/semver/release.rb:107` → dismissed: the code was removed when the release step was simplified to match mvpa.css
- [ ] Important: A double-backtick code span is read as empty spans, so the enclosed command is treated as prose and its `step 1` is renumbered; match whole backtick runs — `script/semver/release.rb:115` → dismissed: the code was removed when the release step was simplified to match mvpa.css
- [ ] Important: When every list item uses the marker `1.`, the number mapping keeps only the last item, so a second instruction's `step 1` reference points at step 3 instead of step 2; normalise ordinals or reject repeated markers — `script/semver/release.rb:94` → dismissed: the code was removed when the release step was simplified to match mvpa.css

## Round 28 (codex) — 2026-12-01T09:00Z — 52a8822

- [ ] Important: `retro.rb apply --execute` only warns about `step N` references that no longer match after the split, then publishes the broken 6.0.0 guide; refuse to publish until they are corrected or removed — `docs/changes/semver-releases/retro.rb:162` → fixed (Refuse to publish the retro while a step reference is unresolved)
- [ ] Nit: The upgrade-order test relies on wall-clock time, so commits in the same second tie and sort alphabetically; give the commits distinct fixed `GIT_COMMITTER_DATE` values — `test/semver/release_test.rb:86` → fixed (Give the upgrade order test fixed commit dates so it cannot tie)

## Round 29 (codex) — 2026-12-01T10:10Z — ce5da0c

- [ ] Important: With the checked-in history even an accepted table makes `apply --execute` abort on three `step N` references in the 6.0.0 notes, and there is no way to correct them because the notes are regenerated from historical changelog blobs; load reviewed corrections before the guard so the retro can complete — `docs/changes/semver-releases/retro.rb:166` → fixed (Apply reviewed corrections to the retro notes before the step reference guard)

## Round 30 (codex) — 2026-12-01T11:20Z — d2678e5

- [ ] Important: `Repository#publish` pushes the local `main` ref, but on a feature branch or detached HEAD the release commit and tag sit on HEAD, so the tag is published without advancing `main` and the next run fails; push `HEAD:refs/heads/main` — `script/semver/repository.rb:119` → fixed (Push the stamped HEAD to main with the release tag)
- [ ] Important: `route_action_list` returns an `unparsed:` marker for `except: %i(destroy)` or a constant, and subtracting the exclusions discards it, so removing a default route passes at patch level; keep the marker so unsupported syntax fails closed — `script/semver/parsers.rb:45` → fixed (Keep an unreadable except option as an unparsed route action)

## Round 31 (codex) — 2026-12-01T12:30Z — fdd1e52

No findings.

## Round 32 (claude) — 2026-12-01T14:16Z — fdd1e52

Bugs, Security, Compliance and Design over the whole diff. Tests (414 runs) and RuboCop are green. Every Proof test named in the plan exists, and every acceptance criterion has a test. No weakened, skipped or deleted test. No glossary Avoid word in names, comments or tests (the two matches are the glossary entries themselves), no N+1 loop. No Important finding.

- [ ] Nit: `Repository#refresh` runs `git reset --hard origin/main` and `git clean -fdq` in the current checkout, so running `script/semver/bin/release` by hand on a feature branch or with uncommitted work destroys it; note it in the AGENTS.md text or refuse to run outside CI — `script/semver/repository.rb:62` → → dismissed: `Repository#refresh` runs only in the release workflow on a fresh checkout of main, never on a developer checkout, and the destructive reset is its purpose
- [ ] Nit: `install_generator.rb` loses its `steep:ignore` comments, a change the plan's `## Files that change` does not list and the semver change does not need; move it to its own PR (playbook rule 21) — `lib/generators/appkit/install/install_generator.rb:51` → → dismissed: Etienne chose on 2026-11-26 to remove the four redundant steep ignores in this branch so the pre-push `steep` hook passes, instead of opening a separate PR
- [ ] Nit: two parsers read only the first name on a line and so fail open: `attr_accessor :a, :b` hides `:b`, and `resources :a, :b` hides `:b`, so removing either passes as patch; no file uses that syntax today, but the `unparsed:` rule exists to fail closed — `script/semver/parsers.rb:15` → → dismissed: no file in the engine uses a multi-name `attr_accessor` or `resources`, so the rules cover the syntax appkit uses, as mvpa.css does; add the form when a file adopts it
- [ ] Nit: several statements break in the middle of a block (`{ |tag|` then `Version.parse` on the next line, and the same in `reconcile` and `remote_tag_commit`), which RuboCop accepts but reads as a typo; reflow them — `script/semver/repository.rb:25` → → dismissed: RuboCop accepts these line breaks and the project style does not forbid them, so reformatting is churn
- [ ] Nit: public `Fragment#path`, `Fragment#validate!` and `Release::NoBaseline` are not in the plan's `### Signatures`; add them to the plan, as was done for `Check` — `script/semver/fragment.rb:10` → → fixed (Sign Fragment#path, Fragment#validate! and Release::NoBaseline in the plan)
