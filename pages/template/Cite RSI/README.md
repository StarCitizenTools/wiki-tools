# Template:Cite RSI

Cites any page on [robertsspaceindustries.com](https://robertsspaceindustries.com), such as a Comm-Link, Galactapedia article or Spectrum thread, inside a `<ref>` tag. In VisualEditor, "Website" in the Cite menu fills it in for you.

## Usage

| Wikitext | Result |
|---|---|
| <syntaxhighlight inline lang="wikitext">{{Cite RSI\|url=https://robertsspaceindustries.com/comm-link/spectrum-dispatch/17143-Galactic-Guide-Gliese-System\|text=Galactic Guide: Gliese System\|accessdate=2019-07-29}}</syntaxhighlight> | {{Cite RSI\|url=https://robertsspaceindustries.com/comm-link/spectrum-dispatch/17143-Galactic-Guide-Gliese-System\|text=Galactic Guide: Gliese System\|accessdate=2019-07-29}} |
| <syntaxhighlight inline lang="wikitext">{{Cite RSI\|url=https://robertsspaceindustries.com/comm-link/14399-Star-Citizen-Patch-V100\|text=Star Citizen Patch V1.0.0\|archiveurl=https://web.archive.org/web/20181031052425/https://robertsspaceindustries.com/comm-link/14399-Star-Citizen-Patch-V100\|urlstatus=dead}}</syntaxhighlight> | {{Cite RSI\|url=https://robertsspaceindustries.com/comm-link/14399-Star-Citizen-Patch-V100\|text=Star Citizen Patch V1.0.0\|archiveurl=https://web.archive.org/web/20181031052425/https://robertsspaceindustries.com/comm-link/14399-Star-Citizen-Patch-V100\|urlstatus=dead}} |

## Parameters

| Name | Label | Type | Required | Default | Description | Example | Aliases |
|------|-------|------|----------|---------|-------------|---------|---------|
| `url` | Link | url | Yes |  | The link to the page on robertsspaceindustries.com. | `https://robertsspaceindustries.com/comm-link/spectrum-dispatch/17143-Galactic-Guide-Gliese-System` | `1` |
| `text` | Title | string | No | (guessed from the link) | The title of the page. | `Galactic Guide: Gliese System` | `title` |
| `author` | Author | string | No |  | Who made the page, such as the writer of a Spectrum post. | `Chris Roberts` |  |
| `date` | Published | date | No |  | The day the page was published, as YYYY-MM-DD. | `2018-08-31` |  |
| `accessdate` | Retrieved | date | No |  | The day you read the page, as YYYY-MM-DD. This is not the day it was published. | `2019-07-29` | `access-date` |
| `archiveurl` | Archive link | url | No |  | The link to an archived copy, for a page that is gone from robertsspaceindustries.com. | `https://web.archive.org/web/20181031052425/https://robertsspaceindustries.com/comm-link/14399-Star-Citizen-Patch-V100` | `archive-url` |
| `archivedate` | Archive date | date | No | (taken from a Wayback Machine link) | The day the archived copy was made, as YYYY-MM-DD. | `2018-10-31` | `archive-date` |
| `urlstatus` | Link status | string | No |  | Write `dead` when the page is gone. The title then leads to the archived copy. | `dead` | `url-status` |

<!-- templatedata: suggestedvalues urlstatus = dead; live -->

## Behavior

- A link may leave out the domain, as in `comm-link/transmission/17595-Invictus-2950`.
- A title that starts with the kind of page, such as "Galactapedia: Aegis Dynamics", is shown without it, because the kind of page follows the title.

## Archived copies

Cloud Imperium Games has delisted older Comm-Links. Some of their links give an error, and others open the list of Comm-Links instead of the article. Keep `url` as the original link, and add `archiveurl` and `urlstatus=dead`, so that the title leads to the copy. Without `urlstatus=dead` the title leads to the original, which suits a page that still works.

A dead link without an archived copy is marked "Dead link" and puts the article in [Category:Pages with unarchived dead links](https://starcitizen.tools/Category:Pages_with_unarchived_dead_links).

Some archived copies hold only the frame of the page, without the text of the article. Open the copy and check that the text is there before you cite it. If the earliest copy is empty, try a later one.

## See also

- [Template:Cite web](https://starcitizen.tools/Template:Cite_web), for any other website.
- [Module:CiteWeb/RSI](https://starcitizen.tools/Module:CiteWeb/RSI), implementation.
