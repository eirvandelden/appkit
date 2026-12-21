# Plan: Remove the two redundant Steep ignores

Author: Etienne van Delden. Status: accepted (2026-12-21). Type: chore. Delivery: autonomous. Codex: no.

## Problem

`bundle exec rake steep` fails on appkit `main` (`0cb8402`), so the `types` CI job and the Lefthook pre-push hook fail on every branch cut from it. Steep 2.x reports `Ruby::RedundantIgnoreComment` on two lines, and a redundant ignore fails the check:

- `lib/generators/appkit/install/install_generator.rb:10`: `source_root File.expand_path("templates", __dir__) # steep:ignore ArgumentTypeMismatch`.
- `lib/appkit/engine.rb:45`: `return unless defined?(SolidCache) && Rails.cache.is_a?(SolidCache::Store) # steep:ignore UnknownConstant`.

The last green CI run on `main` was `04fcedc` (2026-12-02). Only `Release 7.0.0` landed after it, and that commit started no CI run. No appkit code changed: the signatures that Steep reads changed under it.

Verified causes (reproduced in a scratch export of `HEAD`):

- `install_generator.rb:10`: the `rbs` gem's core signatures. `rbs` 4.2.0 types `Kernel#__dir__` as `() -> String?` and `File.expand_path` as `(path, ?path dir_string)`. `rbs` 4.3.0 types `__dir__` as `%a{implicitly-returns-nil} () -> String` and `File.expand_path` as `(path, ?path? dir_string)`. A fresh `bundle lock`, as CI runs it, now resolves `steep` 2.2.0, which requires `rbs ~> 4.3`. This drift comes through `Gemfile` resolution, not through the collection.
- `engine.rb:45`: `ruby/gem_rbs_collection` at `revision: main` now ships `solid_cache` 1.0 signatures, with `class SolidCache::Store < ActiveSupport::Cache::Store`. `rake steep` runs `rbs collection update` on every run, so it picks them up. This drift comes through the collection. The comment on line 44 ("solid_cache ships no RBS in the collection") is now false.
- With the older resolution in the main checkout's `Gemfile.lock` (`steep` 2.1.0, `rbs` 4.2.0) only `engine.rb:45` fails. With a fresh resolution both lines fail.

The PR for this chore must merge before the `align-release-on-merge` branch, which then rebases on it (playbook rule 25).

## Proposed outcome

`bundle exec rake steep` is green on both Steep targets (`Steepfile` and `test/types/Steepfile`) on every gem resolution that `Gemfile` allows. The `types` CI job and the pre-push hook pass again. Each remaining `# steep:ignore` suppresses a real diagnostic, with a true reason above it.

## Affected users and systems

- appkit contributors: the pre-push hook runs `steep`.
- appkit CI: the `types` job in `.github/workflows/ci.yml`.
- The `align-release-on-merge` branch, which is blocked until this merges.
- Host apps: not affected. No runtime code, `sig/` file or gemspec dependency changes.

## Constraints

- Fix the cause. Never weaken `rake steep`, either Steepfile or the CI workflow (Decisions).
- Playbook rule 25: this fix gets its own branch and PR, merged before `align-release-on-merge`.
- `Gemfile.lock` and `rbs_collection.lock.yaml` stay gitignored (`.gitignore`: "the lock is not committed, like Gemfile.lock").
- Dependency policy (`dependencies` skill): constraints use `~> major.minor` with no upper bound. Raising the floor of the existing `steep` development gem adds and removes no gem, so playbook rule 11 does not apply. No other permission under rules 8, 9, 12 or 13 is needed.
- Every PR declares its level in a `changelog.d/<branch-slug>.md` fragment (`CLAUDE.md`, `## Releases and versions`). This change has no app-facing effect: `level: patch`.
- `sig/**/*.rbs` is generated; no `#:` comment changes, so `sig/` must stay identical.

## In scope

- Delete ` # steep:ignore ArgumentTypeMismatch` from `install_generator.rb:10` and its reason comment on line 9.
- Delete ` # steep:ignore UnknownConstant` from `engine.rb:45` and its reason comment on line 44.
- Raise the `steep` constraint in `Gemfile` from `~> 2.1` to `~> 2.2`, with a one-line reason comment above it, so no resolution loads the `rbs` 4.2 core signatures.
- Add `changelog.d/fix-redundant-steep-ignores.md` with `level: patch`.

## Out of scope

- The okcomputer ignore on `engine.rb:48`: Steep still needs it (it is not reported redundant).
- The other `# steep:ignore` comments in `app/`, `lib/` and `test/`: none is reported redundant.
- Committing `rbs_collection.lock.yaml` or `Gemfile.lock`, and pinning the collection `revision:` to a commit SHA (see `### Alternatives`).
- Any change to `rakelib/signatures.rake`, `Steepfile`, `test/types/Steepfile`, `rbs_collection.yaml` or `.github/workflows/`.
- The `align-release-on-merge` change and its rebase.
- README and `CLAUDE.md`: no sentence there names these two ignores or the `steep` version.

## Acceptance criteria

- After a fresh `bundle lock`, `bundle exec rake steep` reports "No type error detected" for `app/` and `lib/`, and again for the host check in `test/types/`.
- A checkout whose `Gemfile.lock` still holds `steep` 2.1.0 cannot type-check against `rbs` 4.2: Bundler re-resolves to `steep` 2.2 or refuses until the lock is updated, so `bundle exec` never loads `rbs` 4.2.
- `sig/` is unchanged: `bundle exec rake rbs:check` passes with no diff.
- The Solid Cache health check guard and the generator's `source_root` behave as before: `bin/rails test` stays green.
- RuboCop reports no offence on the touched files.

## Decisions

- appkit `main` fails `rake steep` because two `# steep:ignore` comments are now redundant; verify the cause — the coordinator's brainstorm with Etienne; the cause is verified above.
- Fix it in its own branch and PR, merged before the `align-release-on-merge` branch, which then rebases — playbook rule 25.
- Type chore, slug `fix-redundant-steep-ignores`, delivery autonomous, Codex no: a fresh Claude critic reads the plan — Etienne's choice in the brainstorm.
- Fix the cause, never by weakening the steep task or the workflow — a weakened check would hide the next stale ignore.
- Whether to commit `rbs_collection.lock.yaml` is a design question: recommend, and ask only if it changes how CI resolves signatures — the recommendation below keeps CI resolution as it is.

## Open questions

None.

## Design

### Domain terms

- **Redundant ignore**: a `# steep:ignore <Diagnostic>` comment on a line that no longer raises that diagnostic. Steep reports it as `Ruby::RedundantIgnoreComment` and fails.
- **Core signatures**: the RBS for Ruby core (`__dir__`, `File.expand_path`) inside the `rbs` gem. `Gemfile` resolution picks them.
- **Collection signatures**: the RBS for third-party gems from `ruby/gem_rbs_collection`, picked by `rbs collection update` at `revision: main`.
- **Steep floor**: the lowest `steep` version `Gemfile` allows. Through `steep`'s own `rbs` dependency it sets the lowest core signatures any resolution loads.

No glossary term covers this area; no new term goes into `GLOSSARY.md`.

### Diagrams

```mermaid
sequenceDiagram
  participant CI as CI types job / pre-push
  participant Bundler
  participant Rake as rake steep
  participant Coll as rbs collection update
  participant Steep as steep check
  CI ->> Bundler: bundle lock (fresh)
  Bundler -->> CI: steep 2.2.x, rbs 4.3.x (core signatures)
  CI ->> Rake: run
  Rake ->> Coll: update at revision main
  Coll -->> Rake: collection signatures (now with solid_cache 1.0)
  Rake ->> Steep: check app/ lib/
  Rake ->> Steep: check test/types (host)
```

### Signatures

No public method and no `#:` comment changes, so `sig/` stays the same.

- `Appkit::Generators::InstallGenerator`: copies appkit's migrations, error pages and CI callers into a host app. Only the class-body call `source_root File.expand_path("templates", __dir__)` loses its ignore and the reason comment above it.
- `Appkit::Engine#register_cache_check` (`#: () -> void`, private): registers the Solid Cache health check when Solid Cache is the cache store. Only the guard line loses its ignore and the reason comment above it. The okcomputer ignore on line 48 and its reason stay.

Checked by: steep check

### Complexity

Not affected: no runtime path and no query changes. `rake steep` costs the same.

### Invariants

- Each `# steep:ignore` in `app/` and `lib/` suppresses a real diagnostic. Enforced by `steep check` (`Ruby::RedundantIgnoreComment`) in CI and in the pre-push hook.
- Every resolution `Gemfile` allows loads `rbs` ≥ 4.3 core signatures. Enforced by `gem "steep", "~> 2.2"`, because `steep` 2.2.0 requires `rbs ~> 4.3`.
- `sig/` equals what the inline signatures generate. Enforced by `rake rbs:check`.

### Alternatives

- **A, chosen: delete both ignores and their reasons, raise the steep floor to `~> 2.2`, keep signatures resolving fresh.** Six changed lines plus a fragment. Verified green with `steep` 2.2.0 and `rbs` 4.3.0. The fresh resolution keeps doing what caught these two lines: it surfaces stale ignores as soon as upstream signatures improve.
- **B, rejected: delete both ignores and keep `~> 2.1`.** Verified red under `steep` 2.1.0 and `rbs` 4.2.0 (`nil <: ::String` on the generator line). A contributor with a stale lock would hit it on the pre-push hook.
- **C, rejected: write `File.expand_path("templates", __dir__.to_s)` and keep `~> 2.1`.** It changes runtime code to satisfy an old signature, adds a coercion a reader must decode, and was not run. `File.dirname(__FILE__)` instead trips RuboCop's `Style/Dir`.
- **D, rejected: commit `rbs_collection.lock.yaml`.** `rake steep` runs `rbs collection update`, which re-resolves and rewrites the lock on every run, so a committed lock does nothing unless the task changes to `rbs collection install`. That changes how CI resolves signatures, reverses the `.gitignore` choice, and freezes collection signatures while `Gemfile.lock` still resolves fresh. It would have prevented only the `engine.rb` failure, not the `rbs` gem drift.
- **E, rejected: pin `revision:` in `rbs_collection.yaml` to a commit SHA.** Same protection as D without changing the task, but it changes how CI resolves collection signatures and makes every bump a manual step that Dependabot never does. It hides stale ignores until someone bumps the SHA, and it still does not stop core-signature drift from the `rbs` gem.

## Design decisions

- Recommendation on the lockfile (brainstorm question): do not commit `rbs_collection.lock.yaml` and do not pin the collection revision. Both change how CI resolves signatures, protect against only half of this failure, and would hide the next stale ignore. Keeping fresh resolution means CI can turn red again when upstream signatures change; the fix is then the same small chore. Because the recommendation leaves CI resolution unchanged, the brainstorm's rule needs no decision from Etienne.
- Raise the steep floor instead of coercing `__dir__`: a `Gemfile` line is cheaper than runtime code written for an outdated signature.
- Add a `level: patch` fragment although a merge with no fragment also releases a patch: `CLAUDE.md` asks every PR to declare its level.

## Integration points

- `ruby/gem_rbs_collection` at `main` (read by `rbs collection update`).
- The `rbs` and `steep` gems resolved by Bundler.
- `.github/workflows/ci.yml` `types` job and `lefthook-local.yml` pre-push `steep` hook: unchanged, they run the check.
- `script/semver/` release workflow: reads the new fragment at merge.

## Files that change

- `lib/generators/appkit/install/install_generator.rb` — delete line 9 (`# __dir__ is nil only inside eval, which never loads this file.`) and the ` # steep:ignore ArgumentTypeMismatch` suffix on line 10.
- `lib/appkit/engine.rb` — delete line 44 (`# solid_cache ships no RBS in the collection.`) and the ` # steep:ignore UnknownConstant` suffix on line 45. Lines 47 and 48 stay.
- `Gemfile` — `gem "steep", "~> 2.1", require: false` becomes `gem "steep", "~> 2.2", require: false`. One comment line goes directly above it, in the style of the `rubocop` floor comment: `# steep 2.2 needs rbs ~> 4.3, whose core signatures type __dir__ as String (install_generator.rb source_root).` The shared `# Type signatures: ...` comment above `rbs-inline` stays.
- `changelog.d/fix-redundant-steep-ignores.md` — new fragment:

  ```markdown
  ---
  level: patch
  ---
  ### Fixed
  - appkit's own `bundle exec rake steep` check passes again. Newer signatures (`rbs` 4.3 and the `solid_cache` types in `ruby/gem_rbs_collection`) made two `# steep:ignore` comments redundant, so they are gone, and appkit's development `Gemfile` requires `steep ~> 2.2`. Apps need no change.
  ```

## Order of work

1. In the worktree, run `bundle lock` (the worktree has no `Gemfile.lock`; it stays gitignored), then `bi` for any missing gem. Run `bundle exec rake steep` and watch it fail with the two `Ruby::RedundantIgnoreComment` warnings. This is the failing check the fix must turn green.
2. Raise the steep floor in `Gemfile` to `~> 2.2` with its reason comment. Run the floor check from `## Proof` and confirm it exits 0. Run `bundle lock` and confirm `steep (2.2.x)` and `rbs (4.3.x)` or later in `Gemfile.lock`.
3. Delete the ignore and its reason in `install_generator.rb`. Run `bundle exec rake steep`: only `engine.rb:45` is left.
4. Delete the ignore and its reason in `engine.rb`. Run `bundle exec rake steep`: both targets green.
5. Run `bundle exec rake rbs:check`, `bundle exec rubocop`, `bundle exec erb_lint --lint-all` and `bin/rails test`.
6. Add the changelog fragment.
7. Commit in small steps: the `Gemfile` floor, the two ignores, the fragment.
8. After the commits, run `script/semver/bin/surface --base origin/main --head HEAD`. It reads fragments from the `HEAD` snapshot only, so it must run after the fragment is committed. It must print `Declared level: patch` and exit 0.

## Risks

- Upstream signatures can change again. A future `rbs` 4.x minor or a new collection commit can make another ignore redundant, or add a real error, with no appkit commit. Accepted on purpose (`### Alternatives`, D and E).
- A contributor with a stale local `Gemfile.lock` must re-resolve before the next `bundle exec`. `CLAUDE.md` already says an existing checkout keeps its lock until `bundle update`.
- A future `rbs` release could revert `__dir__` to `String?`. Steep would then fail on the generator line again, and the fix is a new ignore with its reason.

## Proof

- After a fresh `bundle lock`, `rake steep` is green on both targets → check: `bundle lock && bundle exec rake steep` prints "No type error detected" twice and exits 0.
- A stale lock cannot type-check against `rbs` 4.2 → check, two parts. First, the floor refuses `steep` 2.1: `ruby -rbundler -e 'dep = Bundler::Dsl.evaluate("Gemfile", nil, {}).dependencies.find { |d| d.name == "steep" }; exit(dep.requirement.satisfied_by?(Gem::Version.new("2.1.0")) ? 1 : 0)'` exits 0 (it exits 1 on `~> 2.1`). Second, the stale-lock case: copy the main checkout's `Gemfile.lock` (`steep` 2.1.0, `rbs` 4.2.0) over the worktree's, run `bundle exec ruby -e 'puts Gem.loaded_specs["rbs"].version'`, and accept a Bundler refusal or a printed 4.3 or later. Then restore the fresh lock with `bundle lock`. Record the output as the evidence for this criterion.
- `sig/` is unchanged → check: `bundle exec rake rbs:check` exits 0 (the task runs `git diff --exit-code -- sig/` and refuses untracked files under `sig/`).
- The guard and the generator behave as before → check: `bin/rails test` green.
- RuboCop clean → check: `bundle exec rubocop lib/appkit/engine.rb lib/generators/appkit/install/install_generator.rb Gemfile`.
- The existing tests that cover the touched lines → `test/appkit/engine_test.rb` and `test/generators/appkit/install_generator_test.rb`, run by `bin/rails test`.
- Invariant: each ignore suppresses a real diagnostic, enforced by `steep check` → check: `bundle exec rake steep`.
- Invariant: core signatures are `rbs` ≥ 4.3, enforced by `Gemfile` `steep ~> 2.2` → check: the floor check above, and `grep -E '^    (steep|rbs) ' Gemfile.lock` after `bundle lock` shows `steep (2.2` or later and `rbs (4.3` or later.
- Changelog level → check: after the fragment is committed, `script/semver/bin/surface --base origin/main --head HEAD` prints `Declared level: patch` and exits 0.

Per changed file, the unit tests expected: none. The change removes comments and moves a development-gem floor; it changes no behaviour, so no test is added. The existing suite and `rake steep` prove it.

Test setup: none beyond a fresh `bundle lock` and `bi`.

---
Domain skills applied: dependencies, software-design, ruby-style.

## Critique

### Round 1 (claude -p --model opus)

- No Proof check showed that the `Gemfile` floor does anything: a fresh lock already resolves `steep` 2.2, so every check passed without the edit, and criterion 2 had no Proof entry → fixed (added a two-part Proof check: a Bundler DSL check that the floor refuses `steep` 2.1.0, verified to exit 1 on `~> 2.1` and 0 on `~> 2.2`, and the stale-lock case, verified to re-resolve to `steep` 2.2.0 and `rbs` 4.3.0; Order of work step 2 runs the floor check)
- Step 6 ran `script/semver/bin/surface` before the fragment was committed, so it fell back to patch and validated nothing → fixed (the check moved to a new step 8, after the commits, and must print `Declared level: patch`)
- The raised `steep` floor had no reason comment, unlike the `rubocop` floor beside it → fixed (one comment line above the `steep` line names the `rbs` 4.3 `__dir__` signature; In scope, Files that change and the line count updated)
- The fragment text could read as a requirement on the app's own Gemfile → fixed (the entry now says it concerns appkit's own development check and that apps need no change)
- The `git diff --stat -- sig/` check repeated what `rake rbs:check` already does → fixed (the `sig/` Proof line keeps only `bundle exec rake rbs:check` and names what it runs)
