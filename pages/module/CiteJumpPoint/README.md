# Module:CiteJumpPoint

Cites an article in Jump Point magazine, with a link to the issue and the day it was published.

Editors use this through `{{Cite Jump Point}}`; see [Template:Cite Jump Point](https://starcitizen.tools/Template:Cite_Jump_Point).

## For module editors

### API

- `p.main(frame)` is the `#invoke` entry point. It reads the arguments via [Module:Arguments](https://starcitizen.tools/Module:Arguments) and calls `render`.
- `p.render(args)` returns the citation as wikitext, with its `<templatestyles>` tag. `args` takes the parameters of the template, without blank values. A missing title or issue gives an error message and not a script error.
- `p.getIssue(args)` returns the issue number in the form `06-10`, or nil.

### Gotchas

- The look comes from `Module:CiteWeb/Layout`, which [Module:CiteWeb](https://starcitizen.tools/Module:CiteWeb) and [Module:CiteGame](https://starcitizen.tools/Module:CiteGame) also use.
- The publication date is read from the `jump_point_issue` table of [Extension:Bucket](https://www.mediawiki.org/wiki/Extension:Bucket), which [Module:JumpPointMagazine](https://starcitizen.tools/Module:JumpPointMagazine) fills. A citation shows a corrected date only after its own page is parsed again.
- `month` holds the number of the issue in its volume, not a calendar month. Volume 1 has 13 issues, and some later volumes have six.
