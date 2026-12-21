---
level: patch
---
### Changed
- The release tooling in `script/semver/` refuses to run outside GitHub Actions and stops a release whose version file lost its version line.
- A malformed fragment fails the PR check with its path, not a stack trace.
