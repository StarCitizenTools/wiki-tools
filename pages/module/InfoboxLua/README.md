# Module:InfoboxLua

Data-driven infobox system: pass a Lua table describing the infobox and get back rendered HTML with collapsible sections, tabbed images and subsections, and multi-column item layouts.

Required by [Module:WearableSet](https://starcitizen.tools/Module:WearableSet), [Module:Entity/Infobox](https://starcitizen.tools/Module:Entity/Infobox), [Module:Company](https://starcitizen.tools/Module:Company), [Module:CommLink](https://starcitizen.tools/Module:CommLink), and [Module:JumpPointMagazine](https://starcitizen.tools/Module:JumpPointMagazine); not invoked from templates.

## For module editors

### API

`p.render(data)` returns `<templatestyles>` + the infobox HTML, plus [Category:Infoboxes using placeholder image](https://starcitizen.tools/Category:Infoboxes_using_placeholder_image) when the header shows the placeholder on a page in a content namespace (`$wgContentNamespaces`, which includes Comm-Link and ORG). Schemas are defined in [Module:InfoboxLua/Types](https://starcitizen.tools/Module:InfoboxLua/Types) and enforced per component by [Module:InfoboxLua/Util](https://starcitizen.tools/Module:InfoboxLua/Util)'s `validateAndConstruct`.

**Infobox**: `title` (required), `annotation?` (a second name for the same subject, parenthesised after the title and kept out of the container's `aria-label`), `subtitle?`, `image?` (filename string or an Image table; the lone field with auto-discovery, see Gotchas), `imageUploadName?` (overrides the auto-discovery/upload convention base, default `'<page title> - infobox'`), `images?` (Image[], `src` required on each, rendered as tabs), `sections` (Section[]; required, an unguarded `ipairs` over it errors if omitted, though an empty array is fine), `class?`, `css?` (`{ property = value }`).

**Section**: `label?` (a nested subsection with no `label` is silently skipped), `content?` (wikitext), `items?` (Item[]), `sections?` (nested Section[], rendered as tabs, keyed only by `label`), `columns?` (default `1`), `collapsible?` (default `false`; not honoured on a nested subsection), `collapsed?` (default `false`; only takes effect when `collapsible = true`), `class?`.

**Item**: `content` (required, wikitext), `label?`, `class?`. [Module:InfoboxLua/Components/Item/Card](https://starcitizen.tools/Module:InfoboxLua/Components/Item/Card) (`getItemComponentData(data)`) composes a `label?` + `content?` + `items?` block into one Item, for a card-shaped entry nested inside a section's `items`.

**Image**: `src` (filename; required on every `images[]` entry, auto-discovered only for the top-level `image` field when omitted, see Gotchas), `overlay?` (wikitext), `label?` (tab label), `size?` (px, default `400`), `class?`.

### Gotchas

- `validateAndConstruct` raises a hard Lua error, not `nil`, for a missing required field or a key absent from the schema; a component's `if not x then return nil end` guard is unreachable dead code.
- Auto-discovery is a step `getContentHtml` in `InfoboxLua.lua` runs on the single `image` field before validation, probing `'<page title> - infobox.webp'`/`.png`/`.jpg` in that order ([Module:InfoboxLua/ImageResolver](https://starcitizen.tools/Module:InfoboxLua/ImageResolver)); finding none, it falls back to the placeholder image and marks the container `data-gadget-quantumupload-name` (+ `-categories`) for the QuantumUpload gadget's upload control. `images[]` entries skip this step entirely and are validated as given, so a missing `src` there is a hard error, not a fallback.
- The first rendered image carries `pageimage` (scores +1000 for [PageImages](https://www.mediawiki.org/wiki/Extension:PageImages), MediaWiki 1.44+); the upload placeholder carries `notpageimage` instead (-1000), so a page waiting on an image falls back to a real image elsewhere, or none.
