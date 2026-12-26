# Gadget-selectionChips

A small bar beside selected article text, with one button for each gadget that registers one. It shows nothing by itself; [Gadget-suggestChange](../suggestChange) and [Gadget-blame](../blame) use it.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* selectionChips[ResourceLoader|hidden|package|dependencies=mediawiki.page.ready,mediawiki.util]|selectionChips.js|selectionChips.css
```

## Usage

Add `ext.gadget.selectionChips` to your gadget's `dependencies=`, then:

```js
require( 'ext.gadget.selectionChips' ).register( {
  label: 'Suggest',
  title: 'Suggest a change',
  icon: iconElement,
  order: 10,
  oneBlock: true,
  run: ( range ) => {}
} );
```

- `order` decides the place in the bar, lowest first. Suggest uses 10 and Blame 20.
- `oneBlock` is optional. It leaves the button out when the text spans more than one paragraph, list item or cell.
- `run` gets a copy of the selected range. The selection itself is cleared before it runs.
- Call `pause( true )` while your gadget has its own use for selected text, and `pause( false )` after. No button shows in between.
- `keepSelection( element )` stops a press on your own button from clearing the selection.
- `ROOT_SELECTOR` and `SKIP_SELECTOR` are exported too: the article's element, and the parts inside it that do not count as its text.

## Gotchas

- The bar appears only when the selection starts in the article.
- Who sees a button follows from who loads the gadget that registers it, such as by `rights=`.
