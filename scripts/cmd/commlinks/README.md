# commlinks

Plans the wiki pages of one RSI Comm-Link series or channel that the wiki is missing: a wikitext file per page, and a plan listing each page's images, date, links and checks. See [`../../README.md`](../../README.md) for how tools run; this file covers what this one decides and why.

| Series or channel | Config | Task |
|---|---|---|
| Monthly reports | `config.json` | `mise run commlinks` |
| From the Chairman letters | `config.chairman.json` | `mise run commlinks:chairman` |
| Serialized Fiction stories | `config.serialized-fiction.json` | `mise run commlinks:serialized-fiction` |
| Portfolio articles | `config.portfolio.json` | `mise run commlinks:portfolio` |
| Engineering channel | `config.engineering.json` | `mise run commlinks:engineering` |

Each task has a `:diff` twin, such as `mise run commlinks:chairman:diff`.

## Running it

**Output.** `-out` defaults to `out/commlinks` for `config.json` and to `out/commlinks-NAME` for `config.NAME.json`, so each series keeps its own plan, pages and cache.

**`-diff`** lists each page it would create (RSI number and page name), then the counts. It exits 1 while a page is missing or a review entry is not in `knownReview`.

**`-max-create`** (default 10; a monthly run creates one or two) caps the creations in a plan. A larger plan is written to `plan.rejected.json` only, leaving `plan.json` and `pages/` as the last run within the cap wrote them, and the run exits 2.

**`-only`** plans just the RSI ids it lists. It needs an `-out` other than any series' default (that of every `config*.json` beside the config).

**`-refresh`** re-plans a report the wiki already has, so its page can be regenerated with the current converter. It is only valid with `-only`.

- A listed id is planned as long as the page that stores its RSI number has the title the report converts to. When the wiki stores the number on another title, the report goes to review as `title-exists`.
- Its `create` entry carries `"refresh": true`, so a publisher updates the existing page instead of creating a new one.
- Images are planned as in any other run: files the page already holds are reused by SHA1.

## Review reasons

A report the tool cannot plan safely goes to review instead of getting a page.

| Reason | Meaning |
|---|---|
| `fetch-or-parse` | RSI's page or fragment could not be fetched, its layout was not recognised, or the API has no record of a report RSI's listing names |
| `title-invalid` | the page name holds a character MediaWiki forbids in titles (`# < > [ ] \| { }`, a control character), a percent-encoded byte or HTML entity, a relative path, three tildes, a leading colon, invalid UTF-8, a directional mark MediaWiki strips, an underscore MediaWiki stores as a space or a lower-case first letter it capitalises, is over 255 bytes, or the wiki rejects it; `detail` says which. A `renames` entry that rewrites the RSI title is the fix |
| `title-exists` | the page name is taken by a page that does not store this RSI number, or an earlier report of the same run has the same page name, or (under `-refresh`) the wiki stores this RSI number on another page, which `detail` names |
| `no-date` | neither RSI's listing, the API nor the Wayback Machine dates the report, or the Wayback lookup failed; `detail` says which |
| `images` | an image could not be downloaded (other than a 404), is not an image, or its upload name is taken on the wiki by a different file |
| `api-text` | the API text has under half the page body's words; add the id to `apiTextAccepted` once the page is checked against RSI |
| `fidelity` | API text lines are missing from the page; `detail` lists them |

Accept a review entry for good by adding its id to `knownReview`, which keeps it out of `-diff`'s exit status.

## Config

An unknown key stops the run.

| Key | Meaning |
|---|---|
| **Finding reports** | |
| `series` or `channel` | The RSI slug whose listing is read. Exactly one is required |
| `apiChannel` | The API's name for a channel: every comm-link filed under it is a candidate |
| `titleQuery`, `titlePattern` | The API title search, and the pattern a result must match. Required without `apiChannel` |
| `coveredElsewhere` | RSI numbers whose report the wiki holds outside the Comm-Link namespace, each with its page |
| **Page names and series** | |
| `renames` | Rewrites of the RSI title; the first pattern that matches applies |
| `datedTitlePattern` | Names that several reports share, which take the publication date |
| `infoboxType` | The infobox's type |
| `infoboxSeries` | One infobox series for every report. Excludes `seriesFromReport` |
| `seriesFromReport` | Takes each report's own series. The next three keys need it |
| `seriesRules` | Series by title pattern, API label, or both; the first match wins |
| `seriesRename` | API series labels the wiki spells differently |
| `standaloneSeries` | API series labels that name no story arc |
| **Reading the body** | |
| `greetingPattern`, `signOffPattern` | The opening greeting and closing sign-off. Required unless `noSections`, which never reads them |
| `studioSections` | One section per studio, in classic monthly reports |
| `introHeadings` | The series marks its intro with headings |
| `noSections` | The body is a story: headings are bold text |
| `sceneBreaks` | Keeps a horizontal rule as `----` |
| `byline` | Opens the body with a classic header subtitle that names the author |
| `h1Headings` | A prose `h1` is a subsection heading |
| `tables` | HTML tables become wikitables; without it each cell is a paragraph |
| `bannerImages` | Keeps a textless banner's background picture |
| **Images and links** | |
| `imageCategory`, `imageAuthor` | The category and author on an uploaded file's page |
| `linkCategories`, `aliases` | Categories whose page titles are linked, and other terms for a page |
| `stoplist`, `noLink` | Titles never linked, and phrases inside which nothing is linked |
| **Exceptions** | |
| `knownReview` | RSI ids whose review entry is accepted |
| `apiTextAccepted` | RSI ids a person has read against RSI's page, which pass the word check |
| `fidelityIgnore` | Patterns of API lines that may be missing from the page |
| `apiIngestDates` | Days the API imported reports in bulk, so not publication dates |

### Adding a series

1. Write a `config.NAME.json` and pass it with `-config`. Its plan goes to `out/commlinks-NAME`.
2. Read the first plan against RSI's pages before publishing it. The parsers have been checked only against the shapes these series use:

| Series | Shapes it covers |
|---|---|
| Monthly reports | classic studio sections, the `Conclusion` block, the fragment emphasis article |
| Letters | polls, header slideshows, and the fragment's author block, trailers and banner quotes |
| Stories | heading-styled prose, rule scene breaks, header bylines |
| Portfolio articles | read as stories, with `noSections`: RSI styles their section titles as headings, and the wiki's pages carry them as bold lines |
| Engineering posts | segments, tables, question lists, the platform components |

## How reports are found

- **Two sources.** RSI's own listing, of a series or a channel, plus the Star Citizen Wiki API: its title search, or with `apiChannel` everything filed under that channel. Neither is complete on its own (the API files three Serialized Fiction stories under "Feedback"), so a report either one finds is a candidate. `plan.json` lists those only one found under `discoveryDisagreements`.
- **Missing from the API.** When the API answers 404 for a report only RSI lists, it has no record of it yet, and the report goes to review.
- **Empty answers stop the run**: a listing with no reports, or an `apiChannel` with nothing under it, since the API answers a misspelt channel with an empty list.
- **Titles.** An API title ending in " | Star Citizen" is the page's `og:title` rather than the post's (the API files one Engineering Q&A so), and RSI's listing title replaces it.
- **Missing from the wiki** means that no page's `{{CommLink}}` `url` carries the RSI number (the `comm_link` Bucket table) and `coveredElsewhere` does not name a page for it. The Engineering channel's patch notes, for example, live on Update: pages.

## How the body is read

The text comes from RSI's HTML, in one of these layouts:

- **Classic**: usually blocks of prose. It can also be a header block alone (a gallery post), or segments standing in `div#post` (the Engineering channel's Q&As and The Shipyard, 2017 to 2020).
- **Fragment**: a Vue shell whose body is a separate fragment named by `const s3Url`.

The layout follows the page, not its date: the reports moved to fragments in October 2021, the stories kept the classic body into 2024. A post RSI keeps for Subscribers answers with its restricted area page, and goes to review as `fetch-or-parse` with RSI's message.

### Checking against the API's text

The API's plain text is only a check, never the source.

- **Every API line must appear in the generated page**, or the report goes to review as `fidelity`.
- **The API text must have at least half the words of the page body** (file lines and template calls left out), or it goes to review as `api-text`: a text the API has not finished scraping checks only part of the page.

A gallery's text is its captions, its own and each slide's, read like a thumb's caption. A table's is its cells in row order.

These API artefacts pass on their own:

- **Lines glued across page blocks**, in page order: a paragraph run into the sign-off past the Conclusion title and an image, or a row of captioned images run into the next paragraph. A captioned image's block is its caption.
- **Caption pieces** run together without spaces, such as a credit's intro ("Image by") and a name.
- **Missing dollar amounts**: the API drops `$` and up to two digits, so `$48 million` becomes ` million` and `$100 million` `0 million`.
- **A fragment's labels**, which the API runs into the neighbouring line without a space. A line that fails is checked again with them cut out, and a line of labels alone passes. They are:
  - the introduction's overline and title, and a first `g-header` title, which restate the title the infobox shows
  - the introduction's subtitle, a tagline or the maker's byline ("by RSI"), which the page leaves out
  - a legacy banner's text slots
  - a disclaimer's title
  - each question of a question list, numbered as the API numbers it and RSI's page does not

### Headings

**In a story (`noSections`)** every heading is bold text, since RSI draws a writer's note, a script's scene headings and dialogue, and THE END as headings. No bold line is a subsection title. `byline` opens the body with a classic page's header subtitle that names the author ("By: Autumn Kalquist"). `sceneBreaks` keeps a horizontal rule as `----`, none first, last or twice in a row; otherwise a rule is dropped.

**Anywhere else** headings are RSI's own, plus a bold line standing alone before more text, which becomes a subsection heading one level below the section's. A bold line is never a heading when it:

- holds a colon (an addressee line such as `TO: SQUADRON 42 RECRUITS`)
- belongs to the closing emphasis article, a fragment report's last article, bold throughout; an emphasis article before it is a boxed section, converted as any other
- matches `greetingPattern` or `signOffPattern`

**Greetings and sign-offs.** The same two patterns turn a classic heading into bold text. With `introHeadings` that applies only to an intro heading: an `h1`, or a heading inside `variant-block`. Without it, it applies to a heading at any level, and `variant-block` is only styling. In a fragment report `signOffPattern` turns the sign-off heading and every later heading of its article bold.

**Classic title blocks.** A classic page's first title block is the page title, not a section, when it matches the report's title or `titlePattern`.

**Classic prose `h1`s:**

- With `studioSections`, a page with another title block than its own and `Conclusion` has one section per studio (the monthly reports to August 2018). A prose `h1` there is the studio's name, dropped or, when it names the studio more fully, taken as the section title. Prose headings sit one level lower.
- With `h1Headings`, a prose `h1` that does not repeat its section's title is a subsection heading one level below its section's, or a section of its own before any title block. `h3` to `h6` under it sit one level lower until the next `h2` or title block. An `h1` ending as a sentence does stays text.
- With neither, such an `h1` is text.

**Segment layouts** have headings of their own:

| Element | Becomes |
|---|---|
| Slogan segment | a section title, unless it names the page |
| `h7` | a section title |
| `h1` straight after an `h7` | that section's bold subtitle, never a subsection heading |
| Any other `h1` | a section title |
| `h2` to `h6` (a Q&A's questions) | one level below an open section, else level 2 |
| `h8` | one level below the latest other heading |

A fragment's questions sit as `h2` to `h6` do here. The Shipyard's Further Reading box is a list of its links.

**Capitals.** A heading RSI wrote in capitals is recased, by the first of these that applies:

1. the casing another heading of the run gives the same label
2. as written, when every word is an acronym or a single letter (`VTOL {V}`)
3. sentence case, with the acronyms and proper nouns the reports' API text uses; a word that text never uses mid-sentence (a new ship's name) is capitalised

A fragment's section header, which names a ship or feature, is in title case instead.

### Media, tables and page furniture

| On RSI's page | In the wikitext |
|---|---|
| Slideshow, classic or fragment | One `<gallery>`. A caption every slide shares (a fragment slideshow's title) is its `caption=`; otherwise each slide keeps its own |
| Poll | Its options with their share of the vote, and the vote count. The question is kept only when it is not its section's title |
| Trailer, or a YouTube or Vimeo link | A video embed |
| Embedded Scribd document | A link to it |
| Author block (fragment) | The signature: name and role |
| Banner that shows a paragraph (a pull-quote) | Text; a banner's title is decoration |
| Advanced banner that shows no text (a Q&A's full-width ship render) | With `bannerImages` its background picture, a thumb in place, the first one heading the body; otherwise dropped |
| Question list (`g-faq`, `ArtemisFaq`) | A heading per question, and its answer |
| Platform header (`ArtemisHeader`), or a `g-header` or introduction after the first | A section under its title |
| Disclaimer | A section |
| HTML table, with `tables` | A wikitable. A `th` cell is a header cell, and a spanning cell keeps its `colspan` or `rowspan` |
| The Shipyard's div-drawn table (`#jaredtable-table`), with `tables` | A wikitable between its header and footer |
| Ship stat widget (`ship-spec`, or `#store-wrapper` and the title block beside it) | Left out: store furniture the API text omits too |
| Separator or page background | Left out |

A classic page's header block (`content-block2`) can hold an image, a slideshow or a poll. The platform's banner and trailer convert as `g-banner-advanced` and `g-trailer` do, and its other known components are decoration.

These send the report to review as `fetch-or-parse`: a banner or slideshow whose JSON does not parse, an unknown platform component, and, with `tables`, a table holding a nested table or an image in a cell.

## How pages are named

- **The name** is the RSI title after the first `renames` pattern that matches, with `: ` turned into ` - ` and each run of spaces made one, as MediaWiki stores a title.
- **Invalid names** go to review as `title-invalid`, never to a sanitised name: a `renames` entry decides what it becomes.
- **Shared names.** A name `datedTitlePattern` matches (a bare "Letter from the Chairman") takes ` - ` and the publication date, so the date is found before any name is checked or used. Such a report with no date goes to review as `no-date`.
- **A fuller title on the page.** When a classic page's own title block names a subject that bare title lacks ("Note from the Chairman: Dual Universe" listed as "Note from the Chairman"), the block is the report's title instead: the infobox shows it, and the page is named from it with no date. Under such a name, a first title block that adds a subject to it ("Round Table: Programming" listed as "Round Table") is the page's own title block even when `titlePattern` does not match it.

### Series

The infobox's series also names the page's category and its previous and next pages, so `plan.json` records it per page. It is `infoboxSeries` for every report, or with `seriesFromReport` the first of:

1. **`seriesRules`**: a rule applies when the title matches its `title` pattern, the API label equals its `label`, or both when it gives both. A catch-all `.` rule last catches what the specific ones miss (the Engineering channel labels most posts "None").
2. **The title**, when the API label is in `standaloneSeries` ("News Update", "None"): without its closing part marker (`(Part 1)`, `: Part One`, or `Act` and a number), or whole for a story in one part.
3. **The API's series label**, renamed through `seriesRename` (the API calls one arc "Second Run").

## How dates are found

The first source that has one wins, and `dateSource` records which:

| `dateSource` | Source |
|---|---|
| `rsi` | The `Posted:` value in RSI's listing, the publication time for older items. Recent items show only an age such as "3 weeks ago" |
| `page` | The day in a fragment page's header byline ("05/18/2022 - 1:00 PM"), taken as written since it names no time zone |
| `api` | The API's `created_at`, unless it is one of `apiIngestDates` or later than the first Wayback Machine capture of the RSI page |
| `wayback` | That capture's UTC day |

A classic page's own `Date:` field is never used: it usually shows the publication day but can show the day it is fetched.

The Engineering channel's fragment Q&As carry no date of their own. RSI's listing dates those up to mid-2022 (`rsi`); the rest take the API's `created_at` (the 2026 posts) or, where that is the ingest date, the first Wayback capture.

## How images are planned

- **Hashed, not stored.** Hashes are kept in `cache.json`, keyed by URL. An image whose SHA1 the wiki already holds, or that a page already in the plan uploads, is reused.
- **Names.** The rest are named `<page> - NN.<ext>`, with the extension of the sniffed type, and a lookalike for each character MediaWiki forbids in a file name (`:`, `/`, `\` and those no title may hold). A name the wiki already holds for a file with other bytes sends the report to review.
- **Missing images.** One RSI answers with 404 is left out of the page and listed under the page's `missingImages`.
- **Placement.** Every body image outside a slideshow is a thumb with no fixed size, `[[File:NAME|thumb|center]]`, with `|CAPTION` when it carries one.
- **Repeats.** RSI sometimes shows an image twice on a page (a section header repeated further down). The page keeps only the first appearance, by resolved file name, whether alone or a gallery's slide. A dropped repeat's caption moves to the kept one when that has none; when both captions hold text and differ, both appearances are kept.
- **Credit.** An upload's file page credits `imageAuthor`, unless the caption, or its last clause after `; `, is a community credit (case-insensitive `image by X` or `screenshot by X`), which sets `author=` to X. A reused file's page is never touched.

## How links are added

Each section links the first case-exact mention of a page title in `linkCategories`, or of an `aliases` term. These are never linked:

- disambiguation pages and the `stoplist`
- a title with a parenthetical, or under four characters
- a single word the reports also use in lower case
- a term inside a mention of a longer term: an alias such as `Hurston Dynamics` keeps `Hurston` from linking the planet there
- a term inside a `noLink` phrase, a name used in another sense: `Vulcan (G12)` is the graphics API, not the ship
