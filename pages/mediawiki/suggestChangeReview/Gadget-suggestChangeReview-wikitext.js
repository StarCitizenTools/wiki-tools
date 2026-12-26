/*
 * Gadget: suggestChangeReview — changes to a suggestion's wikitext. No DOM and
 * no mw, so the tests in tests/js/ run it in Node.
 *
 * [[MediaWiki:Gadget-suggestChangeReview-wikitext.js]]
 */
( function () {
	'use strict';

	const TEMPLATE = /\{\{\s*Suggested change\s*(?=[|}])/gi;
	// Reader text has its braces escaped, so the first brace ends the parameters.
	const STATUS = /(\{\{\s*Suggested change\b[^{}]*?\|\s*status\s*=[^\S\n]*)[^\n|}]*/i;

	/**
	 * @param {string} section wikitext of the topic's section
	 * @param {string} status 'open', 'done' or 'declined'
	 * @param {string} reply added below the topic, signed
	 * @return {string|null} the new wikitext, null when the section does not
	 *  hold exactly one suggestion with a status
	 */
	function setStatus( section, status, reply ) {
		if ( ( section.match( TEMPLATE ) || [] ).length !== 1 || !STATUS.test( section ) ) {
			return null;
		}
		const signed = `: ${ reply.replace( /\s+/g, ' ' ).trim() } ~~` + '~~';
		return `${ section.replace( STATUS, ( match, before ) => before + status ).trimEnd() }\n${ signed }`;
	}

	module.exports = { setStatus };
}() );
