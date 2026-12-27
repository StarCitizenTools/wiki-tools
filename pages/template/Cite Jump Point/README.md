# Template:Cite Jump Point

Cites an article in Jump Point magazine, inside a `<ref>` tag. In VisualEditor, it is in the Cite menu.

## Usage

| Wikitext | Result |
|---|---|
| <syntaxhighlight inline lang="wikitext">{{Cite Jump Point\|title=Work in Progress: Banu Defender\|author=Jan Urschel\|issue=05-04\|pages=3-49}}</syntaxhighlight> | {{Cite Jump Point\|title=Work in Progress: Banu Defender\|author=Jan Urschel\|issue=05-04\|pages=3-49}} |
| <syntaxhighlight inline lang="wikitext">{{Cite Jump Point\|title=Power To The Pirates\|issue=06-10\|pages=29}}</syntaxhighlight> | {{Cite Jump Point\|title=Power To The Pirates\|issue=06-10\|pages=29}} |

## Parameters

| Name | Label | Type | Required | Default | Description | Example | Aliases |
|------|-------|------|----------|---------|-------------|---------|---------|
| `title` | Title | string | Yes |  | The title of the article. | `Work in Progress: Banu Defender` | `text` |
| `issue` | Issue | string | Yes |  | The number of the issue: the volume, then the issue in that volume. | `05-04` |  |
| `pages` | Pages | string | No |  | The page or pages of the article. | `3-49` |  |
| `author` | Author | string | No |  | Who wrote or made the article, if it says so. Separate several people with commas. Leave out the editor of the magazine. | `Jan Urschel` | `author1` |
| `accessdate` | Retrieved | date | No |  | The day you read the article, as YYYY-MM-DD. It is shown only when the wiki has no publication date for the issue. | `2017-04-23` | `access-date` |

## Behavior

- The publication date comes from the page of the issue, such as [Jump Point Issue 05-04](https://starcitizen.tools/Jump_Point_Issue_05-04). To correct it, edit that page.
- Each author links to the page with that name.
- Older citations give the issue in `volume` and `month`, the pages in `startpage` and `endpage`, and more people in `author2` and `author3`. They still work.

## See also

- [Template:Cite web](https://starcitizen.tools/Template:Cite_web), for any website.
- [Template:Cite game](https://starcitizen.tools/Template:Cite_game), for something seen in the game.
- [Module:CiteJumpPoint](https://starcitizen.tools/Module:CiteJumpPoint), implementation.
