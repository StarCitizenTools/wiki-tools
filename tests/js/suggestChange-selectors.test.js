'use strict';

const { test } = require( 'node:test' );
const assert = require( 'node:assert/strict' );
const { readFileSync } = require( 'node:fs' );
const { join } = require( 'node:path' );

const source = ( path ) => readFileSync( join( __dirname, '../../pages/mediawiki', path ), 'utf8' );
const launcher = source( 'suggestChange/Gadget-suggestChange.js' );
const dialog = source( 'suggestChangeDialog/Gadget-suggestChangeDialog.js' );

// If they differ, the button can offer a passage that the form then refuses.
[ 'ROOT_SELECTOR', 'SKIP_SELECTOR' ].forEach( ( name ) => {
	test( `${ name } is the same in suggestChange and suggestChangeDialog`, () => {
		const value = ( code ) => code.match( new RegExp( `const ${ name } = (.*);` ) )[ 1 ];
		assert.equal( value( launcher ), value( dialog ) );
	} );
} );
