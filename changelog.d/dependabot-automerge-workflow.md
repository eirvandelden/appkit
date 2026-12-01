---
level: minor
---
### Added
- A reusable `dependabot-automerge.yml` workflow that enables auto-merge on a Dependabot pull request when every updated dependency is a patch or minor update. Major updates, git-SHA bumps and pull requests from forks stay open. The optional `merge_method` input (`merge`, `squash` or `rebase`, default `merge`) sets how it merges. `bin/rails generate appkit:install` copies a thin caller to `.github/workflows/dependabot-automerge.yml`. An app that already installed appkit opts in by adding that caller by hand, as the README's "Dependabot auto-merge" section describes.
