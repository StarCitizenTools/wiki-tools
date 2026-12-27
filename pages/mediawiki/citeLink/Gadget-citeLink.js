/*
 * Gadget: citeLink — adds "From a link" to VisualEditor's Cite menu. This part
 * only loads the hidden citeLinkDialog gadget when VisualEditor starts, so
 * reading a page costs nothing more.
 *
 * [[MediaWiki:Gadget-citeLink.js]]
 */
( function () {
	'use strict';

	// Not mw.libs.ve.addPlugin(): on a page opened with ?veaction=edit the editor
	// has collected those before gadgets run. A callback given to this hook still
	// counts while the editor is loading.
	mw.hook( 've.loadModules' ).add( ( addPlugin ) => {
		// The editor does not open if a plugin fails, so a failure is only logged.
		const loading = mw.loader.using( 'ext.gadget.citeLinkDialog' ).catch( mw.log.warn );
		addPlugin( () => loading );
	} );
}() );
