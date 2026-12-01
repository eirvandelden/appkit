# Plan: Shared Dependabot auto-merge workflow

Author: Etienne van Delden. Status: accepted (2026-11-30). Type: feature. Delivery: step-by-step.

## Problem

Every Dependabot update in an appkit app waits for a manual merge, including patch and minor bumps that pass all checks. journal_administration PR 443 fixes this for one app only. The homelab-iac auto-deploy issue needs it in every app.

## Proposed outcome

A Dependabot update for a patch or minor version merges by itself once every required check is green, in any appkit app. A major update stays open for review. Appkit owns the workflow, so an app carries only a thin caller.

## Affected users and systems

Etienne. The apps clocky, journal_administration, happiness and sticker-app (all `eirvandelden/*`). Appkit's install generator and its reusable workflows.

## Constraints

- Stacked on `semver-releases` (another session's semver change, unmerged): this change is the first minor version after it. It declares `level: minor` in `changelog.d/dependabot-automerge-workflow.md` and never edits `CHANGELOG.md`. Only a major fragment may hold `### Upgrading`, so the opt-in steps live in the README.
- Apps call appkit workflows at the moving major tag (`@<major>`), as the semver change does for `rails-ci.yml`: the new workflow is a separate file, takes only optional inputs with defaults, needs no new binstub, file or secret, and the repository stays public.
- Auto-merge needs the repository setting "Allow auto-merge" and branch protection with required checks on `main`. Without protection it merges at once.
- Playbook rule 19: pushes to `eirvandelden/*` are allowed; replying on GitHub as Etienne is not.

## In scope

- Reusable `workflow_call` workflow `.github/workflows/dependabot-automerge.yml` in appkit, from PR 443, with an optional `merge_method` input (`merge`, `squash`, `rebase`; default `merge`).
- A generator template for the caller and a generator step that copies it.
- README section and a `changelog.d` fragment with `level: minor` (`### Added`).
- After merge, one change per app adding the caller. journal_administration drops its own copy from PR 443.

## Out of scope

- The homelab-iac auto-deploy itself.
- Applying GitHub repository settings (Etienne approves per repository).
- Auto-merge of major updates.

## Acceptance criteria

- Running `bin/rails generate appkit:install` in an app creates `.github/workflows/dependabot-automerge.yml` that calls appkit's reusable workflow on `pull_request_target`.
- A Dependabot update that bumps one gem by a patch or minor version gets auto-merge enabled.
- A Dependabot update with a major bump, a git-SHA bump or no updated dependency gets no auto-merge.
- An app that squash-merges sets `merge_method: squash` in its caller, and auto-merge then squashes.
- An update from a fork, or from a non-Dependabot author, gets no auto-merge.

## Decisions

- Also open caller changes in every appkit app — Etienne wants all apps covered.
- Add an optional `merge_method` input, default `merge` — apps may differ; the default matches PR 443.

## Open questions

None.

## Design

### Domain terms

Not affected: repository automation, no domain term.

### Diagrams

```mermaid
sequenceDiagram
  Dependabot->>App: opens update
  App->>Caller: pull_request_target
  Caller->>Appkit: uses dependabot-automerge.yml@main
  Appkit->>Metadata: fetch-metadata (update types)
  alt every update is patch or minor
    Appkit->>GitHub: enable auto-merge with merge_method
  else major, sha or empty
    Appkit-->>GitHub: nothing
  end
```

### Signatures

```ruby
class Appkit::Generators::InstallGenerator
  #: () -> void
  def copy_dependabot_automerge_workflow
end
```

Checked by: steep check

### Complexity

Not affected: no queries; one workflow job per Dependabot update.

### Invariants

- Auto-merge is enabled only for `dependabot[bot]` updates whose head repository is the base repository. Enforced by the job `if:`; proven by the workflow test.
- Auto-merge is enabled only when every updated dependency is patch or minor. Enforced by the jq filter; proven by the filter test.

### Alternatives

- Copy the full workflow into each app: rejected, four copies drift.
- Hard-code the merge commit: rejected, an app that squashes could not use it.
- Put the job in `rails-ci.yml`: rejected, it needs `pull_request_target` and write permissions, which CI must not have.

## Design decisions

The caller owns the trigger and the `permissions` block, because a reusable workflow cannot set its own trigger and its token is limited to the caller's grant.

## Integration points

GitHub Actions, `dependabot/fetch-metadata` (pinned by SHA), the `gh` CLI, `install_generator.rb`.

## Files that change

- `.github/workflows/dependabot-automerge.yml` — new reusable workflow.
- `lib/generators/appkit/install/templates/github/workflows/dependabot-automerge.yml.tt` — new caller.
- `lib/generators/appkit/install/install_generator.rb`, `sig/` — new step and signature.
- `test/generators/appkit/install_generator_test.rb`, `test/dependabot_automerge_workflow_test.rb` — tests.
- `README.md` — docs and opt-in steps.

## Order of work

1. Write the generator test for the caller file, run it, watch it fail.
2. Add the template and the generator step; regenerate `sig/`.
3. Add the reusable workflow and its test.
4. README and the `changelog.d` fragment.
5. Lint, types, tests, scans. Run `script/semver/bin/surface --base origin/semver-releases --head HEAD` to confirm `minor` passes.
6. After merge and approval: four app changes.

## Risks

- `pull_request_target` runs with a write token. No code from the update is checked out, and the head-repo guard blocks forks.
- Auto-merge without required checks merges unreviewed bumps.
- The reusable workflow at `@<major>` tag reaches an app at the next release of that major.
- The workflow cannot run on a real Dependabot update before rollout.
- Auto-merge uses `GITHUB_TOKEN`, so GitHub merges as `github-actions[bot]` and starts no `push` run on `main`. A push-triggered build or deploy does not run after an auto-merged update. The README states the limit; the workflow takes no token input.

## Proof

- Generator creates the caller → `test/generators/appkit/install_generator_test.rb` `copies the dependabot auto-merge caller workflow`
- Caller uses the reusable workflow on `pull_request_target` with write permissions → `test/generators/appkit/install_generator_test.rb` `dependabot caller triggers on pull_request_target and calls the reusable workflow`
- Reusable workflow is `workflow_call` with `merge_method` defaulting to `merge` → `test/dependabot_automerge_workflow_test.rb` `merge_method input defaults to merge`
- Only Dependabot, same-repo updates → `test/dependabot_automerge_workflow_test.rb` `job runs only for same-repo dependabot updates`
- Invariant: only patch or minor, enforced by the jq filter → `test/dependabot_automerge_workflow_test.rb` `eligibility filter accepts patch and minor, rejects major, sha and empty`
- Real run → check: first Dependabot update in an app after rollout.

Per changed file, the unit tests expected:
- `install_generator.rb`: `InstallGenerator#copy_dependabot_automerge_workflow` creates the caller.

Test setup: parse the YAML files with `YAML.safe_load_file`; the filter test runs the workflow's jq expression through `jq`.

---
Domain skills applied: dependencies, rails-testing, software-design.
