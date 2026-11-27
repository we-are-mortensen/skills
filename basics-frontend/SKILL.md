---
name: basics-frontend
description: >-
  Workflow for frontend work in the Mortensen "basics" WordPress boilerplate — Tailwind CSS v4 (CSS-only config), Vite 6, vanilla ES6+ JavaScript, Blade atomic components, menu walkers, and Alpine.js. Use this skill whenever the user wants to work with styles, JS architecture, Vite entry points, Blade components, or menu walkers in a basics-based theme — phrases like "Tailwind v4", "no tailwind.config.js", "@theme @utility @custom-variant", "hocus variant", "group-hocus", "container-fluid", "grid-standard", "@source directive", "Vite entry point", "vite.config.js entries", "laravel-vite-plugin input", "@vite directive", "app.css", "app.js", "editor.css", "admin.css", "debug.js", "responsive picture component", "x-atom.picture", "atomic Blade components", "atom molecule organism", "@props $attributes->merge", "menu walker", "Walker_Nav_Menu", "PrimaryNavWalker", "MobileNavWalker", "FooterNavWalker", "build_html_atts (not build_atts)", "Alpine x-data x-collapse", "x-click.outside", "no jQuery", "dynamic component loading with await import". For Gutenberg block-specific JavaScript (`resources/js/blocks/*.js` + `@pushOnce`), defer to the `basics-blocks` skill. For data logic in Blade views, defer to the `basics-admin` skill (View Composers).
metadata:
  type: workflow
  stack: tailwind-v4, vite-6, bun, blade, alpine
---

# basics-frontend — Tailwind, Vite, JS, Blade components, walkers

Frontend stack: **Tailwind CSS v4** (config in CSS, no `tailwind.config.js`), **Vite 6** with `laravel-vite-plugin` + `@roots/vite-plugin`, **Bun** as package manager, **vanilla ES6+** JS (no jQuery), Blade atomic components, optional **Alpine.js** for interactivity.

**Out of scope**: block-specific JS lives in `resources/js/blocks/` and uses `@pushOnce` — see `basics-blocks`. Data logic for views belongs in View Composers — see `basics-admin`.

---

## Tailwind CSS v4

- **No config file** — configuration lives in CSS via `@theme`, `@utility`, `@custom-variant`
- `@source` directives scan views and PHP for class detection
- Arbitrary values: `tracking-[-0.02em]`, `[clip-path:polygon(...)]`
- Group variants: `group/header`, `group-[.is-light]/header:bg-white`
- State variants: `[&.is-light]:text-white`
- Custom variants defined in `app.css`:
  - `hocus` — applies on hover AND focus: `hocus:bg-blue-500`
  - `group-hocus` — group hover/focus variant: `group-hocus:text-white`
- Class conflicts resolve by CSS source order — avoid mixing static and dynamic class names that clash

### `app.css` structure

```css
@import 'tailwindcss';
@source "../views/";
@source "../../app/";

@theme {
  --breakpoint-3xl: 100rem;
}

@utility container { @apply px-4 mx-auto md:px-8 2xl:px-16; }
@utility grid-standard { @apply grid grid-cols-8 gap-2 md:grid-cols-12 md:gap-4 lg:gap-6 xl:gap-8; }
@utility container-fluid { /* full-width with responsive padding */ }
@utility no-scrollbar { /* hides scrollbar */ }

@custom-variant hocus (&:hover, &:focus);
@custom-variant group-hocus (.group:hover &, .group:focus &);

/* common/ ships in the main bundle → import all-pages styles here.
   components/ and blocks/ styles must NEVER be imported here —
   push them per view with @pushOnce('styles', 'id') + @vite. */
@import './common/global';
/* Uncomment as needed:
/* @import "./common/fonts"; */
/* @import "./common/pages"; */
/* @import "./common/text"; */
```

CSS modules go in:
- `resources/css/common/` — global, all-pages styles → **imported** in `app.css`
- `resources/css/components/` — per-component styles → **pushed** via `@pushOnce('styles', 'id')`, never imported in `app.css`
- `resources/css/blocks/` — per-block styles → **pushed** via `@pushOnce('styles', 'id')`, never imported in `app.css`

See **Asset loading (`@pushOnce`)** below.

### Header height & WP admin bar (`common/global.css`)

Logged-in users see the WP admin bar, which pushes `<html>` down (32px, 46px at ≤782px;
below 600px it scrolls away with the page). Never hardcode `32px` — use the variables:

- `--header-height` — set by `app.js` from the `<header>`'s height
- `--admin-bar-height` — space the bar takes (0 when there's no bar)
- `--admin-bar-offset` — where sticky/fixed elements start (0 once the bar scrolls away)

`.admin-bar header.top-0` already gets `top: var(--admin-bar-offset)`, and
`.min-h-custom-screen` is `100vh` minus header and admin bar. For any other sticky/fixed
element use `top: var(--admin-bar-offset)`; for full-screen heights subtract `--admin-bar-height`.

---

## Vite

Configured in `vite.config.js` at the theme root. Entry points are listed in the `laravel()` plugin's `input` array.

```javascript
import { defineConfig } from 'vite';
import tailwindcss from '@tailwindcss/vite';
import laravel from 'laravel-vite-plugin';
import { wordpressPlugin, wordpressThemeJson } from '@roots/vite-plugin';
import { globSync } from 'fs';
import path from 'path';

const themeName = path.basename(process.cwd());

export default defineConfig({
  base: `/app/themes/${themeName}/public/build/`,
  plugins: [
    tailwindcss(),
    laravel({
      input: [
        'resources/css/app.css',
        'resources/js/app.js',
        'resources/css/editor.css',
        'resources/js/editor.js',
        ...globSync('resources/css/components/*.css'),
        ...globSync('resources/css/blocks/*.css'),
        ...globSync('resources/js/components/*.js'),
        ...globSync('resources/js/blocks/*.js'),
      ],
      refresh: true,
      assets: ['resources/images/**', 'resources/fonts/**'],
    }),
    wordpressPlugin(),
    wordpressThemeJson({
      disableTailwindColors: false,
      disableTailwindFonts: false,
      disableTailwindFontSizes: false,
      disableTailwindBorderRadius: false,
    }),
  ],
  resolve: {
    alias: {
      '@scripts': '/resources/js',
      '@styles': '/resources/css',
      '@fonts': '/resources/fonts',
      '@images': '/resources/images',
    },
  },
});
```

### Entry points

- `app.css` — main frontend styles
- `app.js` — main JS (asset glob, header height)
- `editor.css` — block editor canvas styles. **No `@import 'tailwindcss'`**: `app.css` is
  loaded into the canvas ahead of it (`app/setup.php`), and a second Tailwind import would
  re-declare the default `:root` tokens and overwrite the theme's fonts and text scale.
  Plain CSS only — see the `basics-blocks` skill for what belongs here (`.acf-block-preview`
  rules, JS-driven layouts, content-width overrides)
- `editor.js` — ACF Select2 HTML rendering filter
- `debug.js` — dev-only grid/screen overlay (pushed via `@pushOnce('scripts', 'debug')` from `debug/grid.blade.php` when `App::environment('development')`)
- `resources/css/components/*.css`, `resources/css/blocks/*.css` — per-component / per-block CSS (auto-globbed; pushed via `@pushOnce('styles', 'id')`)
- `resources/js/components/*.js` — per-component JS (auto-globbed; pushed via `@pushOnce('scripts', 'id')`)
- `resources/js/blocks/*.js` — block-specific JS (auto-globbed; pushed via `@pushOnce('scripts', 'id')`, see `basics-blocks`)

### Testing on a phone (`herd share`)

- Run `bun run build` first and stop `bun run dev`: while the dev server runs, `@vite` points
  at it on the local machine and the phone gets no CSS/JS.
- Run `herd share` from the **project root**, not `web/` (from `web/` it shares `web.test` → 404).
- `config/environments/development.php` swaps `WP_HOME` / `WP_SITEURL` / `WP_CONTENT_URL` to
  the Expose address (read from `X-Original-Host` / `X-Forwarded-Host`, since Expose rewrites
  `Host` to the local site) and forces `HTTPS`. Absolute `.test` URLs stored in the database
  (images in `post_content`, custom menu links) are not rewritten.

---

## Asset loading (`@pushOnce`)

The **global** layer ships in the main bundle; **component/block** assets load on demand from their view, so they only ship when that component/block renders.

| Layer | Location | How it loads |
|---|---|---|
| CSS global | `resources/css/common/**` | `@import` in `app.css` |
| JS global | `resources/js/app.js` | `@vite` in the layout `<head>` |
| CSS per component | `resources/css/components/*.css` | `@pushOnce('styles', 'id')` + `@vite` in the view |
| CSS per block | `resources/css/blocks/*.css` | `@pushOnce('styles', 'id')` + `@vite` in the view |
| JS per component / block / dev tool | `resources/js/components/*.js`, `resources/js/blocks/*.js` | `@pushOnce('scripts', 'id')` + `@vite` in the view |

Rules:
- **Never** `@import` `components/**` or `blocks/**` into `app.css`, and never import them in `app.js`.
- Name assets **1:1** with the view/block slug: `basics-block.blade.php` → `blocks/basics-block.css` + `blocks/basics-block.js`.
- The `@pushOnce` id de-duplicates when the same component renders many times on a page.

Example (in a component view):

```blade
@pushOnce('styles', 'posts-carousel')
  @vite('resources/css/components/posts-carousel.css')
@endpushOnce

@pushOnce('scripts', 'posts-carousel')
  @vite('resources/js/components/posts-carousel.js')
@endpushOnce
```

The layout `layouts/app.blade.php` renders two stacks: `@stack('styles')` in the `<head>` (CSS is render-blocking → in head avoids FOUC; safe because the content view renders before the layout in Blade), and `@stack('scripts')` before the footer (all JS — components, blocks, dev tools).

---

## JavaScript architecture

### `app.js`

```javascript
import.meta.glob(['../images/**', '../fonts/**']);

// Header height CSS variable
window.addEventListener('resize', () => {
  const headerHeight = document.querySelector('header').offsetHeight;
  document.documentElement.style.setProperty('--header-height', `${headerHeight}px`);
});
window.dispatchEvent(new Event('resize'));
```

### Global JS variables

A global object is injected via `app/setup.php` in `wp_footer` (named after the project's text domain):

```javascript
window.<theme-slug>.ajaxurl   // Admin AJAX URL
window.<theme-slug>.wp_env    // Environment (development, production, staging)
window.<theme-slug>.language  // Current language (if WPML active)
```

### Dynamic component loading

Load scripts only when their DOM elements exist:

```javascript
if (document.querySelector('.your-selector')) {
  const { default: initModule } = await import('./components/your-module');
  initModule();
}
```

### Rules

- **NO jQuery** — use ES6+ vanilla JavaScript
- Modularize code in `resources/js/components/`
- Use `await import()` for code splitting in `app.js` only when the code is view-independent
- For block-scoped JS, use `@pushOnce` + `@vite` in the block view (see `basics-blocks`)
- Use event delegation for dynamically added elements

---

## Blade components (Atomic Design)

Components live in `resources/views/components/` organized by atomic design:

- `atom/` — basic elements (buttons, inputs, badges)
- `molecule/` — groups of atoms (cards, forms, media objects)
- `organism/` — complex sections (header, footer, navigation)

Use `@props` for parameters and `$attributes->merge()` for HTML attributes:

```blade
@props(['size' => 'default', 'href' => '#', 'target' => '_self'])

<a href="{{ $href }}" target="{{ $target }}" {!! $attributes->merge(['class' => 'btn']) !!}>
  {!! $slot !!}
</a>
```

Usage:

```blade
{{-- As include --}}
@include('components.molecule.card', ['title' => $title, 'content' => $content])

{{-- As component --}}
<x-atom.button href="/contact">Contact Us</x-atom.button>
```

### Responsive images (`<x-atom.picture>`)

Image fields that need responsive behavior come in pairs (desktop + mobile). Use the `<x-atom.picture>` Blade component instead of crafting `<picture>` manually:

```blade
<x-atom.picture :desktop="$desktop_image" :mobile="$mobile_image" class="w-full h-full object-cover" />
```

Renders a `<picture>` element with a `<source>` per breakpoint (1024px) using `wp_get_attachment_image_url()`.

### Image rules

- **Media library images**: `wp_get_attachment_image($id, $size, false, ['class' => '...'])`
- **Featured images**: `get_the_post_thumbnail($post_id, $size, ['class' => '...'])` or `the_post_thumbnail($size, ['class' => '...'])`
- **Default size**: use `'full'` unless a specific size is needed
- **Never use raw `<img>` tags** for WordPress-managed images — the WP functions handle srcset, alt text, and lazy loading

### SVG icons (`log1x/sage-svg`)

Use dot notation:

```php
get_svg('resources.images.logo', 'w-auto h-14')
get_svg('resources.images.icon.car_crash', 'size-6')
```

**Never paste raw SVG markup into Blade views.** Always save the SVG as a file in `resources/images/` (or a subdirectory) and include it via `@svg()` / `get_svg()`.

---

## Menu walkers

Custom walkers in `app/Walkers/` extend `Walker_Nav_Menu`. Walkers are project-specific — create them as needed for each menu location.

### Conventions

- Use `build_html_atts()` as the method name for building HTML attributes (**NOT** `build_atts` — that name conflicts with the parent `Walker_Nav_Menu` class)
- Buffer children in `start_el()` and render them in `end_el()`
- Each walker handles a single menu location with its specific markup

### Common walker types

- **PrimaryNavWalker** — desktop navigation with dropdowns (Alpine.js for open/close state if available)
- **MobileNavWalker** — mobile accordion (Alpine `x-collapse` if available); can prepend "Home" link and append a header CTA button
- **FooterNavWalker** — footer navigation with simple links
- **FooterColumnsNavWalker** — multi-column footer with parent headings and child links

### Walker skeleton

```php
<?php

namespace App\Walkers;

use Walker_Nav_Menu;

class PrimaryNavWalker extends Walker_Nav_Menu
{
    private $children_output = '';

    public function start_el(&$output, $item, $depth = 0, $args = null, $id = 0)
    {
        $this->children_output = '';
        // Build the menu item HTML
        // Buffer children markup in $this->children_output
    }

    public function end_el(&$output, $item, $depth = 0, $args = null)
    {
        // Render buffered children and close the element
    }

    private function build_html_atts(array $atts): string
    {
        $html = '';
        foreach ($atts as $key => $value) {
            if (!empty($value)) {
                $html .= sprintf(' %s="%s"', esc_attr($key), esc_attr($value));
            }
        }
        return $html;
    }
}
```

Menu locations are registered in `WordpressAdminTweaks.php`:

```php
register_nav_menus([
    'top_navigation' => __('Top Navigation', 'theme-slug'),
    'primary_navigation' => __('Primary Navigation', 'theme-slug'),
    'legal_navigation' => __('Legal Navigation', 'theme-slug'),
]);
```

---

## Alpine.js (when used)

Alpine is a common choice for lightweight interactivity. When a project uses Alpine:

- Install via Bun: `bun add alpinejs @alpinejs/collapse`
- Import and start in `app.js`
- Common patterns: `x-data`, `x-show`, `x-collapse` for accordions, `@click.outside` for dropdowns
- Use `:style` for inline overrides when Tailwind class conflicts arise

---

## Workflow checklists

### Add a JavaScript component

1. Create file in `resources/js/components/your-component.js` and export a default function/class.
2. Load it based on scope:
   - **View-scoped** (only on pages with a specific component) → push from that view: `@pushOnce('scripts', 'your-component')` + `@vite('resources/js/components/your-component.js')`. Preferred — ships only where needed.
   - **Global / view-independent** → import in `app.js` (directly, or `await import()` behind a `document.querySelector` guard).

### Add CSS styles

1. Pick the layer:
   - **Global, all-pages** → `resources/css/common/your-file.css`, then `@import './common/your-file';` in `app.css`.
   - **Per component** → `resources/css/components/your-component.css`, pushed from the view: `@pushOnce('styles', 'your-component')` + `@vite(...)`. **Do not** import in `app.css`.
   - **Per block** → `resources/css/blocks/your-block.css`, pushed from the block view (see `basics-blocks`).
2. Use Tailwind classes or custom CSS.

### Create a menu walker

1. Create file in `app/Walkers/YourWalker.php` extending `Walker_Nav_Menu`
2. Use `build_html_atts()` method name (not `build_atts`)
3. Buffer children in `start_el()`, render in `end_el()`
