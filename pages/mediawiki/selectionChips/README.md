# Gadget-selectionChips

Shows a small bar beside text you select on a page, with buttons from other gadgets such as Suggest change. It shows nothing by itself; [Gadget-suggest](../suggest) and [Gadget-blame](../blame) use it when it is installed.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name. The exception is `Gadget-selectionChips.wikitext`, which goes to `MediaWiki:Gadget-selectionChips`: it is the description readers see in their preferences.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* selectionChips[ResourceLoader|default|actions=view|dependencies=mediawiki.page.ready,mediawiki.util]|selectionChips.js|selectionChips.css
```

The icons are sized for the Citizen skin's own icon markup.

## Usage

```js
mw.hook( 'selectionChips.ready' ).add( ( chips ) => chips.register( {
  label: 'Suggest',
  title: 'Suggest a change',
  icon: iconElement,
  order: 10,
  oneBlock: true,
  run: ( range ) => {}
} ) );
```

It does not matter which gadget loads first, and your gadget needs no dependency on this one. Without the bar the callback never runs, so give readers another way to reach the same tool.

- `order` decides the place in the bar, lowest first. Suggest uses 10 and Blame 20.
- `oneBlock` is optional. It leaves the button out when the text spans more than one paragraph, list item or cell.
- `run` gets a copy of the selected range. The selection itself is cleared before it runs.
- Call `chips.pause( true )` while your gadget has its own use for selected text, and `chips.pause( false )` after. No button shows in between.

## Gotchas

- The bar appears only when the selection starts in the article.
- Who sees a button follows from who loads the gadget that registers it, such as by `rights=`.
