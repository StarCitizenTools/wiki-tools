# MediaWiki namespace: gadgets

The Star Citizen Wiki's gadgets: scripts and styles that add to a page in the browser. Each gadget has its own directory, with a README that says what it does and how to install it. The [page catalog](../README.md#gadgets) lists them all.

[`Gadgets-definition.wikitext`](Gadgets-definition.wikitext) is a copy of the registry, `MediaWiki:Gadgets-definition`. Gadgets it lists that have no directory here are maintained on the wiki.

## Conventions

- Name a gadget in lower camelCase (`quantumUpload`), and start each of its file names with that name (`blame-text.js`). A gadget copied from elsewhere may keep its own name. Renaming one resets the choice of everyone who turned it on or off, since preferences are stored by name.
- A directory has the gadget's name in the registry and holds the files on its registry line. Files keep their full page name: `blame/Gadget-blame-text.js` is `MediaWiki:Gadget-blame-text.js`.
- A gadget's README quotes its registry line. `mise run lint` fails when the two differ, or when a gadget directory has no README.
- A gadget reads its context from `data-gadget-<gadgetname>-<key>` attributes on the element it enhances, and its classes are `gadget-<gadgetname>-…`; `grep gadget-<name>-` finds every emitter and the owning gadget. Attribute segments stay lowercase in markup and are read as `el.dataset.gadget<Name><Key>`.
- Write new gadgets skin-portable: Codex `--color-*` and `--border-*` tokens with fallbacks, spacing in plain pixels, no Citizen-only tokens.
- Gadget JavaScript is tested with Node under `tests/js/` (`mise run test:js`); there is no on-wiki test surface for gadgets.
- Deploying a gadget means pushing each file to its `MediaWiki:` page and, for a new gadget, adding its registry line. A `Gadgets-definition` edit reaches every reader at once, so byte-verify the pushed files first.
