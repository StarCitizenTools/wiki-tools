/*
 * Gadget: suggestChange — a "Suggest a change" button on articles, and the same
 * button beside text the reader selects, for readers who spot a mistake but
 * would rather not edit. This part only adds the buttons: picking a passage,
 * the form and sending it are the hidden suggestChangeDialog gadget, loaded on
 * the first click, so readers who never use it download a few lines of script.
 *
 * [[MediaWiki:Gadget-suggestChange.js]]
 * [[MediaWiki:Gadget-suggestChange.css]]
 */
( function () {
	'use strict';

	const teleportTarget = require( 'mediawiki.page.ready' ).teleportTarget;
	const DIALOG = 'ext.gadget.suggestChangeDialog';
	const LABEL = 'Suggest a change';
	const CHIP_LABEL = 'Suggest';
	const CHIP_GAP = 6;
	// Phones draw a handle under the end of a selection.
	const HANDLE_GAP = 26;
	// Room a skin's sticky header may take at the top of the window.
	const HEADER_ROOM = 64;
	const LOAD_TIMEOUT = 10000;
	// A talk page header has a .mw-parser-output of its own inside #mw-content-text.
	const ROOT_SELECTOR = '#mw-content-text > .mw-parser-output';
	// The dialog leaves out the same parts.
	const SKIP_SELECTOR = 'style, script, sup.reference, .mw-editsection, .mw-cite-backlink, [aria-hidden="true"]';
	// Long enough for a double or triple click to finish selecting.
	const SELECT_DELAY = 300;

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

	/** Pressing a button must not clear the passage the reader selected. */
	function keepSelection( node ) {
		node.addEventListener( 'pointerdown', ( event ) => event.preventDefault() );
		node.addEventListener( 'mousedown', ( event ) => event.preventDefault() );
	}

	/**
	 * @return {Range|null} the selection, when it is text inside one block of the article
	 */
	function selectedRange() {
		const selection = getSelection();
		if ( !selection.rangeCount || !/[\p{L}\p{N}]/u.test( selection.toString() ) ) {
			return null;
		}
		// Looked up each time, because VisualEditor replaces it after saving.
		const root = document.querySelector( ROOT_SELECTOR );
		const range = selection.getRangeAt( 0 );
		if ( !root || !root.contains( range.startContainer ) ) {
			return null;
		}
		const blockOf = ( element ) => {
			while ( element !== root && /^(inline|contents)/.test( getComputedStyle( element ).display ) ) {
				element = element.parentElement;
			}
			return element;
		};
		const walker = document.createTreeWalker( root, NodeFilter.SHOW_TEXT );
		walker.currentNode = range.startContainer;
		let node = range.startContainer.nodeType === Node.TEXT_NODE ? range.startContainer : walker.nextNode();
		let block = null;
		for ( ; node && range.comparePoint( node, 0 ) < 1; node = walker.nextNode() ) {
			if ( !range.intersectsNode( node ) ) {
				continue;
			}
			const text = node.data.slice(
				node === range.startContainer ? range.startOffset : 0,
				node === range.endContainer ? range.endOffset : node.length
			);
			if ( !text.trim() || node.parentElement.closest( SKIP_SELECTOR ) ) {
				continue;
			}
			const own = blockOf( node.parentElement );
			if ( block && own !== block ) {
				return null;
			}
			block = own;
		}
		return block && range.cloneRange();
	}

	/**
	 * Shows a button beside text the reader selects. It never opens anything by
	 * itself and leaves the selection alone, so copying works as usual.
	 *
	 * @param {HTMLElement} link the page's own button, pressed while the form or mode is open
	 * @param {function(Range)} open
	 */
	function addChip( link, open ) {
		const button = document.createElement( 'button' );
		button.type = 'button';
		button.className = 'gadget-suggestchange-chip-button';
		button.title = LABEL;
		button.setAttribute( 'aria-label', LABEL );
		button.append( icon(), CHIP_LABEL );
		const chip = document.createElement( 'div' );
		chip.className = 'gadget-suggestchange-chip';
		chip.hidden = true;
		chip.append( button );
		teleportTarget.append( chip );
		keepSelection( chip );

		let range = null;
		let pressed = false;
		const update = () => {
			range = pressed || link.getAttribute( 'aria-pressed' ) === 'true' ? null : selectedRange();
			// A triple click's range can also have an empty box for the next block.
			const rects = range ? Array.from( range.getClientRects() ).filter( ( rect ) => rect.width ) : [];
			chip.hidden = !rects.length;
			if ( chip.hidden ) {
				return;
			}
			// The teleport target is positioned, and not at the page's origin.
			const base = chip.offsetParent.getBoundingClientRect();
			const edge = ( pick, side ) => pick( ...rects.map( ( rect ) => rect[ side ] ) );
			// Phones put their own copy menu above the selection.
			const touch = matchMedia( '(pointer: coarse)' ).matches;
			const above = edge( Math.min, 'top' ) - chip.offsetHeight - CHIP_GAP;
			const below = edge( Math.max, 'bottom' ) + ( touch ? HANDLE_GAP : CHIP_GAP );
			const center = ( edge( Math.min, 'left' ) + edge( Math.max, 'right' ) - chip.offsetWidth ) / 2;
			const limit = document.documentElement.clientWidth - chip.offsetWidth - 12;
			chip.style.top = `${ ( touch || above < HEADER_ROOM ? below : above ) - base.top }px`;
			chip.style.left = `${ Math.max( 12, Math.min( center, limit ) ) - base.left }px`;
		};
		const schedule = mw.util.debounce( update, SELECT_DELAY );
		document.addEventListener( 'selectionchange', () => {
			if ( getSelection().isCollapsed ) {
				chip.hidden = true;
			}
			schedule();
		} );
		document.addEventListener( 'pointerdown', () => {
			pressed = true;
		}, true );
		[ 'pointerup', 'pointercancel' ].forEach( ( type ) => document.addEventListener( type, () => {
			pressed = false;
			schedule();
		}, true ) );
		document.addEventListener( 'keydown', ( event ) => {
			if ( event.key === 'Escape' ) {
				chip.hidden = true;
			}
		} );
		window.addEventListener( 'resize', schedule );
		button.addEventListener( 'click', () => {
			// Kept from when the chip was shown: a tap can clear the selection.
			if ( range ) {
				open( range );
			}
		} );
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
		addChip( link, open );
	} );
}() );
