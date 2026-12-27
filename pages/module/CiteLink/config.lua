--- @module CiteLink/config
--- The sites this wiki can cite from a link. Each is a module that returns a
--- CiteLinkSite; see Module:CiteLink/doc.
return {
	sites = {
		'Module:CiteLink/RSI',
	},
	--- Cites every link whose site has no template of its own. Without it, those
	--- links are refused.
	template = { name = 'Cite web', title = 'title', date = 'accessdate' },
	--- Domains that readers know by another name.
	domains = {
		['youtu.be'] = 'youtube.com',
	},
}
