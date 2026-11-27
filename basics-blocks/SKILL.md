---
name: basics-blocks
description: >-
  Workflow for creating custom Gutenberg blocks in the Mortensen "basics" WordPress boilerplate (Bedrock + Sage 11 + AbstractBlock + ACF Composer). Use this skill whenever the user wants to create, edit, scaffold, or convert anything into a Gutenberg block in a basics-based theme — phrases like "create a new block", "add a Gutenberg block", "scaffold a block called X", "convert this mockup into a block", "turn this section into an ACF block", "make this a reusable block", "block class extending AbstractBlock", "block fields", "blockFields", "block view template", "block icon", "block preview image", "block category", "block permissions", "allowed_blocks", "which post types should this block appear in", "block-specific JS", "@pushOnce", "block scripts", "resources/js/blocks/...". Also use when the user mentions ACF Block layout work in a basics theme, when an existing block needs new fields or a permission change, when block JS depends on the block's DOM, when the user asks about modifyFields / with() in a block class, or when something on a page should be migrated from static HTML to a custom ACF block. Also use for ACF Blocks V3 and editor-canvas trouble — "the block can only be edited in the sidebar", "no Switch to Edit button", "the canvas shows the block preview screenshot", "Expanded Editor", "auto inline editing", "acf_auto_inline_editing_field_name_", "Cannot access offset of type string on string in a block view", "the editor crashes on a page with blocks", "inline editing stopped working after wp acorn optimize", "blocks look unstyled in the editor", "block preview links navigate the canvas away". ALWAYS triggers the up-front question "in which post types should this block appear?" before scaffolding anything.
metadata:
  type: workflow
  stack: wordpress, bedrock, sage-11, acf-composer
---

# basics-blocks — Gutenberg blocks workflow

Custom blocks in the basics boilerplate live in `app/Blocks/` and extend `AbstractBlock` (which extends `Log1x\AcfComposer\Block`). Block views live in `resources/views/blocks/`.

---

## Step 0 — MUST ask before scaffolding

**Before creating any block, ALWAYS ASK** which Models (Page, Post, CPTs) should display it. Do not assume — confirm explicitly with the user. The answer drives the `$post_types` array and the corresponding `allowed_blocks()` entries.

---

## Required artifacts (every block)

1. PHP class in `app/Blocks/YourBlock.php` extending `AbstractBlock`
2. Blade view in `resources/views/blocks/your-block.blade.php`
3. SVG icon in `resources/images/block-icons/your-block.svg` — **fill only, never stroke**
4. Preview image in `resources/images/block-previews/your-block.png` (shown in the **block inserter** only — the canvas renders the real view)
5. Bidirectional permission registration (see [Block permissions](#block-permissions-bidirectional))
6. Block-specific CSS/JS only if the view needs it (see [Block CSS & JavaScript](#block-css--javascript-pushonce))

---

## Block class structure

```php
<?php

namespace App\Blocks;

use App\Models\Page;
use App\Models\Post;
use Log1x\AcfComposer\Builder;

class YourBlock extends AbstractBlock
{
    public const OBJECT_NAME = 'your-block';

    public $name = 'Your Block';
    public $slug = self::OBJECT_NAME;
    public $description = 'A description of your block.';
    public $category = 'project-slug'; // custom category registered in WordpressAdminTweaks
    public $icon = 'asset:resources.images.block-icons.' . self::OBJECT_NAME;

    public $post_types = [
        Page::OBJECT_NAME,
        Post::OBJECT_NAME,
    ];

    public $mode = 'edit'; // ACF Blocks V3 always render the real view in the canvas

    public $supports = [
        'align' => true,
        'align_text' => false,
        'align_content' => false,
        'full_height' => false,
        'anchor' => false,
        'mode' => true,
        'multiple' => true,
        'jsx' => true,
    ];

    public $styles = [
        ['name' => 'light', 'label' => 'Light', 'isDefault' => true],
        ['name' => 'dark', 'label' => 'Dark'],
    ];

    public function with()
    {
        return $this->modifyFields();
    }

    protected function blockFields(Builder $fields): void
    {
        $fields
            ->addText('title')
            ->addWysiwyg('text', ['media_upload' => 0, 'toolbar' => 'basic'])
            ->addImage('image', ['return_format' => 'id'])
            ->addRepeater('items', [
                'layout' => 'block',
                'button_label' => __('Add Item', 'theme-slug'),
            ])
                ->addText('item_title')
                ->addWysiwyg('item_text', ['media_upload' => 0, 'toolbar' => 'basic'])
            ->endRepeater();
    }

    public function modifyFields()
    {
        // Defaults first, saved values on top. The canvas renders this view for
        // real, so a block that was just inserted arrives here with nothing
        // saved — every key the view touches has to exist. See "ACF Blocks V3".
        return array_merge([
            'title' => '',
            'text' => '',
            'image' => false,
            'items' => [],
        ], get_fields() ?: []);
    }
}
```

---

## How AbstractBlock works

1. **Field group wrapper** — the `fields()` method is `final`. It creates a `Builder` and calls your `blockFields()`. **Never call `$fields->build()` yourself, and don't add an accordion** — the Expanded Editor already puts the fields on a panel headed by the block name.
2. **ACF Blocks V3** — `$blockVersion` / `$apiVersion` are 3, `$autoInlineEditing` / `$expandedEditorButtons` are on, and `$hideFieldsInSidebar` keeps the fields out of the block sidebar. See [ACF Blocks V3 and the editor canvas](#acf-blocks-v3-and-the-editor-canvas).
3. **Preview image system** — `render()` shows the image in `resources/images/block-previews/{slug}.{jpg,jpeg,png,gif,webp}` only for the **block inserter**, recognised by the `is_example` flag in `$example`. Everywhere else — including the editor canvas — the real view renders.
4. **Empty-preview placeholder** — if the view returns nothing at all in preview, `render()` substitutes a labelled `.acf-block-empty-preview` box so the block can still be selected and deleted in the canvas.
5. **Asset loading** — if your block defines an `assets($block)` method, it's auto-enqueued via `enqueue_block_assets` on the frontend (not admin).

---

## Block field conventions (mandatory)

1. **Fields go in `blockFields()`** — override `blockFields(Builder $fields): void`. Never add an accordion, and never call `$fields->build()`.

2. **Block icon SVGs use `fill` only, never `stroke`** — WordPress renders stroke-based SVGs as black squares.

3. **Images return ID**:
   ```php
   ->addImage('featured_image', ['return_format' => 'id'])
   ->addGallery('images', ['return_format' => 'id', 'preview_size' => 'thumbnail'])
   ```

4. **Use Relationship, never Post Object**:
   ```php
   // CORRECT
   ->addRelationship('posts', [
       'post_type' => [Post::OBJECT_NAME],
       'return_format' => 'id',
   ])
   // WRONG — never use addPostObject()
   ```

5. **Repeaters use block layout**:
   ```php
   ->addRepeater('items', [
       'layout' => 'block',
       'button_label' => __('Add Item', 'theme-slug'),
   ])
   ```

6. **True/False always with UI toggle**: `->addTrueFalse('highlight', ['ui' => 1])`

7. **Fields are NOT required by default** — never add `'required' => 1` unless the block absolutely cannot function without it.

8. **Use WYSIWYG, not Textarea** for any text/description content:
   ```php
   // CORRECT
   ->addWysiwyg('text', ['media_upload' => 0, 'toolbar' => 'basic'])
   // WRONG
   ->addTextarea('text', ['rows' => 3])
   ```

---

## ACF Blocks V3 and the editor canvas

Since WordPress 7.1 the editor canvas is always an iframe, and ACF answers that by
forcing every block into **preview** mode: the old in-canvas edit form is gone for good.
Blocks are therefore registered as **V3**, which brings back editing through inline
editing (type straight over the preview) and the Expanded Editor (a toolbar/sidebar
button opening the full field form). The block sidebar does **not** repeat the fields:
`$hideFieldsInSidebar` is on, so they are only edited in place and in the Expanded Editor.
`AbstractBlock` sets all of it up; what follows is what a block author still has to get right.

### The canvas renders the real view

`$preview` is now true in two different situations — the block inserter and the canvas —
and only the inserter gets the screenshot. Consequences:

- **`with()` / `modifyFields()` must return every key the view uses**, even for a block
  with nothing saved. `get_fields()` returns `false` on a freshly inserted block, and an
  undefined variable in Blade takes down the **whole editor**, not just the block. Merge
  over defaults: `array_merge([...defaults...], get_fields() ?: [])`.
- Never let a view fatal on a missing/empty value — guard with `@if (! empty($x))`.
- Block JS does not run in the canvas. If a layout depends on it (carousels, tabs),
  recreate just enough of it in `resources/css/editor.css`, scoped to `.acf-block-preview`.
- A block that overrides `$example` must keep `'is_example' => true` in it, or define an
  `example()` method (acf-composer merges its return value into `$example`) — otherwise the
  block inserter stops showing the screenshot.

### Non-text fields and the inline-editing placeholder

With inline editing on, ACF replaces every **empty, non-array** field value during preview
with the string `acf_auto_inline_editing_field_name_<name>` so empty fields stay clickable.
That would make an empty Link field truthy (`$link['url']` → *"Cannot access offset of
type string on string"*, editor down) and flip True/False sections on.
`GutenbergBlocksConfig::guard_inline_editing_placeholder_values()` hands the placeholder
back only to `text`, `textarea` and `wysiwyg` fields and restores the original value for
everything else. If a block needs to branch on emptiness itself, ACF ships
`acf_inline_editing_field_is_empty()`.

Blocks whose template is too dynamic for ACF to match values back to the markup can opt
out per block: `public $autoInlineEditing = false;` (or `$expandedEditorButtons = false`,
or `['toolbar']` / `['sidebar']` to narrow it down).

### `wp acorn optimize` breaks inline editing

`optimize` runs acf-composer's `acf:cache`, which writes a `block.json` per block and sets
`render_template` to the block's class name. ACF only runs its inline-editing pass when
that template is a real file, so it silently skips it — no error, the Expanded Editor keeps
working, and typing on the page just stops. **Run `wp acorn acf:clear` on any site people
edit.** (`AbstractBlock::toJson()` carries the V3 settings into the JSON so the Expanded
Editor at least survives a cached build.)

### Preloaded previews and the empty `align` setting

ACF renders every block's preview into the editor page while it loads and keys each one
by a hash of the block's attributes; the editor looks the block up by that hash and only
falls back to an `acf/ajax/fetch-block` request when it misses. In the editor ACF copies
every block type setting that's missing from a block's attributes into them, so
acf-composer's default `$align = ''` turns into `align: ''` and lands in the hash — while
PHP drops empty strings before hashing. The keys never match, and **opening a page fires
one admin-ajax request per block** (80 blocks → 80 requests, each booting WordPress), which
is enough to time out a small server and make the editor hang.

`GutenbergBlocksConfig::fix_block_preload_hash()` unsets the empty `align` on
`acf/register_block_type_args`, so nothing is copied and the hashes match. Don't remove it,
and don't set `$align = ''` back on a block expecting it to mean "no alignment" — leaving
the property alone already does that. To check it, open a page with several blocks and
watch admin-ajax: loading the editor should fire no `acf/ajax/fetch-block` at all; one per
block means the preload is missing again.

### Editor styles

`app/setup.php` loads `app.css` **and** `editor.css` into the canvas so previews use the
real tokens, fonts and component styles — safe because the canvas is iframed.
`editor.css` must not `@import 'tailwindcss'` again: a second import re-declares Tailwind's
default `:root` tokens and, loading last, overwrites the theme's fonts and text scale.
It also neutralises links and forms inside `.acf-block-preview` (a click would navigate the
canvas away from the post) while keeping inline-editable elements interactive.

### Verifying a block renders in the canvas

```bash
wp eval '
foreach (acf_get_block_types() as $name => $t) {
  $a = ["name" => $name, "data" => [], "mode" => "preview"];
  $a["id"] = acf_get_block_id($a, false, true);
  try { acf_rendered_block($a, "", true, 0); echo "OK   $name\n"; }
  catch (\Throwable $e) { echo "FAIL $name -- ".$e->getMessage()."\n"; }
}'
```

Then repeat per real post with each block's saved `attrs` — empty-data renders miss the
failures that only real content triggers.

---

## Block permissions (bidirectional)

Blocks must be authorized in **two** places:

- **In the Block class**: define the `$post_types` array
- **In each Model**: add the block to `allowed_blocks()`

`GutenbergBlocksConfig.php` (in `app/Base/`) wires this up automatically: scans all registered Models, filters `allowed_block_types_all` per Model, and passes the page template slug to `allowed_blocks($templateName)` for template-specific filtering.

---

## Block view template

```blade
<section @php(do_action('qm/start', 'your-block')) {!! $attributes->merge(['class' => 'your-classes here']) !!}>
  @if(!empty($title))
    <h2>{!! $title !!}</h2>
  @endif

  @if(!empty($text))
    <div>{!! $text !!}</div>
  @endif

  @if(!empty($image))
    {!! wp_get_attachment_image($image, 'full', false, ['class' => 'w-full']) !!}
  @endif

  @if(!empty($items))
    @foreach($items as $item)
      <div>
        @if(!empty($item['item_title']))
          <h3>{!! $item['item_title'] !!}</h3>
        @endif
        @if(!empty($item['item_text']))
          <div>{!! $item['item_text'] !!}</div>
        @endif
      </div>
    @endforeach
  @endif
</section>
@php(do_action('qm/stop', 'your-block'))
```

**Class attribute rule**: always use `$attributes->merge(['class' => '...'])` on the root element. **Never** put a separate `class="..."` attribute alongside `{!! $attributes !!}` — `$attributes` generates its own `class` attribute and HTML ignores duplicates.

When converting static HTML mockups to CMS-driven blocks:
- Replace all hardcoded content with Blade variables: `{!! $variable !!}` for visible content, `{{ $variable }}` only inside HTML attributes (see `.claude/rules/blade-views.md`)
- Use `@if(!empty($variable))` for optional fields
- Use `@foreach($items as $item)` for repeaters/arrays
- Remove ALL test/placeholder content from mockups

---

## Block CSS & JavaScript (`@pushOnce`)

Block-specific CSS and JS live next to the block, named **1:1 with the block slug**, and load **from the block view** via `@pushOnce` — never imported from `app.css` / `app.js`. This keeps view-dependent assets coupled to the view that needs them, ships them only on pages where the block renders, and `@pushOnce` guarantees each is enqueued exactly once per page even if the block appears multiple times.

- CSS → `resources/css/blocks/{block-slug}.css`, pushed to the `styles` stack.
- JS → `resources/js/blocks/{block-slug}.js`, pushed to the `scripts` stack (shared by all JS — blocks, components, dev tools).

### Setup (already wired)

1. `vite.config.js` auto-globs `resources/css/blocks/*.css` and `resources/js/blocks/*.js` (via `globSync`).
2. `layouts/app.blade.php` renders `@stack('styles')` in the `<head>` and `@stack('scripts')` before `wp_footer()`.

### Usage in a block view

```blade
@pushOnce('styles', 'your-block')
  @vite('resources/css/blocks/your-block.css')
@endpushOnce

@pushOnce('scripts', 'your-block')
  @vite('resources/js/blocks/your-block.js')
@endpushOnce
```

The second argument to `@pushOnce` is the dedupe key — **use the block slug**. If the block renders 5 times on a page, each tag is still emitted only once. (`basics-block.blade.php` is the wired-up example of this pattern.)

### Rules

- Create `resources/css/blocks/{slug}.css` and/or `resources/js/blocks/{slug}.js` for styles/JS scoped to the block (JS that depends on DOM rendered by the view — sliders, toggles, listeners).
- Push at the **end** of the block view: CSS via `@pushOnce('styles', '{slug}')`, JS via `@pushOnce('scripts', '{slug}')`, each wrapping `@vite(...)`.
- Reserve `resources/css/common/**` and `resources/js/app.js` for **view-independent / all-pages** code. Component (non-block) assets use `components/` + the `styles` / `scripts` stacks (see `basics-frontend`).
- Do **not** add block CSS/JS to `vite.config.js` manually — `globSync` picks it up.

---

## Block categories

Custom block categories are registered in `WordpressAdminTweaks::registerCustomBlockGroups()`:

```php
add_filter('block_categories_all', function ($categories) {
    return array_merge($categories, [
        ['slug' => 'project-slug', 'title' => __('Project Name', 'theme-slug')],
    ]);
});
```

---

## Workflow checklist

When the user asks for a new block:

1. ❓ Ask: "In which post types should this block appear? (Page, Post, other CPTs)"
2. Create PHP class in `app/Blocks/YourBlock.php` extending `AbstractBlock`
3. Define `OBJECT_NAME`, `$name`, `$slug`, `$post_types`, `$category`
4. Override `blockFields(Builder $fields): void` (no accordion, no `build()`)
5. Create Blade view in `resources/views/blocks/your-block.blade.php`
6. Create SVG icon in `resources/images/block-icons/your-block.svg` (fill only)
7. Create preview image in `resources/images/block-previews/your-block.png` (block inserter only)
8. Configure bidirectional permissions: `$post_types` in the block + `allowed_blocks()` in each Model (see `basics-models` skill)
9. If the view needs scoped CSS/JS, create `resources/css/blocks/{slug}.css` and/or `resources/js/blocks/{slug}.js` and add `@pushOnce('styles', ...)` / `@pushOnce('scripts', ...)` at the bottom of the view
10. Adapt the view: replace hardcoded content with Blade variables, add conditionals
