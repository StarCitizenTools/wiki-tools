# Gadget-purge

Adds a Purge item to the page's More menu, which refreshes the page along with its links, categories and stored data. The page then reloads and a message says whether everything was updated. If the purge fails, the page stays as it is and the message says why.

Clicking with Ctrl, Shift, Alt or Command held opens MediaWiki's own purge form instead.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* purge[ResourceLoader|default|package|dependencies=mediawiki.api,mediawiki.util,mediawiki.notification,mediawiki.storage|rights=verified-edit]|purge.js|purge-outcome.js
```

Before you use it:

- Change `rights=verified-edit` to a right your wiki has. `verified-edit` is specific to the Star Citizen Wiki. To offer the gadget to everyone, remove `rights=`.
- Check that your skin has the `p-cactions` menu, where the item is added. The item has an icon only on Citizen.
- The interface text is in English, written directly in the script.

## Gotchas

- Keep `forcelinkupdate` in the request. Without it, a purge refreshes the page but not its categories or stored data.
- [`Gadget-purge-outcome.js`](Gadget-purge-outcome.js) must not use the DOM or `mw`, because `tests/js/purge-outcome.test.js` runs it in Node.
