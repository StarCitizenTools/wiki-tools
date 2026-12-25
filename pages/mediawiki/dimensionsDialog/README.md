# Gadget-dimensionsDialog

A 3D view of an object's size, opened by [Gadget-dimensions](../dimensions). It is loaded only when a reader opens it.

The view has two modes:

- **Compare** shows the object beside a person, a banana or cargo containers, at its physical size.
- **Fit** tests the object's stowed size against cargo containers and vehicle cargo grids. A grid can hold an object securely, hold it only loose (there is room, but the object is outside the grid's item limits), or be too small.

If an object has only one of the two sizes, both modes use it.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* dimensionsDialog[ResourceLoader|hidden|package|dependencies=ext.gadget.orbitCamera|codexIcons=cdxIconAdd,cdxIconCheck,cdxIconClose,cdxIconNext,cdxIconPrevious,cdxIconSearch]|dimensionsDialog.js|dimensions-geometry.js|dimensions-spaces.js|dimensionsDialog.css
```

Before you use it:

- Install [Gadget-orbitCamera](../orbitCamera), which moves the 3D scene.
- Check that your version of [Extension:Gadgets](https://www.mediawiki.org/wiki/Extension:Gadgets) supports the `codexIcons` option.
- Choose your own objects: `REFERENCES` and `CONTAINERS` in [`Gadget-dimensions-geometry.js`](Gadget-dimensions-geometry.js) list what an object is compared with.
- Supply the vehicle cargo grids, or remove their groups from `GROUPS` in [`Gadget-dimensions-spaces.js`](Gadget-dimensions-spaces.js). They are read from the `cargo_grid` and `entity` tables of [Extension:Bucket](https://www.mediawiki.org/wiki/Extension:Bucket).
- The interface text is in English, written directly in the script.

## Usage

Another gadget can open the view directly:

```js
mw.loader.using( 'ext.gadget.dimensionsDialog' ).then( ( require ) => {
  require( 'ext.gadget.dimensionsDialog' ).open( subject, mode, opener );
} );
```

| Argument | Value |
|---|---|
| `subject` | `{ name, physical, stowed }`. Each size is `{ length, width, height }` in metres, or `null`. |
| `mode` | `'compare'` or `'fit'`. |
| `opener` | The element that gets keyboard focus back when the view closes. |

## Gotchas

- `Gadget-dimensions-geometry.js` and `Gadget-dimensions-spaces.js` must not use the DOM or `mw`, because the tests in `tests/js/` run them in Node.
- `CONTAINERS` repeats the sizes in `BOX_DIMENSIONS` in `Module:Entity/Related`. Change both together.
