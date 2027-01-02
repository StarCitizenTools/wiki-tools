# scripts

Go programs that build wiki content, or plans for changing it, from data the
wiki does not maintain by hand, plus a few that rebuild this repository's
generated files or run checks.

None of them write to the wiki: publishing goes through the MediaWiki MCP
server, where an agent can resolve conflicts and make editorial calls. Nothing
here touches credentials, and every command runs unauthenticated.

## Requirements

Go 1.23+, provided by `mise install`. The only third-party module is `golang.org/x/net` (HTML parsing), which `go` fetches on first build.

## Tools

### Wiki content and edit plans

Each of these writes a file and, with `:diff`, reports how the live wiki differs.

| Tool | Generates | Source |
|---|---|---|
| [`starmap`](cmd/starmap/README.md) | `Module:Starmap/starmap.json` | [ARK Starmap API](https://robertsspaceindustries.com/starmap) |
| [`systemmap`](cmd/systemmap/README.md) | `Module:SystemMap/systems.json` | the starmap mirror + `pages/module/SystemMap/overlay.json` |
| [`uuidindex`](cmd/uuidindex/README.md) | reconciliation plan for the `UUID:` redirect namespace | the wiki itself (Bucket `entity.uuid` vs `UUID:` pages) |
| [`itemstubs`](cmd/itemstubs/README.md) | stub-page creation plan for datamined items missing from the wiki | [scunpacked-data](https://github.com/StarCitizenWiki/scunpacked-data) `items.json` vs Bucket `entity.uuid` |
| [`commlinks`](cmd/commlinks/README.md) | page and image plan for the Comm-Links of one RSI series or channel missing from the wiki | the [Star Citizen Wiki API](https://api.star-citizen.wiki) comm-links, RSI's Comm-Link pages and series listing, the Wayback Machine, and the wiki (Bucket `comm_link`) |
| [`deadlinks`](cmd/deadlinks/README.md) | plan that marks dead links in web citations and adds archived copies | the cited sites, the [Wayback Machine](https://web.archive.org) and the wiki itself |

### Repository files and checks

| Task | Does | Source |
|---|---|---|
| `mise run docindex` | rebuilds the page catalog in [`pages/README.md`](../pages/README.md) | the `README.md` beside every module, template and gadget |
| `mise run bucket:schemas` | rebuilds the [Bucket schema pages](../pages/bucket/README.md), `pages/bucket/*.json` | the property manifests listed in `Module:BucketQuery/manifests.json` |
| `mise run doclinks` | lists relative links that lead to no file or heading; links to other sites are not checked | every `.md` file in the repository |
| `mise run datatablerows` | prints a row count per live `{{Data table}}` grid, to compare before and after a change to the grids | the wiki itself (rendered HTML + the AGGrid REST endpoint) |

`mise run lint` fails while the output of `docindex` or `bucket:schemas` is stale,
or while `doclinks` finds a broken link.

## Usage

The content tools all follow the same shape:

```sh
mise run starmap:diff     # has upstream changed? exits 1 if the live page is stale
mise run starmap          # write the file to scripts/out/
```

Then publish the result to the wiki. `commlinks` has a pair of tasks per series,
such as `commlinks:chairman` and `commlinks:chairman:diff`; `mise tasks` lists them.

> **Publishing large files.** The MCP `update-page` tool takes the page source as
> a parameter, so an agent has to hold the whole file in context to send it. That
> is fine for ordinary pages, but not for a megabyte of JSON like the starmap.
> Those are posted to the action API directly, streaming the file from disk.

`:diff` is the one to reach for routinely — it is read-only and safe to run on a
schedule to answer "has CIG changed anything?". For the starmap it prints a
field-level summary rather than a line diff, because the file is large:

```
DRIFT against Module:Starmap/starmap.json (rev 374320)
  systems: 90 -> 90  (+0 added, -0 removed, 86 changed)
         86x aggregated_danger
  objects: 889 -> 889  (+0 added, -0 removed, 0 changed)
```

Run `go run ./cmd/<tool> -h` for the full flag list.

## Output is not committed

Generated wiki content lands in `scripts/out/`, which is gitignored. It is
mirrored upstream data, or a plan describing the wiki at one moment: committing
it would add churn on every run without adding anything reviewable.

`systemmap` is the exception, and for the same reason: the diff of its
output *is* the review, and it is generated from a committed overlay of editorial
corrections that only means anything alongside it. It writes straight to
`pages/module/SystemMap/systems.json`.

## Warnings you should not ignore

**Schema drift.** `starmap` and `systemmap` check every upstream field against a
known-key set and report anything new:

```
WARNING: 1 unrecognised upstream field(s):
  object.orbital_inclination
```

The output is still valid — the new field is simply not included. But it means
the upstream data changed, so somebody should decide whether we want it.
Without the warning, an upstream rename would go unnoticed.

**Refusing to write.** A run aborts if the upstream returns implausibly little
data (`-min-systems` / `-min-objects` for starmap, `-min-systems` for systemmap,
`-min-uuids` / `-min-pages` for uuidindex, `-min-items` / `-min-uuids` for
itemstubs, `-min-citations` for deadlinks). That is a degraded API, not a real change; overriding the floor is
almost never the right response.

**Refusing to delete (or create).** `uuidindex` is the only tool whose plan can
remove pages, so it also caps how many (`-max-delete`, default 100). Tripping
the cap writes the plan to `<out>.rejected.json` and exits **2** rather than 1,
so the deletions can be read before anyone decides they are real. Raise the
cap only after reading them. `itemstubs` caps the other direction with
`-max-create` (default 500) — a plan proposing hundreds of new pages is as
likely to be a config mistake (a type wrongly allowlisted) as a real
backlog, and gets the same read-before-raising treatment. `commlinks` has the
same flag with a default of 10.

## Adding a tool

Put the command in `cmd/<name>/`, and reuse the shared packages rather than
re-solving their problems:

- `internal/httpx` — rate-limited HTTP with bounded retry and backoff.
- `internal/mediawiki` — read-only page fetch, for diffing against what is live.
- `internal/bucket` — paged reads of a Bucket table, retrying the rate
  limiter's empty answer instead of reading it as the end of the table.

Then add `<name>` and `<name>:diff` tasks to `.mise.toml`, a row to the table
above, and a `README.md` beside the command for what is specific to it. Keep the
tool read-only: generating and publishing are separate steps on purpose, so that
a bad generation cannot become a bad edit without someone looking at it first.
