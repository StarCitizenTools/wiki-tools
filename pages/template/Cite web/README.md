# Template:Cite web

Cites any page on the web from its link, inside a `<ref>` tag. In VisualEditor, "From a link" in the Cite menu fills it in for you.

## Usage

Only the link is required. Without a title, the reader sees a short form of the link.

| Wikitext | Result |
|---|---|
| <syntaxhighlight inline lang="wikitext">{{Cite web\|url=https://cloudimperiumgames.com/blog/corporate/cloud-imperium-financials-for-2020\|title=Cloud Imperium Financials for 2020\|accessdate=2026-03-18}}</syntaxhighlight> | {{Cite web\|url=https://cloudimperiumgames.com/blog/corporate/cloud-imperium-financials-for-2020\|title=Cloud Imperium Financials for 2020\|accessdate=2026-03-18}} |
| <syntaxhighlight inline lang="wikitext">{{Cite web\|url=https://twitter.com/geriodin84/status/1111762649442856960\|accessdate=2026-10-05}}</syntaxhighlight> | {{Cite web\|url=https://twitter.com/geriodin84/status/1111762649442856960\|accessdate=2026-10-05}} |

## Parameters

| Name | Label | Type | Required | Default | Description | Example | Aliases |
|------|-------|------|----------|---------|-------------|---------|---------|
| `url` | Link | url | Yes |  | The link to the page. | `https://cloudimperiumgames.com/blog/corporate/cloud-imperium-financials-for-2020` | `1` |
| `title` | Title | string | No | (a short form of the link) | The title of the page. | `Cloud Imperium Financials for 2020` | `text` |
| `accessdate` | Retrieved | date | No |  | The day you read the page, as YYYY-MM-DD. This is not the day it was published. | `2026-03-18` | `access-date` |
| `archiveurl` | Archive link | url | No |  | The link to an archived copy, for a page that has changed or is gone. | `https://web.archive.org/web/20210101000000/https://example.org/` | `archive-url` |
| `archivedate` | Archive date | date | No |  | The day the archived copy was made, as YYYY-MM-DD. | `2021-01-01` | `archive-date` |

## Behavior

- The domain follows the title. For pages on robertsspaceindustries.com it is replaced by the RSI logo and the kind of page, such as Comm-Link, and a missing title is guessed from the link.
- A link that contains an equals sign, such as most YouTube links, needs `url=` in front of it.
- Tracking parameters such as `utm_source` are removed from the link.
- Citations copied from Wikipedia work, but show only the parameters above.

## See also

- [Template:Cite RSI](https://starcitizen.tools/Template:Cite_RSI), for robertsspaceindustries.com.
- [Template:Cite game](https://starcitizen.tools/Template:Cite_game), for something seen in the game.
- [Module:Cite web](https://starcitizen.tools/Module:Cite_web), implementation.
