# Module:CiteLink

Turns a link into the template, title and access date of a citation. It backs the "From a link" item in the Cite menu, provided by [Gadget-citeLinkDialog](https://starcitizen.tools/MediaWiki:Gadget-citeLinkDialog.js), and tells [Module:Cite web](https://starcitizen.tools/Module:Cite_web) what to show for a link.

## For module editors

This module holds only what every site shares. Each site with a title lookup or a look of its own has a module, listed in `Module:CiteLink/config`. On this wiki that is `Module:CiteLink/RSI`. Every other link is cited without a title, with the `template` in the config.

### API

- `p.resolve(link, cited)` returns a table. `cited` is an optional list of links the page already cites.
  - If one of them leads to the same page, `cited` in the result is its position in the list, and nothing is looked up.
  - Otherwise the result has `template`, `params` as `{ name, value }` pairs in the order they are written, `titleParam` (the one that holds the title), `title`, `exact` (false when the title is a guess or missing) and `source` (the kind of page, or else the domain).
  - When `ok` is false, `reason` is `invalid`, or `unsupported` with the accepted hosts in `sites`. No link is `unsupported` while the config has a `template`.
- `p.escape(link)` returns the link safe to use in wikitext, with nothing removed, or nil when the text is not a link.
- `p.describe(link)` returns what a citation can show without a lookup: `link`, `short` (the link without `https://` and cut to length), `domain`, and for a known site `icon`, `label` and `title`. It returns nil when the text is not a link.
- `{{#invoke:CiteLink|json|<link>|<cited link>|...}}` returns the same table as JSON. Every link must be percent-encoded.

### Extending

To support another site, create a module that returns the table below and add its name to `Module:CiteLink/config`. Only `hosts` is required. To use this module on another wiki, replace the values in the config.

| Field | Use |
|---|---|
| `hosts` | The site's hosts. Each covers its subdomains. |
| `tracking` | Optional set of query parameters to remove from links, besides `utm_*`, `fbclid` and `gclid`. |
| `getPageKey(url)` | Optional. Returns text that is equal for two links to the same page, for sites where links to one page can differ. |
| `icon` | Optional logo in front of a citation, as `{ file, label }`. Use a dark shape in one color, because its colors are inverted in dark mode. |
| `describe(url)` | Optional. Returns `label`, the kind of page, which replaces the domain, and `title`, a guess from the link. It runs each time a citation is rendered, so it must not look anything up. |
| `fetchTitle(url)` | Optional. Asks the site for the title and returns it as plain text, or nil. |
| `template` | Optional citation template for the site, as `{ name, title, date }` with the names of its parameters. It must take the link in a parameter named `url`, or citations of the site are not found again. |

`url` has `link`, `host`, `domain`, `path`, `segments` and `key`. `Module:CiteLink/Util` has helpers for a title guessed from a link and for JSON from [Extension:Apiunto](https://www.mediawiki.org/wiki/Extension:Apiunto).

### Gotchas

- Links that differ only in `http`, `www`, a slash at the end, tracking parameters or the order of parameters count as the same page on every site, even one without a module.
- `Module:CiteLink/RSI` looks up only Comm-Links and Galactapedia articles, through the `StarCitizenWikiAPI` source of Apiunto. Every other title is guessed from the link, and so are these when the lookup fails. Starmap links hold only codes, so their title is empty.
