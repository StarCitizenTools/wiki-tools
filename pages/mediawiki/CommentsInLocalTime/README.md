# Gadget-CommentsInLocalTime

Shows the times in talk page signatures in the reader's own time zone and date format. Hover over a time to see the original UTC one.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* CommentsInLocalTime[ResourceLoader|default|namespaces=1,3,4,5,7,9,11,13,15,461,829,3001,3003,3005,3007,3009,3017,9593,30001]|CommentsInLocalTime.js|CommentsInLocalTime.css
```

Before you use it:

- Change `namespaces=` to the namespaces where people sign comments on your wiki. The numbers from 461 up are specific to the Star Citizen Wiki, and 4 is the project namespace.
- Signatures must be in UTC with English month names, such as `01:09, 10 December 2026 (UTC)`.

It works on any skin.

## Gotchas

- The time zone comes from the browser, not from the reader's MediaWiki preferences.
- Do not add `moment` as a dependency. MediaWiki has deprecated it, and the browser's `Intl` does the formatting.
