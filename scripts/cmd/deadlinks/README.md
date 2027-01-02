# deadlinks

Checks the links in `{{Cite web}}` and `{{Cite RSI}}`, looks for archived copies
of the dead ones on the Wayback Machine, and plans the edits that mark them.
See [`../../README.md`](../../README.md) for how the tools are run.

```sh
mise run deadlinks                                                   # the next 300 links
mise run deadlinks -- -match robertsspaceindustries.com/pledge       # only the pledge store
mise run deadlinks -- -limit 2000                                    # a longer run
```

A run checks a share of the links and keeps what it found in
`out/deadlinks-state.json`, so the next run continues from there. Deleting that
file starts over. Each site gets one request a second, and archive.org one in
three seconds.

## When a link counts as dead

Only after two checks at least a day apart (`-confirm`), because a site that is
down for an afternoon answers 404 too. So the first run never plans an edit for
a new dead link; run the tool again the next day.

| Answer | Result |
|---|---|
| 404, 410, or the domain does not exist | dead |
| The list of Comm-Links in place of a Comm-Link | dead: RSI answers 200 for the ones it has delisted |
| YouTube's oEmbed service has no such video | dead: the page of a removed video answers 200 |
| 429, 5xx or a timeout | `review`, and checked again the next day |
| 403, a redirect to a home page, a title such as "Page not found", a page without text | `review` |
| Galactapedia article missing from the Star Citizen Wiki API | `review`: RSI answers 200 for any article, and the API follows it with a delay |
| RSI's Starmap API has no such place | `review`: a mistyped code looks the same, and needs a correction |
| Starmap links without a `location`, Issue Council, and sites such as X, Reddit and Discord (`opaqueSites`) | `review`, without a request: the answer is the same for every address |

## Which copy is used

The copy closest to the access date, else the oldest, else the newest. Each is
opened first, and is skipped when it is an error page, the list of Comm-Links,
or a frame without text. Two citations of a link with different access dates can
get different copies. Open every copy that has a `copy.check`: it is a Comm-Link
without the usual article element, which is normal for an event page, but also
what a copy of the menu alone looks like. Read `copy.title` in the plan all the same: a copy can
show a later version of the page that no longer supports the article.

What was not searched for is not planned. A site, or archive.org, that answers
429 or fails three times in a row is left alone until the next run.

## The plan

`out/deadlinks.json` has:

| Key | Meaning | Apply with |
|---|---|---|
| `pages` | edits for each page. `copy` is the copy that was found; `no_copy` says why there is none | `update-page` with `operation: find-replace`, `latestId` from `latest_id`, and `edits` as the replacements (`find`, `replace_with`) |
| `waiting` | dead once, to be checked again | nothing |
| `review` | links that a person has to open | human judgement |

A dead link without a copy gets `urlstatus=dead` alone, which shows "Dead link"
and puts the page in `Category:Pages with unarchived dead links`. A later run
searches for a copy again. Read these links first: one that was mistyped, such
as `/ccomm-link/`, looks the same, and needs a correction instead. A citation
that has an archive link already gets only `urlstatus=dead`.

Items of RSI's Subscribers Store are left alone: every one answers 404 while the
store itself opens, so that does not show that an item is gone.

Links outside these two templates, such as prices in tables and fields of an
infobox, are not checked.
