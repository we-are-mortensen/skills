---
name: basics-blocks
description: >-
  Workflow for creating custom Gutenberg blocks in the Mortensen "basics" WordPress boilerplate (Bedrock + Sage 11 + AbstractBlock + ACF Composer). Use this skill whenever the user wants to create, edit, scaffold, or convert anything into a Gutenberg block in a basics-based theme — phrases like "create a new block", "add a Gutenberg block", "scaffold a block called X", "convert this mockup into a block", "turn this section into an ACF block", "make this a reusable block", "block class extending AbstractBlock", "block fields", "blockFields", "block view template", "block icon", "block preview image", "block category", "block permissions", "allowed_blocks", "which post types should this block appear in", "block-specific JS", "@pushOnce", "block scripts", "resources/js/blocks/...". Also use when the user mentions ACF Block layout work in a basics theme, when an existing block needs new fields or a permission change, when block JS depends on the block's DOM, when the user asks about modifyFields / with() in a block class, or when something on a page should be migrated from static HTML to a custom ACF block. ALWAYS triggers the up-front question "in which post types should this block appear?" before scaffolding anything.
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
4. Preview image in `resources/images/block-previews/your-block.png` (shown in editor preview mode)
5. Bidirectional permission registration (see [Block Permissions](#block-permissions))
6. Block-specific JS only if the view needs it (see [Block JS](#block-javascript-pushonce))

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

    public $mode = 'edit'; // always 'edit' — preview handled by AbstractBlock with preview images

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
        $fields = get_fields();

        if ($fields) {
            // Process/transform field data here if needed
            return $fields;
        }
        return [];
    }
}
```

---

## How AbstractBlock works

1. **Automatic accordion wrapper** — the `fields()` method is `final`. It creates a `Builder`, adds an accordion with the block's name, then calls your `blockFields()`. **Never add your own accordion or call `$fields->build()`.**
2. **Preview image system** — when `$preview` is true, `render()` looks for an image in `resources/images/block-previews/{slug}.{jpg,jpeg,png,gif,webp}` and shows that instead of the actual block output.
3. **Asset loading** — if your block defines an `assets($block)` method, it's auto-enqueued via `enqueue_block_assets` on the frontend (not admin).

---

## Block field conventions (mandatory)

1. **Fields go in `blockFields()`** — override `blockFields(Builder $fields): void`. AbstractBlock auto-wraps in an accordion; never add your own.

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
          <h3>{{ $item['item_title'] }}</h3>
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
- Replace all hardcoded content with Blade variables (`{{ $variable }}` or `{!! $variable !!}`)
- Use `@if(!empty($variable))` for optional fields
- Use `@foreach($items as $item)` for repeaters/arrays
- Remove ALL test/placeholder content from mockups

---

## Block JavaScript (`@pushOnce`)

Block-specific JS lives in `resources/js/blocks/{block-slug}.js` and is loaded **from the block view** via `@pushOnce` — not imported from `app.js`. This keeps view-dependent JS coupled to the view that needs it, and `@pushOnce` guarantees the script is enqueued exactly once per page even if the block appears multiple times.

### Setup (already wired)

1. `vite.config.js` includes every file in `resources/js/blocks/` automatically via `globSync('resources/js/blocks/*.js')`.
2. `layouts/app.blade.php` renders `@stack('block-scripts')` just before `wp_footer()`.

### Usage in a block view

```blade
@pushOnce('block-scripts', 'your-block')
  @vite('resources/js/blocks/your-block.js')
@endpushOnce
```

The second argument to `@pushOnce` (`'your-block'`) is the dedupe key — **use the block slug**. If the block renders 5 times on a page, the `<script>` tag is still emitted only once.

### Rules

- Create `resources/js/blocks/{slug}.js` for any block JS that depends on DOM rendered by the view (event listeners, sliders, toggles, etc.).
- Use `@pushOnce('block-scripts', '{slug}')` + `@vite(...)` at the **end** of the block view.
- Reserve `resources/js/app.js` (and its `components/`) for **view-independent** code.
- Do **not** add the block JS to `vite.config.js` manually — `globSync` picks it up.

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
4. Override `blockFields(Builder $fields): void` (no manual accordion)
5. Create Blade view in `resources/views/blocks/your-block.blade.php`
6. Create SVG icon in `resources/images/block-icons/your-block.svg` (fill only)
7. Create preview image in `resources/images/block-previews/your-block.png`
8. Configure bidirectional permissions: `$post_types` in the block + `allowed_blocks()` in each Model (see `basics-models` skill)
9. If the view needs JS, create `resources/js/blocks/{slug}.js` and add `@pushOnce` at the bottom of the view
10. Adapt the view: replace hardcoded content with Blade variables, add conditionals
