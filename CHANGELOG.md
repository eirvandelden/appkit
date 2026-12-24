# Changelog

**Note:** appkit follows semver. Each release has a section here, newest first, headed `## X.Y.Z - YYYY-MM-DD`, and a git tag `X.Y.Z`. Pin `tag: "X.Y.Z"` in your Gemfile. A release workflow writes the sections from the fragments in `changelog.d/`. Do not edit them by hand.

## 7.0.2 - 2026-12-24

### Changed
- The release tooling in `script/semver/` refuses to run outside GitHub Actions and stops a release whose version file lost its version line.
- A malformed fragment fails the PR check with its path, not a stack trace.

## 7.0.1 - 2026-12-21

### Fixed
- appkit's own `bundle exec rake steep` check passes again. Newer signatures (`rbs` 4.3 and the `solid_cache` types in `ruby/gem_rbs_collection`) made two `# steep:ignore` comments redundant, so they are gone, and appkit's development `Gemfile` requires `steep ~> 2.2`. Apps need no change.

## 7.0.0 - 2026-12-02

### Added
- Semantic versions with automatic releases. Each merge to `main` gets a git tag `X.Y.Z` (no `v` prefix) and a GitHub Release, and a moving major tag such as `3` follows the newest release of that major. A PR declares its level in `changelog.d/<branch-slug>.md`, and a CI check fails a PR whose diff touches the public surface with a level below the detected floor.
- `CHANGELOG.md` has one section per version. The history gets retro versions from `0.1.0`.
- A reusable `dependabot-automerge.yml` workflow that enables auto-merge on a Dependabot pull request when every updated dependency is a patch or minor update. Major updates, git-SHA bumps and pull requests from forks stay open. The optional `merge_method` input (`merge`, `squash` or `rebase`, default `merge`) sets how it merges. `bin/rails generate appkit:install` copies a thin caller to `.github/workflows/dependabot-automerge.yml`. An app that already installed appkit opts in by adding that caller by hand, as the README's "Dependabot auto-merge" section describes.

### Changed
- `Appkit::VERSION` is the plain released version, such as `3.1.0`. It no longer ends in `.pre.git.<sha>`, and `Appkit::BASE_VERSION` is gone. `Appkit::Revision` and the service worker cache name still follow the commit when a host uses a git source.
- `bin/rails generate appkit:install` writes a CI caller that calls `rails-ci.yml` at the major tag of the installed appkit, not at `@main`.

### Upgrading
1. Pin a release in your `Gemfile`: `gem "appkit", github: "eirvandelden/appkit", tag: "X.Y.Z"`. Take the version from the newest GitHub Release. A pin on a git SHA still works.
2. Run `bundle update appkit`.
3. Change the `uses:` line of `.github/workflows/ci.yml` to `eirvandelden/appkit/.github/workflows/rails-ci.yml@<major>`, where `<major>` is the major number of the release you pinned, such as `3`.
4. Replace any code that reads `Appkit::BASE_VERSION` with `Appkit::VERSION`.

## 6.0.0 - 2026-11-13

### Added
- `Appkit::Menu`, `Appkit::Menu::Hub`, `Appkit::Menu::Page` and `Appkit::Menu::Link`: one menu map that places a request in a hub and a page, carries the origin in a `from` query parameter, and gives the back link and the exit path. A hub can sit under a parent hub (`parent:`): it has no rail item, and the rail marks the parent while it is current. A page can be a submit page (`verb: :delete`, for example sign-out): its tile and hub-column item send that request, and search leaves it out. A list origin (`from=<hub>.<page>`, written by `Menu#carry_list` and parsed by `Appkit::Menu::Origin`) brings a record back to the list it was opened from. `Appkit::MenuHelper#menu_entry_to` renders a tile or hub-column entry as a link, with `data-turbo-method` for a submit page.

### Changed
- The `appkit/shared/nav` partial now renders a rail of task hubs and a hub column for the current hub, from an `Appkit::Menu` map. It has no account menu: the host builds an account hub from pages, with a sign-out submit page. It no longer renders the app-name heading, the home link, the yielded list items or the Voorkeuren link. The `appkit.navigation.home` locale key is gone; `appkit.navigation.rail` and `appkit.navigation.hub_column` are new.

### Upgrading
1. Build an `Appkit::Menu` per request from your own map of hubs and pages: `Appkit::Menu.new(hubs:, controller_path: controller_path, params: request.parameters)`. Each `Appkit::Menu::Hub` takes a `landing:` hash (a controller path plus params) and its `pages:`; a hub may hold only one page per controller. Give a hub that has no rail item of its own `parent: <key of a rail hub>`: it still gets its hub column, and the rail marks its parent while it is current. A parent must be a rail hub in the map, or `Appkit::Menu.new` raises `ArgumentError`. Expose the menu to views, for example with `helper_method :menu`.
2. Render the nav with `render layout: "appkit/shared/nav", locals: { menu: menu } do … end`, as the only content of `<body> > <header>`; mvpa.css lays out the shell from that header. The block renders at the top of the rail: put the search button there. Put the Voorkeuren page and a sign-out submit page in an account hub of your own, for example a 👤 rail hub with the pages `Appkit::Menu::Page.new(key: :preferences, label: t("appkit.navigation.preferences"), path: edit_preferences_path, controllers: [ "appkit/preferences" ])` and, last, `Appkit::Menu::Page.new(key: :sign_out, label: t("appkit.navigation.logout"), path: session_path, controllers: [], verb: :delete)`.
3. On each hub's landing page, link every tile with `menu_entry_to menu.tile_path(page), page do … end`, so a submit page's tile sends its request. That href carries the hub as the origin in a `from` query parameter. Link a list's records with `menu.carry_list(path)`, so a record returns to the list it was opened from. Within the flow, pass the origin on with `menu.carry(path)` in links, `menu.origin_params` in `button_to` params and `hidden_field_tag :from, menu.origin_key` in forms. Render `menu.back(fallback)` as the title-bar back link, as the first item of `main > header nav`: it returns an `Appkit::Menu::Link` or `nil`, and the host writes the label, for example `link_to "‹ #{back.label}", back.path`. Redirect to `menu.exit_path(fallback)` after a delete.
4. If your app already passes `account:` to `Appkit::Menu.new`, remove it, and turn each account link into a page of a rail hub of your own, as in the step that builds the account hub.
5. Replace every `rail: false` on an `Appkit::Menu::Hub` with `parent: <key of the rail hub that should light up>`.
6. Add the sign-out submit page last to that account hub, as in the step that builds the account hub.
7. Render landing tiles with `menu_entry_to menu.tile_path(page), page do … end` instead of `link_to`, as in the step that links every tile on a landing page.
8. Drop `user_name:` from the `appkit/shared/nav` locals, and delete every `render "appkit/shared/account_menu"`: the partial is gone.
9. Load Turbo on every page that renders the nav: pin it with `pin "@hotwired/turbo-rails", to: "turbo.min.js"` in `config/importmap.rb`, import it with `import "@hotwired/turbo-rails"` in `app/javascript/application.js`, and render `<%= javascript_importmap_tags %>` in the layout. Also render `<%= csrf_meta_tags %>` in the layout `<head>`: Turbo sends that token with a submit page's request, and without it sign-out fails with `ActionController::InvalidAuthenticityToken`. Without Turbo, a submit page's link sends GET and fails.

## 5.0.2 - 2026-11-10

### Changed
- The reusable `rails-ci.yml` `scan_ruby` job now runs on `ubuntu-latest` instead of `ubuntu-slim`, where `bin/brakeman` failed with `OpenSSL is not available`. Apps need not act.

## 5.0.1 - 2026-11-07

### Changed
- The reusable `rails-ci.yml` `scan_js` and `lint` jobs now run on `ubuntu-latest` instead of `ubuntu-slim`, whose libcrypto lacks `OPENSSL_3.4.0` and could not load `openssl` 4.0.2. Both jobs failed at boot before this change. Apps need not act.

## 5.0.0 - 2026-11-06

### Added
- `Appkit::Menu`, `Appkit::Menu::Hub`, `Appkit::Menu::Page` and `Appkit::Menu::Link`: one menu map that places a request in a hub and a page, carries the origin hub in a `from` query parameter, and gives the back link and the exit path. Plus the `appkit/shared/account_menu` partial.

### Changed
- The `appkit/shared/nav` partial now renders a rail of task hubs and a hub column for the current hub, from an `Appkit::Menu` map, with an account menu under the user's name. It no longer renders the app-name heading, the home link, the yielded list items or the Voorkeuren link. The `appkit.navigation.home` locale key is gone; `appkit.navigation.rail` and `appkit.navigation.hub_column` are new.

### Upgrading
1. Build an `Appkit::Menu` per request from your own map of hubs, pages and account links: `Appkit::Menu.new(hubs:, account:, controller_path: controller_path, params: request.parameters)`. Each `Appkit::Menu::Hub` takes a `landing:` hash (a controller path plus params) and its `pages:`; a hub may hold only one page per controller. Give a hub that the account menu links to, and not the rail, `rail: false`: it stays out of the rail, but still gets its hub column and highlighting. Expose the menu to views, for example with `helper_method :menu`.
2. Render the nav with `render layout: "appkit/shared/nav", locals: { menu: menu, user_name: user_name } do … end`, as the only content of `<body> > <header>`; mvpa.css lays out the shell from that header. `user_name` is the user's display name, which the account menu shows, for example `Current.user.name`; appkit needs no `name` attribute on `User`. The block renders at the top of the rail: put the search button there. Move the Voorkeuren link into the `account:` links as `Appkit::Menu::Link.new(label: t("appkit.navigation.preferences"), path: edit_preferences_path)`. The partial appends the logout button.
3. On each hub's landing page, link every tile with `menu.tile_path(page)`, for example `link_to page.label, menu.tile_path(page)`. That href carries the hub as the origin in a `from` query parameter. Within the flow, pass the origin on with `menu.carry(path)` in links, `menu.origin_params` in `button_to` params and `hidden_field_tag :from, menu.origin_key` in forms. Render `menu.back(fallback)` as the title-bar back link, as the first item of `main > header nav`: it returns an `Appkit::Menu::Link` or `nil`, and the host writes the label, for example `link_to "‹ #{back.label}", back.path`. Redirect to `menu.exit_path(fallback)` after a delete. To show the account menu in a title bar, render `render "appkit/shared/account_menu", menu: menu, user_name: user_name, avatar: true` inside that `<nav>`.
4. Stop relying on the old home link, the app-name heading and the yielded `<li>` items: the nav no longer renders them. Use the `appkit.navigation.home` key no more; it is removed.
5. Move `mvpa-css` in your `Gemfile` to a commit whose CHANGELOG names the rail and hub column. Before that, the new nav renders as plain lists, and a page with a hub column lays out differently from a page with only the rail.

## 4.0.1 - 2026-11-06

### Changed
- Upgrade RuboCop and Ruby so CI lint goes green

## 4.0.0 - 2026-11-03

### Added
- A host app without the `mvpa-css` co-gem now fails at boot with `Appkit::MissingCoGem`, which names the `Gemfile` line to add. Appkit requires mvpa-css itself, so it loads before `Appkit::Engine` whatever the `Gemfile` order or `require:` option.

### Changed
- The `login` layout now renders its flashes as a direct child of `<body>`, above `<main>`. mvpa-css treats `main` as a size container, so flashes inside it scrolled with the content on Safari before 18.4.

### Upgrading
1. Add `gem "mvpa-css", github: "eirvandelden/mvpa.css"` to the app's `Gemfile` and run `bundle install`. Without it the app no longer boots.
2. If the app overrides `app/views/layouts/login.html.erb`, move `<%= render "appkit/shared/flashes" %>` out of `<main>` to a direct child of `<body>`, above `<main>`.

## 3.1.1 - 2026-10-26

### Changed
- Drop the obsolete Brakeman ignore entry

## 3.1.0 - 2026-10-20

### Added
- Type signatures: appkit ships RBS in `sig/`, generated from inline `#:` comments with `rbs-inline`, and checks its own code with Steep. A type-checking app can drop its appkit stub or `@type const` workaround; a hand-written appkit stub left in place makes Steep report duplicate declarations.

## 3.0.3 - 2026-10-20

### Changed
- Finish the untracked-lockfile follow-ups in CI and lefthook

## 3.0.2 - 2026-10-19

### Changed
- The reusable `rails-ci.yml` test job now runs `npm ci` when the calling app has a `package-lock.json`. Apps without that file are unaffected.

## 3.0.1 - 2026-10-16

### Changed
- Add a Dependabot config

## 3.0.0 - 2026-10-16

### Added
- Session-based authentication: login/logout, session cookie, configurable `email_attribute`/`user_scope` (Task 1).
- FirstRun bootstrap, session transfer + QR magic-link handoff, `VersionHeaders`, `Authorization`, static error pages via the install generator, and `Authenticatable#deactivate!` (Task 1b). Portions adapted from Basecamp's Writebook (MIT) — see `THIRD_PARTY_NOTICES.md`.
- Theme/preferences: `UserTheming` concern (`color_scheme`/`light_theme`/`dark_theme` enums), `ThemeHelper`, Stimulus `theme_controller.js`, `PreferencesController`/view with an optional `config.timezone_attribute` gate, a reusable `_flashes` partial, and `en`/`nl`/`it` locale files covering sessions/first_run/preferences (Task 3).

### Fixed
- `app_name` accepts a string or a callable, as the README shows, instead of crashing the sign-in page, first-run page, nav, login page title and PWA manifest with `NoMethodError`. A blank or unset name falls back to the host application module name, and a top-level `app_name` locale key gives a translated name per locale. The PWA manifest now follows the request locale. To do that, the manifest and the service worker now inherit the host's `ApplicationController`, so every host `before_action` runs on them, including a Rails 8 host's `allow_browser versions: :modern`. Both endpoints now send `Cache-Control: max-age=0, private, must-revalidate` instead of `no-cache`, so a CDN or proxy no longer caches them.
- The service worker cache name now changes with every appkit commit, also in hosts whose Docker build deletes the gem's `.git` directory.
- Following the README or running `bin/rails generate appkit:install` no longer leaves engine pages raising `NoMethodError` for `allow_unauthenticated_access`: the generator adds `include Appkit::Authentication` to `ApplicationController`.

### Upgrading
1. Check that no `before_action` in your `ApplicationController` redirects or blocks `GET /manifest` or `GET /service-worker`; both now inherit it.
2. If your `ApplicationController` does not include `Appkit::Authentication`, add `include Appkit::Authentication` to it by hand. Do not re-run `bin/rails generate appkit:install` for this: in an app that has a `sessions` table, it also creates an `align_sessions_for_appkit` migration.

## 2.0.0 - 2026-10-13

### Changed
- appkit now requires Rails 8.1: the gemspec floors are railties `~> 8.1`, turbo-rails `~> 2.0`, importmap-rails `~> 2.2`, web-push `~> 3.1`, rqrcode `~> 3.2` and okcomputer `~> 1.20`, so apps on Rails 8.0 can no longer install appkit.
- The reusable `rails-ci.yml` workflow now uses `actions/checkout@v7`, `actions/cache@v6` and `actions/setup-node@v7`. Checkout v7 refuses to check out a fork's pull request under `pull_request_target` or `workflow_run`, so an app that calls `rails-ci.yml` from one of those triggers fails on fork pull requests.

### Upgrading
1. Upgrade the app to Rails 8.1 before you move its appkit pin to this SHA. Bundler does not resolve appkit next to Rails 8.0.
2. If the app calls `rails-ci.yml` from a `pull_request_target` or `workflow_run` trigger, move that call to `pull_request`. Otherwise checkout v7 fails on fork pull requests.

## 1.2.5 - 2026-10-13

### Changed
- appkit gets an AGENTS.md with upgrade instructions

## 1.2.4 - 2026-10-13

### Fixed
- `app_name` accepts a string or a callable, as the README shows, instead of crashing the sign-in page, first-run page, nav, login page title and PWA manifest with `NoMethodError`. A blank or unset name falls back to the host application module name, and a top-level `app_name` locale key gives a translated name per locale. The PWA manifest now follows the request locale. To do that, the manifest and the service worker now inherit the host's `ApplicationController`, so every host `before_action` runs on them, including a Rails 8 host's `allow_browser versions: :modern`; check that none of them redirects or blocks these two endpoints. Both endpoints now send `Cache-Control: max-age=0, private, must-revalidate` instead of `no-cache`, so a CDN or proxy no longer caches them.

## 1.2.3 - 2026-10-05

### Changed
- Remove the cspell spell checker

## 1.2.2 - 2026-09-30

### Changed
- Bump Rails to 8.1.4

## 1.2.1 - 2026-09-04

### Changed
- Inherit the shared rubocop rules

## 1.2.0 - 2026-09-04

### Changed
- Bump mvpa-css to latest main

## 1.1.2 - 2026-07-20

### Changed
- fix: default --color-accent to magenta

## 1.1.1 - 2026-07-19

### Changed
- fix: login layout never loaded JavaScript at all

## 1.1.0 - 2026-07-19

### Changed
- feat: add session-expiry sweep job

## 1.0.0 - 2026-07-19

### Changed
- fix: move auto_submit_controller into appkit/ namespace, pin it

## 0.1.1 - 2026-07-19

### Changed
- fix: correct i18n key for preferences update success flash

## 0.1.0 - 2026-07-18

### Added
- Engine skeleton and dummy-app test harness (Task 0). No auth/PWA/theme features yet.
- Session-based authentication: login/logout, session cookie, configurable
  `email_attribute`/`user_scope` (Task 1).
- FirstRun bootstrap, session transfer + QR magic-link handoff,
  `VersionHeaders`, `Authorization`, static error pages via the install
  generator, and `Authenticatable#deactivate!` (Task 1b). Portions adapted
  from Basecamp's Writebook (MIT) — see `THIRD_PARTY_NOTICES.md`.
- Theme/preferences: `UserTheming` concern (`color_scheme`/`light_theme`/
  `dark_theme` enums), `ThemeHelper`, Stimulus `theme_controller.js`,
  `PreferencesController`/view with an optional `config.timezone_attribute`
  gate, a reusable `_flashes` partial, and `en`/`nl`/`it` locale files
  covering sessions/first_run/preferences (Task 3).
