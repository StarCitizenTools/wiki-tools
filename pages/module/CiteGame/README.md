# Module:CiteGame

Cites something seen in the game, with the build it was seen in.

Editors use this through `{{Cite game}}`; see [Template:Cite game](https://starcitizen.tools/Template:Cite_game).

## For module editors

### API

- `p.main(frame)` is the `#invoke` entry point. It reads the arguments via [Module:Arguments](https://starcitizen.tools/Module:Arguments) and calls `render`.
- `p.render(args)` returns the citation as wikitext, with its `<templatestyles>` tag. `args` takes the parameters of the template, without blank values.
- `p.formatBuild(build)` returns an Alpha build as a link to its update page, and any other text as it is.

### Gotchas

- The look comes from `Module:CiteWeb/Layout`, which [Module:CiteWeb](https://starcitizen.tools/Module:CiteWeb) and [Module:CiteJumpPoint](https://starcitizen.tools/Module:CiteJumpPoint) also use.
- A link whose text names a different version than its page is left alone, because only the editor knows which one is right.
- The module does not check that the update page exists, so a wrong number gives a red link.
