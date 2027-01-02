# Gadget-suggestCore

A library shared by [Gadget-suggestDialog](../suggestDialog) and [Gadget-suggestReview](../suggestReview): it saves an edit, asks the wiki's captcha question when there is one, and styles buttons, fields and boxes. It does nothing by itself.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* suggestCore[ResourceLoader|hidden|package|dependencies=mediawiki.api]|suggestCore.js|suggestCore.css
```

The buttons are [Codex](https://doc.wikimedia.org/codex/latest/) CSS-only buttons, and need a skin that loads those styles on every page, as Citizen does.

Only captchas that ask a written question work, such as QuestyCaptcha from [Extension:ConfirmEdit](https://www.mediawiki.org/wiki/Extension:ConfirmEdit). With any other kind, people who are asked one cannot save.

## Usage

```js
const { saveWithCaptcha } = require( 'ext.gadget.suggestCore' );

saveWithCaptcha( { title, section: 'new', sectiontitle, text }, ( form, input ) => {
  container.replaceChildren( form );
  input.focus();
} ).then( ( edit ) => {}, ( error ) => {} );
```

The second argument runs only if the wiki asks a question. `error.message` can be shown to the reader, and `error.code` is the API's error code.

An optional third argument, `( question, error ) => ( { form, input, send } )`, builds the question form in another look. The library handles its submit event and disables `send` while the answer is checked. `error` is empty the first time and says so when an answer was wrong.

`setIcon( button, icon, label, size )` makes a [Codex icon](https://doc.wikimedia.org/codex/latest/icons/overview.html) the only content of a button. The icon comes from the calling gadget's own `codexIcons=`. `setLabel( button, label )` changes the label later.

The class `gadget-suggest-box` gives an element the background, border and shadow of the suggestion boxes.
