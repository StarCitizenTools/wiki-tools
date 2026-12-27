# wiki-tools

The code behind the [Star Citizen Wiki](https://starcitizen.tools): its Lua modules, templates and gadgets, and the programs that generate wiki content from game and website data.

## Find your way

| Looking for | Go to |
|---|---|
| A gadget, to read about or install on your own wiki | [Gadget list](pages/README.md#gadgets), and [how gadgets are organised](pages/mediawiki/README.md) |
| A Lua module | [Module list](pages/README.md#module-pages) |
| A template | [Template list](pages/README.md#template-pages) |
| The tables that store the wiki's structured data | [Bucket schemas](pages/bucket/README.md) |
| How a wiki page's title maps to a file here | [`pages/`](pages/README.md) |
| The programs that generate wiki content or plan edits | [`scripts/`](scripts/README.md) |
| How the tests work | [`tests/`](tests/README.md) |
| The photo template for the main page's event cards | [`design/mainpage/`](design/mainpage/README.md) |
| The rules for changing anything here | [`AGENTS.md`](AGENTS.md), written for coding agents and people alike |

`types/mw/` holds LuaCATS stubs for the Scribunto `mw` API, which give editors completion and type checks.

## Development

Install [mise](https://mise.jdx.dev) and [Lua 5.1](tests/README.md#lua-51), then:

```sh
mise install        # Toolchain, pinned in .mise.toml
lefthook install    # Pre-commit formatting checks
mise run lint       # Formatting and consistency checks
mise run fix        # Auto-fix formatting
mise run test       # Every local test; `mise tasks` lists them individually
```

Lint and tests also run in CI on every pull request. Anything that depends on the live wiki is checked on a sandbox page instead, as described in `AGENTS.md`.

Merging does not change the wiki. Pages are deployed separately, with the `deploy-to-wiki` skill, and edits made on the wiki come back with `sync-from-wiki`.

## Agent skills

[`.agents/skills/`](.agents/skills) holds one directory per wiki workflow, such as deploying and syncing pages, importing patch notes, expanding stubs and overhauling company pages. Each `SKILL.md` says when to use it. Describe the task in plain English and the agent picks the matching skill.

## License

[MIT](LICENSE)
