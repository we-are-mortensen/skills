---
name: basics-admin
description: >-
  Workflow for WordPress admin tweaks, hooks, view composers, REST API endpoints, WP-CLI commands and SMTP/email in the Mortensen "basics" boilerplate (Bedrock + Sage 11 + Acorn + roots/acorn-mail). Use this skill whenever the user wants to add or modify admin behavior outside of blocks/CPTs/ACF — phrases like "WordpressAdminTweaks", "admin tweak", "hide ACF menu", "dashboard cleanup", "developer-only feature", "register nav menu", "register_nav_menus", "block category", "WebP auto-conversion", "Imagick", "admin bar environment tag", "DEV STAGING badge", "upload from URL", "View Composer", "Roots\\Acorn\\View\\Composer", "where does this data come from in the view", "global data for all views", "site name composer", "REST API endpoint", "register_rest_route", "wp-json", "custom REST namespace", "WP-CLI command", "wp acorn command", "App\\Console\\Console class", "$this->log $this->success $this->error", "wp_footer global JS object". Also use when the user wants to configure email — phrases like "SMTP", "MAIL_HOST", "Mailpit", "Herd email", "phpmailer_init", "acorn-mail", "wp acorn mail:test", "wp acorn mail:config", "production SMTP credentials", "test sending email". Reminder: data logic belongs in View Composers, NEVER in @php blocks inside Blade views.
metadata:
  type: workflow
  stack: wordpress, bedrock, sage-11, acorn, acorn-mail
---

# basics-admin — Admin, hooks, view composers, REST, WP-CLI, SMTP

This skill covers the cross-cutting infrastructure that doesn't fit blocks/CPTs/ACF: admin UX tweaks, WP hooks, View Composers (the data layer for Blade), the REST API, custom WP-CLI commands, and SMTP/email configuration.

---

## WordpressAdminTweaks

Located at `app/Base/WordpressAdminTweaks.php`, auto-instantiated. Provides:

- **Body classes** — adds custom class
- **Nav menus** — registers menu locations like `top_navigation`, `primary_navigation`, `legal_navigation`
- **Block categories** — registers custom Gutenberg block categories (see also `basics-blocks`)
- **Gutenberg fullscreen** — disabled by default
- **WebP auto-conversion** — converts PNG/JPG to WebP on upload via Imagick. Encoding options: quality 95, `webp:lossless=false`, `webp:method=6`.
- **Admin cleanup** — hides ACF, comments, plugins, tools, update notices, theme selection, dashboard widgets for non-developer users
- **Developer detection** — checks the current user's login against a hardcoded developer username for developer-only features

---

## Hooks (`app/hooks.php`)

- **Excerpt filter** — removes default excerpt trimming
- **Admin bar environment tags** — shows "DEV" or "STAGING" badges
- **Global styles removal** — removes WordPress inline global styles
- **Upload from URL** — AJAX handler for media upload via URL (multi-URL support with progress)
- **Admin scripts** — enqueues `admin.js` with upload-from-URL localization

---

## Setup (`app/setup.php`)

- **JS variable injection** — `window.<theme-slug>` global object in `wp_footer` (text-domain-named)
- **Editor styles** — injects `app.css` and then `editor.css` into the block editor canvas (previews need the real front-end styles; see the `basics-blocks` skill)
- **Editor scripts** — injects `editor.js` with proper dependencies
- **Generated theme.json** — redirects `theme.json` to the Vite-generated version
- **Theme supports** — `title-tag`, `post-thumbnails`, `responsive-embeds`, HTML5, `customize-selective-refresh-widgets`
- **Disabled** — `block-templates` (FSE), `core-block-patterns`

---

## View Composers — the data layer for Blade

Composers in `app/View/Composers/` extend `Roots\Acorn\View\Composer`. **This is where data logic belongs — NEVER inside `@php` blocks in Blade views.**

```php
<?php

namespace App\View\Composers;

use Roots\Acorn\View\Composer;

class App extends Composer
{
    protected static $views = ['*']; // Applied to all views

    public function siteName(): string
    {
        return get_bloginfo('name', 'display');
    }
}
```

- `$views = ['*']` — matches all views (use for global data)
- `$views = ['single', 'single-*']` — matches specific views
- Public methods become `$camelCase` variables in the matched views automatically (e.g., `siteName()` → `$siteName`)

### When to create a composer

- Data is needed in a view → composer
- Data is global → `App.php` with `$views = ['*']`
- Data is view-specific → per-view composer (e.g., `Post.php` for `single`)
- Block-scoped data transformation → use `modifyFields()` in the block class instead

---

## WordPress REST API

Use the WordPress REST API for frontend-to-backend communication (not legacy admin-ajax).

```javascript
// GET request
const response = await fetch('/wp-json/wp/v2/posts');
const posts = await response.json();

// Custom endpoint
const response = await fetch('/wp-json/mynamespace/v1/custom-endpoint');

// POST with nonce
const response = await fetch('/wp-json/mynamespace/v1/endpoint', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    'X-WP-Nonce': wpApiSettings.nonce
  },
  body: JSON.stringify({ data: 'value' })
});
```

Register custom endpoints in `app/setup.php` or a Service Provider:

```php
add_action('rest_api_init', function () {
    register_rest_route('mynamespace/v1', '/endpoint', [
        'methods' => 'GET',
        'callback' => function () {
            return ['success' => true, 'data' => 'value'];
        },
        'permission_callback' => '__return_true'
    ]);
});
```

---

## WP-CLI commands

Commands in `app/Console/` extend `App\Console\Console` and are **auto-registered**.

```php
<?php

namespace App\Console;

class YourCommand extends Console
{
    protected function getCommandName()
    {
        return 'your-command';
    }

    public function handle($args, $assoc_args)
    {
        $this->log("Starting...");
        // Command logic
        $this->success("Done!");
    }
}
```

Helper methods: `$this->log($msg)`, `$this->error($msg, $exit)`, `$this->success($msg)`.

Usage: `wp your-command`

---

## Email / SMTP (`roots/acorn-mail`)

SMTP is handled by `roots/acorn-mail`, which wires WordPress email through Acorn's Laravel-style mail configuration via the `phpmailer_init` hook.

### Configuration (`.env`)

```env
MAIL_HOST=
MAIL_PORT=
MAIL_USERNAME=
MAIL_PASSWORD=
MAIL_ENCRYPTION=tls        # tls (default) or ssl; leave empty for local tools
MAIL_FROM_ADDRESS=         # defaults to noreply@{site-domain}
MAIL_FROM_NAME=            # defaults to WordPress site title
```

**Local development (Mailpit — Laravel Herd default):**

```env
MAIL_HOST=127.0.0.1
MAIL_PORT=1025
# No username/password needed — host + port are enough in non-production
```

### When SMTP activates

- **Non-production**: `MAIL_HOST` + `MAIL_PORT` are sufficient
- **Production**: all four required — `MAIL_HOST`, `MAIL_PORT`, `MAIL_USERNAME`, `MAIL_PASSWORD`

### Commands

```bash
wp acorn mail:config                                       # Publish config/mail.php
wp acorn mail:config --force                               # Overwrite existing config

wp acorn mail:test                                         # Send to WP admin email
wp acorn mail:test --to=you@example.com                    # Custom recipient
wp acorn mail:test --subject="Deploy Test" --body="OK"     # Custom subject and body
```

`mail:test` verifies SMTP is configured, displays the full config (password masked), sends a test email, and reports success or failure with SMTP debug output on error.
