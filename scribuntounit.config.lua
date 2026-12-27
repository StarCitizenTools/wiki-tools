-- SPDX-License-Identifier: MIT
--- Consumer config for mediawiki-scribuntounit (the off-wiki ScribuntoUnit runner).
--- Declares where this wiki's modules live plus the wiki-specific stubs and
--- extensions the generic runner cannot know about. The generic mw.* surface
--- (mw.html/text/uri + ustring/language/title/site shims) is provided by the lib.
return {
	moduleRoot = 'pages/module',

	-- Scribunto lualib ref the runner fetches (mw.html/text/uri fidelity is pinned
	-- to this MediaWiki release). Overridable via the SCRIBUNTO_REF env var.
	scribunto = { ref = 'REL1_43' },

	-- Render primitives: visual / HTML-building modules whose render() returns
	-- opaque strings consumed by facet getSections(); stubbed inert (every method
	-- → '') so suites that only need a string back don't need a render pipeline.
	-- A module that ships its own testcases.lua is loaded for real regardless.
	stubs = {
		'ProgressTiles',
		'RangeBar',
		'MeterBar',
		'FalloffChart',
		'Tiles',
		'StatTiles',
		'Rarity',
		'CardLua',
		'TableLua',
		'InfoboxLua',
	},

	setup = function(api)
		-- Module:Yesno — boolean conversion (not in this repo).
		api.stub('Yesno', function(v, default)
			if v == nil then
				return nil
			end
			if type(v) == 'boolean' then
				return v
			end
			local s = tostring(v):lower()
			if s == 'yes' or s == 'true' or s == '1' then
				return true
			end
			if s == 'no' or s == 'false' or s == '0' then
				return false
			end
			return default
		end)

		-- Module:Details — <details>/<summary> wrapper (Extension:Details). Echoing
		-- rather than inert: an inert stub makes the entire collapsible body
		-- unobservable, so a suite could not tell a correct wrapper from one that
		-- dropped its content or inverted the open flag. Mirrors the real module's
		-- contract, including `open` serialising as the string 'yes'/'no' — a
		-- boolean does not work with Extension:Details. The real module builds this
		-- via frame:extensionTag, which the runner's frame stub returns '' for.
		api.stub('Details', {
			getWikitext = function(d)
				return string.format(
					'<details class="%s" open="%s"><summary class="%s">%s</summary>%s</details>',
					d.details.class or '',
					d.details.open ~= false and 'yes' or 'no',
					d.summary.class or '',
					d.summary.content,
					d.details.content
				)
			end,
		})

		-- Module:CollapsibleCard — card shell + collapse mechanics. Echoing rather
		-- than inert for the same reason as Details above: Module:SystemMap hands
		-- it the whole rail, so an inert stub would make the map body unobservable
		-- and a suite could not tell a correct card from one that dropped its
		-- content or inverted the open flag. Mirrors the real module's contract:
		-- the caller's `class` lands on the CardLua root, `open` gates the
		-- <details>, and eyebrow/title/description render in the card header.
		api.stub('CollapsibleCard', {
			render = function(props)
				props = props or {}
				local eyebrow = ''
				if props.eyebrow and props.eyebrow ~= '' then
					eyebrow = '<div class="t-card__eyebrow">' .. tostring(props.eyebrow) .. '</div>'
				end
				local description = ''
				if props.description and props.description ~= '' then
					description = '<div class="t-card__description">' .. tostring(props.description) .. '</div>'
				end
				return table.concat({
					'<div class="t-card t-collapsible-card ',
					tostring(props.class or ''),
					'"><details class="t-collapsible-card__body" open="',
					props.open == true and 'yes' or 'no',
					'"><summary class="t-card__header t-collapsible-card__header">',
					'<div class="t-card__header-content'
						.. (eyebrow ~= '' and ' t-card__header-content--eyebrow' or '')
						.. '">',
					eyebrow,
					'<div class="t-card__title">',
					tostring(props.title or ''),
					'</div>',
					description,
					'</div><div class="t-collapsible-card__icon"></div></summary>',
					'<div class="t-card__content">',
					tostring(props.content or ''),
					'</div></details></div>',
				})
			end,
		})

		-- Module:BadgeLua — echoes its text so Module:Rarity's badge test exercises
		-- the resolve→label logic; BadgeLua's own HTML is out of scope.
		api.stub('BadgeLua', {
			render = function(opts)
				return tostring((type(opts) == 'table' and opts.text) or '')
			end,
		})

		-- Module:ButtonLua — serializes the def (label, url or link, class) so the
		-- Entity footer and Documentation suites can assert which buttons render;
		-- ButtonLua's own HTML is out of scope. Overrides the inert entry in
		-- `stubs`: an all-'' render makes every footer assertion vacuous.
		api.stub('ButtonLua', {
			render = function(opts)
				if type(opts) ~= 'table' then
					return ''
				end
				return string.format(
					'[button %s -> %s (%s)]',
					tostring(opts.label or ''),
					tostring(opts.url or opts.link or ''),
					tostring(opts.class or '')
				)
			end,
		})

		-- Module:list — list builder (not in this repo). Faithful enough for the
		-- multi-value display logic: makeList returns a <ul> of the positional
		-- items; named options (list_style, etc.) are ignored in the stub. The
		-- real list markup is verified on-wiki / in the browser.
		api.stub('list', {
			makeList = function(_, args)
				local html = mw.html.create('ul')
				for _, item in ipairs(args) do
					html:tag('li'):wikitext(item)
				end
				return tostring(html)
			end,
		})

		-- Module:FloatingUI — rich tooltip wrapper (Extension:FloatingUI). Stubbed so
		-- getHeaderBadge runs in the runner and returns a string; render() passes the
		-- reference through, load() returns an empty string (no parser function needed).
		api.stub('FloatingUI', {
			render = function(reference, _content, _inline)
				return reference
			end,
			renderSection = function(_data)
				return ''
			end,
			getContentHtml = function(content, _tag)
				return content or ''
			end,
			load = function(_frame)
				return ''
			end,
		})

		-- mw.ext.aggrid — require-able stand-in for the AGGrid extension, required
		-- at load time by Module:AGGridColumns / Module:DataGrid. Their suites assert
		-- pure logic, so the builders only need to exist and return plausible shapes.
		api.preload('mw.ext.aggrid', function()
			local aggrid = {}
			local function column(o, columnType)
				o = o or {}
				return {
					field = o.field,
					headerName = o.header,
					type = columnType,
					filter = o.filter,
					sortable = o.sortable,
					width = o.width,
					suppressAutoSize = o.suppressAutoSize,
				}
			end
			function aggrid.imageColumn(o)
				return column(o, 'aggridImage')
			end
			function aggrid.linkColumn(o)
				return column(o, 'aggridLink')
			end
			function aggrid.linkListColumn(o)
				return column(o, 'aggridLinkList')
			end
			function aggrid.listColumn(o)
				return column(o, 'aggridLinkList')
			end
			function aggrid.link(target, display)
				return { text = display or target, href = target }
			end
			function aggrid.thumb(file, width, opts)
				return { file = file, width = width, link = opts and opts.link }
			end
			function aggrid.linkList(targets)
				return { links = targets }
			end
			function aggrid.list(items)
				local links = {}
				for _, item in ipairs(items) do
					if type(item) == 'string' then
						links[#links + 1] = { text = item }
					elseif type(item) == 'table' and item.link ~= nil then
						links[#links + 1] = { text = item.text or item.link, href = item.link }
					elseif type(item) == 'table' and item.text ~= nil then
						links[#links + 1] = { text = item.text }
					end
				end
				return { links = links }
			end
			function aggrid.render()
				return ''
			end
			function aggrid.register() end
			return aggrid
		end)

		-- mw.ext.bucket — recording stand-in for Extension:Bucket. A query chain is
		-- captured as data (select/join/where/limit/offset) and run() returns the
		-- canned rows installed with mw.ext.bucket._setRows(bucketName, rows);
		-- put() appends to mw.ext.bucket._puts. Methods are called with a dot on
		-- the builder, as the real library requires. Built here (setup runs once,
		-- before any suite) and installed on both the global `mw.ext.bucket` (what
		-- module code resolves at call time) and `require('mw.ext.bucket')` (what
		-- suites use), as the same table — installing it eagerly rather than lazily
		-- behind the require means module code that reaches mw.ext.bucket before any
		-- suite has required it (e.g. Entity/Data's parseArgs, via Entity/Store) still
		-- finds it.
		local lib = {}
		lib._rows = {}
		lib._puts = {}
		lib._chains = {}
		lib._failNext = false
		function lib._setRows(name, rows)
			lib._rows[name] = rows
		end
		function lib._reset()
			lib._rows, lib._puts, lib._chains = {}, {}, {}
			lib._failNext = false
		end
		function lib.Or(...)
			return { op = 'or', ... }
		end
		function lib.And(...)
			return { op = 'and', ... }
		end
		function lib.Not(c)
			return { op = 'not', c }
		end
		function lib.Null()
			return '&&NULL&&'
		end
		local function bucketBuilder(name, sub)
			local chain = { bucket = name, sub = sub, select = {}, join = {}, where = {}, limit = nil, offset = nil }
			lib._chains[#lib._chains + 1] = chain
			local b = {}
			function b.select(...)
				for _, s in ipairs({ ... }) do
					chain.select[#chain.select + 1] = s
				end
				return b
			end
			function b.join(other, a, c)
				chain.join[#chain.join + 1] = { other, a, c }
				return b
			end
			function b.where(...)
				for _, w in ipairs({ ... }) do
					chain.where[#chain.where + 1] = w
				end
				return b
			end
			function b.limit(n)
				chain.limit = n
				return b
			end
			function b.offset(n)
				chain.offset = n
				return b
			end
			function b.sub(id)
				return bucketBuilder(name, id)
			end
			function b.put(data)
				lib._puts[#lib._puts + 1] = { bucket = name, sub = sub, data = data }
			end
			function b.run()
				if lib._failNext then
					lib._failNext = false
					error('bucket: simulated failure', 0)
				end
				return lib._rows[name] or {}
			end
			return b
		end
		local mwExtBucket = setmetatable(lib, {
			__call = function(_, name)
				return bucketBuilder(name, nil)
			end,
		})
		-- mw.text.killMarkers delegates to PHP in the real lualib, so the runner gets
		-- nothing back for it. Module:Maintenance uses it to keep a <ref> inside a
		-- maintenance reason from storing the parser's placeholder, and that is worth
		-- a test, so the marker semantics are reproduced here: MediaWiki delimits a
		-- strip marker with \127 (Parser::MARKER_PREFIX / MARKER_SUFFIX) and nothing
		-- else may contain that byte.
		api.mw.text.killMarkers = function(s)
			if type(s) ~= 'string' then
				return s
			end
			return (s:gsub('\127[^\127]*\127', ''))
		end

		-- The runner's mw.ustring has no isutf8, but the lualib it fetches does.
		api.mw.ustring.isutf8 = require('ustring/ustring').isutf8

		api.mw.ext = api.mw.ext or {}
		api.mw.ext.bucket = mwExtBucket
		api.preload('mw.ext.bucket', function()
			return mwExtBucket
		end)
	end,
}
