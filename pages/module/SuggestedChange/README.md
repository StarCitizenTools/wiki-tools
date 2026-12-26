# Module:SuggestedChange

Renders a reader's suggested change to an article: its status, the change with the differing words marked, the reason and the source.

Editors use this through [Template:Suggested change](https://starcitizen.tools/Template:Suggested_change).

## For module editors

### API

- `p.main(frame)`: the `#invoke` entry point. Reads the template's arguments via [Module:Arguments](https://starcitizen.tools/Module:Arguments).

### Gotchas

- The `suggestChangeReview` gadget finds suggestions by `data-gadget-suggestchangereview-status` the edit link by `data-gadget-suggestchangereview-section`, and the row for its buttons by `data-gadget-suggestchangereview-buttons`. It edits the `status` parameter in the topic's wikitext, so renaming the template or that parameter breaks its buttons.
- An unknown `status` renders as open, so a typo never drops a suggestion from the queue.
- "Show in article" searches for the longest run of words without a hyphen, comma or ampersand. Those characters have a meaning in a text fragment, and MediaWiki undoes their percent-encoding in links.
