'use strict';

const { test } = require( 'node:test' );
const assert = require( 'node:assert/strict' );
const { setStatus } = require( '../../pages/mediawiki/suggestChangeReview/Gadget-suggestChangeReview-wikitext.js' );

const SIGN = '~~' + '~~';
const TOPIC = '== Suggestion: "x" ==\n{{Suggested change\n|status=open\n|original=a &#124;status=open\n|suggested=\n}} [[User:A|A]] 12:00\n: Looks right. [[User:B|B]]\n\n';

test( 'setStatus: changes the status and replies below the discussion', () => {
	const out = setStatus( TOPIC, 'done', 'Done, thank you!' );
	assert.equal( out, `== Suggestion: "x" ==\n{{Suggested change\n|status=done\n|original=a &#124;status=open\n|suggested=\n}} [[User:A|A]] 12:00\n: Looks right. [[User:B|B]]\n: Done, thank you! ${ SIGN }` );
} );

test( 'setStatus: reopening keeps earlier replies', () => {
	const out = setStatus( setStatus( TOPIC, 'declined', 'Declined: $& no.' ), 'open', 'Reopened\nthis.' );
	assert.match( out, /\|status=open\n/ );
	assert.ok( out.endsWith( `: Declined: $& no. ${ SIGN }\n: Reopened this. ${ SIGN }` ) );
} );

test( 'setStatus: one-line and empty statuses', () => {
	assert.match( setStatus( '{{suggested change|status=|original=a}}', 'done', 'x' ), /^\{\{suggested change\|status=done\|original=a\}\}/ );
} );

test( 'setStatus: refuses a section it cannot be sure about', () => {
	assert.equal( setStatus( 'No template here.', 'done', 'x' ), null );
	assert.equal( setStatus( TOPIC + TOPIC, 'done', 'x' ), null );
	assert.equal( setStatus( '{{Suggested change|original=a}}', 'done', 'x' ), null );
} );
