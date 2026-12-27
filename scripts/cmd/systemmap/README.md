# systemmap

Rebuilds `Module:SystemMap/systems.json`, the orbit-rail data behind
`{{System map}}`, from the ARK Starmap plus `pages/module/SystemMap/overlay.json`.
See [`../../README.md`](../../README.md) for how to run it.

This file covers running the tool and correcting its output. [`DERIVATION.md`](DERIVATION.md)
covers how each value is worked out from upstream's data and why; read it before
changing the generator, or `Module:SystemMap/Data`, which shares its tables.

The wiki-facing documentation is deliberately thin: `pages/module/SystemMap/README.md`
and `pages/template/System map/README.md` are deployed as `/doc` pages and only
tell an editor that the file is generated, where to go instead, and how to read
the rail.

## Adding a system

1. Add its name to `systems` in the overlay, in the position it should appear.
   An empty entry is valid and means nothing needed correcting.
2. Run `mise run systemmap` and read the diff.
3. Read where the belts landed. Upstream's `distance` places 62 of the 69, so
   this is no longer the per-system cost it was — but check each against the
   belt article's own prose, and write an `after` only where the two genuinely
   disagree. Four such disagreements exist today, all
   [recorded with their reasons](DERIVATION.md#the-eight-after-entries-left).
4. Check the star's page title. `<System> (star)` is the convention for a system
   with one star, but Terra's star is `Terra Nova`; a binary's stars take their
   own designations, `Tyrol A` and `Tyrol B`.
5. Verify every title the run emits against the wiki with `redirects=1`, and
   **compare the redirect target** rather than only asking whether the page
   exists. A redirect passes an existence probe while pointing somewhere else:
   `Charon` resolves to `Charon system`, and `Kyuk'ya Belt Alpha` to
   `Kyuk'ya belt alpha`.
6. Add the system to `internal/systemmap/testdata/starmap.json`, or the
   reproduction test will fail. See the README there.

Every subtype and star class upstream ships is already mapped, so a new system
needs no code change unless CIG adds a vocabulary term, which is
[a two-file job](DERIVATION.md#glyphs).

Titles are stored rather than looked up, so this does not self-heal: a moved
article has to be corrected in the overlay and regenerated.
`Category:Pages with a broken system map link` is where that surfaces on the
wiki, alongside the bodies nobody has written up yet, so the category is mostly a
content backlog rather than a fault report.

## Two inputs, because they fail differently

```
scripts/out/starmap.json              upstream mirror, gitignored, refetched
pages/module/SystemMap/overlay.json   editorial corrections, committed, hand-owned
        |
        v
pages/module/SystemMap/systems.json   committed, deployed via MCP
```

Upstream data goes stale and gets refetched. Editorial judgement has to survive
that refetch: which article a body links to, which planet is really a moon, and
the handful of belt placements where the wiki's own articles disagree with
upstream. Before this tool both lived in the same hand-edited file, so the
refetch would have overwritten the judgement.

The line between the two moves as the derivation gets better, and it moves one
way. Where a belt sits used to be judgement, written out 58 times; carrying
upstream's `distance` through the mirror derived 50 of those, leaving the eight
the data cannot settle. Deriving something the overlay was carrying is a
strictly better outcome than transcribing it again, because a derivation holds
for the systems nobody has looked at yet.

**The output is committed source, not a `scripts/out/` artifact.** It is
reviewed as a diff, and the overlay only means anything next to it.

## The overlay fails loudly

A correction keyed to a body that is not there **stops the build**:

```
error: system Stanton: overlay corrects "Arccorp", which is not a body in this
system (it may have been renamed upstream, excluded, or misspelled here)
```

That is the design. A correction that silently stops matching is exactly how the
work gets lost: upstream renames something, the entry quietly becomes a no-op,
and the map ships with a missing icon or a body in the wrong orbit. The same
applies to `after` and `moonOf` targets, to systems, and to unknown keys in the
overlay itself.

Exclusion patterns are the one exception. They are global while the output is
only the systems the overlay lists, so a pattern matching nothing is reported as
a note rather than an error.

## The overlay's keys

Everything the generator does not [derive](DERIVATION.md#what-is-derived) is an overlay key.

Per body, under a system's `bodies`: `page`, `label`, `icon`, `iconRatio`,
`after` (position a body upstream's own `distance` cannot order;
[eight of them](DERIVATION.md#the-eight-after-entries-left)), `moonOf` (reparent, as Pyro IV under Pyro V), and `km`.

A star is corrected in a sibling `star` block rather than under `bodies`.
Terra's `"star": { "page": "Terra Nova" }` is the whole of it, and a second star
goes in a `companion` block beside it. Both take the same keys except `after`
and `moonOf`, which a body that holds no slot on the planet rail has no use for,
and their `km` is a radius. Filing a star under `bodies` fails the build with
`overlay corrects …` instead of being ignored, so the mistake costs a run rather
than producing a wrong map. So does a `companion` block on a system with one
star, and a `star` block on one of the two systems that have none.

Per system: `page` corrects the system's own article title, which is otherwise
`<upstream name> system`. Kyuk'ya needs it, because upstream still carries the
Perry Line name and calls the system `Kyuk'ya (Indra)`. `companionShape`
overrides how two stars are drawn and should be left alone, since
[it is derived](DERIVATION.md#a-second-star-and-which-of-two-shapes-it-takes).

A top-level `exclude` list, a sibling of `systems`, drops matching bodies from
every system; `*` is its only wildcard. A pattern names a body the way the
overlay does: plainly, or in the type-qualified form two bodies sharing a name
need, as `Ellis XI (PLANET)`. The plain form drops both, the qualified form
drops one. It currently carries upstream's protoplanetary disk placeholders
under both spellings, RSI's and its typo, and the skeletal protoplanet upstream
files under the same designation as Ellis XI's cluster, which is the body that
actually has an article.

## What reads the output

| Page | Responsibility |
| --- | --- |
| `Module:SystemMap` | Entry point. Argument parsing, page-existence annotation, tracking categories. Hands the rail to `Module:CollapsibleCard` for the card shell and collapse. |
| `Module:SystemMap/Data` | System-name resolution, glyph classification, model building, body-count summary. Pure. |
| `Module:SystemMap/Renderer` | Model to HTML, the rail only; the card supplies the header. Pure. |
| `Module:SystemMap/systems.json` | This tool's output: the bodies of every rolled-out system, in orbital order. |
| `Module:SystemMap/styles.css` | TemplateStyles. |

Two tables span the boundary and have to be changed on both sides at once:
`SUBTYPE_KIND` in `Data.lua` against `vocab.go`, and `SCALE_TIER` in `Data.lua`
against the tiers this tool writes.

## Tests

`cd scripts && go test ./...` runs this package's suite in
`internal/systemmap`, including the acceptance gate: regenerating must reproduce
every system captured in `internal/systemmap/testdata/systems.live.json` exactly
as the wiki serves it. The capture is widened rather than reset, so the gate only
ever grows, but it therefore lags the rollout: anything shipped since the last
capture is checked only against the committed `systems.json`, which cannot see a
hand edit made on the wiki. Re-capture after deploying.
`internal/systemmap/testdata/README.md` covers the fixtures and how to refresh
them.

The Lua side has its own suite at `Module:SystemMap/testcases`, run locally with
`mise run test:lua:unit SystemMap`.
