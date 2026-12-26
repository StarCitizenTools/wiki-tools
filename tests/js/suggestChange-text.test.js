'use strict';

const { test } = require( 'node:test' );
const assert = require( 'node:assert/strict' );
const T = require( '../../pages/mediawiki/suggestChangeDialog/Gadget-suggestChange-text.js' );

const draft = ( extra ) => Object.assign( {
	quote: 'specially designed Pisces snub',
	text: 'specially designed C8 Pisces snub',
	reason: '',
	how: 'game',
	source: '',
	from: 'text',
	section: 'History',
	revision: 12
}, extra );
const show = ( pieces ) => pieces.map( ( { type, text } ) => ( { same: text, del: `[-${ text }]`, ins: `[+${ text }]` }[ type ] ) ).join( '' );

test( 'diff: marks only what changed', () => {
	assert.equal( show( T.diff( 'designed Pisces snub', 'designed C8 Pisces snub' ) ), 'designed [+C8 ]Pisces snub' );
	assert.equal( show( T.diff( 'has 6 crew', 'has 4 crew' ) ), 'has [-6][+4] crew' );
	assert.equal( show( T.diff( 'is one of the safest ships', 'is a well-armoured ship' ) ), 'is [-one of the safest ships][+a well-armoured ship]' );
	assert.equal( show( T.diff( 'same', 'same' ) ), 'same' );
	assert.equal( show( T.diff( 'gone', '' ) ), '[-gone]' );
} );

test( 'diff: a very long pair falls back instead of freezing the page', () => {
	const long = 'word '.repeat( 5000 );
	assert.deepEqual( T.diff( long, `${ long }x` ).map( ( { type } ) => type ), [ 'del', 'ins' ] );
} );

test( 'escapeWikitext: reader text cannot become markup', () => {
	const out = T.escapeWikitext( '{{Delete}} [[File:X]] <ref> a|b ~~' + '~~ \'\'\'bold\'\'\' __TOC__ &lt;' );
	assert.doesNotMatch( out, /[{}|[\]<>~]|''|__/ );
	assert.match( out, /&#38;lt;$/ );
	assert.equal( T.escapeWikitext( 'Anvil\'s\n\n own_ship' ), 'Anvil\'s own_ship' );
} );

test( 'escapeWikitext: ordinary links stay readable', () => {
	assert.equal( T.escapeWikitext( 'https://example.com/a?b=1#c' ), 'https://example.com/a?b=1#c' );
} );

test( 'isChanged: spacing alone is not a change', () => {
	assert.equal( T.isChanged( draft() ), true );
	assert.equal( T.isChanged( draft( { text: ' specially  designed Pisces snub\n' } ) ), false );
	assert.equal( T.isChanged( draft( { quote: '', text: 'x' } ) ), false );
} );

test( 'topicTitle: short, plain, and whole characters only', () => {
	assert.equal( T.topicTitle( draft() ), 'Suggestion: "specially designed Pisces snub"' );
	assert.equal( T.topicTitle( draft( { quote: 'a [[b]] {{c}}' } ) ), 'Suggestion: "a b c"' );
	assert.equal( T.topicTitle( draft( { quote: '😀'.repeat( 60 ) } ) ), `Suggestion: "${ '😀'.repeat( 50 ) }…"` );
	assert.equal( T.topicTitle( draft( { quote: '' } ) ), 'Suggestion about this page' );
} );

test( 'topicWikitext: fills the template and signs', () => {
	const out = T.topicWikitext( draft( { reason: 'Exact model.', source: 'Alpha 4.4' } ) );
	assert.match( out, /^\{\{Suggested change\n\|status=open\n\|revision=12\n\|from=text\n\|section=History\n/ );
	assert.match( out, /\|suggested=specially designed C8 Pisces snub\n\|reason=Exact model\.\n\|source=Seen in game: Alpha 4\.4\n\}\} ~{4}$/ );
} );

test( 'topicWikitext: a removed passage says so', () => {
	assert.match( T.topicWikitext( draft( { text: ' ' } ) ), /\|suggested=\n\|remove=yes\n\|reason=/ );
	assert.doesNotMatch( T.topicWikitext( draft() ), /remove/ );
	assert.doesNotMatch( T.topicWikitext( draft( { text: draft().quote } ) ), /remove/ );
} );

test( 'topicWikitext: no source is claimed when the reader chose none', () => {
	assert.match( T.topicWikitext( draft( { how: '' } ) ), /\|source=\n/ );
} );

test( 'topicWikitext: an unchanged passage has no suggested text', () => {
	assert.match( T.topicWikitext( draft( { text: draft().quote, how: 'none', source: 'x' } ) ), /\|suggested=\n\|reason=\n\|source=\n/ );
} );
