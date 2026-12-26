# AGENTS.md

Guidance for LLM agents working in this repository.

## Project Overview

Wiki pages, modules, and automation for [Star Citizen Wiki](https://starcitizen.tools). The `pages/` directory mirrors the wiki's namespace. Lua modules run in Scribunto (Lua 5.1) with the `mw` global.

### Filesystem mirror

- Each wiki namespace is a subdirectory under `pages/` (e.g., `module/`, `template/`).
- A page that has subpages lives inside its own directory next to those subpages. Examples:
  - `Module:InfoboxLua` → `pages/module/InfoboxLua/InfoboxLua.lua`
  - `Module:Entity` → `pages/module/Entity/Entity.lua`, with `Module:Entity/Base` at `pages/module/Entity/Base.lua`
  - `Template:Entity` → `pages/template/Entity/Entity.wikitext`, with `Template:Entity/Description` at `pages/template/Entity/Description.wikitext`
- A gadget's files share a directory named as in `MediaWiki:Gadgets-definition`, and that directory is not part of the title: `MediaWiki:Gadget-blame-text.js` → `pages/mediawiki/blame/Gadget-blame-text.js`. A file belongs to the gadget whose registry line names it.
- File extensions track content model: `.lua` for Scribunto modules, `.wikitext` for template/wikitext pages, `.css` for TemplateStyles and gadget styles, `.js` for gadget scripts.

## Architecture Patterns

- **Rendering components** (InfoboxLua and children): validate input with `Util.validateAndConstruct(rawData, schema)` against a schema from `Types.lua`, then build and return `mw.html` nodes. Each component exposes `p.getHtml(data)`.
- **Entity chain**: type modules are linked via `p.parent` (e.g., `Food → Item → Base`) and each contributes lifecycle hooks — `getSections`, `getStructuredData`, `getApiConfigs`, `getShortDescription`, `getExternalSites`. `Module:Entity` walks the chain to render the infobox and own page metadata (Bucket, SHORTDESC, categories); sibling renderers on the same page consume `Module:Entity/Data` for shared fetch + type resolution.

## Code Conventions

- Lua 5.1 with `require('strict')` at the top of every module.
- LuaCATS annotations (`--- @class`, `--- @field`, `--- @param`, `--- @return`).
- Comments carry durable facts, not the story of how the code got there. Keep a line only if it would stop a specific wrong edit — a constraint, a mechanism, an upstream defect the code works around, a label that looks wrong but isn't. Drop before/after framing, the alternatives weighed, the evidence count behind a conclusion, and restatements of what the code plainly says; those belong in the commit message and `git log`. Applies to Lua, CSS and wikitext alike, and to test comments.
- Module imports use MediaWiki paths: `require('Module:InfoboxLua/Util')`.
- CSS class prefix follows the owning component (e.g., `t-infobox-` for InfoboxLua). The `t-` prefix means **template**, so it is wrong for a gadget: gadget classes use `gadget-<gadgetname>-` (e.g. `gadget-blame-legend`), matching the `data-gadget-<gadgetname>-<key>` attribute convention below.
- CSS uses design tokens from the Citizen skin (`--space-md`, `--color-surface-1`, etc.).
- Gadgets that enhance server-rendered HTML read their context from `data-gadget-<gadgetname>-<key>` attributes on the target element (e.g. a `quantumUpload` placeholder carries `data-gadget-quantumupload-name`). Prefixing by gadget name keeps the contract traceable — `grep gadget-<name>-` finds every emitter and the owning gadget. HTML lowercases attribute names, so keep each segment lowercase in markup and read them via `el.dataset.gadget<Name><Key>`.

## Documentation

The `README.md` beside a module or template is the source of its on-wiki `/doc` page (`Module:X/doc`, `Template:X/doc`), converted by the `doc-page-from-readme` and `templatedata-from-readme` skills and pushed by `deploy-to-wiki`. The README's first paragraph becomes the TemplateData description VisualEditor shows, so keep it to what the template is and where to use it, two sentences at most.

- **Two audiences, never in one section.** Wiki editors read the template doc page: lead, `## Usage`, `## Parameters` (the table the converter turns into TemplateData), `## Behavior`, `## See also`. Module maintainers read `## For module editors` (`### API`, `### Extending`, `### Gotchas`, `### Styles` only for a real contract) on the module page, whose editor-facing content is one pointer sentence naming exactly the templates or pages that reach it. A Lua-only library names its `require` callers instead.
- **A gadget README stands on its own for someone installing the gadget on any wiki**, and is not deployed. H1 `# Gadget-<name>`, a lead, `## Installation` (the registry line verbatim, then everything it assumes about this wiki: rights, categories, templates, modules, extensions, skin tokens), `## Usage` for calling it from code or `## Markup` for the elements it looks for, `## Gotchas`. Changing a registry line means updating the quoted copy; lint fails when they differ. The lead's first sentence is also the gadget's description in user preferences, so write it for wiki users. For a gadget that is not `hidden`, `Gadget-<name>.wikitext` holds that sentence after the gadget's display name, linked to its directory on GitHub; lint fails when it is missing or differs.
- **Only what is unexpected or not obvious, and durable.** Cut anything derivable from the invocation, the parameter table, or the code; no history ("previously", "now"), no evidence counts, no task or PR references. No em dashes in wiki prose. The first mention of a MediaWiki extension on a page links to `https://www.mediawiki.org/wiki/Extension:<Name>`; later mentions stay plain.
- **Verify every behavioural sentence against the current code before keeping it.** Inherited README text is the main source of untrue docs: a value described as not stored that is, a clamp in the wrong direction, a limit that does not exist. Read the code, not the old README, and cite the line in the commit or report.
- **The page catalog in `pages/README.md` is generated.** `mise run docindex` rebuilds it from each page's README (H1 = title, first sentence = summary), and `mise run lint` fails while it is stale or a top-level module, template or gadget directory has no README. Never edit the block between the `docindex` markers by hand.
- **The repo is a partial mirror of the wiki.** A page can exist on the wiki with no mirror here (`Module:Manufacturer` does), and a mirror can lag the wiki. Before documenting a file or calling a missing `require` target a defect, diff the local copy against `https://starcitizen.tools/<Title>?action=raw` and sync it first if it drifted.

## Wiki URL paths

Star Citizen Wiki runs with `$wgArticlePath = "/$1"` — articles live at the **root**, not under `/wiki/`. How you reference a file depends on the context:

- **CSS `url()` (`mask-image`, `background-image`, …)** — use the file's **direct CDN URL**, `https://media.starcitizen.tools/<a>/<ab>/<File>`. Do **not** use `/Special:FilePath/<File>` here: it is a double redirect (`Special:FilePath` → `Special:Redirect/file` → CDN) served `Cache-Control: max-age=0`, so the browser re-walks both hops on every render, while the CDN URL is cacheable (~31 days). TemplateStyles allowlists the `media.starcitizen.tools` host (`$wgTemplateStylesAllowedUrls`, in the `sct-docker-images` repo), so the absolute URL survives the CSS sanitizer. The `<a>/<ab>` segment is `md5(filename)` (first hex char / first two) — resolve it once with `curl -sIL https://starcitizen.tools/Special:FilePath/<File>` and paste the final `Location`. Only do this for stable, long-lived files (e.g. Codex icons): a rename moves the path, and the CSS must then be updated by hand.
- **Wikitext / Lua** — prefer `[[Page name]]` or `[[File:…]]` and let MediaWiki build the cached URL. When you must compose a file URL by hand, `/Special:FilePath/<File>` is the robust choice (resilient to renames; `/wiki/Special:FilePath/…` 404s). For internal links, `/<Page name>`.

## Scribunto API

Modules run in [Scribunto](https://www.mediawiki.org/wiki/Extension:Scribunto/Lua_reference_manual) and have access to the `mw` global. LuaCATS type stubs for the full API live in `types/mw/`, sourced from the [REL1_43 branch](https://github.com/wikimedia/mediawiki-extensions-Scribunto/tree/REL1_43/includes/Engines/LuaCommon/lualib).

### HTML tags in wikitext

MediaWiki's parser sanitizes unknown HTML tags by escaping them as literal text rather than rendering them. `mw.html` output is subject to the same allowlist. The canonical set is defined in [Sanitizer.php's `getRecognizedTagData()`](https://github.com/wikimedia/mediawiki/blob/REL1_43/includes/parser/Sanitizer.php) for MediaWiki 1.43.

Key gotchas:

- HTML5 structural tags — `header`, `footer`, `figure`, `figcaption`, `section`, `article`, `aside`, `nav`, `main`, `hgroup` — are **not** allowed. Use `<div>` or `<p>` with a role class instead.
- `<details>` and `<summary>` work on this wiki because `Extension:Details` provides them; they are not in MediaWiki core.

### Bucket

[Bucket](https://www.mediawiki.org/wiki/Extension:Bucket) stores Entity structured data. Reach it through `mw.ext.bucket`, resolved when a query runs: `require('mw.ext.bucket')` returns a fresh, non-callable copy of the library on the wiki, and the bare `bucket` global fails the undeclared-global scan. QueryBuilder methods are called with a dot (`bucket('x').select('y')`), never a colon. Limits verified live: 60 fields per bucket, bucket name plus field name at most 51 characters, repeated fields must be indexed, one `orderBy`, 5,000 rows, 2 s per query. Joins are LEFT until a `where()` names a joined field, which makes them INNER without warning; `Not()` and `And()` over one repeated field do not work; a relational comparison against an empty string matches every row. `put()` applies on link update, so `action=parse` previews write nothing. Entity code goes through `Module:Entity/Store`; a filter may name a property in any bucket, and that bucket is joined once and the join becomes INNER, the has-a-value semantics a filter means. A property lives in the `entity` bucket when it is emitted by `Base` or `Entity`, for more than one kind (Effects, emitted by Consumable on both Item and Commodity pages; Scm speed, emitted by both Vehicle and FlightController), or by `Item` itself (the Item kind spans three buckets); every other property lives in the one bucket its emitting modules map to. A manifest entry names exactly one bucket, so `kind` never decides where a property is read, only which manifest answers for a name two manifests declare. To move a property between tables, add `migrateTo` so the writer fills both, wait for every page to re-parse, then point `bucket` at the new table. Changing a column's type (INTEGER to DOUBLE included) empties that column for every row; every page holding a value must be re-parsed afterwards.

## Testing

Unit tests use `Module:ScribuntoUnit` and live alongside the module they test as `testcases.lua`. They run locally only: `deploy-to-wiki` never pushes them, because the documentation module would execute a `Module:<Name>/testcases` page on every module-page render and show stale failures once the module moved on. Anything that needs the live wiki is checked on a sandbox page (Browser Testing below).

- Run them locally with `mise run test` (or `mise run test:lua:unit`, plus `mise run test:lua:unit <ModuleName>` to filter to one module). The suites run headless via the [`mediawiki-scribuntounit`](https://github.com/StarCitizenTools/mediawiki-scribuntounit) runner, consumed via mise (the `[tools]` entry provides `scribuntounit` + `scribuntounit-fetch`; needs a system `lua5.1` + `curl`/`wget`). The runner fetches the Scribunto lualib (pinned via `scribunto.ref` in the config, default `REL1_43`) into a gitignored `.scribuntounit/` cache — `test:lua:unit` depends on `test:lua:fetch`, so it's automatic. It auto-discovers every `pages/module/**/testcases.lua` — no registry — and is a merge-blocking CI gate. Wiki-specific config (module root, render-primitive stubs, `mw.ext.aggrid`/`BadgeLua`/`Yesno` stand-ins) lives in `scribuntounit.config.lua` at the repo root; `tests/README.md` has the details.
- The runner covers **logic only** (type resolution, row-building, pure helpers), not rendered HTML, the Apiunto fetch layer, or the live Bucket store. Separately, `tests/manifest.lua` validates the Entity JSON config files (`mise run test:lua:manifest`). For rendering/visual behavior use Browser Testing below.
- A module that ships its own `testcases.lua` is loaded for real by the runner; render primitives without their own suite are stubbed (add them to `stubs` in `scribuntounit.config.lua`). Only test modules with real logic (validation, data transformation); skip pure rendering components.
- Prefix test functions with `test`; ScribuntoUnit ignores everything else.

### Browser Testing

To verify behavior that depends on wiki runtime — rendered output, parser behavior, extension APIs, cross-`#invoke` state, visual QA, automated UI flows — deploy a scratch module to `Module:Sandbox/<Username>/<TestName>` and a wikitext harness to `User:<Username>/sandbox/<test-name>`. Delete both pages once the question is answered.

- When creating a module page, always pass `contentModel: Scribunto` — the default `wikitext` silently produces "No such module" errors.
- **Use Playwright CLI (the `playwright-cli` skill) for any visual, CSS, or interaction check** — anything to do with how a thing *looks* or *behaves*. Parsing the page HTML (via `action=parse` or `get-page`) only proves the markup/classes are emitted; it cannot tell you whether styles loaded, an icon is the right size, hover states fire, or a `<details>` actually toggles. Those regressions are invisible to HTML inspection (e.g. a card that emits the right classes but renders unstyled because its TemplateStyles weren't injected). Drive a real browser: `playwright-cli open <url>`, then assert on **computed styles** and live interactions, e.g. `playwright-cli eval "() => getComputedStyle(document.querySelector('.t-collapsible-card__icon')).width"` and `playwright-cli click` to toggle. Reserve HTML-fetch checks for data/structure assertions (row counts, presence of a value), not for look-and-feel.
- Remember the live MediaWiki **parser cache**: after deploying a module change, `?action=purge` the test page (POST) before re-inspecting, or you will read a stale render.

## Formatting

Linters in `.mise.toml` enforce style. Run `mise run lint` to check, `mise run fix` to auto-fix.

## Project skills

Project-scoped agent skills live under `.agents/skills/<name>/SKILL.md`. They encode workflows specific to wiki-tools (e.g., deploying to the wiki, converting README parameter tables to TemplateData). Always check `.agents/skills/` for an applicable skill before improvising a workflow that overlaps with one of those concerns. Personal skills under `~/.claude/skills/` are not the right place for this project's conventions.
