/*
 * Gadget: CommentsInLocalTime — shows signature times in the reader's own time
 * zone.
 *
 * [[MediaWiki:Gadget-CommentsInLocalTime.js]]
 * [[MediaWiki:Gadget-CommentsInLocalTime.css]]
 */
( function () {
	'use strict';

	const SIGNED = /(\d\d:\d\d), (\d{1,2} [A-Z][a-z]+ \d{4}) \(UTC\)/;
	// `time` keeps a second run over the same content from converting it again.
	const SKIP = 'code, pre, textarea, time';

	// The reader's regional format (en-GB, en-US), but only in the interface
	// language, so an English page never gets a German date.
	const language = mw.config.get( 'wgUserLanguage' );
	const locale = navigator.languages.find( ( l ) => l.split( '-' )[ 0 ] === language ) || language;
	const format = new Intl.DateTimeFormat( locale, { dateStyle: 'long', timeStyle: 'short' } );

	function convert( root ) {
		const walker = document.createTreeWalker( root, NodeFilter.SHOW_TEXT );
		const nodes = [];
		while ( walker.nextNode() ) {
			const node = walker.currentNode;
			if ( SIGNED.test( node.data ) && !node.parentElement.closest( SKIP ) ) {
				nodes.push( node );
			}
		}
		nodes.forEach( ( node ) => {
			let match;
			while ( ( match = SIGNED.exec( node.data ) ) ) {
				const stamp = node.splitText( match.index );
				node = stamp.splitText( match[ 0 ].length );
				const date = new Date( match[ 2 ] + ' ' + match[ 1 ] + ' UTC' );
				if ( isNaN( date ) ) {
					continue;
				}
				const time = document.createElement( 'time' );
				time.className = 'gadget-commentsinlocaltime';
				time.dateTime = date.toISOString();
				time.title = match[ 0 ];
				time.textContent = format.format( date );
				stamp.replaceWith( time );
			}
		} );
	}

	// Also fires for previews and for replies added without a reload.
	mw.hook( 'wikipage.content' ).add( ( $content ) => $content.each( ( i, root ) => convert( root ) ) );
}() );
