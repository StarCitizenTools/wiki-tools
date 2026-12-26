/*
 * Gadget: suggestChangeReview — Mark done, Decline and Reopen buttons on the
 * suggestions of a talk page. Each changes the suggestion's status and posts a
 * reply in one edit, so the person who suggested it sees what happened.
 *
 * [[MediaWiki:Gadget-suggestChangeReview.js]]
 * [[MediaWiki:Gadget-suggestChangeReview-wikitext.js]]
 * [[MediaWiki:Gadget-suggestChangeReview.css]]
 */
( function () {
	'use strict';

	const { setStatus } = require( './suggestChangeReview-wikitext.js' );
	const { el, button, saveWithCaptcha } = require( 'ext.gadget.suggestChangeCore' );

	const P = 'gadget-suggestchangereview';
	const ASKING = `${ P }--asking`;
	const REASONS = [ 'Needs a source', 'Already correct', 'Doesn\'t fit the wiki' ];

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
		}, showCaptcha );
	}

	function enhance( box ) {
		const section = sectionIndex( box );
		if ( !section || box.querySelector( `.${ P }` ) ) {
			return;
		}
		const status = el( 'div', { class: 'gadget-suggestchange-error', role: 'alert' } );
		const row = el( 'div', { class: 'gadget-suggestchange-actions' } );
		const panel = el( 'div', { class: P }, row, status );
		const details = box.querySelector( 'details' );
		const closed = box.dataset.gadgetSuggestchangereviewStatus !== 'open';
		const reopen = closed && button( 'Reopen', ( event ) => {
			// It sits in the header, where a click also folds the suggestion.
			event.preventDefault();
			run( 'open', 'Reopened this suggestion.' );
		} );

		/**
		 * @param {boolean} asking hides the links beside the buttons, to make room
		 * @param {...(Node|string)} content
		 */
		function fill( asking, ...content ) {
			row.replaceChildren( ...content );
			panel.classList.toggle( ASKING, asking );
		}

		/** Unfolds a closed suggestion, whose questions and errors would be out of sight. */
		function reveal() {
			panel.hidden = false;
			if ( details ) {
				details.open = true;
			}
		}

		function run( newStatus, reply ) {
			const shown = Array.from( row.childNodes );
			const asking = panel.classList.contains( ASKING );
			const controls = Array.from( row.querySelectorAll( 'button, input' ) ).concat( reopen || [] );
			const focused = document.activeElement;
			status.textContent = '';
			controls.forEach( ( control ) => {
				control.disabled = true;
			} );
			change( section, newStatus, reply, ( form, input ) => {
				reveal();
				fill( true, form );
				input.focus();
			} ).then( () => {
				location.reload();
			}, ( error ) => {
				// The same controls again, so a reason typed for declining is kept.
				reveal();
				fill( asking, ...shown );
				controls.forEach( ( control ) => {
					control.disabled = false;
				} );
				focused.focus();
				status.textContent = error.code === 'editconflict' ?
					'Someone else changed this topic. Reload the page and try again.' :
					error.message || 'It could not be saved. Please try again.';
			} );
		}

		function askReason() {
			status.textContent = '';
			fill(
				true,
				el( 'span', null, 'Why?' ),
				...REASONS.map( ( reason ) => button( reason, () => run( 'declined', `Declined: ${ reason[ 0 ].toLowerCase() }${ reason.slice( 1 ) }.` ) ) ),
				button( 'Other', askCustomReason ),
				button( 'Cancel', start, 'quiet' )
			);
			row.querySelector( 'button' ).focus();
		}

		function askCustomReason() {
			const input = el( 'input', {
				type: 'text',
				class: 'gadget-suggestchange-input',
				'aria-label': 'Reason for declining',
				placeholder: 'Tell the reader why',
				maxlength: 500
			} );
			const send = button( 'Decline', null, 'primary' );
			fill( true, el( 'form', {
				class: `${ P }-reason`,
				onsubmit: ( event ) => {
					event.preventDefault();
					const reason = input.value.trim();
					if ( reason ) {
						run( 'declined', `Declined: ${ reason }` );
					} else {
						status.textContent = 'Write a short reason first.';
						input.focus();
					}
				}
			}, input, send, button( 'Back', askReason, 'quiet' ) ) );
			input.focus();
		}

		function start() {
			fill(
				false,
				button( 'Mark done', () => run( 'done', 'Done, thank you!' ) ),
				button( 'Decline', askReason )
			);
		}

		if ( closed ) {
			panel.hidden = true;
			const header = box.querySelector( 'summary' );
			if ( header ) {
				reopen.classList.add( `${ P }-reopen` );
				header.lastElementChild.before( reopen );
			} else {
				box.append( reopen );
			}
		} else {
			start();
		}
		const buttons = box.querySelector( '[data-gadget-suggestchangereview-buttons]' );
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
		const link = event.target.closest( '[data-gadget-suggestchangereview-section] a' );
		if ( !link || event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey ) {
			return;
		}
		const anchor = link.closest( '[data-gadget-suggestchangereview-section]' ).dataset.gadgetSuggestchangereviewSection;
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
			$content[ 0 ].querySelectorAll( '[data-gadget-suggestchangereview-status]' ).forEach( enhance );
		} );
		document.addEventListener( 'click', onEditClick );
	}
}() );
