# Module:Cite RSI

Renders a citation of a page on robertsspaceindustries.com with [Module:Cite web](https://starcitizen.tools/Module:Cite_web), and accepts links without the domain.

Editors use this through `{{Cite RSI}}`; see [Template:Cite RSI](https://starcitizen.tools/Template:Cite_RSI).

## For module editors

### API

- `p.main(frame)` is the `#invoke` entry point. It reads the arguments via [Module:Arguments](https://starcitizen.tools/Module:Arguments) and calls `render`.
- `p.render(args)` completes `args.url` in place and returns what `render` of Module:Cite web returns.

### Gotchas

- A link to another site is left as it is, because many articles cite videos with this template.
- `text` wins over `title`, because citations that give both have the wording for readers in `text`.
- Anything after the first space in `url` is dropped. Some citations have a label there.
