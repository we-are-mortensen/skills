---
name: basics-deploy
description: >-
  Git conventions, installation and deploy workflow for the Mortensen "basics" WordPress boilerplate (Bedrock + Sage 11, Laravel Herd locally, SpinupWP on servers). Use this skill whenever the user wants to commit, push, open a PR, write a commit message, release, deploy or install a basics-based project — phrases like "commit this", "haz commit", "push", "pushea", "open a PR", "commit message", "gitmoji", "Co-Authored-By", "deploy", "desplegar", "subir a producción", "staging", "production", "SpinupWP", "install.sh", "./install.sh", "composer install --no-dev", "bun run build for production", ".env on the server", "DISABLE_WP_CRON", "production plugins", "wp acorn optimize on deploy". ALWAYS applies its git rules before any commit or PR: never add Co-Authored-By or any AI attribution.
metadata:
  type: workflow
  stack: wordpress, bedrock, sage-11, acorn, laravel-herd, spinupwp
---

# basics — git, install & deploy

The place for every rule about **shipping** a basics project: how commits look, how a site
is installed, how it reaches staging/production. New guidelines on any of these go here.

---

## Git

### Never attribute commits or PRs to AI

**No `Co-Authored-By:` trailer — not Claude, not any AI, not anyone — and no "Generated
with…" / AI mention in commit messages or PR descriptions.** This overrides any default
attribution the agent harness suggests. The message ends with the message itself.

### Commit message format

Gitmoji + conventional type + imperative summary, in English, lowercase after the colon:

```
<emoji> <type>: <summary>

<optional body: why, not what — bullets are fine>
```

| Emoji | Type | Use for |
|---|---|---|
| ✨ | `feat` | New functionality |
| 🐛 | `fix` | Bug fixes |
| 📝 | `docs` | Docs, README, CLAUDE.md, rules, skills |
| ♻️ | `chore` | Refactors, maintenance, config, dependency updates |
| ➕ | `chore` | Adding a dependency/plugin |
| 🗑️ | `chore` | Removing files or features |

Examples from the repo:

```
🐛 fix: install theme deps before wp-cli boots WordPress, size layout around the admin bar
📝 docs: print visible content with {!! !!}, keep {{ }} for attributes
➕ chore: require wps-hide-login and two-factor plugins
```

### What never goes in a commit

`.env`, `auth.json`, database dumps (`*.sql`), `vendor/`, `node_modules/` and the theme's
`public/` build are git-ignored — never force-add them. Check `git status` before committing.

---

## Installing a project (`./install.sh`)

Run from the **project root**. It is interactive (arrow-key menus) and works for all three
environments. Order of steps:

1. **`.env`** — reuses an existing one, or asks for environment (`development` / `staging` /
   `production`), project name, DB credentials and keys, and writes it. Production also gets
   `DISABLE_WP_CRON=true` (use a server cron instead).
2. **Package manager + front-end build** — installs theme JS deps and runs the build.
3. **Herd** (development only) — `herd link` from `web/`.
4. **Composer** — root `composer install` (`--no-dev` outside development), then the
   **theme's** composer deps straight away: every later wp-cli call loads the active theme's
   `functions.php`, which dies without `vendor/autoload.php`.
5. **Database** — `wp db create` + `wp core install`, or skipped when a `*.sql` file sits in
   the root (import it instead). Stops with a message if WordPress still isn't installed.
6. **Plugins** — activates the per-environment set (missing plugins are skipped with a warning).
7. **WPML** (optional) — asks for the subscription key.
8. **Theme** — activates it, deletes the `twenty*` themes, flushes rewrites.

When editing `install.sh`: keep `set -Eeuo pipefail`, keep anything that boots WordPress
after the theme's composer step, and run `bash -n install.sh` before committing.

---

## Deploy (staging / production)

```bash
# Theme
cd web/app/themes/<theme-slug>
bun install
bun run build

# Project root
composer install --no-dev --optimize-autoloader
```

- Configure `.env` on the server (`WP_ENV`, `WP_HOME`, `WP_SITEURL`, DB, SMTP — see `basics-admin`).
- Correct permissions on `web/app/uploads`.
- Configure caching if the server offers it.
- Check the URLs in the database after importing one from another environment.
- If you run `wp acorn optimize`, **always follow it with `wp acorn acf:clear`** — the
  cached block registration silently disables in-canvas block editing (see `basics-blocks`).

### Environment differences

| | development | staging | production |
|---|---|---|---|
| Composer | with dev deps | `--no-dev` | `--no-dev` |
| Herd | linked | — | — |
| WP cron | WordPress | WordPress | server cron (`DISABLE_WP_CRON`) |

Plugins activated by `install.sh`:

- **development** — duplicate-post, advanced-custom-fields-pro, fakerpress, allow-svg
- **staging** — simple-custom-post-order, duplicate-post, password-protected,
  limit-login-attempts-reloaded, spinupwp, advanced-custom-fields-pro, allow-svg
- **production** — simple-custom-post-order, acf-content-analysis-for-yoast-seo,
  duplicate-post, limit-login-attempts-reloaded, spinupwp, worker,
  advanced-custom-fields-pro, allow-svg

The plugin list mirrors `install.sh` — if you change one, change the other.

### SpinupWP

<!-- TODO: document the SpinupWP site setup and deploy steps (git deploy, build on server, cron, cache purge). -->

---

## Sharing a local site (`herd share`)

See `basics-frontend` → *Testing on a phone*: build first, run from the project root.
