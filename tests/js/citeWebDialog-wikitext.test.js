'use strict';

const test = require( 'node:test' );
const assert = require( 'node:assert' );

const wikitext = require( '../../pages/mediawiki/citeWebDialog/Gadget-citeWebDialog-wikitext.js' );

const result = {
	template: 'Cite RSI',
	titleParam: 'text',
	params: [ [ 'url', 'https://robertsspaceindustries.com/a%7Cb' ], [ 'text', 'Old' ], [ 'accessdate', '2026-12-26' ] ]
};

test( 'isLink accepts links with and without a scheme', () => {
	for ( const link of [
		'https://robertsspaceindustries.com/comm-link/transmission/17495-Anvil-Carrack',
		' robertsspaceindustries.com/starmap?location=STANTON ',
		'http://example.org',
		'https://robertsspaceindustries.com/en/invictus2951#/Schedule/May25-26'
	] ) {
		assert.ok( wikitext.isLink( link ), link );
	}
} );

test( 'isLink rejects text that is not a link', () => {
	for ( const text of [ '', 'https://', 'Anvil Carrack', 'https://robertsspaceindustries', 'a.com b', 'javascript:alert(1)' ] ) {
		assert.ok( !wikitext.isLink( text ), text );
	}
} );

test( 'escapeText leaves ordinary titles alone', () => {
	for ( const title of [ "Writer's Guide: Part Three", 'IFCS Q&A', 'Star Citizen Alpha 3.1.2', '10% off = good' ] ) {
		assert.strictEqual( wikitext.escapeText( title ), title );
	}
} );

test( 'escapeText keeps wikitext from taking effect', () => {
	assert.strictEqual( wikitext.escapeText( '[All Backers] Alpha' ), '&#91;All Backers&#93; Alpha' );
	assert.strictEqual( wikitext.escapeText( 'a | b}}' ), 'a &#124; b&#125;&#125;' );
	assert.strictEqual( wikitext.escapeText( '</ref>' ), '&#60;/ref&#62;' );
	assert.strictEqual( wikitext.escapeText( "a''b'''" ), 'a&#39;&#39;b&#39;&#39;&#39;' );
	assert.strictEqual( wikitext.escapeText( '~~~~ __TOC__' ), '&#126;&#126;&#126;&#126; &#95;&#95;TOC&#95;&#95;' );
	assert.strictEqual( wikitext.escapeText( '&lt; &#91; & co' ), '&amp;lt; &amp;#91; & co' );
	assert.strictEqual( wikitext.escapeText( ' two\n lines ' ), 'two lines' );
} );

test( 'the title the editor left replaces the looked-up one', () => {
	const params = wikitext.getParams( result, 'New | title' );
	assert.strictEqual(
		wikitext.buildReference( result.template, params ),
		'<ref>{{Cite RSI|url=https://robertsspaceindustries.com/a%7Cb|text=New &#124; title|accessdate=2026-12-26}}</ref>'
	);
} );

test( 'every value except the link is escaped', () => {
	const video = {
		template: 'Cite web',
		titleParam: 'title',
		params: [ [ 'url', 'https://example.org/~~x' ], [ 'title', 'A' ], [ 'author', 'B | C' ] ]
	};
	assert.strictEqual(
		wikitext.buildReference( video.template, wikitext.getParams( video, 'A' ) ),
		'<ref>{{Cite web|url=https://example.org/~~x|title=A|author=B &#124; C}}</ref>'
	);
} );

test( 'a parameter without a value is left out', () => {
	assert.strictEqual(
		wikitext.buildReference( result.template, wikitext.getParams( result, '  ' ) ),
		'<ref>{{Cite RSI|url=https://robertsspaceindustries.com/a%7Cb|accessdate=2026-12-26}}</ref>'
	);
} );

const LINK = 'https://example.org/a?b=1';
const CITE = '{{Cite web|url=' + LINK + '|title=Page}}';

test( 'findReferences uses the name a reference already has', () => {
	for ( const name of [ 'name="Page"', "name='Page'", 'name=Page' ] ) {
		assert.deepStrictEqual(
			wikitext.findReferences( 'A.<ref ' + name + '>{{Cite RSI|url=' + LINK + '|text=Page &#91;x&#93;|accessdate=2020-01-01}}</ref>' ),
			[ { url: LINK, title: 'Page [x]', tag: '<ref ' + name + ' />', naming: null } ]
		);
	}
} );

test( 'findReferences gives an unnamed reference a name that is free', () => {
	const text = 'A.<ref name=":0" />B.<ref>{{Cite RSI\n| url = ' + LINK + '\n| text = Page {{!}} x\n}}</ref>';
	const [ { url, tag, naming } ] = wikitext.findReferences( text );
	assert.strictEqual( url, LINK );
	assert.strictEqual( tag, '<ref name=":1" />' );
	assert.ok( ( text.slice( 0, naming.offset ) + naming.text + text.slice( naming.offset ) ).includes( 'B.<ref name=":1">{{Cite RSI' ) );
} );

test( 'findReferences puts named references first and accepts plain links', () => {
	assert.deepStrictEqual(
		wikitext.findReferences( '<ref>' + LINK + '</ref><ref name="b">[' + LINK + ' Page]</ref>' )
			.map( ( { url, title, tag } ) => [ url, title, tag ] ),
		[ [ LINK, 'Page', '<ref name="b" />' ], [ LINK, '', '<ref name=":0" />' ] ]
	);
} );

test( 'findReferences leaves out what cannot be reused as it is', () => {
	for ( const text of [
		'',
		CITE,
		'<ref>Page 5</ref>',
		'<ref>{{Cite game|build=1}}</ref>',
		'<ref group="note">' + CITE + '</ref>',
		'<ref>See ' + CITE + '</ref>',
		'<ref>' + CITE + ' {{Cite game|build=1}}</ref>',
		'<!-- <ref>' + CITE + '</ref> -->',
		'<nowiki><ref>' + CITE + '</ref></nowiki>',
		'<ref name="a" /> text ' + CITE + ' <references />'
	] ) {
		assert.deepStrictEqual( wikitext.findReferences( text ), [], text );
	}
} );

test( 'findReferences ignores references that only show or belong to a group list', () => {
	for ( const text of [
		'<pre><ref>' + CITE + '</ref></pre>',
		'<syntaxhighlight lang="wikitext"><ref>' + CITE + '</ref></syntaxhighlight>',
		'<references group="note"><ref name="x">' + CITE + '</ref></references>',
		'<ref name="">' + CITE + '</ref>'
	] ) {
		assert.deepStrictEqual( wikitext.findReferences( text, false ), [], text );
	}
	for ( const text of [
		'<nowiki /><ref>' + CITE + '</ref><nowiki>x</nowiki>',
		'<references group="note" /><ref>' + CITE + '</ref><references></references>',
		'<references><ref name="x">' + CITE + '</ref></references>'
	] ) {
		assert.strictEqual( wikitext.findReferences( text, false ).length, 1, text );
	}
} );

test( 'a name given in one section does not depend on the names in it', () => {
	const tag = ( text ) => wikitext.findReferences( text, true )[ 0 ].tag;
	const other = '<ref>' + CITE.replace( 'Page', 'Other' ) + '</ref>';
	assert.match( tag( '<ref>' + CITE + '</ref>' ), /^<ref name=":[a-z0-9]{3,}" \/>$/ );
	assert.strictEqual( tag( '<ref>' + CITE + '</ref>' ), tag( '<ref name=":0" /><ref>' + CITE + '</ref>' ) );
	assert.notStrictEqual( tag( '<ref>' + CITE + '</ref>' ), tag( other ) );
} );

test( 'getCitation keeps an entity that is not a character', () => {
	assert.strictEqual( wikitext.getCitation( { url: LINK, title: 'A &#9999999; B&#33;' } ).title, 'A &#9999999; B!' );
} );
