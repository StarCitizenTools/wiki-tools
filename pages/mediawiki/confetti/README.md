# Gadget-confetti

Fires a burst of confetti after each saved edit. On the Citizen skin, readers can also run it from the command palette with `/confetti`.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* confetti[ResourceLoader|default|dependencies=mediawiki.util|rights=edit]|confetti.js|confetti-lib.js
```

It works on any skin. `rights=edit` limits it to people who can edit.

## Usage

Another gadget can fire the same burst:

```js
mw.loader.using( 'ext.gadget.confetti' ).then( () => {
  window.confettiFromPageSide();
} );
```

[Gadget-quantumUpload](../quantumUpload) does this after an upload, and [Gadget-suggestDialog](../suggestDialog) after a suggestion is sent.

## Gotchas

- [`Gadget-confetti-lib.js`](Gadget-confetti-lib.js) is an unmodified copy of canvas-confetti 1.9.3. To update it, replace the whole file.
