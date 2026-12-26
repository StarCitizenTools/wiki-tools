# Gadget-suggest

Adds a "Suggest change" button to articles, for readers who spot a mistake but would rather not edit. This gadget only adds the button; picking a passage and sending the suggestion is [Gadget-suggestDialog](../suggestDialog), which loads on the first click.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* suggest[ResourceLoader|default|namespaces=0|actions=view|dependencies=mediawiki.util]|suggest.js
```

Before you use it:

- Install [Gadget-suggestDialog](../suggestDialog) and [Gadget-suggestCore](../suggestCore) too, and [Gadget-suggestReview](../suggestReview) for the people who answer suggestions.
- Optional: install [Gadget-selectionChips](../selectionChips) for a second Suggest button beside selected text. It appears only when the text stays within one paragraph, list item or cell.
- With this line everyone gets the button on every article. Logged-in users can turn it off in their preferences, where `MediaWiki:Gadget-suggest` is its description.
- Add `categories=` to limit it to the articles in some categories.
- The page button goes in the `p-views` menu. The icons need the Citizen skin; other skins show the label only.
- The interface text is in English, written directly in the script.
