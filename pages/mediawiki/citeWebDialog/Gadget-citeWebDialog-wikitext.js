/*
 * Gadget: citeWebDialog — the parts that turn a lookup into wikitext.
 *
 * [[MediaWiki:Gadget-citeWebDialog-wikitext.js]]
 */
'use strict';

/**
 * Whether the text could be a link worth looking up, so that a half-typed one
 * does not cause a request.
 *
 * @param {string} text
 * @return {boolean}
 */
function isLink( text ) {
	return /^(https?:\/\/)?[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}([/?#]\S*)?$/i.test( text.trim() );
}

/**
 * Plain text as wikitext that shows the same characters inside a template
 * parameter and an external link's label.
 *
 * @param {string} text
 * @return {string}
 */
function escapeText( text ) {
	return text
		.replace( /\s+/g, ' ' )
		.trim()
		.replace( /&(?=#?\w+;)/g, '&amp;' )
		.replace( /[<>[\]{}|]|'{2,}|~{2,}|_{2,}/g, ( match ) => [ ...match ].map( ( char ) => '&#' + char.charCodeAt( 0 ) + ';' ).join( '' ) );
}

/**
 * @param {Object} result Lookup result from Module:CiteWeb/Link
 * @param {string} title Title as the editor left it
 * @return {Array[]} Name and wikitext value of each template parameter
 */
function getParams( result, title ) {
	return result.params
		.map( ( [ name, value ] ) => [ name, name === result.titleParam ? title : value ] )
		// The link is already safe, and escaping it would change it.
		.map( ( [ name, value ] ) => [ name, name === 'url' ? value : escapeText( value ) ] )
		.filter( ( [ , value ] ) => value );
}

/**
 * @param {string} template
 * @param {Array[]} params
 * @return {string}
 */
function buildReference( template, params ) {
	return '<ref>{{' + template + params.map( ( [ name, value ] ) => '|' + name + '=' + value ).join( '' ) + '}}</ref>';
}

/**
 * The parameters of a text that is one template and nothing else.
 *
 * @param {string} text
 * @return {Object|null} Values by lowercase name
 */
function parseTemplate( text ) {
	const match = text.trim().match( /^\{\{([\s\S]*)\}\}$/ );
	if ( !match ) {
		return null;
	}
	const parts = [];
	let depth = 0;
	let start = 0;
	for ( const token of match[ 1 ].matchAll( /\{\{|\[\[|\}\}|\]\]|\|/g ) ) {
		if ( token[ 0 ] === '|' ) {
			if ( depth === 0 ) {
				parts.push( match[ 1 ].slice( start, token.index ) );
				start = token.index + 1;
			}
		} else {
			depth += token[ 0 ] === '{{' || token[ 0 ] === '[[' ? 1 : -1;
			if ( depth < 0 ) {
				return null;
			}
		}
	}
	parts.push( match[ 1 ].slice( start ) );

	const params = {};
	parts.slice( 1 ).forEach( ( part ) => {
		const equals = part.indexOf( '=' );
		if ( equals > 0 ) {
			params[ part.slice( 0, equals ).trim().toLowerCase() ] = part.slice( equals + 1 ).trim();
		}
	} );
	return params;
}

/**
 * @param {Object} params Template parameters by lowercase name
 * @return {{url: string, title: string}|null}
 */
function getCitation( params ) {
	if ( !params.url ) {
		return null;
	}
	const title = ( params.text || params.title || '' )
		.replace( /&#(\d+);/g, ( entity, code ) => code > 0x10FFFF ? entity : String.fromCodePoint( code ) )
		.replace( /&amp;/g, '&' );
	return { url: params.url, title: title === params.url ? '' : title };
}

/**
 * What a reference cites, or null when it holds anything besides one template
 * or one link: reusing it would then bring the rest along.
 *
 * @param {string} content
 * @return {{url: string, title: string}|null}
 */
function parseCitation( content ) {
	const params = parseTemplate( content );
	if ( params ) {
		return getCitation( params );
	}
	const link = content.trim().match( /^(?:\[(https?:\/\/[^\s\]]+)(?:\s+([^\]]*))?\]|(https?:\/\/[^\s[\]{}<>|]+))$/i );
	return link && getCitation( { url: link[ 1 ] || link[ 3 ], title: link[ 2 ] } );
}

/**
 * A name for a reference without one.
 *
 * @param {string} content
 * @param {Set<string>} names Names in use
 * @param {boolean} isSection Whether names outside the text are unknown
 * @return {string}
 */
function createName( content, names, isSection ) {
	if ( isSection ) {
		// Cite rejects a name that is used twice, unless the content is the same.
		let hash = 0;
		for ( let i = 0; i < content.length; i++ ) {
			hash = Math.imul( hash, 31 ) + content.charCodeAt( i ) >>> 0;
		}
		return ':' + hash.toString( 36 );
	}
	// VisualEditor names the references it reuses in the same way.
	let number = 0;
	while ( names.has( ':' + number ) ) {
		number++;
	}
	return ':' + number;
}

/**
 * Find the references in wikitext that can be used again, those with a name
 * first.
 *
 * @param {string} text
 * @param {boolean} isSection Whether the text is only one section of the page
 * @return {{url: string, title: string, tag: string, naming: {offset: number, text: string}|null}[]}
 *  The tag that uses the reference again, and what to add to the reference
 *  itself if it has no name
 */
function findReferences( text, isSection ) {
	const names = new Set();
	const references = [];
	// The first three parts are places where a <ref> is not one of the page's own,
	// or takes a group from the list around it.
	const pattern = new RegExp( [
		'<!--[\\s\\S]*?-->',
		'<(nowiki|pre|syntaxhighlight|source)(?:\\s[^>]*[^/>]|\\s*)>[\\s\\S]*?</\\1\\s*>',
		'<references(?:\\s[^>]*)?\\sgroup\\s*=[^>]*[^/>]>[\\s\\S]*?</references\\s*>',
		'<ref(\\s[^>]*?)?(?:/>|>([\\s\\S]*?)</ref\\s*>)'
	].join( '|' ), 'gi' );
	for ( const match of text.matchAll( pattern ) ) {
		const [ , , attributes = '', content ] = match;
		const name = attributes.match( /\sname\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'/>]+))/i );
		const nameValue = name && ( name[ 1 ] || name[ 2 ] || name[ 3 ] || '' ).trim();
		if ( nameValue ) {
			names.add( nameValue );
		}
		// Other groups have a list of their own, "details" and "follow" belong to
		// another reference, and an empty name would clash with a new one.
		if ( !content || nameValue === '' || /\s(group|details|follow)\s*=/i.test( attributes ) ) {
			continue;
		}
		const citation = parseCitation( content );
		if ( citation ) {
			references.push( { citation, content, name: name && name[ 0 ].trim(), offset: match.index + '<ref'.length } );
		}
	}

	return references
		.sort( ( a, b ) => !!b.name - !!a.name )
		.map( ( { citation, content, name, offset } ) => {
			const attribute = name || 'name="' + createName( content, names, isSection ) + '"';
			return Object.assign( citation, {
				tag: '<ref ' + attribute + ' />',
				naming: name ? null : { offset, text: ' ' + attribute }
			} );
		} );
}

module.exports = { isLink, escapeText, getParams, buildReference, getCitation, findReferences };
