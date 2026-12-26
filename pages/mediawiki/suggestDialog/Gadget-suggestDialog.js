/*
 * Gadget: suggestDialog — suggestion mode: the reader picks a passage,
 * says what it should be, and the suggestion becomes a topic on the article's
 * talk page. Hidden; the suggest gadget loads it on the first click.
 * Exports toggle( opener, range ).
 *
 * [[MediaWiki:Gadget-suggestDialog.js]]
 * [[MediaWiki:Gadget-suggest-text.js]]
 * [[MediaWiki:Gadget-suggestDialog.css]]
 */
( function () {
	'use strict';

	const text = require( './suggest-text.js' );
	const icons = require( './icons.json' );
	const { el, button, saveWithCaptcha } = require( 'ext.gadget.suggestCore' );
	const teleportTarget = require( 'mediawiki.page.ready' ).teleportTarget;

	const P = 'gadget-suggest';
	// A talk page header has a .mw-parser-output of its own inside #mw-content-text.
	const ROOT_SELECTOR = '#mw-content-text > .mw-parser-output';
	const SKIP_SELECTOR = 'style, script, sup.reference, .mw-editsection, .mw-cite-backlink, [aria-hidden="true"]';
	// This wiki's template and module components all use t- classes.
	const TEMPLATE_SELECTOR = '[class^="t-"], [class*=" t-"]';
	// Long enough for a double or triple click to finish selecting.
	const CLICK_DELAY = 280;
	const WORD = /[\p{L}\p{N}]/u;
	const SOURCES = [
		[ 'game', 'I saw it in game', 'Game version and where you saw it' ],
		[ 'link', 'I have a link', 'Paste the link' ],
		[ 'none', 'Not sure', '' ]
	];

	const talkPage = new mw.Title( mw.config.get( 'wgPageName' ) ).getTalkPage().getPrefixedText();
	// Drafts closed without sending, so picking the same passage brings the text back.
	const drafts = {};

	let root = null;
	let opener = null;
	// Opened for one passage from the button beside it, so closing the form ends the mode.
	let single = false;
	let ui = null;
	let draft = null;
	let clickTimer = 0;
	let selectTimer = 0;
	let pointer = '';

	/**
	 * The article's text with the node behind every character. Whitespace is
	 * folded one for one, so offsets stay offsets into the nodes.
	 *
	 * @return {{text: string, parts: Array<{node: Text, start: number, end: number, block: Element}>}}
	 */
	function index() {
		const blocks = new Map();
		const blockOf = ( element ) => {
			if ( !blocks.has( element ) ) {
				const display = getComputedStyle( element ).display;
				let block = element;
				if ( display === 'none' || element.matches( SKIP_SELECTOR ) ) {
					block = null;
				} else if ( element !== root ) {
					const outer = blockOf( element.parentElement );
					if ( !outer || display === 'contents' || display.startsWith( 'inline' ) ) {
						block = outer;
					}
				}
				blocks.set( element, block );
			}
			return blocks.get( element );
		};
		const walker = document.createTreeWalker( root, NodeFilter.SHOW_TEXT );
		const parts = [];
		let all = '';
		while ( walker.nextNode() ) {
			const node = walker.currentNode;
			const block = blockOf( node.parentElement );
			if ( block ) {
				parts.push( { node, block, start: all.length, end: all.length + node.length } );
				all += node.data.replace( /\s/g, ' ' );
			}
		}
		return { text: all, parts };
	}

	/**
	 * @param {Object} map from index()
	 * @param {number} start
	 * @param {number} end
	 * @return {Object|null} the passage, null when it is only whitespace
	 */
	function passage( map, start, end ) {
		while ( start < end && map.text[ start ] === ' ' ) {
			start++;
		}
		while ( end > start && map.text[ end - 1 ] === ' ' ) {
			end--;
		}
		if ( start === end ) {
			return null;
		}
		const partAt = ( offset ) => map.parts.find( ( part ) => offset < part.end );
		if ( partAt( start ).block !== partAt( end - 1 ).block ) {
			return { crossesBlocks: true };
		}
		// A selection that starts or ends inside a word takes the whole word.
		const insideWord = ( at ) => at > 0 && at < map.text.length &&
			WORD.test( map.text[ at - 1 ] ) && WORD.test( map.text[ at ] ) &&
			partAt( at - 1 ).block === partAt( at ).block;
		while ( insideWord( start ) ) {
			start--;
		}
		while ( insideWord( end ) ) {
			end++;
		}
		const range = document.createRange();
		const from = partAt( start );
		const to = partAt( end - 1 );
		range.setStart( from.node, start - from.start );
		range.setEnd( to.node, end - to.start );
		return {
			quote: map.text.slice( start, end ).replace( / +/g, ' ' ),
			range,
			from: from.node.parentElement.closest( TEMPLATE_SELECTOR ) ? 'template' : 'text',
			section: sectionOf( range )
		};
	}

	function sectionOf( range ) {
		let id = '';
		root.querySelectorAll( 'h2[id], h3[id], h4[id], h5[id], h6[id]' ).forEach( ( heading ) => {
			if ( range.comparePoint( heading, 0 ) < 0 ) {
				id = heading.id;
			}
		} );
		return id;
	}

	/**
	 * @param {Range} [range] the reader's current selection when left out
	 * @return {Object|null} the passage in it
	 */
	function selectedPassage( range ) {
		if ( !range ) {
			const selection = getSelection();
			if ( !selection.rangeCount || selection.isCollapsed ) {
				return null;
			}
			range = selection.getRangeAt( 0 );
		}
		if ( !range.intersectsNode( root ) ) {
			return null;
		}
		const map = index();
		let start = -1;
		let end = -1;
		map.parts.forEach( ( part ) => {
			if ( !range.intersectsNode( part.node ) ) {
				return;
			}
			const from = part.node === range.startContainer ? range.startOffset : 0;
			const to = part.node === range.endContainer ? range.endOffset : part.node.length;
			if ( to > from ) {
				start = start < 0 ? part.start + from : start;
				end = part.start + to;
			}
		} );
		return start < 0 ? null : passage( map, start, end );
	}

	function highlight( range ) {
		if ( !window.CSS || !CSS.highlights || !window.Highlight ) {
			return;
		}
		if ( range ) {
			CSS.highlights.set( P, new Highlight( range ) );
		} else {
			CSS.highlights.delete( P );
		}
	}

	/** Puts a box under a passage, inside the viewport's width. */
	function place( node, range ) {
		const base = node.offsetParent.getBoundingClientRect();
		const rects = range ? range.getClientRects() : [];
		const rect = rects.length ? rects[ rects.length - 1 ] : null;
		const top = rect ? rect.bottom + 8 : Math.max( 72, innerHeight / 6 );
		const left = rect ? range.getBoundingClientRect().left : ( innerWidth - node.offsetWidth ) / 2;
		const limit = document.documentElement.clientWidth - node.offsetWidth - 12;
		node.style.top = `${ top - base.top }px`;
		node.style.left = `${ Math.max( 12, Math.min( left, limit ) ) - base.left }px`;
	}

	function closeIcon() {
		const node = el( 'button', {
			type: 'button',
			class: `${ P }-button cdx-button cdx-button--weight-quiet cdx-button--icon-only`,
			'aria-label': 'Close',
			title: 'Close',
			onclick: closeForm
		} );
		node.innerHTML = `<svg width="20" height="20" viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">${ icons.cdxIconClose }</svg>`;
		return node;
	}

	function build() {
		const toast = el( 'div', { class: `${ P }-toast`, role: 'status', hidden: true } );
		const pill = button( '', () => openSelection(), 'primary' );
		pill.classList.add( `${ P }-pill` );
		pill.hidden = true;
		// Pressing the button must not clear the selection it acts on.
		pill.addEventListener( 'pointerdown', ( event ) => event.preventDefault() );
		pill.addEventListener( 'mousedown', ( event ) => event.preventDefault() );
		const card = el( 'div', { class: `${ P }-card`, role: 'dialog', 'aria-labelledby': `${ P }-title`, tabindex: -1, hidden: true } );
		const layer = el( 'div', { class: `${ P }-layer` }, pill, card, toast );
		teleportTarget.append( layer );
		toast.append(
			el( 'span', null, 'Highlight the text you want to change.' ),
			button( 'Whole page', () => openForm( { quote: '', range: null, from: 'page', section: '' } ) ),
			button( 'Done', leave, 'primary' )
		);
		return { layer, toast, pill, card };
	}

	function show( heading, ...content ) {
		ui.card.replaceChildren(
			el( 'div', { class: `${ P }-header` },
				el( 'h2', { id: `${ P }-title`, class: `${ P }-title` }, heading ),
				closeIcon()
			),
			el( 'div', { class: `${ P }-body` }, ...content )
		);
		ui.card.hidden = false;
		ui.toast.hidden = true;
		ui.pill.hidden = true;
		place( ui.card, draft.range );
		ui.card.scrollIntoView( { block: 'nearest' } );
	}

	/**
	 * @param {Range} [range] the reader's current selection when left out
	 * @return {boolean} whether it was a passage to open the form for
	 */
	function openSelection( range ) {
		const picked = selectedPassage( range );
		const usable = !!picked && !picked.crossesBlocks;
		if ( usable ) {
			openForm( picked );
		}
		return usable;
	}

	function openForm( picked ) {
		draft = Object.assign(
			{ text: picked.quote, reason: '', how: '', source: '' },
			drafts[ picked.quote ],
			picked,
			{ revision: mw.config.get( 'wgRevisionId' ) }
		);
		getSelection().removeAllRanges();
		root.classList.remove( `${ P }-picking` );
		highlight( draft.range );
		showForm();
	}

	function showForm( error ) {
		const current = draft;
		const status = el( 'div', { class: `${ P }-error`, role: 'alert' }, error );
		const change = el( 'div', { class: `${ P }-diff` } );
		const changeLabel = el( 'div', { class: `${ P }-label` }, 'Your change' );
		const source = el( 'input', {
			type: 'text',
			class: `${ P }-input`,
			maxlength: 500,
			'aria-label': 'Source details',
			oninput: () => {
				current.source = source.value;
			}
		} );
		source.value = current.source;
		const choices = SOURCES.map( ( [ how, label ] ) => {
			const radio = el( 'input', {
				type: 'radio',
				name: `${ P }-how`,
				onchange: () => {
					current.how = how;
					current.source = '';
					source.value = '';
					update();
				}
			} );
			radio.checked = current.how === how;
			return el( 'label', { class: `${ P }-choice` }, radio, el( 'span', null, label ) );
		} );
		const reason = el( 'textarea', {
			id: `${ P }-reason`,
			class: `${ P }-input`,
			rows: 2,
			maxlength: 1000,
			oninput: () => {
				current.reason = reason.value;
			}
		} );
		reason.value = current.reason;
		const rewrite = el( 'textarea', {
			id: `${ P }-text`,
			class: `${ P }-input`,
			rows: Math.min( 8, Math.ceil( current.quote.length / 40 ) + 1 ),
			oninput: () => {
				current.text = rewrite.value;
				update();
			}
		} );
		rewrite.value = current.text;

		function update() {
			const changed = text.isChanged( current );
			change.hidden = changeLabel.hidden = !changed;
			if ( changed ) {
				change.replaceChildren( ...text.diff( current.quote, text.collapse( current.text ) )
					.map( ( piece ) => ( piece.type === 'same' ? piece.text : el( piece.type, null, piece.text ) ) ) );
			}
			const [ , , placeholder ] = SOURCES.find( ( [ how ] ) => how === current.how ) || [ '', '', '' ];
			source.placeholder = placeholder;
			source.hidden = !placeholder;
		}

		const send = button( 'Send suggestion', null, 'primary' );
		const form = el( 'form', {
			onsubmit: ( event ) => {
				event.preventDefault();
				if ( !text.isChanged( current ) && !current.reason.trim() ) {
					status.textContent = current.quote ? 'Change the text or say what is wrong.' : 'Say what is wrong or missing.';
					return;
				}
				send.disabled = true;
				status.textContent = '';
				submit( current );
			}
		},
		current.from === 'template' && el( 'p', { class: `${ P }-hint` }, 'This may come from a template or game data, so editors will be told to check there too.' ),
		current.quote && el( 'label', { for: rewrite.id, class: `${ P }-label` }, 'What should it say?' ),
		current.quote && rewrite,
		changeLabel,
		change,
		el( 'label', { for: reason.id, class: `${ P }-label` }, current.quote ? 'Why? (optional if you changed the text)' : 'What is wrong or missing?' ),
		reason,
		el( 'fieldset', { class: `${ P }-sources` },
			el( 'legend', { class: `${ P }-label` }, 'How do you know?' ),
			...choices
		),
		source,
		status,
		el( 'div', { class: `${ P }-actions` }, send ),
		el( 'p', { class: `${ P }-hint ${ P }-footer` }, 'Posted publicly on the talk page for volunteers to check.' )
		);
		update();
		show( current.quote ? 'Suggest a change' : 'Suggest something about this page', form );
		( current.quote ? rewrite : reason ).focus( { preventScroll: !!current.range } );
	}

	/** The Confetti gadget is optional; without it nothing happens. */
	function celebrate() {
		if ( !matchMedia( '(prefers-reduced-motion: reduce)' ).matches ) {
			mw.loader.using( 'ext.gadget.Confetti' ).then( () => window.confettiFromPageSide() );
		}
	}

	function submit( current ) {
		saveWithCaptcha( {
			title: talkPage,
			section: 'new',
			sectiontitle: text.topicTitle( current ),
			text: text.topicWikitext( current )
		}, ( form, input ) => {
			// The reader may have closed the form while the wiki was answering.
			if ( draft === current ) {
				show( 'One more step', form );
				input.focus( { preventScroll: true } );
			} else {
				mw.notify( 'Your suggestion was not sent, because the wiki has a question for you first. Select the same text again to finish.', { type: 'warn' } );
			}
		} ).then( () => {
			celebrate();
			delete drafts[ current.quote ];
			if ( draft !== current ) {
				mw.notify( 'Your suggestion was sent.' );
				return;
			}
			current.sent = true;
			highlight( null );
			show( 'Thanks, your suggestion is in',
				el( 'p', null, 'It is on the ', el( 'a', { href: mw.util.getUrl( talkPage ) }, 'talk page' ), ', where volunteer editors can check it and reply.' ),
				mw.config.get( 'wgIsProbablyEditable' ) && el( 'p', { class: `${ P }-hint` },
					'Feeling confident? You can also ',
					el( 'a', { href: mw.util.getUrl( mw.config.get( 'wgPageName' ), { action: 'edit' } ) }, 'edit the page yourself' ),
					'. Every change can be undone, so you cannot break the wiki.'
				),
				el( 'div', { class: `${ P }-actions` }, !single && button( 'Suggest another', closeForm, 'primary' ), button( 'Done', leave, single && 'primary' ) )
			);
			ui.card.focus( { preventScroll: true } );
		}, ( error ) => {
			if ( draft === current ) {
				showForm( error.message );
			} else {
				mw.notify( error.message, { type: 'error' } );
			}
		} );
	}

	function endDraft() {
		if ( draft && !draft.sent ) {
			drafts[ draft.quote ] = draft;
		}
		draft = null;
		highlight( null );
		ui.card.hidden = true;
	}

	/** Back to picking a passage, or to reading. */
	function closeForm() {
		if ( single ) {
			leave();
			return;
		}
		endDraft();
		root.classList.add( `${ P }-picking` );
		ui.toast.hidden = false;
	}

	function onPointerDown( event ) {
		pointer = event.pointerType;
	}

	function onClick( event ) {
		if ( draft || ui.layer.contains( event.target ) ) {
			return;
		}
		clearTimeout( clickTimer );
		clickTimer = setTimeout( () => {
			if ( !draft && pointer === 'mouse' ) {
				openSelection();
			}
		}, CLICK_DELAY );
	}

	/**
	 * A touch selection has handles the reader may still be dragging, so it gets
	 * a button to confirm instead of opening the form by itself.
	 */
	function onSelectionChange() {
		clearTimeout( selectTimer );
		selectTimer = setTimeout( () => {
			if ( draft ) {
				return;
			}
			const picked = selectedPassage();
			ui.pill.hidden = !picked || ( pointer === 'mouse' && !picked.crossesBlocks );
			if ( !ui.pill.hidden ) {
				ui.pill.disabled = !!picked.crossesBlocks;
				ui.pill.textContent = picked.crossesBlocks ? 'Select within one paragraph' : 'Suggest change';
				place( ui.pill, getSelection().getRangeAt( 0 ) );
			}
		}, 150 );
	}

	function onKeyDown( event ) {
		pointer = 'key';
		if ( event.key === 'Escape' ) {
			if ( draft ) {
				closeForm();
			} else {
				leave();
			}
		}
	}

	function onResize() {
		if ( draft ) {
			place( ui.card, draft.range );
		}
	}

	function listen( method ) {
		document[ method ]( 'pointerdown', onPointerDown, true );
		document[ method ]( 'keydown', onKeyDown );
		document[ method ]( 'selectionchange', onSelectionChange );
		// On the document, because a selection can end outside the article.
		document[ method ]( 'click', onClick, true );
		window[ method ]( 'resize', onResize );
	}

	/** The selection bar, if there is one, would offer its buttons for the same text. */
	function pauseBar( on ) {
		mw.hook( 'selectionChips.ready' ).add( ( chips ) => chips.pause( on ) );
	}

	function enter( from, range ) {
		root = document.querySelector( ROOT_SELECTOR );
		if ( !root ) {
			return;
		}
		ui = ui || build();
		opener = from;
		opener.setAttribute( 'aria-pressed', 'true' );
		pauseBar( true );
		root.classList.add( `${ P }-picking` );
		listen( 'addEventListener' );
		ui.toast.hidden = false;
		// A passage selected before pressing the button is the one the reader means.
		single = openSelection( range ) && !!range;
	}

	/** Keyboard users continue from the passage, since the button they pressed is gone. */
	function focusPassage( range ) {
		const node = range.startContainer.parentElement;
		if ( !node.hasAttribute( 'tabindex' ) ) {
			node.tabIndex = -1;
			node.addEventListener( 'blur', () => node.removeAttribute( 'tabindex' ), { once: true } );
		}
		node.focus( { preventScroll: true } );
	}

	function leave() {
		const range = single && draft && draft.range;
		clearTimeout( clickTimer );
		clearTimeout( selectTimer );
		endDraft();
		listen( 'removeEventListener' );
		root.classList.remove( `${ P }-picking` );
		ui.toast.hidden = true;
		ui.pill.hidden = true;
		opener.removeAttribute( 'aria-pressed' );
		pauseBar( false );
		if ( range ) {
			focusPassage( range );
		} else {
			opener.focus( { preventScroll: true } );
		}
		opener = null;
	}

	/**
	 * Enters suggestion mode, or leaves it when it is on.
	 *
	 * @param {HTMLElement} from the page's button; focused again on leaving
	 * @param {Range} [range] open the form for this passage, and leave when it closes,
	 *  with focus on the passage
	 */
	function toggle( from, range ) {
		if ( opener ) {
			leave();
		} else {
			enter( from, range );
		}
	}

	module.exports = { toggle };
}() );
