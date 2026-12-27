# Module:Cite web

Renders a citation of a page on the web: a link with its title, where the page is, and when it was retrieved.

Editors use this through `{{Cite web}}`; see [Template:Cite web](https://starcitizen.tools/Template:Cite_web).

## For module editors

### API

- `p.main(frame)` is the `#invoke` entry point. It reads the arguments via [Module:Arguments](https://starcitizen.tools/Module:Arguments) and calls `render`.
- `p.render(args)` returns the citation as wikitext, with its `<templatestyles>` tag. `args` takes the parameters of the template, without blank values. A missing or invalid link gives an error message and not a script error.

### Extending

The logo, the kind of page and the guessed title come from the site modules of [Module:CiteLink](https://starcitizen.tools/Module:CiteLink), so a site is added there. A site without a module shows its domain.
