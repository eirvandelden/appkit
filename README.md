# Appkit

A non-isolated Rails engine bundling session-based authentication, PWA installability with web push notifications, and theme/preferences management for host Rails applications.

Appkit requires [`mvpa-css`](https://github.com/eirvandelden/mvpa.css) as a co-gem for its themed UI components. `mvpa-css` is not declared in `appkit.gemspec` — gemspecs cannot declare git-sourced dependencies, so it is declared in this repo's `Gemfile` instead. Consuming apps must add `gem "mvpa-css", github: "eirvandelden/mvpa.css"` to their own `Gemfile` as well. Appkit requires `mvpa-css` itself at boot and raises `Appkit::MissingCoGem` when the bundle does not have it.

Appkit depends directly on [`importmap-rails`](https://github.com/rails/importmap-rails) (declared in `appkit.gemspec`, unlike `mvpa-css` — no action needed in consuming apps). The engine's own `config/importmap.rb` pins `appkit/pwa.js`, `appkit/controllers/push_controller.js`, `appkit/controllers/theme_controller.js`, and `appkit/controllers/auto_submit_controller.js` via the importmap DSL, and `lib/appkit/engine.rb` adds that file to the host app's `config.importmap.paths` automatically. The host's own layouts must still render `<%= javascript_importmap_tags %>` (including the `login` layout — a missing tag there silently breaks the auto-submit magic-link flow, since no JS runs on that page at all).

The engine is deliberately **not** `isolate_namespace`d: host apps' URL helpers (`root_url`, etc.) need to work from inside engine controllers and views.

### JavaScript controllers

`eagerLoadControllersFrom` only autoloads Stimulus controllers from the host app's own `controllers/` importmap namespace — it does **not** pick up appkit's `appkit/controllers/*` pins automatically. Host apps must register each one explicitly in their `app/javascript/controllers/index.js`:

```js
import PushController from "appkit/controllers/push_controller"
application.register("push", PushController)

import ThemeController from "appkit/controllers/theme_controller"
application.register("theme", ThemeController)

import AutoSubmitController from "appkit/controllers/auto_submit_controller"
application.register("auto-submit", AutoSubmitController)
```

Skipping `auto-submit` breaks the session-transfer (magic-link) flow silently: the transfer `show` page renders but never submits, so the user gets stuck on the intermediate page instead of being logged in.

### Login page branding

The login layout colors its heading with `--color-accent`. Host apps set this once, e.g. in a `themes/brand.css`:

```css
:root {
  --color-accent: var(--color-blue);
}
```

If a host app forgets to set it, the login page falls back to magenta rather than rendering unstyled.

## Installation

```ruby
gem "appkit", github: "eirvandelden/appkit", tag: "X.Y.Z"
gem "mvpa-css", github: "eirvandelden/mvpa.css"
```

appkit follows [semver](https://semver.org). A major version marks a change that needs app work, a minor version an opt-in feature, a patch version a fix. Each release is a git tag without a `v` prefix, such as `1.2.3`, and a GitHub Release. Replace `X.Y.Z` in the sample with the newest version in `CHANGELOG.md`. `CHANGELOG.md` lists each version, with its `### Upgrading` steps. Read the sections between your version and the new one before you move the tag. A pin on a git SHA keeps working.

Then install the gem, copy the migrations, error pages and CI caller, and migrate:

1. Run `bundle install`.
2. Run `bin/rails generate appkit:install`. It also adds `include Appkit::Authentication` to your `ApplicationController` when it is missing.
3. Run `bin/rails db:migrate`.

Most engine controllers inherit your `ApplicationController` and call `allow_unauthenticated_access` or `require_unauthenticated_access` as class methods. `Appkit::Authentication` defines both, plus the default `require_authentication` filter, so your `ApplicationController` must include it:

```ruby
class ApplicationController < ActionController::Base
  include Appkit::Authentication

  # Only allow modern browsers supporting webp images, web push, badges,
  # import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
end
```

See "Configuration" and "Web Push setup" below for the remaining per-app setup steps.

## Status

Phase 0 is complete: session-based authentication (login, FirstRun bootstrap, session transfer/QR handoff), PWA installability with web push notifications, theme/preferences management, VersionHeaders, Authorization, static error pages, and CI (engine + reusable app workflow) are all implemented.

## Configuration

Host apps configure Appkit via `Appkit.config` (see `lib/appkit/configuration.rb` for the source of truth), typically in a `config/initializers/appkit.rb`:

```ruby
Appkit.configure do |config|
  config.app_name = "My App"
end
```

| Option | Default | Description |
| --- | --- | --- |
| `app_name` | the host application module name split into words (`MyRecipeBook` shows "My Recipe Book") | Display name: a string or a callable. A blank value (`""`, or a callable returning `nil` or `""`) counts as unset. The name is chosen per request locale: the host's top-level `app_name` locale key when the current locale defines it, then this option, then the module name. Shown in the sign-in page, first-run page, login page title and PWA manifest. Host views can render it with `Appkit.config.app_display_name`. |
| `email_attribute` | `:email` | Attribute on `user_class` used as the user's email/login identifier. |
| `user_scope` | `-> { User.all }` | Relation used to look up users (e.g. for sign-in). |
| `user_class` | `-> { "User".constantize }` | Lazily-resolved host app User class. |
| `first_run` | creates a `User` with `role: :administrator` | Callable used by the FirstRun bootstrap flow to create the first administrator account. |
| `icons` | `%w[/icon.svg /icon-192.png /icon-512.png /icon-mask-512.png]` | Icon paths advertised in the PWA manifest. |
| `sw_extra_cache_paths` | `[]` | Extra paths the service worker should precache alongside the default offline shell. |
| `brand_color` | `nil` | Theme color used in the PWA manifest and browser chrome. |
| `timezone_attribute` | `nil` | Attribute on the user model for their timezone preference; the timezone field on the preferences form is only shown when this is set and the user responds to it. |
| `locale_attribute` | `:locale` | Attribute on the user model for their locale preference; the locale field on the preferences form is only shown when this is set and the user responds to it. |
| `session_expiry` | `1.year` | How long a session may sit idle before `Appkit::SessionExpiryJob` destroys it. Matches the signed-cookie lifetime by default, so it changes no real user's experience — see "Session hygiene" below. |
| `session_class` | `-> { "Session".constantize }` | Lazily-resolved host app Session class. |

## Session hygiene

The signed session cookie stops renewing once a browser drops it, but a stolen token replayed directly against the server never goes through the cookie at all — nothing expires it. `Appkit::SessionExpiryJob` closes that gap by destroying any session whose `last_active_at` is older than `config.session_expiry`. It isn't scheduled automatically (the engine doesn't own the host's recurring-job config) — add it yourself, e.g. in `config/recurring.yml`:

```yaml
production:
  appkit_session_expiry:
    class: Appkit::SessionExpiryJob
    schedule: every day at midnight
```

## Web Push setup

Push notifications use the `web-push` gem with VAPID keys. Generate a key pair with the bundled rake task:

```
bin/rails appkit:vapid_keys
```

This prints a public/private key pair and a `credentials.yml.enc` snippet to paste in (`bin/rails credentials:edit`):

```yaml
web_push:
  vapid_public_key: ...
  vapid_private_key: ...
  subject: mailto:you@example.com
```

`Appkit::PushNotificationJob` reads these via `Rails.application.credentials.dig(:web_push, :subject/:vapid_public_key/:vapid_private_key)` at delivery time.

## Version headers

`Appkit::VersionHeaders` sets `X-Version`/`X-Rev` response headers from `Rails.application.config.app_version`/`config.git_revision`. Host apps must set both themselves; they are not provided by the engine. See `test/dummy/config/application.rb` for the pattern:

```ruby
module MyApp
  class Application < Rails::Application
    config.app_version = "1.2.3"
    config.git_revision = "deadbeef"
  end
end
```

## Health checks

Appkit mounts [`okcomputer`](https://github.com/sportngin/okcomputer) so an uptime monitor (e.g. Uptime Kuma) can poll a check that's representative of real app health, not just a bare 200 OK. By default it registers:

- `"default"` — trivial "app is running" check (from the gem itself).
- `"database"` — real DB connectivity (from the gem itself, auto-registered whenever `ActiveRecord` is defined).
- `"cache"` — only when `Rails.cache` is a `SolidCache::Store`; skipped for other cache backends.
- `"queue"` — only when `Rails.application.config.active_job.queue_adapter` is `:solid_queue`; verifies at least one `SolidQueue::Process` has heartbeated recently (worker liveness), not queue depth/backlog.

Point your uptime monitor at `<health_check_path>/all`, **not** the bare root — the root path only runs the trivial `"default"` check, while `/all` runs every registered check and returns `500` if any fail.

Configure the mount path (default `"healthz"`, chosen to avoid colliding with Rails' own `/up` health check route):

```ruby
Appkit.configure do |config|
  config.health_check_path = "healthz"
end
```

To protect the endpoint with HTTP Basic auth, call `OkComputer.require_authentication` directly from your own initializer (Appkit does not wrap this, since Uptime Kuma polling usually doesn't need auth):

```ruby
OkComputer.require_authentication(Rails.application.credentials.dig(:health_check, :username),
                                   Rails.application.credentials.dig(:health_check, :password))
```

## Development

appkit does not commit its `Gemfile.lock`, so a fresh clone and every CI run resolve the newest gems that `appkit.gemspec` and `Gemfile` allow. `Appkit::VERSION` is the plain released version: the release workflow stamps it, and nobody edits it by hand. Each PR adds a fragment, `changelog.d/<branch-slug>.md`, that declares its level (`major`, `minor` or `patch`) and the changelog text. `AGENTS.md` describes the format and the levels, and `script/semver/` holds the code. `Appkit::Revision` still names the installed commit when a host uses a git source, so the service worker cache name rotates with every commit. A host that uses a path source gets the release version, so its cache name no longer changes with each local commit.

A fresh clone and every CI run resolve the newest gems that `appkit.gemspec` and `Gemfile` allow, so two runs on one commit can use different gem versions. An existing local `Gemfile.lock` stays untracked and keeps its versions; `bundle update` moves it to newer gems.

## Type signatures

appkit ships RBS signatures in `sig/`, so an app that type-checks with Steep resolves appkit's modules and classes without a stub. A host's `rbs collection` loads `sig/` from the installed gem.

The inline `#:` comments in `app/` and `lib/` are the source of those types. `sig/**/*.rbs` is generated from them with `rbs-inline`; never edit it by hand. `sig/manifest.yaml` is the one hand-written file.

- `bundle exec rake rbs:generate` regenerates `sig/` from the inline signatures.
- `bundle exec rake rbs:check` regenerates `sig/` and fails when it differs from what git holds.
- `bundle exec rake rbs:check_staged` does the same for the staged files only, and, when the staged copy is stale, writes what the staged files generate into `sig/` to stage.
- `bundle exec rake steep` type-checks `app/` and `lib/` against `sig/`, then `test/types/` as a host app.

CI runs `rbs:check` and `steep` in the `types` job. Lefthook runs `rbs:check_staged` before a commit and `steep` before a push.

RBS does not extend a class with a concern's `ClassMethods` when the class includes the concern. A host that type-checks its own `ApplicationController`, `User` and `Session` declares the `extend` next to each `include` in its signatures, or with `# @rbs!` in the class:

```rbs
class ApplicationController < ActionController::Base
  include Appkit::Authentication
  extend Appkit::Authentication::ClassMethods
end

class User < ApplicationRecord
  include Appkit::Transferable
  extend Appkit::Transferable::ClassMethods
end

class Session < ApplicationRecord
  include Appkit::SessionBehavior
  extend Appkit::SessionBehavior::ClassMethods
end
```

`test/types/` checks these declarations as a host would: `host.rbs` holds them, and `host_probe.rb` calls appkit's class methods and configuration.

Types for what the host app owns, such as `User`, `Session` and `Current`, are `untyped`. Where Steep cannot type a Rails macro or a host constant, the line carries a `# steep:ignore` marker with its reason on the line above.

## Continuous Integration

This repo's own `.github/workflows/ci.yml` tests the engine against `test/dummy` (`bundle exec rake test`), lints with RuboCop, checks `sig/` and runs Steep, and scans for security issues with Brakeman/bundler-audit.

Consuming apps get CI via `.github/workflows/rails-ci.yml`, a reusable `workflow_call` workflow with `scan_ruby`, `scan_js`, `lint`, `test`, and `system-test` jobs. Each app's own CI becomes a thin ~6-line caller (see `lib/generators/appkit/install/templates/github/workflows/ci.yml.tt`, copied in by `bin/rails generate appkit:install`). The `@<major>` is the moving major tag, the bare major number of the appkit release the app pinned (for example `@3`). The release workflow moves it to the newest `<major>.x.y`, so an app gets workflow fixes without a breaking change. Replace `<major>` with that number:

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]
jobs:
  ci:
    uses: eirvandelden/appkit/.github/workflows/rails-ci.yml@<major>
    with:
      run_system_tests: true
```

### Dependabot auto-merge

`.github/workflows/dependabot-automerge.yml` is a reusable workflow that enables auto-merge on a Dependabot pull request when every updated dependency is a patch or minor update. A major update, a git-SHA bump or a pull request from a fork stays open. The caller owns the trigger and the token permissions, so `bin/rails generate appkit:install` copies this thin caller (`templates/github/workflows/dependabot-automerge.yml.tt`). `<major>` is the moving major tag, as for `rails-ci.yml`. An app that already ran the generator adds the file by hand, because re-running the generator in an app with a `sessions` table also creates an `align_sessions_for_appkit` migration:

```yaml
name: Dependabot auto-merge
on:
  pull_request_target:
    branches: [main]
    types: [opened, reopened, synchronize]
permissions:
  contents: write
  pull-requests: write
jobs:
  automerge:
    uses: eirvandelden/appkit/.github/workflows/dependabot-automerge.yml@<major>
    with:
      merge_method: merge
```

`merge_method` is `merge`, `squash` or `rebase` and defaults to `merge`. The repository needs "Allow auto-merge" enabled and branch protection with required status checks on `main`; without required checks the pull request merges at once.

**Limit:** the workflow enables auto-merge with the `GITHUB_TOKEN`, so GitHub merges as `github-actions[bot]`. GitHub starts no workflow run for an event that `GITHUB_TOKEN` causes. An auto-merged update therefore starts no `push` run on `main`: not the app's `ci.yml` `push` run, and not any build or deploy that a `push` to `main` triggers. Run such a build or deploy another way, for example on a schedule or by hand.

Cross-repo reusable workflows require this repo to stay **public** — a private repo would need each consuming app's Settings → Actions → Access to explicitly allow `eirvandelden/appkit`, plus credentials for `bundle install` to fetch the git-sourced gem.

## Third-party notices

Some of appkit's auth code is adapted from Basecamp's [Writebook](https://github.com/basecamp/writebook) (MIT license). See `THIRD_PARTY_NOTICES.md` for details.
