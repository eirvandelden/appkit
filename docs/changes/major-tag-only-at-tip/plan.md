# Plan: Set a major tag only at the tip of main

Author: Claude (plan stage) for Etienne van Delden. Status: accepted (2026-12-29). Type: chore. Delivery: autonomous. Codex: no

## Problem

The release run moves the bare major tag of every major to the newest release of that major (`Semver::Repository#reconcile`, private `move_major_tag`, `script/semver/repository.rb:47-54` and `:107-112`). When that release commit is older than the tip of `main`, and a workflow file changed between that commit and the tip, GitHub refuses the push made with the workflow's `github.token`: "refusing to allow a GitHub App to create or update workflow `.github/workflows/release.yml` without `workflows` permission". The run then fails before it cuts the new release, and every later run fails the same way, so no release ships until someone pushes the tag by hand.

Evidence from the JS twin (herdr-space-finder, release run 50823963402, 2026-12-21): the run failed while it created tag `0` at `0.8.0` (9103c27). After Etienne pushed tag `0` by hand, the rerun published `0.9.0` and moved `0` to the tip (ec16265) without an error. A tag at the tip of `main` works; a tag at an older commit fails.

appkit is not hit today: its tags `0` to `7` exist and point at the right commits. It is hit as soon as a major tag goes missing or stale while `main` has moved on, for example after a failed major-tag push followed by a merge that changes a workflow file.

## Proposed outcome

A release run never pushes a major tag at a commit other than the tip of `main`. When the newest release of a major is behind the tip, the run skips that tag, prints one line that names the tag and the reason, and goes on to cut the new release. The next release of that major, which is always at the tip, sets the tag. appkit and herdr-space-finder behave the same way.

## Affected users and systems

- The appkit release workflow (`.github/workflows/release.yml` → `script/semver/bin/release` → `Semver::Release#cut` → `Semver::Repository`).
- Apps that call `rails-ci.yml` and `dependabot-automerge.yml` at `@<major>`: the tag they pin still follows each new release of that major.
- Etienne, who no longer has to unblock a failed release by pushing a tag by hand.
- The JS twin `script/semver/repository.js` in herdr-space-finder gets the same rule in its own plan; this plan covers appkit only.

## Constraints

- Standard library only in `script/semver/` (AGENTS.md, `## Releases and versions`).
- No personal access token and no `workflows` permission for the release workflow.
- Same observable behaviour as the JS twin: the same rule for the same cases, on both the reconcile path and the publish path.
- No permissions under playbook rules 8, 9, 11, 12 or 13 are needed: no gem, no system tool, no migration and no deploy file. `.github/workflows/release.yml` does not change.

## In scope

- The tip guard in `Semver::Repository`, for both `reconcile` and `publish`.
- The skip line on standard error, with the exact wording in `### Signatures`.
- A one-clause README note that a major tag can lag until the next release of that major.
- Tests in `test/semver/repository_test.rb` and `test/semver/remote_test.rb`, and a `pre-receive` hook helper in `test/semver/semver_test_helper.rb`.
- A `level: patch` fragment, `changelog.d/major-tag-only-at-tip.md`.
- AGENTS.md `## Releases and versions`: the rule and the manual repair for an old major, without a plain force push.
- GLOSSARY.md: the **Major tag** definition, which can now lag behind the newest release of a major.

## Out of scope

- herdr-space-finder and its `repository.js` (its own plan, same rule).
- MVPA.css and any other repository.
- A personal access token, a GitHub App or a `workflows` permission.
- A backfill of missing tags for old majors. appkit's tags `0` to `7` are correct today.
- `.github/workflows/release.yml` and `CHANGELOG.md`.
- A guard that also moves a tag behind the tip when no workflow file changed in between (see `## Critique`, round 1).
- The publish race in which another push lands between the atomic release push and the major-tag push: the guard covers it, but no test simulates it (see `## Risks`).

## Acceptance criteria

- When release `1.0.0` is behind the tip of `main` and tag `1` is missing, a merge of a minor fragment releases `1.1.0`: the run does not push tag `1` at `1.0.0`, prints one line that names tag `1` and says `1.0.0` is not the tip of main, and then points tag `1` at `1.1.0`.
- When release `1.0.0` is behind the tip and tag `1` is missing, a merge of a major fragment releases `2.0.0` and sets tag `2`; tag `1` stays missing and the run prints the skip line for tag `1`.
- When the newest release of a major is the tip of `main`, the run still creates or moves its tag, as today.
- When the major tag already points at the newest release, the run pushes nothing for it and prints nothing, as today.

## Decisions

- The release creates or moves a major tag only when the target commit is the tip of `origin/main` at that moment; otherwise it skips that tag and prints one line that names the tag and the reason, and the next release of that major sets it — agreed by Etienne on 2026-12-29 (brainstorm); a tag at the tip is the only push GitHub accepts from `github.token` when workflow files changed.
- No personal access token and no `workflows` permission — rejected alternative, agreed by Etienne on 2026-12-29 (brainstorm); no secret to rotate and no wider token.
- The same rule in both references, with a `level: patch` fragment in each — agreed by Etienne on 2026-12-29 (brainstorm); the two copies stay identical in behaviour.

## Open questions

None.

## Design

### Domain terms

- **Major tag** (GLOSSARY.md): the bare major number, such as `7`. Its definition changes: a release run sets it only at the tip of `main`, so it can lag behind the newest release of a major until the next release of that major.
- **Last release** (GLOSSARY.md): unchanged.
- **Tip of main**: the commit that `refs/heads/main` on `origin` names, read with `git ls-remote` just before the tag would move. Not added to the glossary: it is plain git language.
- **Skip line**: the one line on standard error that names a major tag the run did not move, and why. Not added to the glossary.

### Diagrams

Before:

```mermaid
classDiagram
  Release --> Repository : reconcile(versions), publish
  class Repository {
    +reconcile(versions) void
    +publish() void
    -move_major_tag(newest) void
    -remote_tag_commit(tag) String
  }
```

`reconcile` calls `move_major_tag(group.max)` per major. `publish` runs its own `git tag -f` and `git push --force` for the major tag after the atomic push.

After:

```mermaid
classDiagram
  Release --> Repository : reconcile(versions), publish
  class Repository {
    +reconcile(versions) void
    +publish() void
    -move_major_tag(newest) void
    -tip() String
    -remote_tag_commit(tag) String
  }
```

```mermaid
flowchart TD
  A[move_major_tag newest] --> B{remote major tag == release commit?}
  B -- yes --> Z[do nothing]
  B -- no --> C{release commit == tip of main?}
  C -- no --> W[warn: skip line] --> Z
  C -- yes --> D[git tag -f major commit] --> E[git push --force origin refs/tags/major]
```

### Signatures

`Semver::Repository` — the git and gh edge; every external effect passes through it. Its public interface does not change.

```ruby
#: (Array[Version]) -> void
def reconcile(versions)         # unchanged: still calls move_major_tag(group.max) per major

#: () -> void
def publish                     # commit, tag, push_atomic, then move_major_tag(version); the two inline tag lines go

private

#: (Version) -> void
def move_major_tag(newest)
  commit = git("rev-parse", "refs/tags/#{newest.tag}^{commit}").strip
  return if remote_tag_commit(newest.major_tag) == commit

  head = tip
  return skip(newest, commit, head) unless commit == head

  git("tag", "-f", newest.major_tag, commit)
  git("push", "--force", "origin", "refs/tags/#{newest.major_tag}")
end

#: () -> String
def tip
  git("ls-remote", "origin", "refs/heads/main").split.first.to_s
end

#: (Version, String, String) -> void
def skip(newest, commit, head)
  warn "major tag #{newest.major_tag} not moved: release #{newest} (#{commit[0, 7]}) is not the tip of main " \
       "(#{head[0, 7]}); the next #{newest.major}.x release sets it"
end
```

The bodies are illustrative; the implementer may shape them to RuboCop and the 5-line method target. Two things are fixed: `move_major_tag` reads the tip once and the skip line uses that same value, and the line is exactly `major tag <M> not moved: release <X.Y.Z> (<sha7>) is not the tip of main (<sha7>); the next <M>.x release sets it`. The herdr-space-finder plan must print the same line.

Checked by: steep check (`bundle exec rake steep`, target `semver`, inline signatures).

### Complexity

- `reconcile`: unchanged for a major whose remote tag already matches (the early return comes first). A major whose tag is missing or stale adds one `git ls-remote` of `refs/heads/main` and prints the skip line, on every run, until a release of that major or a manual push sets the tag. appkit has eight majors and all eight tags match today, so a normal run adds no call.
- `publish`: adds one local `git rev-parse` and two `git ls-remote` calls (the major tag, then main, read once) per release.
- No `gh` call is added.

### Invariants

- The run pushes `refs/tags/<major>` only at the commit that `git ls-remote origin refs/heads/main` named just before the push. Enforced by `Repository#move_major_tag`, the only place that pushes a major tag.
- A skipped tag never fails the run: the guard returns and does not raise. Enforced by `move_major_tag`.
- A major tag that already matches is never pushed again and prints nothing. Enforced by the early return in `move_major_tag`.
- A major tag never moves backwards: unchanged, `merged_versions` after `refresh`, proved by `test_a_stale_checkout_never_moves_the_major_tag_backwards`.
- A refused major-tag push at the tip still fails the run, and the next run repairs it: unchanged, proved by `test_rejected_major_tag_push_fails_the_run_and_the_next_run_repairs_it`.

### Alternatives

1. **Guard inside the one helper, `publish` routed through it, tip read with `git ls-remote` (chosen).** Smallest change, one place enforces the rule, the same shape as the JS twin's single `#moveMajorTag` that serves both paths. `ls-remote` reads the remote at that moment, as the decision says, and matches the existing `remote_tag_commit`.
2. **A `Semver::MajorTag` value object** with `place(log) { |commit| ... }`, an injected `log:` lambda on `Repository`, and the tip read from the local `refs/remotes/origin/main`. Rejected: the decision is two comparisons, so a class, a test file and an injected logger add structure that the JS twin lacks, and the two copies stop matching line for line. Its local-ref tip saves network calls but can be stale after a push that lands after `refresh`.
3. **Mirror the JS `onlyWhenStale` flag** (`move_major_tag(version, only_when_stale:)`), so `publish` skips the equality check. Rejected: a boolean flag for one saved `ls-remote` per release; the observable behaviour is the same either way.

## Design decisions

- Default, chosen without asking (auto mode): an old major whose tag is missing or stale, and that gets no newer release, stays that way. AGENTS.md documents the manual repair, with Etienne's own credentials and never a plain `--force` (playbook rule 20; the consent guard refuses it). A missing tag needs no force: `git push origin <sha>:refs/tags/<major>`, where `<sha>` is `git rev-parse <X.Y.Z>^{commit}`. A tag that exists at the wrong commit moves with a lease on that tag ref: `git push --force-with-lease=refs/tags/<major>:<old-sha> origin <sha>:refs/tags/<major>`, where `<old-sha>` is what `git ls-remote origin refs/tags/<major>` prints. Run it from a feature worktree, because lefthook's `no-push-to-main` pre-push hook (`lefthook.yml`) refuses any push from a checkout on `main`. Both commands were checked on a scratch repository: the first creates the tag, a plain push over an existing tag is refused, and the lease push moves it only when `<old-sha>` matches. This matches what Etienne did for herdr-space-finder. Etienne may override this before he accepts the plan.
- Default: the skip line goes to standard error through `Kernel#warn`. The Actions log shows it next to `released X.Y.Z`; tests capture it with `assert_output`. No logger is injected, because `Repository` has no other output.
- Default: the tip is read with `git ls-remote origin refs/heads/main`, not the local `origin/main` ref (see `### Alternatives`).
- Default: `publish` uses the same guard. After a won atomic push the release commit is the tip, so the guard passes; if another push lands in between, the run skips the tag and still succeeds.
- Default: GLOSSARY.md's **Major tag** definition is edited to say it can lag; no new glossary term.
- No conflict with `## Decisions`.

## Integration points

- GitHub's ref-update check for workflow files, through `github.token` in `.github/workflows/release.yml` (unchanged).
- `Semver::Release#cut` calls `reconcile` and, through `#publish`, `Repository#publish` (unchanged callers).
- The JS twin in herdr-space-finder must produce the same behaviour.

## Files that change

- `script/semver/repository.rb` — the tip guard in `move_major_tag`, the new private `tip` and `skip`, and `publish` calling `move_major_tag(version)` in place of its two inline tag lines.
- `test/semver/repository_test.rb` — unit tests of `reconcile` for a tag behind the tip and at the tip.
- `test/semver/remote_test.rb` — fixture tests of a full `cut` with a tag behind the tip.
- `test/semver/semver_test_helper.rb` — `GitFixture#refuse_major_tags_off_the_tip`, which installs a `pre-receive` hook on the bare remote that refuses a `refs/tags/<digits>` update whose new commit is not `refs/heads/main`, as GitHub does when a workflow file changed.
- `changelog.d/major-tag-only-at-tip.md` — new `level: patch` fragment with a `### Fixed` line.
- `AGENTS.md` — `## Releases and versions`: the release moves the major tag only when the release commit is the tip of `main`, why, that the skip line repeats on each run until the tag is set, and the manual repair for an old major: `git push origin <sha>:refs/tags/<major>` for a missing tag, `git push --force-with-lease=refs/tags/<major>:<old-sha> origin <sha>:refs/tags/<major>` for a tag at the wrong commit, never a plain `--force`, run from a feature worktree because lefthook's `no-push-to-main` refuses a push from `main`. `CLAUDE.md` is a symlink to it.
- `README.md` — line 213: one clause that the major tag can lag until the next release of that major.
- `GLOSSARY.md` — the **Major tag** definition.

## Order of work

1. Add `GitFixture#refuse_major_tags_off_the_tip`. Write `RemoteTest#test_a_major_tag_behind_the_tip_waits_for_the_next_release_of_that_major` with that hook installed, run it with `bundle exec ruby -Itest test/semver/remote_test.rb -n test_a_major_tag_behind_the_tip_waits_for_the_next_release_of_that_major`, and watch it fail the way production fails: today `reconcile` pushes tag `1` at `1.0.0`, the hook refuses it, and `cut` raises `CommandFailed` before it releases `1.1.0`.
2. Write the other new tests in `remote_test.rb` and `repository_test.rb`; run them and watch the skip tests fail.
3. Add the guard, `tip` and `skip` to `move_major_tag`; route `publish` through it.
4. Run `test/semver/repository_test.rb` and `test/semver/remote_test.rb`, then `bundle exec rake test`.
5. Run `bundle exec rubocop` and `bundle exec rake steep` (its `semver` target checks the inline `#:` signatures in `script/semver`; `rbs:check` covers only `app` and `lib`).
6. Add `changelog.d/major-tag-only-at-tip.md`; run `script/semver/bin/surface --base origin/main --head HEAD` and check it passes at `patch`.
7. Edit AGENTS.md, GLOSSARY.md and README.md.

## Risks

- Main can move between the `ls-remote` read and the tag push. The result is today's behaviour: a refused push fails the run, and the next run repairs it. No test simulates this window.
- The same window in `publish`, between the atomic push and the major-tag push: a merge there makes the run skip the tag and print the line, so the tag lags until the next release of that major. `FakeRunner` has no hook between those two pushes, so no test covers this path; it shares the guard that the reconcile tests prove.
- An old major with no newer release never gets its tag set by the run, and every later run prints its skip line and pays one `ls-remote` until someone pushes the tag by hand. Accepted; AGENTS.md documents both the repeat and the manual push.
- The tip rule also skips a tag when no workflow file changed between the release commit and the tip, a push GitHub would accept. Accepted: Decision 1 chose the simple rule over one built on GitHub's inferred check.
- Rejected: a personal access token or the `workflows` permission (see `## Decisions`).

## Proof

- A tag behind the tip waits for the next release of its major → `test/semver/remote_test.rb` `test_a_major_tag_behind_the_tip_waits_for_the_next_release_of_that_major` (install `refuse_major_tags_off_the_tip`, delete tag `1` locally and on the remote, merge a minor fragment, `cut`: no `CommandFailed`, the run returns `1.1.0`, only one `git push --force` call happens and it comes after the atomic push, standard error holds `major tag 1 not moved` and `not the tip of main`, and remote tag `1` names `1.1.0^{commit}`).
- An old major stays without its tag → `test/semver/remote_test.rb` `test_an_older_major_without_its_tag_stays_without_one` (delete tag `1`, merge a major fragment, `cut`: remote tags hold `2` and `2.0.0` and no `1`, and standard error holds the skip line for `1`).
- A release at the tip still sets its tag → `test/semver/repository_test.rb` `test_reconcile_sets_a_missing_major_tag_at_the_tip`, plus the existing `remote_test.rb` `test_the_moving_major_tag_follows_the_newest_release` and `test_the_first_run_puts_the_major_tag_on_the_commit_of_an_annotated_release`.
- A matching tag is left alone → `test/semver/repository_test.rb` `test_reconcile_leaves_a_matching_major_tag_alone` (tag `1` already on the remote at `1.0.0`, a later commit pushed: no `git push` call and empty standard error).
- Invariant: no major tag is pushed behind the tip, enforced by `Repository#move_major_tag` → `test/semver/repository_test.rb` `test_reconcile_skips_a_major_tag_behind_the_tip_and_says_why` (release `1.0.0` behind a pushed later commit, tag `1` not on the remote: no `git push` call, no remote tag `1`, standard error holds the skip line).
- Invariant: a skipped tag never fails the run, enforced by `Repository#move_major_tag` → `test/semver/remote_test.rb` `test_a_major_tag_behind_the_tip_waits_for_the_next_release_of_that_major`.
- Invariant: a refused push at the tip still fails the run and the next run repairs it → existing `test/semver/remote_test.rb` `test_rejected_major_tag_push_fails_the_run_and_the_next_run_repairs_it`, unchanged.
- Invariant: publish still pushes main and the release tag atomically, then the major tag → existing `test/semver/repository_test.rb` `test_publish_pushes_main_and_the_tag_atomically_then_the_major_tag`, unchanged.
- The fragment passes the changelog check at `patch` → check: `script/semver/bin/surface --base origin/main --head HEAD` exits 0.
- AGENTS.md, GLOSSARY.md and README.md describe the rule → check: read the three edited paragraphs in the diff.

Per changed file, the unit tests expected:
- `script/semver/repository.rb`: `Repository#reconcile skips a major tag behind the tip and says why`, `sets a missing major tag at the tip`, `leaves a matching major tag alone`; `Repository#publish pushes main and the tag atomically, then the major tag` (existing).

Test setup: `GitFixture` with its bare remote and `FakeRunner` from `test/semver/semver_test_helper.rb`. `GitFixture#refuse_major_tags_off_the_tip` writes an executable `hooks/pre-receive` into the bare remote, as `test_a_push_declined_by_a_hook_stops_on_the_first_attempt` does: for each `refs/tags/[0-9]+` update whose new SHA differs from `git rev-parse refs/heads/main`, it prints a refusal and exits 1. A test deletes tag `1` with `@fixture.git(@fixture.dir, "tag", "-d", "1")` and `@fixture.git(@fixture.dir, "push", "origin", ":refs/tags/1")`. Repository tests push main only (`@fixture.git(@fixture.dir, "push", "origin", "main")`) so the remote holds no tag `1`. Standard error is captured with Minitest's `assert_output`.

---
Domain skills applied: software-design, glossary, ruby-style, rails-testing (Minitest).

## Critique

### Round 1 (claude -p --model opus --permission-mode plan)

- The regression test did not reproduce the bug: `FakeRunner` accepts every push, so today's run never fails in the fixture → fixed (a `pre-receive` hook on the bare remote, `GitFixture#refuse_major_tags_off_the_tip`, refuses a major tag off the tip; step 1 now fails with `CommandFailed` before `1.1.0`, as production does)
- The skip line and one `ls-remote` repeat on every later run while an old major's tag stays missing; the Complexity section hid that → fixed (Complexity, Risks and the AGENTS.md entry in Files that change now state the repeat)
- The example `skip` read the tip a second time, a second `ls-remote` that could print a different tip than the one compared → fixed (`move_major_tag` reads the tip once and passes it to `skip`; made a rule in Signatures)
- The Domain terms named a **Release** glossary entry that does not exist → fixed (only **Last release** is named)
- README line 213 says the release moves the tag to the newest `<major>.x.y`, which can now lag → fixed (README gets one clause; moved from Out of scope to In scope and Files that change)
- The skip-line wording was left to the implementer, though the JS twin must behave the same → fixed (the exact line is in Signatures, and the herdr-space-finder plan must print the same)
- `rake rbs:check` covers only `app` and `lib`, so it proves nothing for `script/semver` → fixed (dropped from step 5; `rake steep` is the check)
- A finer guard could also move a tag behind the tip when `git diff --quiet <commit> <tip> -- .github/workflows` passes → dismissed: it overrides Decision 1, which chose the tip rule, and it rests on an inferred GitHub check; recorded in Out of scope and Risks

### Round 2 (coordinator)

- The manual repair in AGENTS.md used a plain force push, which playbook rule 20 forbids and the consent guard refuses, and it did not say where to run it → fixed (a missing tag uses `git push origin <sha>:refs/tags/<major>` with no force; a tag at the wrong commit uses `git push --force-with-lease=refs/tags/<major>:<old-sha> origin <sha>:refs/tags/<major>`; run from a feature worktree because lefthook's `no-push-to-main` refuses a push from `main`; both commands checked on a scratch repository; changed in Design decisions, In scope and Files that change)
