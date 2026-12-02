# Review: dependabot-automerge-workflow

## Round 1 — 2026-12-01 20:14 UTC — 78300ea

Base: `origin/semver-releases` (the branch was rebased onto it during this review; `plan.md` records the stack). No REVIEW.md or REVIEW.local.md exists, so the reviewer's default passes apply.

Checks on 78300ea: `bundle exec rake test` 419 runs, 0 failures. RuboCop clean. `rake rbs:check` clean. `rake steep` no type error. `script/semver/bin/surface --base origin/semver-releases --head HEAD` passes at `minor`. Brakeman (dummy app) 0 warnings. bundler-audit clean. `dependabot/fetch-metadata@25dd0e3…` is the `v3.1.0` tag commit (checked with `gh api`).

Pre-existing, not from this diff: the gem-root Brakeman scan reports 1 warning, "Ruby 4.0.9 has a critical remote code execution vulnerability (CVE-2026-132825)" on `.ruby-version`, and lists one obsolete ignore entry. Both come from the base. `origin/ruby-4-0-10` looks like the fix. CI on this branch stays red until that lands.

Compliance:
- Generator creates the `pull_request_target` caller → `install_generator_test.rb` "copies the dependabot auto-merge caller workflow", "dependabot caller triggers on pull_request_target and calls the reusable workflow".
- Patch or minor update gets auto-merge → `dependabot_automerge_workflow_test.rb` "eligibility filter accepts patch and minor, …" (the filter only; the enable step is untested).
- Major, git-SHA or empty update gets no auto-merge → same filter test.
- `merge_method: squash` squashes → missing.
- Fork or non-Dependabot update gets no auto-merge → "job runs only for same-repo dependabot updates".
- Every test named in `## Proof` exists. No existing test was weakened, skipped or deleted.

- [ ] Important: Auto-merge enabled with `GITHUB_TOKEN` merges as `github-actions[bot]`, and GitHub creates no workflow run for events from `GITHUB_TOKEN` (except `workflow_dispatch` and `repository_dispatch`). So an auto-merged update starts no `push` run on `main`: not the app's `ci.yml` `push: branches: [main]` run, and not a push-triggered build or deploy. `plan.md` names the homelab-iac auto-deploy as the reason for this change, but neither `## Risks` nor the README states this. Confirm how homelab-iac picks up a merge, then record the limit in `plan.md` `## Risks` and the README section, or change the design — `.github/workflows/dependabot-automerge.yml:41` → dismissed: Etienne chose to record the limit in the README and keep `GITHUB_TOKEN`; the README and plan.md `## Risks` now state it (4bb35c6)
- [ ] Nit: Acceptance criterion "`merge_method: squash` … auto-merge then squashes" has no test, and `## Proof` names none. No test reads the enable step either: its `if: steps.eligible.outputs.result == 'true'`, the `case` guard, or the `--$MERGE_METHOD` flag — `test/dependabot_automerge_workflow_test.rb:19` → fixed (Validate merge_method before the metadata fetch and test the enable step)
- [ ] Nit: The `merge_method` check runs only inside "Enable auto-merge", after an eligible update. A caller with a typo such as `squahs` passes every major or SHA update green and fails only on the first patch or minor one. Validate the input in a first step, before the metadata fetch — `.github/workflows/dependabot-automerge.yml:46` → fixed (Validate merge_method before the metadata fetch and test the enable step)
- [ ] Nit: CLAUDE.md still describes only `rails-ci.yml` as a reusable workflow apps call at `@<major>`, and "The install generator … is the only way migrations, error pages and the CI caller reach an app" omits the new caller. The same reach rules (optional inputs only, no new secret, public repository) now apply to `dependabot-automerge.yml` — `CLAUDE.md:32` → fixed (Describe the Dependabot auto-merge caller in the repository rules)
- [ ] Nit: `plan.md` "Order of work" step 4 still says "README and CHANGELOG" after the rebase. The change writes a `changelog.d` fragment and never edits `CHANGELOG.md`, as its `## Constraints` says — `docs/changes/dependabot-automerge-workflow/plan.md:122` → fixed (docs: name the changelog fragment in plan order of work)

## Round 2 — 2026-12-01 20:30 UTC — 148634a

Base: `origin/semver-releases` (0c1873f), as `plan.md` `## Constraints` records the stack. `git diff origin/main...HEAD` also holds every semver-releases commit, so this round reads only the commits after the stack base. The round re-checks the four fix commits (4bb35c6, c8c773f, 8b46be8, 148634a) and the full change again. No REVIEW.md or REVIEW.local.md exists, so the reviewer's default passes apply.

Checks on 148634a: `bundle exec rake test` 422 runs, 0 failures. The two changed test files alone: 19 runs, 0 failures. RuboCop clean. `rake rbs:check` clean. `rake steep` no type error (the first run stopped during `rbs collection update`; the second run passed both Steepfiles). `script/semver/bin/surface --base origin/semver-releases --head HEAD` passes at `minor`. Brakeman (dummy app) 0 warnings. bundler-audit clean.

Fix verification:
- Round 1 Important (GITHUB_TOKEN starts no `push` run): README "**Limit:**" paragraph and `plan.md` `## Risks` state it. Dismissal by Etienne stands.
- Validate step: "Validate merge_method" is the first step, before "Fetch Dependabot metadata". `dependabot_automerge_workflow_test.rb` runs the step's script through `bash` for `merge`, `squash`, `rebase`, `squahs`, `MERGE` and the empty string.
- Enable step: a test reads its `if:`, its `MERGE_METHOD` env and the `gh pr merge --auto "--$MERGE_METHOD"` command.
- `AGENTS.md` (`CLAUDE.md` links to it) names the Dependabot caller in the generator sentence and gives `dependabot-automerge.yml` the same reach rules as `rails-ci.yml`.
- `plan.md` "Order of work" step 4 names the `changelog.d` fragment.

Bugs: none. Every `${{ }}` value reaches `run:` through `env:`, so a pull request title or branch name cannot inject shell. The eligibility step writes `result=false` for an empty or missing `updated-dependencies-json`, because `jq -e` with no input exits non-zero. `fetch-metadata` returns no metadata when a commit on the pull request is not from Dependabot, so a human push onto a Dependabot branch gets no new auto-merge. `--match-head-commit` pins the enable call to the event's head SHA.

Security: none. The caller checks out no code from the pull request. The job `if:` blocks forks and non-Dependabot authors. The token has only `contents: write` and `pull-requests: write`, granted by the caller.

Compliance: every acceptance criterion except the squash run and the real Dependabot run has a test; the squash criterion now rests on the enable-step test plus the validation test. The real run stays a post-rollout check, as `## Proof` says. No test was weakened, skipped or deleted. The fragment is `level: minor` with only `### Added`, and `CHANGELOG.md` and `lib/appkit/version.rb` are unchanged by this change's commits.

Design: none. The workflow is one job with four short steps; the generator step follows `copy_ci_workflow`.

Pre-existing, not from this diff: the gem-root Brakeman scan still reports "Ruby 4.0.9 has a critical remote code execution vulnerability (CVE-2026-132825)" on `.ruby-version`, and one obsolete ignore entry. `origin/main` now holds the fix (15ab138, PR #35 `ruby-4-0-10`). `origin/semver-releases` is not rebased onto it yet, so CI on this branch stays red until semver-releases is rebased and this branch is rebased onto it. Both branches also carry the same "Remove steep ignore comments" change as main (20f6124 here, 2898aa2 on main), so expect that rebase to drop it as already applied.

Observation, not a finding: the `plan.md` sequence diagram still shows `uses dependabot-automerge.yml@main`, while `## Constraints`, the template and the README use `@<major>`. `deliver` removes the change folder, so nothing ships with it.

No findings in this round.
