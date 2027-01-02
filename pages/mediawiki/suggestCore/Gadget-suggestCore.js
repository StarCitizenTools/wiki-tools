/*
 * Gadget: suggestCore — what suggestDialog and suggestReview
 * share: saving to a talk page, the captcha question when the wiki asks one,
 * and the look of the buttons, fields and boxes. Hidden.
 *
 * [[MediaWiki:Gadget-suggestCore.js]]
 * [[MediaWiki:Gadget-suggestCore.css]]
 */
( function () {
	'use strict';

	const P = 'gadget-suggest';
	const LOGGED_OUT = 'You are no longer logged in. Log in again in another tab, then try again here.';
	const MESSAGES = {
		http: 'The wiki could not be reached. Please try again.',
		assertuserfailed: LOGGED_OUT,
		assertnameduserfailed: LOGGED_OUT
	};

	/**
	 * @param {string} tag
	 * @param {Object} [attrs] on* values are listeners; false, null and undefined omit one
	 * @param {...(Node|string|false|null)} children
	 * @return {HTMLElement}
	 */
	function el( tag, attrs, ...children ) {
		const node = document.createElement( tag );
		Object.entries( attrs || {} ).forEach( ( [ key, value ] ) => {
			if ( typeof value === 'function' ) {
				node.addEventListener( key.slice( 2 ), value );
			} else if ( value !== false && value !== null && value !== undefined ) {
				node.setAttribute( key, value === true ? '' : value );
			}
		} );
		node.append( ...children.filter( ( child ) => child !== null && child !== undefined && child !== false ) );
		return node;
	}

	/**
	 * A Codex button. The skin loads its styles on every page.
	 *
	 * @param {string} label
	 * @param {Function|null} onclick null for the button that submits a form
	 * @param {string|false} [kind] 'primary' for the main action
	 * @return {HTMLElement}
	 */
	function button( label, onclick, kind ) {
		return el( 'button', {
			type: onclick ? 'button' : 'submit',
			class: `${ P }-button cdx-button${ kind ? ' cdx-button--weight-primary cdx-button--action-progressive' : '' }`,
			onclick
		}, label );
	}

	function setLabel( node, label ) {
		node.title = label;
		node.setAttribute( 'aria-label', label );
	}

	/**
	 * Makes an icon the only content of a button.
	 *
	 * @param {HTMLElement} node
	 * @param {string} icon from the calling gadget's icons.json
	 * @param {string} label
	 * @param {number} [size]
	 */
	function setIcon( node, icon, label, size = 20 ) {
		node.innerHTML = `<svg width="${ size }" height="${ size }" viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">${ icon }</svg>`;
		setLabel( node, label );
	}

	/**
	 * @param {Object} params for action=edit
	 * @return {Promise<{edit: Object}|{captcha: {id: string, question: string}}>}
	 *  rejects with an Error whose message can be shown, and whose code is the API's
	 */
	function save( params ) {
		return new Promise( ( resolve, reject ) => {
			const fail = ( code, text ) => {
				reject( Object.assign( new Error( text || 'It could not be saved. Please try again.' ), { code } ) );
			};
			const api = new mw.Api();
			const request = Object.assign( {
				action: 'edit',
				formatversion: 2,
				errorformat: 'plaintext'
			}, params );
			// An expired login would otherwise post as somebody else. Not for logged-out
			// readers, whose first edit gives them a temporary account.
			api.postWithToken( 'csrf', mw.config.get( 'wgUserName' ) ? api.assertCurrentUser( request ) : request ).then( ( data ) => {
				const edit = data.edit || {};
				if ( edit.result === 'Success' ) {
					resolve( { edit } );
				} else if ( edit.captcha && edit.captcha.question ) {
					// The question is HTML on some wikis; only its text is shown.
					const html = new DOMParser().parseFromString( edit.captcha.question, 'text/html' );
					resolve( { captcha: { id: edit.captcha.id, question: html.body.textContent.trim() } } );
				} else {
					fail( 'unknown' );
				}
			}, ( code, data ) => {
				fail( code, MESSAGES[ code ] || api.getErrorMessage( data ).text() );
			} );
		} );
	}

	/**
	 * @param {string} question
	 * @param {string} error '' the first time
	 * @return {{form: HTMLElement, input: HTMLElement, send: HTMLElement}}
	 */
	function captchaForm( question, error ) {
		const input = el( 'input', { type: 'text', id: `${ P }-captcha`, class: `${ P }-input`, autocomplete: 'off' } );
		const send = button( 'Send', null, 'primary' );
		const form = el( 'form', null,
			el( 'label', { for: input.id, class: `${ P }-label` }, question ),
			input,
			el( 'p', { class: `${ P }-hint` }, 'One quick question to keep spam bots out.' ),
			el( 'div', { class: `${ P }-error`, role: 'alert' }, error ),
			el( 'div', { class: `${ P }-actions` }, send )
		);
		return { form, input, send };
	}

	/**
	 * Saves, asking the wiki's captcha question in between when there is one.
	 * Whether there is one follows the user's rights (skipcaptcha) and is the
	 * wiki's decision alone.
	 *
	 * @param {Object} params for action=edit
	 * @param {function(HTMLElement, HTMLElement)} show puts the question form on
	 *  screen; gets the form and the field to focus
	 * @param {function(string, string): Object} [build] makes a form of another look,
	 *  with the parameters and the result of captchaForm
	 * @return {Promise<Object>} the API's edit result
	 */
	function saveWithCaptcha( params, show, build = captchaForm ) {
		const attempt = ( extra ) => save( Object.assign( {}, params, extra ) ).then( ( result ) => {
			if ( result.edit ) {
				return result.edit;
			}
			return new Promise( ( resolve, reject ) => {
				const { form, input, send } = build( result.captcha.question, extra ? 'That was not right. Here is another try.' : '' );
				form.addEventListener( 'submit', ( event ) => {
					event.preventDefault();
					if ( !input.value.trim() ) {
						input.focus();
						return;
					}
					send.disabled = true;
					attempt( { captchaid: result.captcha.id, captchaword: input.value.trim() } ).then( resolve, reject );
				} );
				show( form, input );
			} );
		} );
		return attempt();
	}

	module.exports = { el, button, setLabel, setIcon, saveWithCaptcha };
}() );
