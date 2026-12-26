/*
 * Gadget: suggestChangeDialog — the text work: comparing two versions of a
 * passage and writing the talk page topic. No DOM and no mw, so the tests in
 * tests/js/ run it in Node.
 *
 * [[MediaWiki:Gadget-suggestChange-text.js]]
 */
( function () {
	'use strict';

	const TITLE_LENGTH = 50;
	// Cells in the comparison table, about two passages of 1,000 words each.
	const MAX_CELLS = 4e6;

	const collapse = ( text ) => text.replace( /\s+/g, ' ' ).trim();
	const tokens = ( text ) => text.match( /[\p{L}\p{N}]+|\s+|[^\p{L}\p{N}\s]/gu ) || [];

	/**
	 * @param {string} before
	 * @param {string} after
	 * @return {Array<{type: string, text: string}>} type is 'same', 'del' or 'ins'
	 */
	function diff( before, after ) {
		const a = tokens( before );
		const b = tokens( after );
		const out = [];
		const add = ( type, text ) => {
			const last = out[ out.length - 1 ];
			if ( last && last.type === type ) {
				last.text += text;
			} else if ( text ) {
				out.push( { type, text } );
			}
		};
		if ( ( a.length + 1 ) * ( b.length + 1 ) > MAX_CELLS ) {
			add( 'del', before );
			add( 'ins', after );
			return out;
		}
		// lcs[ i ][ j ] is the longest common run of a from i and b from j.
		const lcs = Array.from( { length: a.length + 1 }, () => new Uint16Array( b.length + 1 ) );
		for ( let i = a.length - 1; i >= 0; i-- ) {
			for ( let j = b.length - 1; j >= 0; j-- ) {
				lcs[ i ][ j ] = a[ i ] === b[ j ] ?
					lcs[ i + 1 ][ j + 1 ] + 1 :
					Math.max( lcs[ i + 1 ][ j ], lcs[ i ][ j + 1 ] );
			}
		}
		let i = 0;
		let j = 0;
		while ( i < a.length || j < b.length ) {
			if ( i < a.length && j < b.length && a[ i ] === b[ j ] ) {
				add( 'same', a[ i ] );
				i++;
				j++;
			} else if ( j >= b.length || ( i < a.length && lcs[ i + 1 ][ j ] >= lcs[ i ][ j + 1 ] ) ) {
				add( 'del', a[ i++ ] );
			} else {
				add( 'ins', b[ j++ ] );
			}
		}
		return joinChanges( out );
	}

	/**
	 * Changes with only a space between them read as one: all that goes, then
	 * all that comes in its place.
	 *
	 * @param {Array<{type: string, text: string}>} pieces
	 * @return {Array<{type: string, text: string}>}
	 */
	function joinChanges( pieces ) {
		const out = [];
		let del = '';
		let ins = '';
		pieces.forEach( ( piece, i ) => {
			const next = pieces[ i + 1 ];
			if ( piece.type === 'del' ) {
				del += piece.text;
			} else if ( piece.type === 'ins' ) {
				ins += piece.text;
			} else if ( del && ins && next && !piece.text.trim() ) {
				del += piece.text;
				ins += piece.text;
			} else {
				out.push( { type: 'del', text: del }, { type: 'ins', text: ins }, piece );
				del = ins = '';
			}
		} );
		out.push( { type: 'del', text: del }, { type: 'ins', text: ins } );
		return out.filter( ( { text } ) => text );
	}

	/**
	 * Reader text as wikitext that renders as exactly that text: no templates,
	 * links, tags, signatures, bold or magic words. A bare URL still links.
	 *
	 * @param {string} text
	 * @return {string}
	 */
	function escapeWikitext( text ) {
		const entities = ( match ) => Array.from( match, ( char ) => `&#${ char.codePointAt( 0 ) };` ).join( '' );
		return collapse( text ).replace( /[&{}|[\]<>~]|''+|__+/g, entities );
	}

	/**
	 * @param {Object} draft
	 * @return {boolean} the reader rewrote the passage
	 */
	function isChanged( draft ) {
		return !!draft.quote && collapse( draft.text ) !== collapse( draft.quote );
	}

	/**
	 * Markup characters are dropped, not escaped, because the title is also
	 * shown raw in edit summaries and notification feeds.
	 *
	 * @param {Object} draft
	 * @return {string}
	 */
	function topicTitle( draft ) {
		const quote = collapse( draft.quote.replace( /[{}|[\]<>~&]|''+|__+/g, ' ' ) );
		if ( !quote ) {
			return 'Suggestion about this page';
		}
		const chars = Array.from( quote );
		return `Suggestion: "${ chars.length > TITLE_LENGTH ? `${ chars.slice( 0, TITLE_LENGTH ).join( '' ).trim() }…` : quote }"`;
	}

	function sourceText( draft ) {
		const detail = collapse( draft.source );
		if ( draft.how === 'game' ) {
			return detail ? `Seen in game: ${ detail }` : 'Seen in game';
		}
		return draft.how === 'link' ? detail : '';
	}

	/**
	 * @param {Object} draft { quote, text, reason, how: ''|'game'|'link'|'none',
	 *  source, from: 'text'|'template'|'page', section, revision }
	 * @return {string} the topic's wikitext, signed
	 */
	function topicWikitext( draft ) {
		const changed = isChanged( draft );
		return [
			// suggestChangeReview rewrites status in place, so it has to be written even while open.
			'{{Suggested change',
			'|status=open',
			`|revision=${ draft.revision }`,
			`|from=${ draft.from }`,
			`|section=${ escapeWikitext( draft.section || '' ) }`,
			`|original=${ escapeWikitext( draft.quote ) }`,
			`|suggested=${ changed ? escapeWikitext( draft.text ) : '' }`,
			// An empty suggested text also means the passage was left as it is.
			...( changed && !collapse( draft.text ) ? [ '|remove=yes' ] : [] ),
			`|reason=${ escapeWikitext( draft.reason ) }`,
			`|source=${ escapeWikitext( sourceText( draft ) ) }`,
			'}} ~~' + '~~'
		].join( '\n' );
	}

	module.exports = { collapse, diff, escapeWikitext, isChanged, topicTitle, topicWikitext };
}() );
