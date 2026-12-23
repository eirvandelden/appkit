# Review: align-release-on-merge

## Round 1 — 2026-12-21T15:44Z — fc1c3f4

No `REVIEW.md` or `REVIEW.local.md` exists, so the reviewer defaults apply. Checks at `fc1c3f4`: `bin/rails test test/semver` 182 runs, 0 failures (one "missing assertions" warning); RuboCop on `script`, `test/semver` and `Steepfile` clean; `rake rbs:check` clean; `rake steep` reports no type error in either target.

Compliance (acceptance criterion → test):

- Laptop run refuses → `release_flow_test` `test_bin_release_refuses_outside_github_actions`
- `released 1.2.4`, then `nothing to release` → `release_flow_test` `test_bin_release_prints_released_then_nothing_to_release`
- Missing version line pushes nothing → `release_flow_test` `test_a_version_file_without_its_line_pushes_nothing`
- Hook environment leaves the real repository untouched → `repository_test` `test_the_fixture_ignores_an_inherited_git_dir`
- Declined push fails at once; lost race retries → `remote_test` `test_a_push_declined_by_a_hook_stops_on_the_first_attempt`, `test_rejected_push_replans_from_the_advanced_remote_tip`
- Non-markdown file refused → `fragment_test` `test_pending_refuses_a_file_that_is_not_markdown`, `check_test` `test_an_added_non_markdown_file_in_changelog_d_is_a_problem`
- Broken YAML names the path once, base side too → `surface_cli_test` `test_a_fragment_with_broken_yaml_exits_one_and_names_it`, `fragment_test` `test_a_yaml_error_names_the_fragment_path`, `check_test` `test_a_broken_fragment_names_its_path_once`, `test_a_broken_pending_fragment_on_the_base_side_names_its_path`
- Major needs a numbered step → `fragment_test` `test_a_major_fragment_without_upgrading_steps_is_refused`
- Unindented Upgrading line refused → `fragment_test` `test_an_unindented_line_after_an_upgrading_step_is_refused`
- No section, repeated section → `fragment_test` `test_a_fragment_without_a_section_is_refused`, `test_parse_refuses_a_repeated_section`
- importmap key → `parsers_test` `test_a_multi_line_pin_all_from_with_an_expression_path_is_read`, `test_a_trailing_comment_is_not_an_importmap_option`
- Copies need three files → `generic_files_test` `test_generic_files_name_no_stamped_path_and_no_appkit`
- Annotated release tags → `remote_test` `test_the_first_run_puts_the_major_tag_on_the_commit_of_an_annotated_release`
- Workflows → `check_workflow_test` (three named tests), `release_workflow_test` (two named tests)
- Steep → `bundle exec rake steep` exits with no type error
- Every test named in `## Proof` exists. The rule-specific cases moved from `rule_test`, `surface_change_test` and `check_test` into `rules_test.rb` as the plan says; no test was skipped or deleted without a replacement.

- [ ] Important: A PR that deletes a stray non-markdown file from `changelog.d` now fails the PR check. `fragment_path?` now counts `notes.txt` as a fragment, and `fragment_problems` parses its base side, so `bin/surface` exits 1 with `semver check failed: changelog.d/notes.txt: fragment has no front matter` (reproduced in a scratch repository). On `origin/main` the same PR passes. Such a file stops the release, so the PR that removes it is the only repair, and it cannot pass. A copy that re-pins with a stray file in `changelog.d` hits this first. Skip the base-side parse for a path that is not `.md` — `script/semver/check.rb:43` → fixed (Let a PR repair a pending fragment or delete a stray changelog.d file)
- [ ] Important: P12 moved the repeated-section refusal into `Fragment.parse`, and `fragment_problems` parses the base side with it. A fragment pending on `main` with a repeated `### Fixed` (valid before this change) stops the release, and the PR that repairs it fails the check with `semver check failed: changelog.d/old.md: repeated section "Fixed"` (reproduced). The same holds for any base-side parse error. Only the base fragment's level is needed there: read it without the strict section rules, or treat an unparsable base as no level to compare — `script/semver/check.rb:48` → fixed (Let a PR repair a pending fragment or delete a stray changelog.d file)
- [ ] Important: P20 is in scope but has no test. `release_flow_test` still checks only that a release for `1.3.0` exists (`assert_includes @runner.releases.keys`), not its exact body — `test/semver/release_flow_test.rb:30` → fixed (Assert the exact GitHub Release body in the release flow test)
- [ ] Nit: `test_check_passes_when_every_stamped_file_holds_its_version_line` has no assertion, and Minitest warns "Test is missing assertions". Wrap the call in `assert_nothing_raised` — `test/semver/stamp_test.rb:30` → fixed (Tighten three semver test assertions and always clean up local fixtures)
- [ ] Nit: `test_a_new_minor_fragment_with_upgrading_fails` (P23) asserts only `ArgumentError`, so a different refusal would also pass it. Assert `/must declare level major/` — `test/semver/check_test.rb:147` → fixed (Tighten three semver test assertions and always clean up local fixtures)
- [ ] Nit: `Fragment.build` and `Fragment.front_matter` are internal steps of `parse` but stay public, and `### Signatures` does not sign them. Add them to `private_class_method` — `script/semver/fragment.rb:22` → fixed (Let a PR repair a pending fragment or delete a stray changelog.d file)
- [ ] Nit: Several new continuation lines start at column 0 (`invalid(path,\nafter)`, `files.reject { |file|\n file ==`, `filter_map { |code|\n code.match`). Put each call on readable lines or extract a local — `script/semver/check.rb:47` → fixed (Put split semver calls on readable lines)
- [ ] Nit: New tests that build their own `GitFixture` call `cleanup` on the last line, so a failed assertion leaves the temporary directory behind. Use `ensure` — `test/semver/remote_test.rb:159` → fixed (Tighten three semver test assertions and always clean up local fixtures)

## Round 2 — 2026-12-23T18:19Z — 52b5bb1

No `REVIEW.md` or `REVIEW.local.md` exists, so the reviewer defaults apply. Checks at `52b5bb1`: `bin/rails test test/semver` 187 runs, 0 failures, no "missing assertions" warning; full `bin/rails test` 482 runs, 0 failures; RuboCop on `script`, `test/semver` and `Steepfile` clean; `rake rbs:check` clean; `rake steep` reports no type error.

Round 1 fixes, checked against the original scenarios:

- Deleting a stray `changelog.d/notes.txt` now passes (`check_test` `test_deleting_a_stray_non_markdown_file_is_no_problem`), and editing it still fails with the "not a fragment" line (`test_editing_a_stray_non_markdown_file_is_a_problem`).
- A pending fragment with a repeated `### Fixed` can be repaired: the base side goes through `Fragment.level_in`, which reads only the front matter (`test_repairing_a_pending_fragment_with_a_repeated_section_is_no_problem`, `fragment_test` `test_level_in_reads_the_level_of_a_fragment_that_parse_refuses`).
- A base-side front-matter error still fails the check with its path once (`test_level_in_names_the_path_of_broken_front_matter`). That matches P8. Such a fragment could not have merged through the check on `origin/main` either, so this leaves no repair gap.
- The release flow test asserts the exact GitHub Release body; the stamp test asserts with `assert_nothing_raised`; P23 asserts `/must declare level major/`; local fixtures clean up in `ensure`; `build`, `split`, `front_matter`, `level_from`, `ignored?` and `named` are private; the column-0 continuations are gone from the new code.
- Pre-existing, not in scope: a PR that deletes a nested `changelog.d/<dir>/x.md` from `main` still gets the "pending fragment is deleted" problem, as on `origin/main`.

- [ ] Nit: The rule "a dot-prefixed file that is not Markdown is no fragment" now lives twice: `Check#fragment_path?` (`path.end_with?(".md") || !name.start_with?(".")`) and the private `Fragment.ignored?`. The two agree today, but a change to one leaves the PR check and the release disagreeing about which files are fragments. Make `Fragment.ignored?` (or a `Fragment.fragment_path?`) public and call it from `Check#fragment_path?` — `script/semver/check.rb:61` → fixed (Decide which changelog.d files are fragments in one place)

## Round 3 — 2026-12-23T18:25Z — 6053a2b

No `REVIEW.md` or `REVIEW.local.md` exists, so the reviewer defaults apply. Checks at `6053a2b`: `bin/rails test test/semver` 188 runs, 0 failures; full `bin/rails test` 483 runs, 0 failures; RuboCop on `script`, `test/semver` and `Steepfile` clean; `rake rbs:check` clean; `rake steep` reports no type error. No uncommitted change besides this file.

Round 2 fix, checked against the original scenario:

- `Check#fragment_path?` now calls the public `Fragment.fragment_file?`, and `Fragment.pending` selects with the same method, so the PR check and the release cannot disagree about which files are fragments. The rule is unchanged: `README.md` and a dot-prefixed name that does not end in `.md` are skipped; `.hidden.md` and `notes.txt` count (and `notes.txt` is then refused). `fragment_test` `test_fragment_file_skips_the_readme_and_dot_files_that_are_not_markdown` pins all six cases; `check_test` still covers an added `.gitkeep` in the PR check.
- The private `ignored?` is gone and `private_class_method` no longer names it.

Fresh pass over the full diff (Bugs, Security, Compliance, Design): `Stamper.check!` still runs before `reconcile`; `lost_race?` retries only `(fetch first)` or `(non-fast-forward)` on `-> main`; the new major tag names `^{commit}`; the workflow edits stay within P27 to P29; the fragment is `level: patch` and passes its own check. AGENTS.md's "a name that starts with a dot is ignored" qualifies the non-`.md` clause before it, which matches the code. No finding.
