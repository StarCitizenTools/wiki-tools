# Template:Cite web

Cites any page on the web from its link, inside a `<ref>` tag. In VisualEditor, "Website" in the Cite menu fills it in for you.

## Usage

Only the link is required. Without a title, the reader sees a short form of the link.

| Wikitext | Result |
|---|---|
| <syntaxhighlight inline lang="wikitext">{{Cite web\|url=https://cloudimperiumgames.com/blog/corporate/cloud-imperium-financials-for-2020\|title=Cloud Imperium Financials for 2020\|accessdate=2026-03-18}}</syntaxhighlight> | {{Cite web\|url=https://cloudimperiumgames.com/blog/corporate/cloud-imperium-financials-for-2020\|title=Cloud Imperium Financials for 2020\|accessdate=2026-03-18}} |
| <syntaxhighlight inline lang="wikitext">{{Cite web\|url=https://twitter.com/geriodin84/status/1111762649442856960\|accessdate=2026-10-05}}</syntaxhighlight> | {{Cite web\|url=https://twitter.com/geriodin84/status/1111762649442856960\|accessdate=2026-10-05}} |
| <syntaxhighlight inline lang="wikitext">{{Cite web\|url=https://youtu.be/n1Fjctpk2qU?t=395\|title=Inside Star Citizen: Finding the North Star\|author=Star Citizen\|accessdate=2026-12-27}}</syntaxhighlight> | {{Cite web\|url=https://youtu.be/n1Fjctpk2qU?t=395\|title=Inside Star Citizen: Finding the North Star\|author=Star Citizen\|accessdate=2026-12-27}} |

## Parameters

| Name | Label | Type | Required | Default | Description | Example | Aliases |
|------|-------|------|----------|---------|-------------|---------|---------|
| `url` | Link | url | Yes |  | The link to the page. | `https://cloudimperiumgames.com/blog/corporate/cloud-imperium-financials-for-2020` | `1` |
| `title` | Title | string | No | (a short form of the link) | The title of the page. | `Cloud Imperium Financials for 2020` | `text` |
| `author` | Author | string | No |  | Who made the page, such as a writer or a YouTube channel. | `Star Citizen` |  |
| `date` | Published | date | No |  | The day the page was published, as YYYY-MM-DD. | `2021-11-24` |  |
| `accessdate` | Retrieved | date | No |  | The day you read the page, as YYYY-MM-DD. This is not the day it was published. | `2026-03-18` | `access-date` |
| `archiveurl` | Archive link | url | No |  | The link to an archived copy, for a page that has changed or is gone. | `https://web.archive.org/web/20210101000000/https://example.org/` | `archive-url` |
| `archivedate` | Archive date | date | No | (taken from a Wayback Machine link) | The day the archived copy was made, as YYYY-MM-DD. | `2021-01-01` | `archive-date` |
| `urlstatus` | Link status | string | No |  | Write `dead` when the page is gone. The title then leads to the archived copy. | `dead` | `url-status` |

<!-- templatedata: suggestedvalues urlstatus = dead; live -->

## Behavior

- The domain is shown after the title. For pages on robertsspaceindustries.com it is replaced by the RSI logo and the kind of page, such as Comm-Link, and a missing title is guessed from the link.
- For a YouTube link that starts partway into the video, the start time is shown after the title, such as "(6:35)".
- A citation of a YouTube video with a publication date shows only that date, not the day it was retrieved.
- A link that contains an equals sign, such as most YouTube links, needs `url=` in front of it.
- Tracking parameters such as `utm_source` are removed from the link. Links to YouTube videos, such as `youtu.be` links, all become `youtube.com/watch` links.
- With `urlstatus=dead` the title leads to the archived copy, and the page itself is linked as "Original". With any other status, or none, the title leads to the page, so an archived copy can be added before the page is gone.
- A dead link without an archived copy is marked "Dead link" and puts the article in [Category:Pages with unarchived dead links](https://starcitizen.tools/Category:Pages_with_unarchived_dead_links).
- Citations copied from Wikipedia work, but show only the parameters above.

## See also

- [Template:Cite RSI](https://starcitizen.tools/Template:Cite_RSI), for robertsspaceindustries.com.
- [Template:Cite game](https://starcitizen.tools/Template:Cite_game), for something seen in the game.
- [Template:Cite Jump Point](https://starcitizen.tools/Template:Cite_Jump_Point), for Jump Point magazine.
- [Module:CiteWeb](https://starcitizen.tools/Module:CiteWeb), implementation.
