/*
 * Gadget: suggestReview — Mark done, Decline and Reopen buttons on the
 * suggestions of a talk page. Each changes the suggestion's status and posts a
 * reply in one edit, so the person who suggested it sees what happened. Mark
 * done and Decline open a popover to write that reply in.
 *
 * [[MediaWiki:Gadget-suggestReview.js]]
 * [[MediaWiki:Gadget-suggestReview-wikitext.js]]
 * [[MediaWiki:Gadget-suggestReview.css]]
 */
( function () {
	'use strict';

	const icons = require( './icons.json' );
	const { setStatus } = require( './suggestReview-wikitext.js' );
	const { el, button, setLabel, setIcon, saveWithCaptcha } = require( 'ext.gadget.suggestCore' );

	const P = 'gadget-suggestreview';
	const DONE = 'Done, thank you!';
	const REASONS = [ 'Needs a source', 'Already correct', 'Doesn\'t fit the wiki' ];

	// Without the popover attribute the box is shown in the page, under the suggestion.
	const POPOVER = 'popover' in HTMLElement.prototype;

	const config = mw.config.get( [ 'wgPageName', 'wgRevisionId', 'wgCurRevisionId', 'wgIsProbablyEditable' ] );

	/**
	 * @param {HTMLElement} box
	 * @return {string|null} index of the section the suggestion is in
	 */
	function sectionIndex( box ) {
		let found = null;
		document.querySelectorAll( '#mw-content-text .mw-heading2' ).forEach( ( heading ) => {
			if ( heading.compareDocumentPosition( box ) & Node.DOCUMENT_POSITION_FOLLOWING ) {
				const link = heading.querySelector( '.mw-editsection a[href*="section="]' );
				found = link && new URL( link.href ).searchParams.get( 'section' );
			}
		} );
		// "T-1" is a section of a transcluded page, which this page's text does not have.
		return /^\d+$/.test( found || '' ) ? found : null;
	}

	/**
	 * The edit is made against the revision on screen, whose section numbers are
	 * the ones above; the wiki merges it with later edits or reports a conflict.
	 * DiscussionTools replaces that revision without a reload, so it is read here.
	 *
	 * @param {string} section
	 * @param {string} status
	 * @param {string} reply
	 * @param {Function} showCaptcha
	 * @return {Promise}
	 */
	async function change( section, status, reply, showCaptcha ) {
		const revision = mw.config.get( 'wgRevisionId' );
		const data = await new mw.Api().get( {
			action: 'query',
			prop: 'revisions',
			revids: revision,
			rvprop: 'content',
			rvslots: 'main',
			rvsection: section,
			formatversion: 2
		} );
		const wikitext = setStatus( data.query.pages[ 0 ].revisions[ 0 ].slots.main.content, status, reply );
		if ( !wikitext ) {
			throw new Error( 'This suggestion\'s wikitext was changed by hand, so please edit it by hand.' );
		}
		return saveWithCaptcha( {
			title: config.wgPageName,
			section,
			text: wikitext,
			baserevid: revision,
			nocreate: 1,
			summary: reply
		}, showCaptcha, captchaForm );
	}

	/**
	 * @param {string} label
	 * @return {HTMLElement} the arrow that sends what is in the popover
	 */
	function arrowButton( label ) {
		const node = el( 'button', {
			type: 'submit',
			class: `${ P }-send cdx-button cdx-button--icon-only cdx-button--weight-primary cdx-button--action-progressive`
		} );
		setIcon( node, icons.cdxIconArrowUp, label, 16 );
		return node;
	}

	/** The captcha question in the look of the reply it replaces. */
	function captchaForm( question, error ) {
		const input = el( 'input', {
			type: 'text',
			id: `${ P }-captcha`,
			class: `${ P }-input`,
			placeholder: 'Your answer',
			autocomplete: 'off'
		} );
		const send = arrowButton( 'Send' );
		const form = el( 'form', { class: `${ P }-composer` },
			el( 'label', { for: input.id, class: 'gadget-suggest-label' }, question ),
			input,
			el( 'div', { class: 'gadget-suggest-error', role: 'alert' }, error ),
			send
		);
		return { form, input, send };
	}

	/**
	 * A box under a button. The browser closes it on Escape and on a click
	 * elsewhere, which keeps what was typed.
	 *
	 * @param {HTMLElement} opener
	 * @param {string} label
	 * @param {HTMLElement} content
	 * @return {{node: HTMLElement, focus: Function, toggle: Function, bindOpener: Function}}
	 */
	function createPopover( opener, label, content ) {
		const node = el( 'div', { class: `gadget-suggest-box ${ P }-popover`, role: 'dialog', 'aria-label': label, tabindex: '-1' }, content );

		// From the top of the page, so it scrolls with its button.
		function place() {
			const rect = opener.getBoundingClientRect();
			node.style.setProperty( `--${ P }-top`, `${ rect.bottom + window.scrollY }px` );
			node.style.setProperty( `--${ P }-left`, `${ rect.left + window.scrollX }px` );
		}

		function focus() {
			// A field would bring up the keyboard, over a reply that may stay empty.
			const field = !window.matchMedia( '(pointer: coarse)' ).matches && node.querySelector( 'input, textarea' );
			( field || node ).focus();
			node.scrollIntoView( { block: 'nearest' } );
		}

		function markOpener( open ) {
			opener.classList.toggle( `${ P }-opener--open`, open );
		}

		function toggle( open ) {
			const fold = opener.closest( 'details' );
			if ( open && fold && !opener.closest( 'summary' ) ) {
				// A button that is folded away has no place to put the box under.
				fold.open = true;
			}
			if ( POPOVER ) {
				node.togglePopover( open );
			} else {
				node.hidden = !open;
				markOpener( open );
			}
			if ( open ) {
				focus();
			}
		}

		/** Makes the button open and close the box. */
		function bindOpener() {
			if ( POPOVER ) {
				opener.popoverTargetElement = node;
			} else {
				opener.addEventListener( 'click', () => toggle( node.hidden ) );
			}
		}

		if ( POPOVER ) {
			node.popover = 'auto';
			node.addEventListener( 'beforetoggle', ( event ) => {
				place();
				markOpener( event.newState === 'open' );
			} );
			node.addEventListener( 'toggle', ( event ) => {
				if ( event.newState === 'open' ) {
					window.addEventListener( 'resize', place );
					focus();
				} else {
					window.removeEventListener( 'resize', place );
					// Safari does not focus a button on click, so has none to go back to
					// and leaves the focus in the closed box.
					const active = document.activeElement;
					if ( active === document.body || node.contains( active ) ) {
						opener.focus( { preventScroll: true } );
					}
				}
			} );
		} else {
			node.hidden = true;
		}
		return { node, focus, toggle, bindOpener };
	}

	function enhance( box ) {
		if ( box.querySelector( `.${ P }, .${ P }-reopen` ) ) {
			return;
		}
		const section = sectionIndex( box );
		if ( !section ) {
			return;
		}
		const openers = [];

		/**
		 * @param {Object} action
		 * @param {HTMLElement} action.opener
		 * @param {Object} action.popover
		 * @param {HTMLElement} action.content of the popover, put back after a captcha
		 * @param {HTMLElement} action.status
		 * @param {string} newStatus
		 * @param {string} reply
		 */
		function run( { opener, popover, content, status }, newStatus, reply ) {
			const controls = Array.from( content.querySelectorAll( 'button, textarea' ) ).concat( openers );
			status.textContent = '';
			controls.forEach( ( control ) => {
				control.disabled = true;
			} );
			change( section, newStatus, reply, ( form ) => {
				popover.node.replaceChildren( form );
				// A click elsewhere hides the question; its button brings it back.
				opener.disabled = false;
				popover.toggle( true );
			} ).then( () => {
				location.reload();
			}, ( error ) => {
				popover.node.replaceChildren( content );
				controls.forEach( ( control ) => {
					control.disabled = false;
				} );
				status.textContent = error.code === 'editconflict' ?
					'Someone else changed this topic. Reload the page and try again.' :
					error.message || 'It could not be saved. Please try again.';
				popover.toggle( true );
			} );
		}

		/**
		 * @param {string} label
		 * @param {string} newStatus
		 * @param {Object} options
		 * @param {string} options.question names the field
		 * @param {string} options.placeholder
		 * @param {string[]} [options.reasons] that fill in the reply
		 * @param {function(string): string} options.toReply from what was typed,
		 *  '' when that is not enough to send
		 * @return {HTMLElement} the button
		 */
		function replyButton( label, newStatus, { question, placeholder, reasons = [], toReply } ) {
			const opener = button( label, () => {} );
			const input = el( 'textarea', {
				class: `${ P }-input`,
				rows: 1,
				maxlength: 500,
				'aria-label': question,
				placeholder,
				enterkeyhint: 'send',
				oninput: refresh,
				onkeydown: ( event ) => {
					// Safari ends the composition before this event, which only the code then tells.
					if ( event.key !== 'Enter' || event.isComposing || event.keyCode === 229 ) {
						return;
					}
					// A reply is one line of wikitext, so there are no line breaks to type.
					event.preventDefault();
					// The key may still be down from opening the popover.
					if ( !event.repeat ) {
						send.click();
					}
				}
			} );
			const send = arrowButton( label );
			const status = el( 'div', { class: 'gadget-suggest-error', role: 'alert' } );

			function updateSend() {
				const text = input.value.trim();
				const reply = toReply( text );
				send.disabled = !reply;
				// An empty box can send a reply of its own, which only the placeholder shows.
				setLabel( send, reply && !text ? `Send "${ reply }"` : label );
			}

			function refresh() {
				updateSend();
				status.textContent = '';
				input.style.height = 'auto';
				input.style.height = `${ input.scrollHeight }px`;
			}

			/** Swaps the reason at the start, and keeps what was written after it. */
			function pick( reason ) {
				const old = reasons.find( ( entry ) => input.value.startsWith( `${ entry }.` ) );
				const rest = input.value.slice( old ? old.length + 1 : 0 ).trim();
				input.value = `${ reason }. ${ rest }`;
				refresh();
				popover.focus();
			}

			const content = el( 'form', {
				class: `${ P }-composer`,
				onsubmit: ( event ) => {
					event.preventDefault();
					run( { opener, popover, content, status }, newStatus, toReply( input.value.trim() ) );
				}
			},
			input,
			reasons.length > 0 && el( 'div', { class: `${ P }-reasons` }, ...reasons.map( ( reason ) => el( 'button', {
				type: 'button',
				class: `${ P }-reason`,
				onclick: () => pick( reason )
			}, reason ) ) ),
			status,
			send
			);
			const popover = createPopover( opener, label, content );
			popover.bindOpener();
			openers.push( opener );
			// Not beside the button: a folded suggestion would hide it.
			box.append( popover.node );
			updateSend();
			return opener;
		}

		function reopenButton() {
			const status = el( 'div', { class: 'gadget-suggest-error', role: 'alert' } );
			const opener = button( 'Reopen', ( event ) => {
				// It sits in the header, where a click also folds the suggestion.
				event.preventDefault();
				if ( popover.node.contains( status ) ) {
					run( { opener, popover, content: status, status }, 'open', 'Reopened this suggestion.' );
				} else {
					popover.toggle( true );
				}
			} );
			const popover = createPopover( opener, 'Reopen', status );
			opener.classList.add( `${ P }-reopen` );
			openers.push( opener );
			box.append( popover.node );
			return opener;
		}

		if ( box.dataset.gadgetSuggestreviewStatus !== 'open' ) {
			const header = box.querySelector( 'summary' );
			if ( header ) {
				header.lastElementChild.before( reopenButton() );
			} else {
				box.append( reopenButton() );
			}
			return;
		}
		const panel = el( 'div', { class: P }, el( 'div', { class: 'gadget-suggest-actions' },
			replyButton( 'Mark done', 'done', {
				question: 'Reply to the reader',
				placeholder: DONE,
				toReply: ( text ) => text || DONE
			} ),
			replyButton( 'Decline', 'declined', {
				question: 'Reason for declining',
				placeholder: 'Why decline it?',
				reasons: REASONS,
				toReply: ( text ) => text && `Declined: ${ text }`
			} )
		) );
		const buttons = box.querySelector( '[data-gadget-suggestreview-buttons]' );
		if ( buttons ) {
			buttons.prepend( panel );
		} else {
			box.append( panel );
		}
	}

	/**
	 * The template links to the editor for the whole article, because section
	 * numbers move as the article is edited; this looks up the current one.
	 *
	 * @param {MouseEvent} event
	 */
	function onEditClick( event ) {
		const link = event.target.closest( '[data-gadget-suggestreview-section] a' );
		if ( !link || event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey ) {
			return;
		}
		const anchor = link.closest( '[data-gadget-suggestreview-section]' ).dataset.gadgetSuggestreviewSection;
		if ( !anchor ) {
			return;
		}
		event.preventDefault();
		const url = new URL( link.href );
		new mw.Api().get( {
			action: 'parse',
			page: new mw.Title( config.wgPageName ).getSubjectPage().getPrefixedText(),
			prop: 'sections',
			formatversion: 2
		} ).then( ( data ) => {
			const section = data.parse.sections.find( ( entry ) => entry.anchor === anchor );
			if ( section && /^\d+$/.test( section.index ) ) {
				url.searchParams.set( 'section', section.index );
			}
		} ).always( () => {
			location.assign( url );
		} );
	}

	if ( config.wgIsProbablyEditable && config.wgRevisionId === config.wgCurRevisionId ) {
		mw.hook( 'wikipage.content' ).add( ( $content ) => {
			$content[ 0 ].querySelectorAll( '[data-gadget-suggestreview-status]' ).forEach( enhance );
		} );
		document.addEventListener( 'click', onEditClick );
	}
}() );
