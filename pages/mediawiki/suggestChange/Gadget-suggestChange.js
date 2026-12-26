/*
 * Gadget: suggestChange — a "Suggest a change" button on articles, and the same
 * button beside text the reader selects, for readers who spot a mistake but
 * would rather not edit. This part only adds the buttons: picking a passage,
 * the form and sending it are the hidden suggestChangeDialog gadget, loaded on
 * the first click, so readers who never use it download a few lines of script.
 *
 * [[MediaWiki:Gadget-suggestChange.js]]
 */
( function () {
	'use strict';

	const { keepSelection, register } = require( 'ext.gadget.selectionChips' );
	const DIALOG = 'ext.gadget.suggestChangeDialog';
	const LABEL = 'Suggest a change';
	const LOAD_TIMEOUT = 10000;

	const config = mw.config.get( [ 'wgArticleId', 'wgRevisionId', 'wgCurRevisionId', 'wgDiffNewId' ] );
	// A suggestion records the revision it was made on, so an old revision or a
	// diff would send editors to text the article no longer has.
	if ( !config.wgArticleId || config.wgDiffNewId || config.wgRevisionId !== config.wgCurRevisionId ) {
		return;
	}

	function icon() {
		// The markup Citizen renders for its own icons.
		const node = document.createElement( 'span' );
		node.className = 'citizen-ui-icon mw-ui-icon-speechBubbleAdd mw-ui-icon-wikimedia-speechBubbleAdd';
		return node;
	}

	$( () => {
		const item = mw.util.addPortletLink( 'p-views', '#', LABEL, 'ca-suggest-change', 'Point out a mistake without editing the page' );
		if ( !item ) {
			return;
		}
		const link = item.querySelector( 'a' );
		link.setAttribute( 'role', 'button' );
		if ( mw.config.get( 'skin' ) === 'citizen' ) {
			// addPortletLink takes no icon.
			link.prepend( icon(), ' ' );
		}

		let loading = false;
		const open = ( range ) => {
			if ( loading ) {
				return;
			}
			loading = true;
			Promise.race( [
				mw.loader.using( DIALOG ),
				// mw.loader never settles when the download itself fails. A download that
				// ends later must not open a form the reader gave up on.
				new Promise( ( resolve, reject ) => {
					setTimeout( reject, LOAD_TIMEOUT );
				} )
			] ).then(
				( require ) => require( DIALOG ).toggle( link, range ),
				() => mw.notify( 'The suggestion form could not be loaded. Reload the page and try again.', { type: 'error' } )
			).finally( () => {
				loading = false;
			} );
		};
		keepSelection( link );
		link.addEventListener( 'click', ( event ) => {
			event.preventDefault();
			open();
		} );
		link.addEventListener( 'keydown', ( event ) => {
			// A link reacts to Enter only, but this one is announced as a button.
			if ( event.key === ' ' ) {
				event.preventDefault();
				link.click();
			}
		} );
		register( {
			label: 'Suggest',
			title: LABEL,
			icon: icon(),
			order: 10,
			oneBlock: true,
			run: open
		} );
	} );
}() );
