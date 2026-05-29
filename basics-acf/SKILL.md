---
name: basics-acf
description: >-
  Workflow for creating ACF field groups, options pages, and the global blocks pattern in the Mortensen "basics" WordPress boilerplate (log1x/acf-composer Builder pattern, ACF Pro). Use this skill whenever the user wants to create or edit ACF fields outside of a block — phrases like "ACF field group", "add ACF fields to this CPT", "field group for posts", "options page", "Theme Settings options page", "acf_add_options_sub_page", "Scaffolding options page", "acf-composer", "Log1x Builder", "Field class extends Log1x AcfComposer Field", "setLocation", "global blocks pattern", "is_global toggle", "shared content across pages from options". Also use when the user wants to make a block's content optionally globally-overridable from an options page (the is_global pattern), when explaining ACF field conventions that apply outside of blocks (image return ID, Relationship not Post Object, block-layout repeaters, UI toggles, no-required-by-default, WYSIWYG over Textarea), or when refactoring fields to share state between a block and an options page. For ACF fields INSIDE a Gutenberg block, defer to the `basics-blocks` skill instead.
metadata:
  type: workflow
  stack: wordpress, bedrock, sage-11, acf-pro, acf-composer
---

# basics-acf — ACF field groups & options pages workflow

Fields are managed via `log1x/acf-composer` using the Builder pattern. Field group classes live in `app/Fields/` and extend `Log1x\AcfComposer\Field`. Registration is automatic — drop the class in the directory.

**Scope note**: this skill is for field groups attached to **post types, taxonomies, options pages**, etc. For fields **inside a Gutenberg block** (`blockFields()`), use the `basics-blocks` skill — the conventions are shared but the entry point is different.

---

## Field groups

```php
<?php

namespace App\Fields;

use Log1x\AcfComposer\Builder;
use Log1x\AcfComposer\Field;

class YourCPT extends Field
{
    public const OBJECT_NAME = 'your-cpt';

    public function fields()
    {
        $fields = Builder::make('your_cpt_data', [
            'title' => __('CPT Data', 'theme-slug'),
        ]);

        $fields->setLocation('post_type', '==', self::OBJECT_NAME);

        $fields
            ->addTab('info', ['label' => __('Information', 'theme-slug')])
            ->addText('field_name', ['label' => __('Field Name', 'theme-slug')])
            ->addWysiwyg('field_content', [
                'label' => __('Content', 'theme-slug'),
                'media_upload' => 0,
                'toolbar' => 'simple',
            ])
            ->addImage('field_image', [
                'label' => __('Image', 'theme-slug'),
                'return_format' => 'id',
            ]);

        return $fields->build();
    }
}
```

---

## Options pages

Options pages are defined in `app/Base/Scaffolding.php`. The boilerplate ships with a "Theme Settings" parent menu (icon: `dashicons-admin-settings`, position 41) containing sub-pages for global content like header/footer, privacy text, 404 page, etc.

Access option-page fields with `get_field('field_name', 'option')`.

### Creating a new options page

```php
// In app/Base/Scaffolding.php boot() method:
acf_add_options_sub_page([
    'page_title'  => __('Your Page', 'theme-slug'),
    'menu_title'  => __('Your Page', 'theme-slug'),
    'menu_slug'   => 'your-page-slug',
    'parent_slug' => $parent['menu_slug'],
]);

$fields = Builder::make('your-page-slug', [
    'title' => __('Your Page Title', 'theme-slug'),
]);
$fields
    ->addText('your_field', ['label' => __('Label', 'theme-slug')])
    ->setLocation('options_page', '==', 'your-page-slug');

\acf_add_local_field_group($fields->build());
```

---

## Global blocks pattern (optional)

Some blocks should be reusable across pages — same content driven by a global ACF options page. Use this pattern when content is shared site-wide but optionally overridable.

1. **Options page**: add fields under `Theme Settings > Global Blocks` in `Scaffolding.php` (prefixed, e.g., `workflow_title`, `workflow_items`)
2. **Block class**: add an `is_global` true/false toggle. In `with()`, branch on the toggle to return data from either `get_field('field_name', 'option')` or `get_fields()`
3. **Conditional fields**: hide the per-block fields when `is_global` is on

```php
// In blockFields():
$fields->addTrueFalse('is_global', ['ui' => 1, 'default_value' => 1])
    ->addText('title')->conditional('is_global', '!=', 1)
    ->addRepeater('items')->conditional('is_global', '!=', 1)
    // ...

// In with():
if (!empty($fields['is_global'])) {
    return ['title' => get_field('workflow_title', 'option'), ...];
}
return ['title' => $fields['title'] ?? '', ...];
```

---

## Field conventions (apply everywhere)

These apply to all field definitions — block fields, CPT fields, options pages:

- **Images return ID**: `'return_format' => 'id'` for image and gallery fields
- **Use Relationship, not Post Object** for selecting posts
- **Repeaters use block layout**: `'layout' => 'block'`
- **True/False with UI toggle**: `'ui' => 1`
- **Use WYSIWYG, not Textarea** for any text/description content
- **Fields are NOT required by default** — only add `'required' => 1` when truly mandatory

---

## Workflow checklist

When the user asks for ACF fields (non-block):

1. Create file in `app/Fields/YourGroup.php` extending `Log1x\AcfComposer\Field`
2. Use `Builder` fluent interface to define fields
3. Set location rules with `setLocation()`
4. The field group registers automatically (handled by acf-composer)
