# Gadget-citeLink

Adds "From a link" to the Cite menu in VisualEditor, which turns a link into a finished citation. This gadget only makes the editor load [Gadget-citeLinkDialog](../citeLinkDialog), which holds the menu item and its dialog.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* citeLink[ResourceLoader|default|rights=edit]|citeLink.js
```

Before you use it:

- Install [Gadget-citeLinkDialog](../citeLinkDialog) and everything it needs.
- Install [Extension:VisualEditor](https://www.mediawiki.org/wiki/Extension:VisualEditor). The menu item appears in both its visual and source modes, but not in the classic wikitext editor.
- With this line everyone who can edit gets the menu item. Logged-in users can turn it off in their preferences, where `MediaWiki:Gadget-citeLink` is its description.
