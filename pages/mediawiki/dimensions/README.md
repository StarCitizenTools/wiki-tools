# Gadget-dimensions

Lets readers click a [Module:Dimensions](../../module/Dimensions) diagram to open a full 3D view of the object's size. This gadget only adds the button to the diagram; the view is [Gadget-dimensionsDialog](../dimensionsDialog), which loads on the first click.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* dimensions[ResourceLoader|default|hidden|package|categories=Pages using dimensions gadget|codexIcons=cdxIconFullscreen]|dimensions.js|dimensions.css
```

Before you use it:

- Install [Gadget-dimensionsDialog](../dimensionsDialog) and [Gadget-orbitCamera](../orbitCamera) too.
- Check that your version of [Extension:Gadgets](https://www.mediawiki.org/wiki/Extension:Gadgets) supports the `codexIcons` option.
- Put every page that has a diagram in `Category:Pages using dimensions gadget`, or change the category in the line above. Module:Dimensions adds the category itself.
- The interface text is in English, written directly in the script.

## Markup

The gadget works on any element with the class `t-dimensions` and these attributes:

| Attribute | Value |
|---|---|
| `data-length`, `data-width`, `data-height` | The object's size in metres. All three are required and must be above zero. |
| `data-gadget-dimensions-size` | `stowed` if this is the size when stored as cargo. Anything else counts as the physical size. |

Diagrams inside the same `.t-infobox` are treated as one object, so the view can use both sizes. A stowed diagram opens the view on its Fit tab, any other on Compare.
