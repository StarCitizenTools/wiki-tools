# Gadget-instantDiffs

Opens diffs and revisions in a dialog on the current page. This is [Instant Diffs](https://www.mediawiki.org/wiki/Instant_Diffs) by Serhio Magpie, with a site configuration and a style fix for the Citizen skin.

## Installation

1. Build and deploy Instant Diffs from [its repository](https://github.com/SerDIDG/instant-diffs), with `target` set to `MediaWiki:Gadget-$name` and `i18n` to `MediaWiki:Gadget-$name-i18n/` in `env.json`. For the Star Citizen Wiki, `server` is `https://starcitizen.tools` and `scriptPath` is an empty string.
2. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
3. Add this line to `MediaWiki:Gadgets-definition`:

```text
* instantDiffs [ResourceLoader|default|dependencies=site,mediawiki.api,mediawiki.util,mediawiki.storage,mediawiki.notification,mediawiki.Title,oojs|rights=viewmywatchlist]|instantDiffs-config.js|instantDiffs.js|instantDiffs-citizen.css
```

`rights=viewmywatchlist` limits it to people who can view their own watchlist, which by default means logged-in users. `Gadget-instantDiffs-citizen.css` only affects the Citizen skin.

## Gotchas

- `Gadget-instantDiffs.js`, `Gadget-instantDiffs.css` and the `Gadget-instantDiffs-i18n` pages are build output and are not mirrored here. Deploying a new version overwrites them, so put site settings in [`Gadget-instantDiffs-config.js`](Gadget-instantDiffs-config.js).
- Keep `instantDiffs-config.js` before `instantDiffs.js` on the registry line. Instant Diffs reads its defaults once, when it starts.
- `logTimers: false` stops the timing messages in the browser console. Warnings and errors still appear there.
- The script loads `Gadget-instantDiffs.css` itself, so the registry line does not list it.
