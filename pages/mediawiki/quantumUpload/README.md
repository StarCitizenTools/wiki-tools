# Gadget-quantumUpload

Adds an "Add image" button to the placeholder in an infobox that has no image. An editor picks or drops a file, checks the preview and publishes it without leaving the page.

The gadget then purges the page so that the infobox can find the new file.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* quantumUpload[ResourceLoader|default|dependencies=mediawiki.api,mediawiki.notification|rights=verified-edit]|quantumUpload.js|quantumUpload.css
```

Before you use it:

- Change `rights=verified-edit` to a right your wiki has. `verified-edit` is specific to the Star Citizen Wiki.
- Make your infobox mark its placeholder (see below) and look for a file with that name. [Module:InfoboxLua](../../module/InfoboxLua) does both on the Star Citizen Wiki.
- Create the templates used on the new file page: `{{Information}}`, `{{en}}`, `{{own}}` and `{{Cc-by-sa-4.0}}`. To use others, change `LICENSE_TEMPLATE` and `buildPageText` in [`Gadget-quantumUpload.js`](Gadget-quantumUpload.js).
- Make sure Codex button styles (`cdx-button`) are loaded on the page. The gadget does not load them.
- For confetti after an upload, install [Gadget-Confetti](../Confetti). It is optional.
- The interface text is in English, written directly in the script.

## Markup

Add these attributes to the element that holds the placeholder image. Give that element the class `t-infobox-image-container--placeholder` or your own `position: relative`, because the button is positioned over it.

| Attribute | Value |
|---|---|
| `data-gadget-quantumupload-name` | Name for the new file, without its extension. Required. |
| `data-gadget-quantumupload-categories` | Categories for the file page, separated by `\|`. |
| `data-gadget-quantumupload-desc` | Description for the file page. |
| `data-gadget-quantumupload-license` | License template to use instead of `Cc-by-sa-4.0`. |

Every uploaded file is also added to `Category:Images uploaded via QuantumUpload`.
