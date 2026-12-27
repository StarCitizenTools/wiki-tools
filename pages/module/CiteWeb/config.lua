--- @module CiteWeb/config
--- The sites this wiki can cite from a link. Each is a module that returns a
--- CiteWebSite; see Module:CiteWeb/doc.
return {
	sites = {
		'Module:CiteWeb/RSI',
	},
	--- Cites every link whose site has no template of its own. Without it, those
	--- links are refused.
	template = { name = 'Cite web', title = 'title', date = 'accessdate' },
	--- Domains that readers know by another name.
	domains = {
		['youtu.be'] = 'youtube.com',
	},
}
