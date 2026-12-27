# Gadget-citeWeb

Adds "From a link" to the Cite menu in VisualEditor, which turns a link into a finished citation. This gadget only makes the editor load [Gadget-citeWebDialog](../citeWebDialog), which holds the menu item and its dialog.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* citeWeb[ResourceLoader|default|hidden|rights=edit]|citeWeb.js
```

Before you use it:

- Install [Gadget-citeWebDialog](../citeWebDialog) and everything it needs.
- Install [Extension:VisualEditor](https://www.mediawiki.org/wiki/Extension:VisualEditor). The menu item appears in both its visual and source modes, but not in the classic wikitext editor.
- With this line everyone who can edit gets the menu item, and it is not listed in their preferences. To let people turn it off, remove `hidden` and describe the gadget on `MediaWiki:Gadget-citeWeb`.
