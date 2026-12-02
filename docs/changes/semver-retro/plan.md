# Plan: Split the changelog per retro version

Author: Etienne van Delden. Status: accepted (2026-12-02). Type: chore. Delivery: step-by-step.

## Problem

The retro gave the 24 merged PRs their versions and created the tags and GitHub Releases. `CHANGELOG.md` on `main` still has the old `## Unreleased` and dated sections, so it does not match the tags.

## Proposed outcome

`CHANGELOG.md` has one section per version, 6.0.0 down to 0.1.0, the same text as the GitHub Releases. An app that moves between two versions reads the `### Upgrading` steps of each version in between.

## Affected users and systems

Apps that read `CHANGELOG.md` when they move to a new appkit version. The release workflow, which stamps the next version above these sections.

## Constraints

The tags, Releases and `CHANGELOG.md` must agree. `retro.rb verify` checks this.

## In scope

- The rewritten `CHANGELOG.md`, committed as `6fdd1cf` on branch `semver-retro`.

## Out of scope

- The tags and Releases: they exist already.
- The release workflow, the fragments and the checks.

## Acceptance criteria

- `CHANGELOG.md` holds a section for each version from 0.1.0 to 6.0.0.
- Each section equals the notes of the GitHub Release with the same version.
- The first heading after the file header is `## 6.0.0 - 2026-11-13`.

## Decisions

- The retro stops at merge #32 (6.0.0) — #35 and #36 reached `main` after the table. The release workflow picks them up.
- Tags are signed — Etienne chose signed over unsigned tags.

## Open questions

None.

## Design

### Domain terms

Not affected: no new terms.

### Diagrams

Not affected: a documentation change.

### Signatures

Not affected: no Ruby code changes.

### Complexity

Not affected.

### Invariants

Not affected.

### Alternatives

Not affected: the retro tool already produced this text.

## Design decisions

None.

## Integration points

The release workflow stamps new sections above the retro sections in `CHANGELOG.md`.

## Files that change

- `CHANGELOG.md` — one section per retro version.

## Order of work

1. The change is already committed (`6fdd1cf`). Run the check below.

## Risks

A merge to `main` before this PR lands could add text to the old changelog, and the rewrite would drop it. Only the release workflow adds text, and it has not run yet.

## Proof

- Each version has a section → check: `ruby docs/changes/semver-releases/retro.rb verify` prints `retro verified: 25 versions`
- First heading is 6.0.0 → check: `grep -m1 '^## ' CHANGELOG.md` prints `## 6.0.0 - 2026-11-13`

---
Domain skills applied: None.
