# Gadget-aggridRenderers

Column types for tables built with [Extension:AGGrid](https://www.mediawiki.org/wiki/Extension:AGGrid): cards, badges, stacked numbers, signed bars, yes/no icons and text that sorts numbers correctly. A column uses one by naming it, for example `scwCard` or `scwBadge`.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* aggridRenderers[ResourceLoader|default|hidden|categories=Pages using AG Grid|dependencies=mediawiki.base]|aggridRenderers.js|aggridRenderers.css
```

Before you use it:

- Install Extension:AGGrid.
- Put every page that has a grid in `Category:Pages using AG Grid`, or change the category in the line above.
- On a skin other than Citizen, define the design tokens the stylesheet uses (such as `--space-sm`, `--color-surface-1` and `--font-size-small`) or replace them. They have no fallback values.

## Usage

The header comment of [`Gadget-aggridRenderers.js`](Gadget-aggridRenderers.js) lists every column type and the cell value it expects. On the Star Citizen Wiki, [Module:AGGridColumns](../../module/AGGridColumns) builds those values in Lua.

## Gotchas

- The `.t-badge` styles are a copy of those in `Module:BadgeLua/styles.css`, because cells built in the browser cannot load TemplateStyles. Change both together.
