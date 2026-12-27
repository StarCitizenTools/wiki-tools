# Module:CiteLink

Turns a link into the template, title and access date of a citation. It backs the "From a link" item in the Cite menu, provided by [Gadget-citeLinkDialog](https://starcitizen.tools/MediaWiki:Gadget-citeLinkDialog.js).

## For module editors

This module holds only what every site shares. Each site it can cite has a module of its own, listed in `Module:CiteLink/config`. On this wiki that is `Module:CiteLink/RSI`.

### API

- `p.resolve(link, cited)` returns a table. `cited` is an optional list of links the page already cites.
  - If one of them leads to the same page, `cited` in the result is its position in the list, and nothing is looked up.
  - Otherwise the result is what the site module returned, with `ok` set to true.
  - When `ok` is false, `reason` is `invalid`, or `unsupported` with the accepted hosts in `sites`.
- `{{#invoke:CiteLink|json|<link>|<cited link>|...}}` returns the same table as JSON. Every link must be percent-encoded.

### Extending

To support another site, create a module that returns the table below and add its name to `Module:CiteLink/config`. To use this module on another wiki, replace the list in the config.

| Field | Use |
|---|---|
| `hosts` | The site's hosts. Each covers its subdomains. |
| `tracking` | Optional set of query parameters to remove from links, besides `utm_*`, `fbclid` and `gclid`. |
| `getPageKey(url)` | Optional. Returns text that is equal for two links to the same page, for sites where links to one page can differ. |
| `getCitation(url)` | Returns `template`, `params` as `{ name, value }` pairs in the order they are written, `titleParam` (the one that holds the title), `title`, `exact` (false when the title is a guess) and `source` (a name for the kind of page). The template must take the link in a parameter named `url`, or citations of the site are not found again. The gadget escapes only the title, so any other text from the site must be safe as wikitext. |

`url` has `link`, `host`, `path`, `segments` and `key`. Use `url.link` in the citation: it is cleaned and cannot break the template. `Module:CiteLink/Util` has helpers for today's date, a title guessed from a link, and JSON from [Extension:Apiunto](https://www.mediawiki.org/wiki/Extension:Apiunto).

### Gotchas

- Links that differ only in `http`, `www`, a slash at the end, tracking parameters or the order of parameters count as the same page on every site, even one without a module.
- `Module:CiteLink/RSI` looks up only Comm-Links and Galactapedia articles, through the `StarCitizenWikiAPI` source of Apiunto. Every other title is guessed from the link, and so are these when the lookup fails. Starmap links hold only codes, so their title is empty.
