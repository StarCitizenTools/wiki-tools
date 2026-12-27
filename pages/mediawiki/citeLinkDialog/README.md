# Gadget-citeLinkDialog

The "From a link" item in VisualEditor's Cite menu, loaded by [Gadget-citeLink](../citeLink). The editor pastes a link, the wiki looks up the title, and the dialog inserts a reference with the citation template filled in. When the page already cites the link, that reference is used again.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* citeLinkDialog[ResourceLoader|hidden|package|dependencies=ext.cite.visualEditor,ext.visualEditor.mwtransclusion,mediawiki.api]|citeLinkDialog.js|citeLinkDialog-wikitext.js
```

Before you use it:

- Install [Gadget-citeLink](../citeLink), which loads this gadget.
- Install [Module:CiteLink](../../module/CiteLink), and set up its list of sites. It decides which links are accepted, which template cites them, what the title is, and whether two links lead to the same page.
- Install [Extension:VisualEditor](https://www.mediawiki.org/wiki/Extension:VisualEditor), [Extension:Cite](https://www.mediawiki.org/wiki/Extension:Cite) and [Extension:Scribunto](https://www.mediawiki.org/wiki/Extension:Scribunto).
- The interface text is in English, written directly in the script.
## Gotchas

- [`Gadget-citeLinkDialog-wikitext.js`](Gadget-citeLinkDialog-wikitext.js) must not use the DOM or `mw`, because `tests/js/citeLinkDialog-wikitext.test.js` runs it in Node.
- Pressing Enter before the lookup ends inserts the citation once the title is found. A guessed or missing title always waits for the editor. A missing one may stay empty, but a guessed one must be kept or replaced, because the citation template guesses the same title again when it has none.
- A reference is used again only when it holds one template with a `url` parameter, or one link, and nothing else. References in a named group are left alone.
- Only references the editor can see are found. Those inside a template, such as an infobox, are missed in visual mode, and those in other sections are missed when one section is edited in source mode.
- In source mode, using a reference without a name again adds a name such as `:0` to it, as VisualEditor does in visual mode. When one section is edited the name is longer, because the names in other sections are unknown.
- Brackets, braces and pipes in a title are saved as character entities, because they would break the template or its link.