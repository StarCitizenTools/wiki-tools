# Module:CiteWeb

Cites a page on the web from its link. It shows the title, where the page is and when it was retrieved, and it fills in the citation for "From a link" in VisualEditor.

Editors use this through `{{Cite web}}` and `{{Cite RSI}}`; see [Template:Cite web](https://starcitizen.tools/Template:Cite_web) and [Template:Cite RSI](https://starcitizen.tools/Template:Cite_RSI). "From a link" is provided by [Gadget-citeWebDialog](https://starcitizen.tools/MediaWiki:Gadget-citeWebDialog.js).

## For module editors

- `Module:CiteWeb` renders the citation.
- `Module:CiteWeb/Link` works out what a link is. It holds what every site shares.
- `Module:CiteWeb/config` lists the site modules. Each site with a title lookup or a look of its own has one. Every other link is cited without a title, with the `template` in the config.
- `Module:CiteWeb/RSI` is the site module for robertsspaceindustries.com, and renders `{{Cite RSI}}`.

### API

Module:CiteWeb and Module:CiteWeb/RSI:

- `p.main(frame)` is the `#invoke` entry point. It reads the arguments via [Module:Arguments](https://starcitizen.tools/Module:Arguments) and calls `render`.
- `p.render(args)` returns the citation as wikitext, with its `<templatestyles>` tag. `args` takes the parameters of the template, without blank values. A missing or invalid link gives an error message and not a script error.

Module:CiteWeb/Link:

- `p.resolve(link, cited)` returns a table. `cited` is an optional list of links the page already cites.
  - If one of them leads to the same page, `cited` in the result is its position in the list, and nothing is looked up.
  - Otherwise the result has `template`, `params` as `{ name, value }` pairs in the order they are written, `titleParam` (the one that holds the title), `title`, `exact` (false when the title is a guess or missing) and `source` (the kind of page, or else the domain).
  - When `ok` is false, `reason` is `invalid`, or `unsupported` with the accepted hosts in `sites`. No link is `unsupported` while the config has a `template`.
- `p.escape(link)` returns the link safe to use in wikitext, with nothing removed, or nil when the text is not a link.
- `p.describe(link)` returns what a citation can show without a lookup: `link`, `short` (the link without `https://` and cut to length), `domain`, and for a known site `icon`, `label` and `title`. It returns nil when the text is not a link.
- `{{#invoke:CiteWeb/Link|json|<link>|<cited link>|...}}` returns the same table as JSON. Every link must be percent-encoded.

### Extending

To support another site, create a module that returns the table below and add its name to `Module:CiteWeb/config`. Only `hosts` is required. To use this module on another wiki, replace the values in the config.

| Field | Use |
|---|---|
| `hosts` | The site's hosts. Each covers its subdomains. |
| `tracking` | Optional set of query parameters to remove from links, besides `utm_*`, `fbclid` and `gclid`. |
| `getPageKey(url)` | Optional. Returns text that is equal for two links to the same page, for sites where links to one page can differ. |
| `icon` | Optional logo in front of a citation, as `{ file, label }`. Use a dark shape in one color, because its colors are inverted in dark mode. |
| `describe(url)` | Optional. Returns `label`, the kind of page, which replaces the domain, and `title`, a guess from the link. It runs each time a citation is rendered, so it must not look anything up. |
| `fetchTitle(url)` | Optional. Asks the site for the title and returns it as plain text, or nil. |
| `template` | Optional citation template for the site, as `{ name, title, date }` with the names of its parameters. It must take the link in a parameter named `url`, or citations of the site are not found again. |

`url` has `link`, `host`, `domain`, `path`, `segments` and `key`. `Module:CiteWeb/Util` has helpers for a title guessed from a link and for JSON from [Extension:Apiunto](https://www.mediawiki.org/wiki/Extension:Apiunto).

### Gotchas

- Links that differ only in `http`, `www`, a slash at the end, tracking parameters or the order of parameters count as the same page on every site, even one without a module.
- `Module:CiteWeb/RSI` looks up only Comm-Links and Galactapedia articles, through the `StarCitizenWikiAPI` source of Apiunto. Every other title is guessed from the link, and so are these when the lookup fails. Starmap links hold only codes, so their title is empty.
- `{{Cite RSI}}` leaves a link to another site as it is, because many articles cite videos with it.
- In `{{Cite RSI}}`, `text` wins over `title`, because citations that give both have the wording for readers in `text`. Anything after the first space in `url` is dropped, because some citations have a label there.
