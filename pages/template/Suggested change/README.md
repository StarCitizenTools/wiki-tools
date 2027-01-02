# Template:Suggested change

Shows a change a reader suggested for an article, on the article's talk page. The "Suggest a change" button on articles adds it.

## Usage

To close a suggestion, press **Mark done** or **Decline** in it, which verified editors see. Both ask for a reply to the reader and post it. Left empty, **Mark done** posts "Done, thank you!"; **Decline** needs a reason. A closed suggestion has **Reopen** in its header. Without the buttons, change `status` to `done` or `declined` and reply to the topic.

```wikitext
{{Suggested change
|status=open
|revision=414335
|from=text
|original=specially designed Pisces snub
|suggested=specially designed C8 Pisces snub
|reason=Names the exact model.
|source=Seen in game: Alpha 4.4, ship hangar
}}
```

## Parameters

| Name | Label | Type | Required | Default | Description | Example | Aliases |
|------|-------|------|----------|---------|-------------|---------|---------|
| `status` | Status | string | Yes | `open` | `open`, `done` or `declined`. Anything else counts as open. | `done` |  |
| `revision` | Revision | number | No |  | ID of the article revision the reader was looking at. | `414335` |  |
| `from` | Comes from | string | No | `text` | `text` for article text, `template` for text shown by a template, which may come from the article or from game data, `page` for the page as a whole. | `text` |  |
| `section` | Section | string | No |  | Anchor of the article section the passage is in. | `History` |  |
| `original` | Original text | string | No |  | The passage as it was in the article. | `Pisces snub` |  |
| `suggested` | Suggested text | string | No |  | What the passage should say. | `C8 Pisces snub` |  |
| `remove` | Remove | string | No |  | `yes` when the passage should be removed. Used only without a suggested text. | `yes` |  |
| `reason` | Reason | string | No |  | Why it should change. | `Names the exact model.` |  |
| `source` | Source | string | No |  | How the reader knows. | `Seen in game: Alpha 4.4` |  |

## Behavior

- An open suggestion puts the talk page in [Category:Open suggestions](https://starcitizen.tools/Category:Open_suggestions), a closed one in [Category:Closed suggestions](https://starcitizen.tools/Category:Closed_suggestions). A page with both kinds is in both.
- A closed suggestion is folded; click its header to read it.
- An empty reason or source is left out.
- Search engines are told not to index a talk page that has a suggestion.
- Outside talk pages the template adds no category.

## See also

- [Module:SuggestedChange](https://starcitizen.tools/Module:SuggestedChange), the implementation.
