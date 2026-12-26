# Gadget-suggestChangeCore

A library shared by [Gadget-suggestChangeDialog](../suggestChangeDialog) and [Gadget-suggestChangeReview](../suggestChangeReview): it saves an edit, asks the wiki's captcha question when there is one, and styles buttons and fields. It does nothing by itself.

## Installation

1. Copy each `Gadget-*` file in this directory to the `MediaWiki:` page with the same name.
2. Add this line to `MediaWiki:Gadgets-definition`:

```text
* suggestChangeCore[ResourceLoader|hidden|package|dependencies=mediawiki.api]|suggestChangeCore.js|suggestChangeCore.css
```

The buttons are [Codex](https://doc.wikimedia.org/codex/latest/) CSS-only buttons, and need a skin that loads those styles on every page, as Citizen does.

Only captchas that ask a written question work, such as QuestyCaptcha from [Extension:ConfirmEdit](https://www.mediawiki.org/wiki/Extension:ConfirmEdit). With any other kind, people who are asked one cannot save.

## Usage

```js
const { saveWithCaptcha } = require( 'ext.gadget.suggestChangeCore' );

saveWithCaptcha( { title, section: 'new', sectiontitle, text }, ( form, input ) => {
  container.replaceChildren( form );
  input.focus();
} ).then( ( edit ) => {}, ( error ) => {} );
```

The second argument runs only if the wiki asks a question. `error.message` can be shown to the reader, and `error.code` is the API's error code.
