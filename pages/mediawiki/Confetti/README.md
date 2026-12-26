# Gadget-Confetti

Fires a burst of confetti after each saved edit. On the Citizen skin, readers can also run it from the command palette with `/confetti`.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* Confetti[ResourceLoader|default|dependencies=mediawiki.util|rights=edit]|Confetti.js|Lib-Canvas-Confetti.js
```

It works on any skin. `rights=edit` limits it to people who can edit.

## Usage

Another gadget can fire the same burst:

```js
mw.loader.using( 'ext.gadget.Confetti' ).then( () => {
  window.confettiFromPageSide();
} );
```

[Gadget-quantumUpload](../quantumUpload) does this after an upload, and [Gadget-suggestChangeDialog](../suggestChangeDialog) after a suggestion is sent.

## Gotchas

- [`Gadget-Lib-Canvas-Confetti.js`](Gadget-Lib-Canvas-Confetti.js) is an unmodified copy of canvas-confetti 1.9.3. To update it, replace the whole file.
