# Gadget-suggestDialog

Suggestion mode, opened by [Gadget-suggest](../suggest). The reader highlights text, writes what it should say, and the suggestion is posted as a new topic on the article's talk page.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* suggestDialog[ResourceLoader|hidden|package|dependencies=ext.gadget.suggestCore,mediawiki.util,mediawiki.Title,mediawiki.page.ready|codexIcons=cdxIconClose]|suggestDialog.js|suggest-text.js|suggestDialog.css
```

Before you use it:

- Install [Gadget-suggestCore](../suggestCore).
- Optional: install [Gadget-Confetti](../Confetti) for a burst of confetti when a suggestion is sent. It is skipped for readers who ask their device for less motion.
- Install [Template:Suggested change](../../template/Suggested%20change), which displays the suggestion.
- Check that your version of [Extension:Gadgets](https://www.mediawiki.org/wiki/Extension:Gadgets) supports the `codexIcons` option.
- Text inside an element with a `t-` class is marked as shown by a template. Change `TEMPLATE_SELECTOR` if your templates use other classes.
- The interface text is in English, written directly in the script.

## Usage

```js
mw.loader.using( 'ext.gadget.suggestDialog' ).then( ( require ) => {
  require( 'ext.gadget.suggestDialog' ).toggle( button );
} );
```

`toggle` turns the mode on, or off when it is on. Give it a `Range` as a second argument to open the form for that text right away. The mode then ends when the form closes, with focus on that text. `button` gets `aria-pressed` while the mode is on and, when no `Range` was given, keyboard focus when it ends.

## Gotchas

- [`Gadget-suggest-text.js`](Gadget-suggest-text.js) must not use the DOM or `mw`, because `tests/js/suggest-text.test.js` runs it in Node.
- The passage is marked with the CSS Custom Highlight API. A browser without it still works, but shows no mark.
