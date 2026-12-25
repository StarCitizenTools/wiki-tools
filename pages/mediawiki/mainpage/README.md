# Gadget-mainpage

Adds the moving parts of the main page that [Module:Mainpage](../../module/Mainpage) renders. The page works without JavaScript; only the recent-changes list needs it, and its card then shows just a "See all changes" link.

The gadget has six independent features:

- the large hero image, loaded after the rest of the page
- site statistics that stay up to date
- a search label that cycles through suggestions
- event countdowns
- fades that show when a card has more to scroll
- the list of recent changes

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* mainpage[ResourceLoader|default|hidden|categories=Pages using main page gadget]|mainpage.js|mainpage.css
```

Before you use it:

- Expect to adapt it. The script relies on the HTML and class names of Module:Mainpage and [Module:Countdown](../../module/Countdown).
- Put your main page in `Category:Pages using main page gadget`, or change the category in the line above.

## Usage

Each feature runs only where it finds its own `data-gadget-mainpage-*` attribute, so you can use some and leave out the rest. The header comment of [`Gadget-mainpage.js`](Gadget-mainpage.js) shows the markup for each one.

## Gotchas

- [`Gadget-mainpage.css`](Gadget-mainpage.css) styles only the rolling digits, which the script creates. All other styles belong to the modules.
