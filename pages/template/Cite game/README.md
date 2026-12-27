# Template:Cite game

Cites something seen in the game or found in its files, inside a `<ref>` tag. In VisualEditor, it is in the Cite menu.

## Usage

| Wikitext | Result |
|---|---|
| <syntaxhighlight inline lang="wikitext">{{Cite game\|build=4.8.0\|accessdate=2026-05-15}}</syntaxhighlight> | {{Cite game\|build=4.8.0\|accessdate=2026-05-15}} |
| <syntaxhighlight inline lang="wikitext">{{Cite game\|text=Plaque at [[Maria Pure of Heart]]\|build=3.17.0\|accessdate=2022-04-09}}</syntaxhighlight> | {{Cite game\|text=Plaque at [[Maria Pure of Heart]]\|build=3.17.0\|accessdate=2022-04-09}} |
| <syntaxhighlight inline lang="wikitext">{{Cite game\|text=Datamine\|build=4.2.1\|accessdate=2025-08-15}}</syntaxhighlight> | {{Cite game\|text=Datamine\|build=4.2.1\|accessdate=2025-08-15}} |

## Parameters

| Name | Label | Type | Required | Default | Description | Example | Aliases |
|------|-------|------|----------|---------|-------------|---------|---------|
| `build` | Build | string | Yes |  | The version of the game. For an Alpha build, the number is enough. | `4.8.0` |  |
| `text` | What you saw | string | No | `In-game survey` | What the information comes from, such as a sign, a mission or an item description. Use "Datamine" for the game files. | `Plaque at [[Maria Pure of Heart]]` | `title` |
| `accessdate` | Retrieved | date | Yes |  | The day you saw it, as YYYY-MM-DD. | `2026-05-15` | `access-date` |
| `game` | Game | string | No | `Star Citizen` | The name of the game, when it is not Star Citizen. | `Squadron 42` |  |

## Behavior

- An Alpha build links to its update page, however it is written: `4.8.0`, `Alpha 4.8.0` or a link.
- A build without its last number, such as `4.2`, links to the first patch, Alpha 4.2.0.
- Any other build, such as `Pyro Preview Channel`, is shown as it is written. So is a link whose text names a different version than its page.

## See also

- [Template:Cite web](https://starcitizen.tools/Template:Cite_web), for any website.
- [Template:Cite Jump Point](https://starcitizen.tools/Template:Cite_Jump_Point), for Jump Point magazine.
- [Module:CiteGame](https://starcitizen.tools/Module:CiteGame), implementation.
