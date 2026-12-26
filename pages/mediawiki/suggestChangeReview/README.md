# Gadget-suggestChangeReview

Adds **Mark done**, **Decline** and **Reopen** buttons to the suggestions on a talk page. Each button changes the suggestion's status and posts a signed reply in one edit.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* suggestChangeReview[ResourceLoader|default|hidden|package|namespaces=1|categories=Open suggestions,Closed suggestions|actions=view|rights=verified-edit|dependencies=ext.gadget.suggestChangeCore,mediawiki.api,mediawiki.Title]|suggestChangeReview.js|suggestChangeReview-wikitext.js|suggestChangeReview.css
```

Before you use it:

- Install [Gadget-suggestChangeCore](../suggestChangeCore) and [Template:Suggested change](../../template/Suggested%20change).
- The template puts a talk page in the two categories above, so the gadget loads only where there is a suggestion.
- Change `rights=verified-edit` to a right your trusted editors have. It only decides who sees the buttons: anyone who can edit the talk page can still change a status by hand.
- The interface text is in English, written directly in the script.

## Markup

| Attribute | Value |
|---|---|
| `data-gadget-suggestchangereview-status` | On the suggestion's box: `open`, `done` or `declined`. **Reopen** goes before the last element of the `<summary>` inside it. |
| `data-gadget-suggestchangereview-buttons` | On an element inside the box: the other buttons go at its start. Without it, they go at the end of the box. |
| `data-gadget-suggestchangereview-section` | Around the link that edits the article: the anchor of the section it should open. |

## Gotchas

- Each suggestion needs a level 2 section of its own with one `{{Suggested change}}` that has a `status`. Otherwise the gadget asks for an edit by hand.
- [`Gadget-suggestChangeReview-wikitext.js`](Gadget-suggestChangeReview-wikitext.js) must not use the DOM or `mw`, because `tests/js/suggestChangeReview-wikitext.test.js` runs it in Node.
