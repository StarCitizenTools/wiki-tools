# Gadget-orbitCamera

A library that lets readers turn, zoom and pan a 3D scene built with CSS. It does nothing by itself; other gadgets load it.

| Action | Mouse | Touch |
|---|---|---|
| Turn | Drag | Drag with one finger |
| Zoom | Wheel | Pinch |
| Pan | Right-drag or Shift-drag | Drag with two fingers |

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* orbitCamera[ResourceLoader|hidden|package]|orbitCamera.js|orbitCamera-math.js
```

It works on any wiki and skin.

## Usage

In `MediaWiki:Gadgets-definition`, give your gadget the `package` option and add `ext.gadget.orbitCamera` to its `dependencies`. Then:

```js
const OrbitCamera = require( 'ext.gadget.orbitCamera' );

const camera = new OrbitCamera( viewport, scene, {
  presets: {
    '3d': { tilt: 58, spin: -38 },
    top: { tilt: 0, spin: 0 }
  },
  initial: '3d'
} );
camera.setContent( { size, center, buildScale }, { fit: true } );
```

| Name | Value |
|---|---|
| `viewport` | The element that receives the gestures. It must be positioned. |
| `scene` | The element the camera moves, placed at the centre of the viewport. |
| `presets` | Named views, with angles in degrees. A `tilt` of 0 looks straight down and 90 is level. |
| `initial` | The preset to start with. |
| `size`, `center` | The content's size and centre, each `{ x, y, z }` in the scene's own units. |
| `buildScale` | How many pixels per unit the scene was built at. |

The constructor's comment in [`Gadget-orbitCamera.js`](Gadget-orbitCamera.js) lists the optional settings.

| Method | Does |
|---|---|
| `setContent( content, options )` | Sets the content's size and centre, and fits it with `{ fit: true }`. |
| `setPreset( name )` | Turns to a named view and fits the content. |
| `setInset( top, bottom )` | Keeps space clear at the top and bottom, in pixels, for text over the scene. |
| `fit()` | Centres the content and fits it to the viewport. |
| `zoomBy( factor )` | Zooms about the centre of the viewport. |
| `resize()` | Refits the content, unless the reader has zoomed or panned. |
| `destroy()` | Removes the camera's event listeners. |

## Gotchas

- Zooming also scales borders and backgrounds. To keep them sharp, rebuild the scene at the new scale in the `onSettle` callback, which runs when a movement ends.
- The camera does not notice when the viewport changes size. Call `resize()` yourself.
- [`Gadget-orbitCamera-math.js`](Gadget-orbitCamera-math.js) must not use the DOM or `mw`, because `tests/js/orbitCamera-math.test.js` runs it in Node.
