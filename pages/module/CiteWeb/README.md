# Module:CiteWeb

Cites a page on the web from its link. It shows the title, who made the page, where it is and when it was retrieved, and it fills in the citation for "Website" in VisualEditor's Cite menu.

Editors use this through `{{Cite web}}` and `{{Cite RSI}}`; see [Template:Cite web](https://starcitizen.tools/Template:Cite_web) and [Template:Cite RSI](https://starcitizen.tools/Template:Cite_RSI). "Website" is provided by [Gadget-citeWebDialog](https://starcitizen.tools/MediaWiki:Gadget-citeWebDialog.js).

## For module editors

- `Module:CiteWeb` renders the citation.
- `Module:CiteWeb/Layout` is the look of a citation. [Module:CiteGame](https://starcitizen.tools/Module:CiteGame) and [Module:CiteJumpPoint](https://starcitizen.tools/Module:CiteJumpPoint) use it too.
- `Module:CiteWeb/Link` works out what a link is. It holds what every site shares.
- `Module:CiteWeb/config` lists the site modules. Each site with a title lookup or a look of its own has one. Every other link is cited without a title, with the `template` in the config.
- `Module:CiteWeb/RSI` is the site module for robertsspaceindustries.com, and renders `{{Cite RSI}}`.
- `Module:CiteWeb/YouTube` is the site module for YouTube.

### API

Module:CiteWeb and Module:CiteWeb/RSI:

- `p.main(frame)` is the `#invoke` entry point. It reads the arguments via [Module:Arguments](https://starcitizen.tools/Module:Arguments) and calls `render`.
- `p.render(args)` returns the citation as wikitext, with its `<templatestyles>` tag. `args` takes the parameters of the template, without blank values. A missing or invalid link gives an error message and not a script error.

Module:CiteWeb/Link:

- `p.resolve(link, cited)` returns a table. `cited` is an optional list of links the page already cites.
  - If one of them leads to the same page, `cited` in the result is its position in the list, and nothing is looked up.
  - Otherwise the result has `template`, `params` as `{ name, value }` pairs in the order they are written (plain text to escape, except that `url` is ready for wikitext), `titleParam` (the one that holds the title), `title`, `exact` (false when the title is a guess or missing) and `source` (the kind of page, or else the domain).
  - When `ok` is false, `reason` is `invalid`, or `unsupported` with the accepted hosts in `sites`. No link is `unsupported` while the config has a `template`.
- `p.escape(link)` returns the link safe to use in wikitext, with nothing removed, or nil when the text is not a link.
- `p.describe(link)` returns what a citation can show without a lookup: `link`, `short` (the link without `https://` and cut to length), `domain`, and for a known site `icon`, `label`, `title`, `time` and `unchanging`. It returns nil when the text is not a link.
- `{{#invoke:CiteWeb/Link|json|<link>|<cited link>|...}}` returns the same table as JSON. Every link must be percent-encoded.

Module:CiteWeb/Layout:

- `p.render(citation)` returns a citation as wikitext, with its `<templatestyles>` tag. `citation` has `class` (the kind of source), an optional `icon`, `title`, an optional `note` that stays with the title, and `details`, a list of the parts after it. All text in it is wikitext.
- `p.formatDate(text)` returns a date, with its label, as a part for `details`.
- `p.formatError(message)` returns an error message.

### Extending

To support another site, create a module that returns the table below and add its name to `Module:CiteWeb/config`. Only `hosts` is required. To use this module on another wiki, replace the values in the config.

| Field | Use |
|---|---|
| `hosts` | The site's hosts. Each covers its subdomains. |
| `tracking` | Optional set of query parameters to remove from links, besides `utm_*`, `fbclid` and `gclid`. |
| `getCanonicalLink(url)` | Optional. Returns the one form that every link to the page gets, or nil to keep the link. The citation shows and saves that form. |
| `getPageKey(url)` | Optional. Returns text that is equal for two links to the same page, for sites where links to one page can differ. |
| `icon` | Optional logo in front of a citation, as `{ class, label }`. In `Module:CiteWeb/styles.css`, give the class the `width` of the logo at a height of 11px, and its file as `mask-image`. Only the shape of the file shows, in a subtle text color. |
| `describe(url)` | Optional. Returns `label`, the kind of page, which replaces the domain, `title`, a guess from the link, `time`, where the link starts a recording, and `unchanging`, true for a page that stays as it was published. Such a page shows its access date only when it has no publication date. It runs each time a citation is rendered, so it must not look anything up. |
| `fetchPage(url)` | Optional. Asks the site about the page and returns `title`, `author` and `published` (as YYYY-MM-DD) as plain text, or nil. |
| `template` | Optional citation template for the site, as `{ name, title, author, published, date }` with the names of its parameters. `date` takes the access date. `author` and `published` are optional. It must take the link in a parameter named `url`, or citations of the site are not found again. |

`url` has `link`, `host`, `domain`, `path`, `segments` and `key`. `Module:CiteWeb/Util` has helpers for a title guessed from a link and for JSON from [Extension:Apiunto](https://www.mediawiki.org/wiki/Extension:Apiunto).

### Gotchas

- `[[Category:Pages with unarchived dead links]]` is added only on content pages, so the examples on template pages stay out of it.
- The archive date is read only from links to `web.archive.org` with a full date. Other archives need `archivedate`.
- Links that differ only in `http`, `www`, a slash at the end, tracking parameters or the order of parameters count as the same page on every site, even one without a module.
- `Module:CiteWeb/RSI` looks up only Comm-Links and Galactapedia articles, through the `StarCitizenWikiAPI` source of Apiunto. Every other title is guessed from the link, and so are these when the lookup fails. Starmap links hold only codes, so their title is empty.
- `Module:CiteWeb/YouTube` looks up the title, the channel and the publication date through a source of Apiunto named `YouTube`, whose `baseUrl` is `https://youtube.googleapis.com/youtube/v3/`. It needs an API key for the YouTube Data API, which has a daily quota. When the lookup fails, the title is empty.
- The publication date is the day in UTC, so it can differ by one from the day YouTube shows.
- Every link to a video becomes `https://www.youtube.com/watch?v=<id>`, with only the start time and a linked comment kept.
- Two links to one video that start at different times count as different pages, because they support different statements.
- `{{Cite RSI}}` leaves a link to another site as it is, because many articles cite videos with it.
- In `{{Cite RSI}}`, `text` wins over `title`, because citations that give both have the wording for readers in `text`. Anything after the first space in `url` is dropped, because some citations have a label there.
