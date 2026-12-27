/*
 * Gadget: citeWebDialog — the "Website" item in VisualEditor's Cite menu.
 * The citeWeb gadget loads it together with VisualEditor. The lookup itself is
 * Module:CiteWeb/Link, asked through the wiki's own API because the content
 * security policy keeps scripts from reaching other sites.
 *
 * [[MediaWiki:Gadget-citeWebDialog.js]]
 * [[MediaWiki:Gadget-citeWebDialog-wikitext.js]]
 */
'use strict';

const wikitext = require( './citeWebDialog-wikitext.js' );

const NAME = 'citeWeb';
const LABEL = 'Website';
// Tools from MediaWiki:Cite-tool-definition.json that this one replaces. They are
// only left out of the menu, because Cite also uses them to edit citations.
const REPLACED = [ 'cite-web', 'cite-rsi' ];
const TYPING_DELAY = 300;

const INVALID = 'This does not look like a link. Check it and try again.';

/* Dialog */

function CiteWebDialog( config ) {
	CiteWebDialog.super.call( this, config );
}
OO.inheritClass( CiteWebDialog, OO.ui.ProcessDialog );

CiteWebDialog.static.name = NAME;
CiteWebDialog.static.title = 'Cite a website';
CiteWebDialog.static.actions = [
	{ action: 'insert', label: 'Insert', flags: [ 'primary', 'progressive' ] },
	{ label: 'Cancel', flags: [ 'safe', 'close' ] }
];

CiteWebDialog.prototype.initialize = function () {
	CiteWebDialog.super.prototype.initialize.call( this );

	this.api = new mw.Api();
	this.linkInput = new OO.ui.TextInputWidget( { type: 'url', placeholder: 'https://…' } );
	this.titleInput = new OO.ui.TextInputWidget();
	this.titleField = new OO.ui.FieldLayout( this.titleInput, { label: 'Title', align: 'top' } );
	this.message = new OO.ui.MessageWidget( { inline: true } );
	this.content = new OO.ui.PanelLayout( { padded: true, expanded: false } );
	this.content.$element.append(
		new OO.ui.FieldsetLayout( {
			items: [
				new OO.ui.FieldLayout( this.linkInput, { label: 'Link', align: 'top' } ),
				new OO.ui.FieldLayout( this.message, { align: 'top' } ),
				this.titleField
			]
		} ).$element
	);
	this.$body.append( this.content.$element );

	this.linkInput.connect( this, { change: 'onLinkChange', enter: 'onEnter' } );
	this.titleInput.connect( this, { change: 'updateAbilities', enter: 'onEnter' } );
};

CiteWebDialog.prototype.getBodyHeight = function () {
	return this.content.$element.outerHeight( true );
};

CiteWebDialog.prototype.getSetupProcess = function ( data ) {
	return CiteWebDialog.super.prototype.getSetupProcess.call( this, data ).next( () => {
		this.surface = data.surface;
		this.linkInput.setValue( '' );
		this.reset();
	} );
};

CiteWebDialog.prototype.getReadyProcess = function ( data ) {
	return CiteWebDialog.super.prototype.getReadyProcess.call( this, data ).next( () => {
		this.linkInput.focus();
	} );
};

CiteWebDialog.prototype.getTeardownProcess = function ( data ) {
	return CiteWebDialog.super.prototype.getTeardownProcess.call( this, data ).next( () => {
		this.reset();
		this.surface = null;
	} );
};

/** Forget the current lookup, including one still under way. */
CiteWebDialog.prototype.reset = function () {
	clearTimeout( this.timer );
	if ( this.request ) {
		this.request.abort();
		this.request = null;
		this.linkInput.popPending();
	}
	this.result = null;
	this.reuse = null;
	this.insertWhenFound = false;
	this.titleInput.setValue( '' );
	this.titleField.toggle( false );
	this.showMessage( null );
};

CiteWebDialog.prototype.showMessage = function ( type, text ) {
	this.message.toggle( !!type );
	if ( type ) {
		this.message.setType( type );
		this.message.setLabel( text );
	}
	this.updateAbilities();
	this.updateSize();
};

CiteWebDialog.prototype.canInsert = function () {
	// The template guesses the same title again when it is left out, so a title
	// that was filled in has to be replaced, not removed.
	return !!this.reuse || !!this.result && ( !this.result.title || !!this.titleInput.getValue().trim() );
};

CiteWebDialog.prototype.updateAbilities = function () {
	this.actions.setAbilities( { insert: this.canInsert() } );
};

CiteWebDialog.prototype.onLinkChange = function ( value ) {
	this.reset();
	if ( wikitext.isLink( value ) ) {
		this.timer = setTimeout( () => this.lookUp(), TYPING_DELAY );
	}
};

CiteWebDialog.prototype.onEnter = function () {
	// Unlike a click on the button, Enter is not ignored during an insertion.
	if ( this.isPending() || this.isClosing() ) {
		return;
	}
	if ( this.canInsert() ) {
		this.executeAction( 'insert' );
		return;
	}
	if ( this.result ) {
		return;
	}
	if ( !wikitext.isLink( this.linkInput.getValue() ) ) {
		if ( this.linkInput.getValue().trim() ) {
			this.showMessage( 'error', INVALID );
		}
		return;
	}
	// Pasting and pressing Enter straight away should not need a second Enter.
	if ( !this.request ) {
		clearTimeout( this.timer );
		this.lookUp();
	}
	this.insertWhenFound = true;
};

CiteWebDialog.prototype.lookUp = function () {
	const references = findReferences( this.surface );
	const links = [ this.linkInput.getValue().trim(), ...references.map( ( { url } ) => url ) ];
	// POST, because a page can cite more links than fit in a URL.
	const request = this.api.post( {
		action: 'expandtemplates',
		prop: 'wikitext',
		formatversion: 2,
		text: '{{#invoke:CiteWeb/Link|json|' + links.map( encodeURIComponent ).join( '|' ) + '}}'
	} );
	this.request = request;
	this.linkInput.pushPending();
	this.showMessage( null );

	const finish = ( show ) => ( response ) => {
		// A later change to the link has already replaced this lookup.
		if ( this.request !== request ) {
			return;
		}
		this.request = null;
		this.linkInput.popPending();
		show( response );
	};
	const fail = () => this.showMessage( 'error', 'The link could not be looked up. Press Enter to try again.' );
	request.then( finish( ( response ) => {
		let result;
		try {
			result = JSON.parse( response.expandtemplates.wikitext );
		} catch ( e ) {
			// A script error in the module arrives as its error message.
			fail();
			return;
		}
		this.showResult( result, references );
	} ), finish( fail ) );
};

CiteWebDialog.prototype.showResult = function ( result, references ) {
	if ( !result.ok ) {
		this.showMessage( 'error', result.reason === 'invalid' ?
			INVALID :
			'Only links to ' + result.sites.join( ', ' ) + ' can be looked up. For other sources, use another item in the Cite menu.' );
		return;
	}
	if ( result.cited ) {
		this.reuse = references[ result.cited - 1 ];
		this.showMessage( 'success', this.reuse.title ?
			'This page already cites “' + this.reuse.title + '”. That citation will be reused.' :
			'This page already cites this link. That citation will be reused.' );
	} else {
		this.result = result;
		this.titleInput.setValue( result.title );
		this.titleField.toggle( true );
		if ( result.exact ) {
			this.showMessage( 'success', result.source + ' found.' );
		} else {
			if ( result.title ) {
				this.showMessage( 'warning', 'The title could not be looked up, so this one is guessed from the link. Check it before you insert the citation.' );
			} else {
				this.showMessage( 'notice', 'The title could not be looked up. Enter it, or leave it empty to show the link instead.' );
			}
			this.titleInput.focus().select();
			return;
		}
	}
	if ( this.insertWhenFound ) {
		this.executeAction( 'insert' );
	}
};

CiteWebDialog.prototype.getActionProcess = function ( action ) {
	if ( action === 'insert' ) {
		// After the selection, as Cite's own dialogs do.
		const fragment = this.surface.getModel().getFragment().collapseToEnd();
		return new OO.ui.Process( () => {
			if ( this.reuse ) {
				this.reuse.insert( fragment );
				return;
			}
			const params = wikitext.getParams( this.result, this.titleInput.getValue() );
			return insertReference( this.surface, fragment, this.result.template, params );
		} ).next( () => {
			fragment.collapseToEnd().select();
			this.close( { action } );
		} );
	}
	return CiteWebDialog.super.prototype.getActionProcess.call( this, action );
};

/* Reuse */

/**
 * Find the references on the page that can be used again.
 *
 * @param {ve.ui.Surface} surface
 * @return {{url: string, title: string, insert: function(ve.dm.SurfaceFragment)}[]}
 */
function findReferences( surface ) {
	const surfaceModel = surface.getModel();

	if ( surface.getMode() === 'source' ) {
		return wikitext.findReferences( surface.getDom(), ve.init.target.section !== null ).map( ( { url, title, tag, naming } ) => ( {
			url,
			title,
			insert: ( fragment ) => {
				const existing = naming && surfaceModel.getLinearFragment(
					surfaceModel.getRangeFromSourceOffsets( naming.offset ), true
				);
				fragment.insertContent( tag );
				if ( existing ) {
					existing.insertContent( naming.text );
				}
			}
		} ) );
	}

	const doc = surfaceModel.getDocument();
	const references = [];
	doc.getNodesByType( 'mwReference' ).forEach( ( node ) => {
		// Other groups have a list of their own, and a node with a main reference
		// only adds details to it.
		if ( node.getAttribute( 'refGroup' ) || node.getAttribute( 'mainListKey' ) || node.getAttribute( 'placeholder' ) ) {
			return;
		}
		const item = doc.getInternalList().getItemNode( node.getAttribute( 'listIndex' ) );
		const citation = item && readCitation( doc, item );
		if ( citation ) {
			references.push( Object.assign( citation, {
				insert: ( fragment ) => {
					ve.dm.MWReferenceModel.static.newFromReferenceNode( node ).insertIntoFragment( fragment );
				}
			} ) );
		}
	} );
	return references;
}

/**
 * What a reference cites, or null when it holds anything besides one template
 * or one link.
 *
 * @param {ve.dm.Document} doc
 * @param {ve.dm.InternalItemNode} item
 * @return {{url: string, title: string}|null}
 */
function readCitation( doc, item ) {
	const range = item.getRange();
	const elements = doc.getData( range ).filter( ( { type } ) => type && type[ 0 ] !== '/' && type !== 'paragraph' );
	const text = doc.data.getText( false, range ).trim();

	if ( elements.length === 0 ) {
		const links = doc.data.getAnnotationsFromRange( range ).getAnnotationsByName( 'link/mwExternal' );
		return links.getLength() === 1 ?
			wikitext.getCitation( { url: links.get( 0 ).getAttribute( 'href' ), title: text } ) :
			null;
	}
	if ( elements.length > 1 || text ) {
		return null;
	}
	const { href, mw } = elements[ 0 ].attributes || {};
	if ( href ) {
		return wikitext.getCitation( { url: href } );
	}
	if ( !mw || !mw.parts || mw.parts.length !== 1 || !mw.parts[ 0 ].template ) {
		return null;
	}
	const params = {};
	Object.entries( mw.parts[ 0 ].template.params ).forEach( ( [ name, { wt } ] ) => {
		params[ name.toLowerCase() ] = wt.trim();
	} );
	return wikitext.getCitation( params );
}

/* Insertion */

/**
 * @param {ve.ui.Surface} surface
 * @param {ve.dm.SurfaceFragment} fragment
 * @param {string} templateName
 * @param {Array[]} params
 * @return {jQuery.Promise|undefined}
 */
function insertReference( surface, fragment, templateName, params ) {
	if ( surface.getMode() === 'source' ) {
		fragment.insertContent( wikitext.buildReference( templateName, params ) );
		return;
	}

	const surfaceModel = surface.getModel();
	const transclusion = new ve.dm.MWTransclusionModel();
	const template = ve.dm.MWTemplateModel.newFromName( transclusion, templateName );
	return transclusion.addPart( template ).then( () => {
		params.forEach( ( [ name, value ] ) => {
			template.addParameter( new ve.dm.MWParameterModel( template, name, value ) );
		} );

		const doc = surfaceModel.getDocument();
		const reference = new ve.dm.MWReferenceModel( doc );
		reference.insertIntoFragment( fragment );
		const item = reference.findInternalItem( surfaceModel );
		transclusion.insertTransclusionNode(
			fragment.clone( new ve.dm.LinearSelection( item.getChildren()[ 0 ].getRange() ) ),
			'inline'
		);
		// The references list does not show the new content until the item is
		// replaced; ve.ui.MWCitationDialog does the same.
		reference.setDocument( doc.cloneFromRange(
			doc.getInternalList().getItemNode( reference.getListIndex() ).getRange()
		) );
		reference.updateInternalItem( surfaceModel );
	} );
}

/* Registration */

function CiteWebTool() {
	CiteWebTool.super.apply( this, arguments );
}
OO.inheritClass( CiteWebTool, ve.ui.WindowTool );
// Not "cite-…": Cite reserves that prefix for MediaWiki:Cite-tool-definition.json.
CiteWebTool.static.name = NAME;
CiteWebTool.static.group = 'cite';
CiteWebTool.static.icon = 'browser';
CiteWebTool.static.title = LABEL;
CiteWebTool.static.commandName = NAME;
CiteWebTool.static.autoAddToCatchall = false;

ve.ui.windowFactory.register( CiteWebDialog );
ve.ui.commandRegistry.register( new ve.ui.Command(
	NAME, 'window', 'open',
	{ args: [ NAME ], supportedSelections: [ 'linear' ] }
) );
ve.ui.toolFactory.register( CiteWebTool );

// Cite adds its menu in the same hook, and its handler is registered first.
mw.hook( 've.newTarget' ).add( ( target ) => {
	const menu = target.constructor.static.toolbarGroups.find( ( group ) => group.name === 'cite' );
	if ( menu && !( menu.promote || [] ).includes( NAME ) ) {
		menu.promote = [ NAME, ...( menu.promote || [] ) ];
		menu.exclude = [ ...( menu.exclude || [] ), ...REPLACED ];
	}
} );
