# Plan: Ruby 4.0.10

Author: Etienne van Delden. Status: accepted (2026-12-01). Type: chore. Delivery: step-by-step.

## Problem

`.ruby-version` pins `ruby-4.0.9`. The `brakeman-gem` scan fails on that Ruby because of a known Ruby 4.0.9 vulnerability, so CI and delivery evidence stay red. The fix is Ruby 4.0.10.

## Proposed outcome

`.ruby-version` names `ruby-4.0.10`. The `brakeman-gem` scan passes on it.

## Affected users and systems

appkit development and CI. Ruby 4.0.10 is already installed through `rv` on this machine. CI uses `ruby-version: current`, which reads `.ruby-version`. The gem does not pin a Ruby, so host apps are not affected.

## Constraints

No Ruby install or switch is needed (playbook rule 8). No dependency changes.

## In scope

Change `.ruby-version` to `ruby-4.0.10`.

## Out of scope

The semver change on the `semver-releases` branch. Any gem bump. Host apps.

## Acceptance criteria

- `.ruby-version` reads `ruby-4.0.10`.
- `bundle exec brakeman -p . --force-scan --no-pager --ignore-config config/brakeman.gem.ignore` passes on Ruby 4.0.10.
- The full test suite, RuboCop and `steep` pass on Ruby 4.0.10.

## Decisions

- Ruby bump goes in its own branch and PR, not in `semver-releases` — Etienne asked to "prepare the ruby bump branch"; it keeps the change unrelated to rule 21 hygiene.

- The four redundant `# steep:ignore` comments in `install_generator.rb` also go in this PR — `main`'s `steep` check is red on the newest gems, which blocks the pre-push hook and the PR's `types` job; Etienne chose on 2026-11-26 to remove them rather than open a separate PR.

## Open questions

None.

## Design

Not affected: a one-line configuration change.

## Files that change

`.ruby-version` — `ruby-4.0.9` becomes `ruby-4.0.10`.

`lib/generators/appkit/install/install_generator.rb` — remove four redundant `# steep:ignore` comments so `steep check` passes.

## Order of work

1. Change `.ruby-version`.
2. Run the checks below.

## Risks

A gem that does not build on 4.0.10. The check run shows it.

## Proof

- `.ruby-version` reads `ruby-4.0.10` → check: `cat .ruby-version`
- `brakeman-gem` passes → check: `bundle exec brakeman -p . --force-scan --no-pager --ignore-config config/brakeman.gem.ignore`
- Tests, RuboCop and steep pass → check: `bundle exec rake test`, `bundle exec rubocop`, `bundle exec steep check`

---
Domain skills applied: None.
