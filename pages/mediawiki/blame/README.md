# Gadget-blame

Shows who wrote each part of an article: "Blame this page" in the Tools menu colours every word by the editor who last changed it. A legend lists the editors and their share of the page.

Click a word to see its revision, date, edit summary and a link to the diff. With the keyboard, tab into the text, move with the arrow keys and press Enter. Words that come from a template or module are hatched, because the page's own history does not say who wrote them.

With [Gadget-selectionChips](../selectionChips) installed, select some text and press Blame in the bar that appears to see who wrote just that text. Text by several editors is listed part by part.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name. The exception is `Gadget-blame.wikitext`, which goes to `MediaWiki:Gadget-blame`: it is the description readers see in their preferences.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* blame[ResourceLoader|default|package|dependencies=mediawiki.util,mediawiki.api,mediawiki.page.ready|rights=verified-edit]|blame.js|blame-text.js|blame.css
```

Before you use it:

- Optional: install [Gadget-selectionChips](../selectionChips) for the Blame button beside selected text.
- Change `rights=verified-edit` to a right your wiki has. `verified-edit` is specific to the Star Citizen Wiki. To offer the gadget to everyone, remove `rights=`.
- The interface text is in English, written directly in the script.

## Gotchas

- The first blame of a page reads its whole history, even for a few selected words. The result is kept until the page is reloaded or edited.
- The page history comes from `Special:Export`. If the export fails or your wiki does not allow full-history exports, the gadget uses the revisions API instead.
- [`Gadget-blame-text.js`](Gadget-blame-text.js) must not use the DOM or `mw`, because `tests/js/blame-text.test.js` runs it in Node.
