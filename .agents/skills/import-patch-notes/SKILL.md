---
name: import-patch-notes
description: Use when a new Star Citizen patch has gone LIVE and its Update: page needs writing or filling in - resolving CIG's patch-notes comm-link, pulling the full notes out of it, turning the pre-release stub into the finished page, and pointing the main page at the new release. Triggered by "a new patch dropped", "import the 4.10 patch notes", "write the Update page for 4.10.0", "4.10.1 is out".
---

# Import Patch Notes for a New Patch

Operator-run pass that turns CIG's patch-notes comm-link into a finished `Update:Star Citizen Alpha <version>` page. Run it once per release, major or point.

This is **not** an ingestion pipeline and is not automated. CIG changes its comm-link format regularly - era-5 prose moved into Vue component attributes on a separate fragment, the component set varies from patch to patch, and the attribute quoting and heading depth have both shifted mid-era. The steps below record the shape as of Alpha 4.10.3 (verified 2026-11-12) **and how to re-derive it when it shifts**. Expect to check, not to assume.

The 167-page standardisation pass that established this layout is done; see the `project_patch_page_redesign` and `project_patch_pass_resume` memories. Every `Update:` page already matches the skeleton in step 5, so a new page only has to join them.

**REQUIRED BACKGROUND:** `expand-stub-with-source` covers the `{{Cite RSI}}` and named-ref conventions used in steps 5 and 8, and its draft-before-post discipline applies here in full (step 9). Publish with `deploy-to-wiki`'s MCP contract - `wiki: "starcitizen.tools"` on every call.

## When to use vs not

**Use** when:
- A patch has gone LIVE and its `Update:` page is still the pre-release stub, or has only a summary.
- A point release (4.10.1, 4.10.2) has shipped.

**Don't use** when:
- The patch is unreleased. Those pages carry a roadmap link instead of patch notes and there is no comm-link to import.
- You only need one mechanical edit to an existing page.
- The page is era 1-4 (below 4.0). Those are done and their sources differ.

## Prerequisites

- Public reads via `curl`. No credentials, no API key.
- Dry-run renders go through the MediaWiki MCP's `parse-wikitext`. A burst of anonymous `POST`s to `starcitizen.tools/api.php` gets throttled (HTTP 403 or a Cloudflare challenge), so render dry runs through the MCP's `parse-wikitext` rather than `action=parse` over `curl`; a single `POST` with a browser User-Agent, such as the purge in step 9, goes through. A single `action=parse` `POST` carrying a whole page is refused too (403 on 5.0's 108KB draft), so a failed MCP login leaves no anonymous dry run; checking the saved revision with a `GET` `action=parse&oldid=` works instead. `GET` requests to `api.php` and `action=raw` are unaffected.
- Writes through the MediaWiki MCP with `bot: true`.

## The starting state is a pre-release stub, not a blank page

Read this before step 1. The page almost always exists already, written months earlier from the roadmap, and **the job is a delta, not a fresh write**. As of today `Update:Star Citizen Alpha 4.10.0` reads:

```
{{stub}}
{{Patch
| build =
| prev = Star Citizen Alpha 4.9.0
| next = Star Citizen Alpha 4.11.0
| upcoming = yes
| date =
...
```

`Template:Patch` keys three visible behaviours off `upcoming`: the category (`Upcoming patches` vs `Patch notes`), the status badge (**Upcoming** vs **Released**), and the short description ("scheduled for" vs "released on"). **Leaving it set publishes a shipped patch as upcoming.** The release transitions:

| Field / section | Pre-release | After import |
|---|---|---|
| `upcoming` | `yes` | **empty** |
| `build` | empty | from the release line, e.g. `4.9.0-LIVE.12232306` |
| `date` | empty | the LIVE date |
| `{{stub}}` | present | removed |
| lead | "is a **planned** major update … **expected to bring**" | past tense, what shipped |
| `== Official links ==` | roadmap link only | the real link set (step 7) |
| `== Roadmap deliverables ==` | already populated from the roadmap | reconcile against what actually shipped; deliverables get cut |

Everything else - `prev`, `next`, `image`, categories, `DEFAULTSORT` - carries over verbatim. Never synthesise those (`feedback_carry_metadata_verbatim`). Check the neighbouring pages' `| next =` and `| prev =` chain to the new page.

**Another editor may have started the page on release day**, with `upcoming` already cleared and `build`, `date` and a lead already filled from the launcher rather than the comm-link. Treat their values as claims to check, not as given: on 4.10.1 the stub's `build` was `12660092` while CIG's release line said `12650677`, and on 4.10.3 the stub carried 4.10.2's build forward unchanged. The two must agree because the page prints both. The corpus keys `build` to CIG's release line, so that is the default, but a genuine post-notes rebuild is possible - surface the mismatch to the owner rather than picking silently.

## Steps

### 1. Resolve the comm-link

Patch notes live under `/comm-link/Patch-Notes/<id>-<slug>`. Announcements and patch reports live under `/comm-link/transmission/<id>-<slug>`.

**Always pass `-L`.** `/comm-link/…` 301s to `/en/comm-link/…`; without `-L` you get a **301 and a zero-byte body**, which reads like "CIG changed the format" when nothing has changed. Set a browser User-Agent too.

If you have the id but not the slug, probe the id-redirect endpoint. **Capture the status code** - it, not the URL, is the discriminator:

```bash
UA='Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36'
curl -s -o /dev/null -w '%{http_code} %{url_effective}\n' -L -r 0-0 -A "$UA" \
  "https://robertsspaceindustries.com/comm-link/SCW/<id>-API"
```

`-r 0-0` keeps it to one byte. The two signals together answer three questions:

| Result | Means |
|---|---|
| `200` at `/en/comm-link/…` | a real comm-link - read the section and slug off the URL |
| `200` at some other path | the id exists but is not a comm-link (an event page, a sale) |
| `404` at `/en/comm-link/SCW/<id>-API` | **the id does not exist yet** |

That last row is how you tell "CIG has not published it" from "wrong id". Note the URL is *not* unchanged on a miss - `/en/` still gets inserted - so match on the `404` and the `SCW/…-API` tail, not on the URL alone.

**Do not use `-I`.** A HEAD request returns **200 for every id**, including ids that do not exist (verified with 99999, where GET gives 404). It makes the whole id space look alive.

If you have neither id nor slug, **scan the whole window** above the previous patch's notes id and keep every hit under `/comm-link/Patch-Notes/`. Do not stop at the first miss: the id space is sparse, and 21240, 21200 and 21100 are all 404 while 21245 exists. Alpha 4.0's notes are 20360 and 4.9's are 21245, so roughly 90-100 ids per release; the announcement and patch report land *before* the notes, so their ids are lower.

Beware the **soft 404**: a delisted comm-link returns HTTP 200 and serves the index page. Check for a generic `<title>` rather than trusting the status code alone.

### 2. Pull CIG's prose out of the comm-link

The page HTML is a Vue shell. The prose lives in a separate fragment:

```bash
curl -sL -A "$UA" "<comm-link url>" -o page.html
grep -oE 'alexandria\\?/html\\?/[0-9a-f]+\\?/[0-9a-f]+\\?/[A-Za-z0-9_-]+' page.html | head -1 | sed 's#\\/#/#g'
curl -sL -A "$UA" "https://robertsspaceindustries.com/<fragment path>" -o fragment.html
```

(No leading slash on the concatenation - the grep output already starts at `alexandria/`.)

Since 4.10.3 the fragment URL sits only inside the JSON-escaped `data-platform-client-props` (`htmlUrl`, written `alexandria\/html\/…`), so an unescaped-slash pattern matches nothing, the fragment path comes out empty, and the curl fetches the RSI homepage: a ~17KB site shell with no `<g-` components. Check that the fragment holds `<g-` tags and is tens of KB before going further.

**Inventory what the fragment actually contains before extracting.** The component set varies per patch, so dump every JSON attribute and walk it for strings holding `<p>` or `<li>`, with their key paths. As of 4.10.2:

| Component | Attribute | Encoding | Carries |
|---|---|---|---|
| `<g-faq>` | `:question-list="…"` | HTML-escaped **JSON** | the feature/fix sections, as `{title, content}` (4.9 and 4.10.1; absent from 4.10.2) |
| `<g-article>` | `body="…"` | **raw HTML**, entities escaped | the release line, and one or more of stability / bug fixes / known issues |
| `<g-platform-client-component>` | `:properties='…'` | HTML-escaped JSON | dispatch on `componentId`. `MiniGrid`: an HTML string at `componentProps.gridOptions.uiData.elements[].data.text`, each opening with its own `<h2>`/`<h3>` title (4.10.2's feature sections), in 4.10.3 preceded by an `<h5>` overline (`New Mission:`, `Beginning November 13th`). `ArtemisNarrative`: the real body at `componentProps.blocks[].value.body` (4.10.2's stability, bug fixes and hotfixes in one string). `Separator`: nothing. 4.8 and the announcement transmissions also use this component |
| `<g-banner-advanced>` | `:content="…"` | HTML-escaped JSON | version and divider banners (step 3) |
| `<g-narrative-group>` | - | - | a **wrapper** around `g-article`, not a carrier. Ignore it and read the `g-article` inside |

**Quoting is per attribute and not uniform.** `:properties` is usually delimited by **single** quotes and every other attribute above by double, but not always: in 4.10.2 the `ArtemisNarrative`'s `:properties` is double-quoted while the `MiniGrid`s beside it are single-quoted. A regex for one delimiter matches nothing on the other and returns silently, which reads as "this patch has no narrative bodies" when the fragment is full of them. Accept either delimiter on every attribute, and assert you extracted a non-zero number of blocks.

Watch the encoding column: the JSON attributes need an unescape *then* a parse, but `g-article`'s `body=` is already raw markup (`<h3>…`) with only entities escaped. A blanket unescape step mangles one or the other.

**Fix bullets nest.** Since 4.10.1 a fix `<li>` can carry a `<ul><li>` explanation of the root cause, inline after the issue-council link and with no separating markup. Those become nested `**` bullets. A `<li>.*?</li>` regex stops at the *inner* `</li>` and silently truncates every fix that has one, so parse the block properly (`html.parser` and a tree walk) rather than pattern-matching list items.

Everything else is marketing furniture - `g-grid` (roughly 47KB of the 88KB 4.9 fragment), nav, `g-introduction`, subscriber promos. Do not transcribe it. `g-introduction` is a judgement call: it holds the Build Info block (LTP status, server meshing config, starting aUEC), which 4.0.0 and 4.2.1 transcribe under `=== Build and server information ===` but 4.5.0 onward drop. **Drop it** - modern pages do.

Two things to filter:

- **Turbulent's lorem ipsum.** The component templates ship pre-filled and it leaks into the rendered fragment. In 4.8.1's span a `g-platform-client-component` carries a lorem `body` *right beside* the real one; in 4.10.2 the `ArtemisNarrative` block holds a lorem `value.value.body` one level below the real `value.body`, and the `g-grid` furniture cards carry lorem `description`s. Drop any block matching `lorem ipsum`, `ut labore et dolore`, `tempor incididunt`, `dolor sit amet`, `consectetur adipiscing`.
- **Ordering.** Sort blocks by their offset in the fragment, not by component type, or the sections come out shuffled. Inside one `MiniGrid`, `elements[]` is **not** in reading order: 5.0's Arena Commander grid lists its store and dev-note texts before the main text, and its Freight Elevator grid lists Bugfixes before Updates. Order a grid's `mg.text` elements by `dispositions.small.position.y`, the single-column layout.

**If the selectors match nothing**, the format has moved. Dump the fragment and look for the longest runs of escaped prose; the carrier is whichever attribute holds `&lt;p&gt;` or `&lt;li&gt;`. Record what you find here before moving on.

### 3. A point release may or may not have its own comm-link

This has gone both ways and the banner inventory is what tells you which. 4.7.1, 4.7.2, 4.8.1, 4.8.2 and 4.8.3 have their notes as a **version-titled section inside the 4.7 / 4.8 comm-link**. 4.10.1 has its **own** Patch-Notes comm-link (21330) whose fragment holds exactly one version banner. Do the partition either way: on a dedicated comm-link it is a no-op that costs one pass, and skipping it on a shared one silently drops most of the patch.

Partition the fragment by `<g-banner-advanced>` markers, but **only those whose `:content` JSON has a `text.title` matching `Star Citizen Alpha ([\d.]+) LIVE`**. Each *version* banner starts a span running to the next *version* banner, or to end of fragment for the last one. One version banner means the whole fragment is that release.

**Divider banners do not split a span.** CIG uses the same component for section dividers, and they sit *inside* a version span. The live 4.8 fragment:

```
  1525  VERSION  Star Citizen Alpha 4.8.3 LIVE
 10279  VERSION  Star Citizen Alpha 4.8.2 LIVE
 20480  VERSION  Star Citizen Alpha 4.8.1 LIVE
 31045  VERSION  Star Citizen Alpha 4.8 LIVE     <- base span, runs to EOF (147246)
 83775  divider  Features and Gameplay
126460  divider  Bug Fixes & Technical Updates
140606  divider  Known Issues & Information
```

Treating dividers as span boundaries ends the 4.8 base span at 83775 and **silently discards about 78% of the patch notes**. Version banners are ordered newest-first, so the base release is the last span - exactly where the truncation costs most.

Those three divider titles are worth knowing by name: they also supply the group labels for `== What's new ==` (step 5), and whether a `Known Issues` divider exists at all tells you whether the patch has a known-issues section.

CIG titles the base patch "Alpha 4.8 LIVE" while the wiki calls it 4.8.0 - zero-pad both sides to three parts before comparing, or the base release matches nothing.

### 4. Turn CIG's blocks into wikitext

CIG's markup is shallow and regular: `h2`/`h3`/`h4` for sections, `ul`/`li` (sometimes nested) for change lists, `p` for prose, `strong`/`em` for emphasis.

**Heading depth is per carrier, not global:**

- A `g-faq` entry's `title` becomes an `h3` section; the headings *inside* its `content` map onto `h4`, whatever level CIG gave them.
- A `g-article`'s own top-level headings map onto `h3`. 4.9's second article carries `<h3>Stability & Performance</h3>` and `<h3>Bug Fixes</h3>`, which the live page renders as `=== Stability and performance ===` / `=== Bug fixes ===`. Mapping them to `h4` buries the whole bug-fix tree a level too deep.
- A `MiniGrid` text's opening `<h2>` or `<h3>` title becomes an `h3` section with no category above it, kept verbatim (4.10.2: `=== RSI Discovery Month ===`, `=== Physics Networking Overhaul ===`). An `<h5>` overline ending in a colon joins the title (`=== New Mission: InterSec Defense Solutions ===`, matching the `New Ship: …` headings CIG writes in its articles); any other overline becomes an italic line under the heading (`''Beginning November 13th''`). The opening title is not always `h2`/`h3`: 5.0's Freight Elevator grid opens with an `h4`. Map each grid's shallowest non-empty heading, across all its text elements, to `h3` and the rest relative to it.
- An `ArtemisNarrative` body uses `<h2>` for its wrappers (`Stability and Performance`, `Hotfixes Already Applied to Live`) and `<h3>` for bug-fix categories: map them onto `h3` and `h4`, and its `<p><strong><u>` labels onto `h5`. 4.10.3 tags its hotfix rollup `<h3>Hotfixed in 4.10.2</h3>`, a category's level; it is still its own `===` (step 5). 5.0 puts `<h3>Crashes and Stability</h3>` after the last bug-fix category, behind an empty `<h2>`; it is the release's stability section, so it gets its own `=== Crashes and stability ===` in CIG's position rather than a slot under `=== Bug fixes ===`.

**CIG's own heading levels are not a reliable ranking.** Within one 4.10.1 article the peer bug-fix categories are split between `h4` (Missions, Ships and Vehicles, UI) and `h3` (Inventory and Items) for no reason, and `<h3><br></h3>` / `<h4><br></h4>` appear as pure spacers. Drop any heading whose text is empty, and rank the rest by what they contain, not by their tag. The reliable discriminator is the **markup of the label**, not the level:

| Source markup | Meaning |
|---|---|
| `<h3>`/`<h4>` with text | a category, one level under the wrapper |
| `<p><strong><u>…</u></strong></p>` | a pseudo-heading label, one level under its category |
| `<p><strong>…</strong></p>` | a label *only* if it passes the step-6 guards; otherwise emphasised prose |
| `<p>` with no emphasis | explanatory prose - keep it in source order, it sits between bullet lists |

CIG also dropped its own `<h3>Bug Fixes</h3>` wrapper in 4.10.1 and 4.10.2 while keeping the categories under it. Supply `=== Bug fixes ===` yourself; the whole namespace has it. In 4.10.2 the Knowledge Base link and the "closes N issues" summary come *before* CIG's Stability heading; 4.10.1's page keeps them under `=== Stability and performance ===`, so move the heading above them.

**Repair CIG's copy-paste damage in the HTML before converting.** 4.10.2 had three kinds: a label glued onto the end of the previous nested bullet (`… that transition. <strong>Creatures</strong></li></ul></li>`), a category's items pasted into the preceding list, inline labels and all, *as well as* into their own section (Props and flair and Crafting inside Armor and clothing), and a doubled label (`<strong>Server stability</strong> <strong>Server stability</strong>`). 4.10.3 had a fourth: a fix's root-cause `<ul>` left unclosed, so the next two fixes rendered as `**` notes under it, with their own notes at `***`. Grep the output for `***` as a cheap check for it. 5.0 had a fifth: a root-cause note pasted straight after the issue link with no `<ul><li>` (`STARC-200248</a>It took the character…`), and once the glued fix itself sat inside the previous fix's note list. Grep the raw HTML for `</a>[A-Za-z]`. Make each repair an exact-match replacement that fails unless it matches once, keep each item once in its own section, and run the step 9 fidelity gate against the **unrepaired** blocks so the repairs are checked too.

**A faq `title` is a teaser string, not a heading.** Keep only the text before the first colon, then canonicalise it (`reference_heading_case_normalisation`):

| fragment `title` | heading |
|---|---|
| `Gameplay: "Support the Miners" Mission Pack - Ordnance Framing - Frieght Eleva…` | `=== Gameplay ===` |
| `Ships & Vehicles:  Hit Markers - Weapon Rebalance` | `=== Ships and vehicles ===` |
| `Content & Feature Updates: Defend Location Missions` | `=== Content and feature updates ===` |

Emitting the whole string ships CIG's typos as headings (`Frieght` above). Headings *inside* a block are kept verbatim - only the faq title is truncated at the colon.

### 5. Assemble the page

The settled skeleton, in this order. Omit a section only when it genuinely has no content.

```
{{Patch}}
[[File:<banner>|thumb]]              (when one exists; editors often upload CIG's key art on release day under its own name, e.g. File:Sc-patch-4102-delivery.webp, so search for the patch number, not only "Alpha <v> artwork")
<lead prose> + <ref>{{Cite RSI|…}}</ref>

== Official links ==
== What's new ==                     (only when CIG published a summary)
== Patch notes ==
== Roadmap deliverables ==
== Media ==
== References ==
<references />

{{DEFAULTSORT:<n.nn.n>, Alpha}}
[[Category:Major patches]]          or [[Category:Minor patches]]
```

Rules the whole namespace follows:

- **All of CIG's prose goes under `== Patch notes ==`**, keeping CIG's own structure. Do not summarise, reorder or trim it.
- **Known issues goes last** inside `== Patch notes ==`, as `=== Known issues ===`, opening with the gloss `''The issues Cloud Imperium Games listed as outstanding at release.''` so it reads as CIG's list rather than the wiki's. Some patches have none - 4.9 links a Knowledge Base instead, and its page has no such section. Do not manufacture one.
- **A hotfix rollup gets its own `===`**, not a slot under `=== Bug fixes ===`. Point-release notes now end with a block of fixes that already reached live between the major and this patch (4.10.1: `Fixed by Hotfix Since 4.10.0 Went Live`, 26 of them; 4.10.2: `Hotfixes Already Applied to Live`). The heading is CIG's title in sentence case. It is a different release window, and its subsections repeat the bug-fix category names, so nesting it collides.
- **`<references />`**, never `{{reflist}}`. No `=` (h1) headings anywhere.
- **`DEFAULTSORT` zero-pads the minor**: 4.9.0 sorts as `4.09.0, Alpha`, 4.10.1 as `4.10.1, Alpha`. It goes on its own line directly above the category, no blank line between. Every page in the namespace now carries one bar the redirects and the unreleased `Update:Star Citizen Release 1.0`, so a missing one is an omission, not a convention.
- **`== What's new ==`** is a wikilinked digest of the release, grouped under bold labels that reuse the divider-banner titles from step 3 (`'''Features and Gameplay'''`, `'''Bug Fixes and Technical Updates'''`). Include it only when CIG published a summary to digest.

### 6. Promote CIG's pseudo-headings

CIG marks sub-topics several ways that MediaWiki renders as prose, not headings. Promote each to a real subsection one level below its parent. Full catalogue in `reference_patch_pseudo_heading_shapes`; the two that appear in fresh CIG imports:

- `'''// Label'''` and `'''► Label'''` - CIG's **outer** tier.
- A plain bold line, or a paragraph opening `- Label` - the **inner** tier. Where a page uses `//` or `►`, plain-bold labels nest one level under the nearest marker; where it does not, they sit directly under the enclosing heading.

CIG's bolding is unreliable: 4.8.0 writes `'''// 01 - '''Approach and Defend Tranquility`, closing the bold run after the number. The label is everything after the marker, bolded or not.

Guards, or prose gets promoted:

- **A trailing full stop disqualifies it.** `?` and `!` do not - FAQ-style headings are real (`What can I expect?`).
- Not a label if a value follows an inner colon: `Build Update: VERSION 4.8.3-LIVE.12122953` is a statement, and appears un-promoted on the live 4.8.1. A classifying colon is fine: `Delivery: Courier`. A digit in the text after the colon separates the two cleanly. Skip this guard and the release line itself (`Your launcher should now display: VERSION 4.10.1-LIVE.12650677`) is promoted to a heading and loses its bold.
- Strip `&nbsp;` before applying any of these guards. CIG puts one after the colon in the release line, so a plain `': '` test misses it.
- Not a label if it trails off into the next line (`PIT provides an interface to`).

### 7. Official links, Media, and Roadmap deliverables

**`== Official links ==`**, in this order, as `{{Link RSI}}` bullets. The `url=` is **site-relative** - no leading slash, no `/en/`:

```wikitext
* {{Link RSI|url=comm-link/Patch-Notes/21245-Star-Citizen-Alpha-49|text=Full patch notes}}
* {{Link RSI|url=comm-link/transmission/21220-Alpha-49-Frontier-Tensions|text=Alpha 4.9: Frontier Tensions}} &ndash; announcement
* {{Link RSI|url=comm-link/transmission/21228-Inside-Star-Citizen|text=Inside Star Citizen: Alpha 4.9 Patch Report}}
```

Order: full patch notes, the Spectrum release-notes thread when one exists, the announcement (suffixed ` &ndash; announcement`), then the patch report.

The Spectrum thread takes a full URL, `{{Link RSI|url=https://robertsspaceindustries.com/spectrum/community/SC/forum/190048/thread/<slug>|text=Star Citizen Alpha 4.10.2 LIVE Release Notes}}`. The slug is `star-citizen-alpha-<version with dashes>-live-release-notes` (4.3.2, 4.8 and 4.10.x), not the older `…-live-<build>-patch-notes`; a wrong slug comes back as `ErrValidationFailed` / `Invalid thread slug`, which does not mean there is no thread. List the patch-notes channel rather than guessing:

```bash
curl -s -A "$UA" -H 'Content-Type: application/json' -X POST \
  https://robertsspaceindustries.com/api/spectrum/forum/channel/threads \
  -d '{"channel_id":"190048","page":1,"sort":"newest","label_id":null}'   # -> data.threads[]: slug, subject, time_created
```

The LIVE thread's `time_created` is also the best evidence for `date`.

**`== Media ==`** carries the YouTube videos as bare external links:

```wikitext
* [https://www.youtube.com/watch?v=OX__JZULs-Y Inside Star Citizen: Alpha 4.9 Patch Report] &ndash; ''YouTube''
```

The announcement trailer first, then the patch report. The announcement transmission usually embeds both - pull the video ids from it rather than searching YouTube. Recent announcements sometimes embed none: 4.10.1's carries only store copy, so its page has no `== Media ==`. Grep the fragment for `youtube`/`youtu.be`/`vimeo` and ignore the template boilerplate that holds a literal `{$video_id}` placeholder; real ids are the only reason to emit the section.

The wiki's comm-link mirror finds announcements and reports faster than probing ids, and it now carries the Patch-Notes series too (21330 is there as series `Release Info`), so it usually answers "has CIG published the notes yet" and gives a `created_at` that settles `date`. It can lag: on 4.10.2's release day it had the announcement but not the notes (21351), and on 4.10.3's it had neither (notes 21429, announcement 21420), so fall back to the id scan in step 1 and scan down from the notes id as well as up. The first version banner's `text.overline` also carries the release date (`October 9th, 2026`):

```bash
curl -s 'https://api.star-citizen.wiki/api/comm-links/21330'                                  # -> title, rsi_url, created_at, images
curl -sg 'https://api.star-citizen.wiki/api/comm-links?filter[title]=Inside%20Star%20Citizen'  # newest first; -g stops curl globbing the brackets
curl -s 'https://api.star-citizen.wiki/api/comm-links?limit=5&sort=-id'                       # newest overall
```

Announcements are titled like `Alpha 4.9: Frontier Tensions`; patch reports are always `Inside Star Citizen`. A patch report is not guaranteed - 4.10 and 4.10.1 have none, and the mirror listing is how you establish that rather than assuming one exists. An empty response body means the query was malformed, not that nothing matched; check the base endpoint returns 200 before believing a zero result.

**`== Roadmap deliverables ==`** is a `{| class="wikitable"` grouped by category with `colspan="2"` header rows. It comes from **RSI's roadmap, not the patch notes** - the two do not match, and deliverables get cut. The pre-release page already has this table; reconcile it against what shipped rather than rebuilding it. Link subjects that have wiki pages.

### 8. Write the lead

Wiki-written, not CIG's. One or two sentences naming what the release is actually for, cited.

**Never invent a summary.** If you cannot ground a claim in the notes, the announcement or the patch report, state the release factually instead: `'''Star Citizen Alpha 4.10.0''' is a major update for ''[[Star Citizen]]''.`

Cite whatever actually grounds the claim - era-5 leads commonly cite the patch report or a Roadmap Roundup rather than the notes. `<ref name="patchnotes">` is the corpus-wide convention (132 of 168 pages) and is the right name when the lead does cite the notes; do not force it when it does not.

No em dashes in wiki prose (`feedback_no_em_dash`).

### 9. Show the draft, then deploy and verify

**Show the assembled page before publishing and wait for an explicit yes** (`expand-stub-with-source` §5). This step overwrites a live 25-50KB article; the draft gate is not optional.

Publish through the MediaWiki MCP with `wiki: "starcitizen.tools"` and **`bot: true`**; confirm `botMarked` in the response.

Then run both gates. Neither is optional - a successful `update-page` proves only that the wiki stored something. Do not lean on `latestRevisionId` as a conflict guard; it is accepted but not enforced (`reference_mcp_updatepage_latestid_not_enforced`), so the byte-diff is the real check.

**Fidelity gate - did the extraction keep everything?** Every heading and body line **in the blocks you extracted in step 2** must appear in the output. (Not the whole fragment - most of it is marketing furniture, and gating on that floods you with false misses until you switch the gate off.) Normalise both sides - strip wiki markup, HTML tags, `&nbsp;`, punctuation, lowercase - and report any source line with no match. This is the gate that matters most: there is no committed generator, successive runs are not byte-reproducible, and silent truncation is the failure mode. During the pass it caught 19 lost table rows on 4.0.0 and a whole patch duplicated on 4.0.2.

**Byte-diff gate - did the wiki store what you sent?** Fetch `index.php?title=<title>&action=raw` and diff against your source. Use `action=raw`, not `get-page`, which truncates at 50k. Tolerate only a trailing-newline difference. Hand-pasting a long page has already introduced a stray blank line once; this is what catches it.

Fix and redeploy until both are clean.

**Purge after the final save.** Bucket reads register no page dependency, so each update page shows its neighbours' release dates, and `Patch notes` shows its list, as of that page's last parse. That lasts up to three days for `Patch notes` and for an undated upcoming page. After the last save, purge the neighbours and the list in one call. A single purge like this goes through with a browser User-Agent:

```bash
curl -s -A 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Safari/537.36' \
  -X POST https://starcitizen.tools/api.php \
  -d 'action=purge&format=json&formatversion=2&titles=Update:<prev>|Update:<next>|Patch notes'
```

Check that each title comes back with `"purged": true`. `Patch notes` draws its list as an AG Grid whose rows load from `/rest.php/aggrid/v0/grid/<pageid>/<token>/<index>/rows` (both values are `data-mw-aggrid-*` attributes in the page HTML), so the parsed HTML holds no versions at all. Confirm the new row through that endpoint, not by searching the page.

### 10. Update the main page

The main page (`Star Citizen Wiki`) reads the current patch from `Module:Mainpage/settings.json`, which is editor-owned and not mirrored in this repo, so edit it on the wiki. Show the change before saving, as in step 9.

- **`patches`**: point the `LIVE` entry's `name` and `page` at the new release and replace its `highlights`. That one entry feeds both the hero's status chip and the "New in <version>" card. Keep six short, wikilinked lines in the shape of the previous release's, ending with the bug-fix count (`129 bug fixes since 4.10.2`). Drop a PTU entry the release has superseded.
- **`event`**: when the release launches an event, it replaces the previous one. `starts`/`ends` are `YYYY-MM-DD HH:MM` UTC, and the card shows a countdown only when `ends` is set, so leave `ends` empty rather than guess an hour CIG has not published. Take the start time from CIG's event comm-link (IAE 2956: the free-fly comm-link, `November 13, 16:00 UTC`). `image` takes an ordinary photo (split layout); `banner` takes a 1080×83 strip from `Category:Main page banner images` (banner layout). The key decides the layout, so never put a photo in `banner`.
- Leave `featured` alone; another editor curates it.

Use `find-replace` on the two blocks rather than rewriting the file, then check the saved page still parses as JSON.

Then add the release to the date page (`November 12`, a mainspace page per calendar day), which the main page's "on this day" panel transcludes. Add a `[[<year>]]` row under `== Real-life events ==` in year order, or a bullet under that year's existing row, with one cited sentence in the shape of the previous release's entry (see `October 9` for 4.10.2).

Purge the main page and the date page, then confirm in `action=parse` of `Star Citizen Wiki` that "New in <version>", the event name and the date-page sentence all appear.

## Gotchas

- **Check the previous patch's page first.** Fetch its `action=raw` and match its conventions wherever they disagree with this document - the corpus is the authority, and it drifts. Cheapest possible guard against this file going stale.
- **Edit sections back to front.** MediaWiki's `section=N` replaces a section *and its subsections*, and promoting a label adds a subsection, renumbering everything after it. Section edits are much cheaper than a full-page write on a 50KB page.
- A section edit that would drop subsections is refused unless you pass `removeSubsections`. That refusal is usually telling you the target section is broader than you think - re-target rather than override.
- The mainspace twin (`Star Citizen Alpha 4.10.0`) is a redirect to the `Update:` page. Leave it alone.

## What this skill does not do

- **Eras 1-4** (below Alpha 4.0). Those pages are complete and were built from different sources - the wiki's comm-link mirror rather than the Vue fragment.
- **Detecting that a patch shipped.** An operator starts this; nothing polls.
- **Deciding whether a thin point release keeps `{{stub}}`.** If CIG published almost nothing, a short page is the correct outcome - do not pad it. Whether the tag stays is the owner's editorial call.
- **Authoring roadmap deliverables.** They come from RSI's roadmap and are usually already on the page before the patch ships.
