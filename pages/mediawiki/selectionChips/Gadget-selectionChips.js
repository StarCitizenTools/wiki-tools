/*
 * Gadget: selectionChips — a small bar beside selected article text, with one
 * button for each gadget that registers one. Gadgets find it through the
 * selectionChips.ready hook, so they also work without it.
 *
 * [[MediaWiki:Gadget-selectionChips.js]]
 * [[MediaWiki:Gadget-selectionChips.css]]
 */
( function () {
	'use strict';

	const teleportTarget = require( 'mediawiki.page.ready' ).teleportTarget;
	const P = 'gadget-selectionchips';
	const GAP = 6;
	// Phones draw a handle under the end of a selection.
	const HANDLE_GAP = 26;
	// Room a skin's fixed bars may take at the top and bottom of the window.
	const HEADER_ROOM = 64;
	const FOOTER_ROOM = 76;
	// A talk page header has a .mw-parser-output of its own inside #mw-content-text.
	const ROOT_SELECTOR = '#mw-content-text > .mw-parser-output, #mw-imagepage-content > .mw-parser-output';
	const SKIP_SELECTOR = 'style, script, sup.reference, .mw-editsection, .mw-cite-backlink, [aria-hidden="true"]';
	// Long enough for a double or triple click to finish selecting.
	const SELECT_DELAY = 300;

	const actions = [];
	let bar = null;
	let picked = null;
	let pressed = false;
	let paused = false;

	/**
	 * @return {{range: Range, oneBlock: boolean}|null} the selected article text, and
	 *  whether it stays within one paragraph, list item or cell
	 */
	function selectedText() {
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
				return { range: range.cloneRange(), oneBlock: false };
			}
			block = own;
		}
		return block && { range: range.cloneRange(), oneBlock: true };
	}

	function update() {
		picked = pressed || paused ? null : selectedText();
		const offered = picked ? actions.filter( ( action ) => picked.oneBlock || !action.oneBlock ) : [];
		// A triple click's range can also have an empty box for the next block.
		const rects = offered.length ? Array.from( picked.range.getClientRects() ).filter( ( rect ) => rect.width ) : [];
		bar.hidden = !rects.length;
		if ( bar.hidden ) {
			return;
		}
		bar.replaceChildren( ...offered.map( ( action ) => action.button ) );
		// The teleport target is positioned, and not at the page's origin.
		const base = bar.offsetParent.getBoundingClientRect();
		const edge = ( pick, side ) => pick( ...rects.map( ( rect ) => rect[ side ] ) );
		// Phones put their own copy menu above the selection.
		const touch = matchMedia( '(pointer: coarse)' ).matches;
		const above = edge( Math.min, 'top' ) - bar.offsetHeight - GAP;
		const below = edge( Math.max, 'bottom' ) + ( touch ? HANDLE_GAP : GAP );
		const center = ( edge( Math.min, 'left' ) + edge( Math.max, 'right' ) - bar.offsetWidth ) / 2;
		const limit = document.documentElement.clientWidth - bar.offsetWidth - 12;
		// A long selection can start and end outside the window.
		const top = Math.max( HEADER_ROOM, Math.min( touch || above < HEADER_ROOM ? below : above, innerHeight - bar.offsetHeight - FOOTER_ROOM ) );
		bar.style.top = `${ top - base.top }px`;
		bar.style.left = `${ Math.max( 12, Math.min( center, limit ) ) - base.left }px`;
	}

	function build() {
		bar = document.createElement( 'div' );
		bar.className = P;
		bar.hidden = true;
		// Pressing a button must not clear the text the reader selected.
		bar.addEventListener( 'pointerdown', ( event ) => event.preventDefault() );
		bar.addEventListener( 'mousedown', ( event ) => event.preventDefault() );
		teleportTarget.append( bar );

		const schedule = mw.util.debounce( update, SELECT_DELAY );
		document.addEventListener( 'selectionchange', () => {
			if ( getSelection().isCollapsed ) {
				bar.hidden = true;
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
				bar.hidden = true;
			}
		} );
		window.addEventListener( 'resize', schedule );
	}

	/**
	 * Adds a button to the bar. It shows while article text is selected, and never
	 * does anything until it is pressed, so copying works as usual.
	 *
	 * @param {Object} action
	 * @param {string} action.label one word
	 * @param {string} action.title what the button does, in full
	 * @param {HTMLElement} action.icon
	 * @param {number} action.order lower comes first, whichever gadget loads first
	 * @param {boolean} [action.oneBlock] only for text within one paragraph, list item or cell
	 * @param {function(Range)} action.run
	 */
	function register( action ) {
		const button = document.createElement( 'button' );
		button.type = 'button';
		button.className = `${ P }-button`;
		button.title = action.title;
		button.setAttribute( 'aria-label', action.title );
		button.append( action.icon, action.label );
		button.addEventListener( 'click', () => {
			// Kept from when the bar was shown: a tap can clear the selection.
			if ( picked ) {
				const { range } = picked;
				bar.hidden = true;
				// Or the bar would come back.
				getSelection().removeAllRanges();
				action.run( range );
			}
		} );
		actions.push( Object.assign( { button }, action ) );
		actions.sort( ( a, b ) => a.order - b.order );
		if ( !bar ) {
			build();
		}
	}

	/**
	 * Keeps the bar away while a gadget has its own use for selected text.
	 *
	 * @param {boolean} on
	 */
	function pause( on ) {
		paused = on;
		if ( bar && on ) {
			bar.hidden = true;
		}
	}

	// Fired once: a hook repeats only its last call to gadgets that load later.
	mw.hook( 'selectionChips.ready' ).fire( { register, pause } );
}() );
