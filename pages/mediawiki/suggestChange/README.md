# Gadget-suggestChange

Adds a "Suggest a change" button to articles and beside text the reader selects, for readers who spot a mistake but would rather not edit. This gadget only adds the buttons; picking a passage and sending the suggestion is [Gadget-suggestChangeDialog](../suggestChangeDialog), which loads on the first click.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* suggestChange[ResourceLoader|hidden|supportsUrlLoad|namespaces=0|categories=Ships|actions=view|dependencies=mediawiki.util,mediawiki.page.ready]|suggestChange.js|suggestChange.css
```

Before you use it:

- Install [Gadget-suggestChangeDialog](../suggestChangeDialog) and [Gadget-suggestChangeCore](../suggestChangeCore) too, and [Gadget-suggestChangeReview](../suggestChangeReview) for the people who answer suggestions.
- With this line the button appears only when `?withgadget=suggestChange` is in the address. Add `default` to show it to everyone.
- Change or remove `categories=Ships` to choose which articles have the button.
- The page button goes in the `p-views` menu. The icons need the Citizen skin; other skins show the label only.
- The button beside selected text appears only when the selection starts in the article and stays within one paragraph, list item or cell.
- The interface text is in English, written directly in the script.
