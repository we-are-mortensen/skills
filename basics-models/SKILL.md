---
name: basics-models
description: >-
  Workflow for creating Custom Post Types, taxonomies and Archive Pages in the Mortensen "basics" WordPress boilerplate (Bedrock + Sage 11, johnbillion/extended-cpts, auto-instantiated Models extending App\Base\Base). Use this skill whenever the user wants to create, edit or wire up a CPT, taxonomy, archive page, or block permission — phrases like "new CPT", "custom post type", "register post type", "register taxonomy", "extended-cpts", "Model class", "extends Base", "auto-instantiated model", "ArchivePages", "editable archive page", "archive_pages CPT", "associated_cpt", "front-page template blocks", "template-based block permissions", "allowed_blocks()", "what blocks should this CPT allow", "Page model allowed_blocks", "block permissions per template". Also use when the user asks about adding a CPT to the ArchivePages list, when an archive page is missing or returns nothing on an empty archive (the `getAbstractArchivePage()` helper falls back to `get_query_var('post_type')`), or when defining which blocks are available on a specific page template. ALWAYS reminds the user that blocks need bidirectional permissions (both `$post_types` in the block AND `allowed_blocks()` in the Model).
metadata:
  type: workflow
  stack: wordpress, bedrock, sage-11, extended-cpts
---

# basics-models — Custom Post Types & taxonomies workflow

Models in `app/Models/` extend `App\Base\Base` and use `johnbillion/extended-cpts`. They're **auto-instantiated** by `app/models.php` on the `init` hook — just create a class in the directory and it works. No manual registration.

---

## Base class

```php
abstract class Base
{
    public const OBJECT_NAME = 'base';

    public function __construct()
    {
        add_action('init', [$this, 'register']);
        $this->boot();
    }

    public function boot() {}     // Override for additional initialization
    public function register() {} // Override to register CPTs/taxonomies

    public static function get_object_name() { return static::OBJECT_NAME; }
    public static function getName()  // Returns class name without namespace
    public static function getTitle() // Converts ClassName to "Class Name"
    public static function getSlug()  // Converts ClassName to "class_name"
}
```

---

## Creating a new CPT

```php
<?php

namespace App\Models;

use App\Base\Base;
use App\Blocks\YourBlock;

class YourCPT extends Base
{
    public const OBJECT_NAME = 'your-cpt';

    public function register()
    {
        register_extended_post_type(
            self::OBJECT_NAME,
            [
                'has_archive' => true,
                'rewrite' => ['slug' => 'your-cpt'],
                'supports' => ['title', 'thumbnail', 'page-attributes', 'editor', 'excerpt'],
                'menu_icon' => 'dashicons-admin-post',
                'show_in_rest' => true,
                'rest_base' => self::OBJECT_NAME,
            ],
            [
                'singular' => 'Your CPT',
                'plural' => 'Your CPTs',
                'slug' => self::OBJECT_NAME,
            ]
        );

        // Optional: CPT-specific taxonomy
        register_extended_taxonomy(
            'your_cpt_cat',
            self::OBJECT_NAME,
            [],
            [
                'singular' => 'Category',
                'plural' => 'Categories',
                'slug' => 'your-cpt-cat',
            ]
        );
    }

    public function boot()
    {
        // Additional initialization
    }

    public static function allowed_blocks()
    {
        $prefix = 'acf/';
        return [
            'core/html',
            'core/image',
            'core/heading',
            'core/paragraph',
            'core/list',
            'core/list-item',
            $prefix . YourBlock::OBJECT_NAME,
        ];
    }
}
```

---

## Page and Post models

`Page.php` and `Post.php` don't register new post types (those exist already) but define `allowed_blocks()` to control which Gutenberg blocks are available in the editor.

The Page model supports **template-based block filtering**:

```php
public static function allowed_blocks($template = null)
{
    $prefix = 'acf/';

    // Detect front page
    $front_page_id = get_option('page_on_front');
    $id = get_the_ID();
    if ($front_page_id == $id) {
        $template = 'front-page';
    }

    $blocksAvailableToAllPages = [
        'core/html',
        'core/image',
        'core/heading',
        'core/paragraph',
        'core/list',
        'core/list-item',
        'core/quote',
        'core/table',
        $prefix . YourBlock::OBJECT_NAME,
    ];

    switch ($template) {
        case "template-your-template.blade.php":
            return [
                'core/html',
                $prefix . SpecificBlock::OBJECT_NAME,
            ];
        default:
            return $blocksAvailableToAllPages;
    }
}
```

---

## Archive Pages CPT

The boilerplate ships with an `ArchivePages` model that creates editable archive pages for CPTs. To enable an archive page for a CPT, add its `OBJECT_NAME` to the `CPTs` constant:

```php
public const CPTs = [YourCPT::OBJECT_NAME, AnotherCPT::OBJECT_NAME];
```

This automatically:
- Creates a post in `archive_pages` for each listed CPT
- Adds "Edit Page" / "View Page" links in the admin bar when viewing archives
- Adds a submenu link under each CPT's admin menu
- Highlights the correct menu when editing the archive page

### Edge case — admin screens answer true to `is_post_type_archive()`

WordPress parses query vars from admin URLs too, so `edit.php?post_type=<cpt>` makes
`is_post_type_archive()` return **true** in the admin. There is no global post there, so
`get_post_type()` is `false` and `get_post_type_object(false)` returns `null`. Any hook
that branches on `is_post_type_archive()` — the admin-bar links above, for instance —
must be gated with `! is_admin()` and null-check the post type object, or the CPT list
table dies with *"Attempt to read property … on null"* (which surfaces as a confusing
"headers already sent" fatal, because Acorn can no longer render its error page).

### Edge case — empty CPT archive

`getAbstractArchivePage()` looks up the archive page via `get_post_type()`. On an archive with **zero published entries**, `$GLOBALS['post']` is never set and `get_post_type()` returns `false`. The helper falls back to `get_query_var('post_type')`:

```php
'value' => get_post_type() ?: get_query_var('post_type'),
```

Keep this fallback when editing the helper.

---

## Block permission system

`GutenbergBlocksConfig.php` (in `app/Base/`) automatically connects blocks to post types:

1. Scans all registered Models
2. For each Model with `allowed_blocks()`, filters the `allowed_block_types_all` hook
3. Passes the page template slug to `allowed_blocks($templateName)` for template-specific filtering

**Bidirectional rule**: a block appears in a Model's editor **only if** both:
- The Model lists `acf/{block-slug}` in `allowed_blocks()`
- The Block lists the Model's `OBJECT_NAME` in `$post_types`

WYSIWYG custom toolbars are defined in `GutenbergBlocksConfig`:
- `simple` — bold, italic, underline, link
- `title` — bold only

---

## Workflow checklist

When the user asks for a new CPT:

1. Create class in `app/Models/YourCPT.php` extending `Base`
2. Define `OBJECT_NAME` and implement `register()` with `register_extended_post_type()`
3. Define `allowed_blocks()` to limit available Gutenberg blocks (remember bidirectional permissions — see `basics-blocks`)
4. Create ACF fields in `app/Fields/YourCPT.php` if needed (see `basics-acf` skill)
5. Optionally add to `ArchivePages::CPTs` for an editable archive page
6. The CPT registers automatically on `init` — no manual registration needed
