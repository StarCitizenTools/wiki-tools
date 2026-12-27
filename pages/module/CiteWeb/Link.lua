require('strict')

--- @module CiteWeb/Link
--- Turns a link into a filled-in citation for the citeWeb gadget, and tells
--- Module:CiteWeb what to show for a link. What is specific to one site lives
--- in the modules that Module:CiteWeb/config lists.

local config = require('Module:CiteWeb/config')

local p = {}

--- Query parameters that only track the visitor, besides those that start with
--- `utm_`.
local TRACKING = { fbclid = true, gclid = true }

--- Longest link shown in place of a title, in characters.
local SHORT_LENGTH = 56

--- @class CiteWebUrl
--- @field link string  The whole link, safe as a template parameter
--- @field host string
--- @field domain string  The host without `www.`
--- @field path string
--- @field segments string[]
--- @field key string  Equal for two links that differ only in how they are written

--- @class CiteWebTemplate
--- @field name string  Must take the link in a parameter named `url`
--- @field title string  The parameter that takes the title
--- @field author string|nil  The parameter that takes the author
--- @field published string|nil  The parameter that takes the publication date
--- @field date string  The parameter that takes the access date

--- @class CiteWebDescription
--- @field label string|nil  What kind of page the link is
--- @field title string|nil  Guessed from the words in the link
--- @field time string|nil  Where the link starts a recording, such as 7:30
--- @field unchanging boolean|nil  Whether the page stays as it was published, so that its publication date replaces the access date

--- What a site says about a page, as plain text.
--- @class CiteWebPage
--- @field title string|nil
--- @field author string|nil
--- @field published string|nil  As YYYY-MM-DD

--- @class CiteWebSite
--- @field hosts string[]  Each also covers its subdomains
--- @field tracking table<string, boolean>|nil  More query parameters to remove
--- @field getCanonicalLink (fun(url: CiteWebUrl): string|nil)|nil  The one form for links to the same page; nil keeps the link as it is
--- @field getPageKey (fun(url: CiteWebUrl): string|nil)|nil  Equal for two links to the same page; nil falls back to `url.key`
--- @field icon { file: string, label: string }|nil  Logo shown in front of a citation; a dark shape in one color, because its colors are inverted in dark mode
--- @field describe (fun(url: CiteWebUrl): CiteWebDescription)|nil  Runs each time a citation is rendered, so it must not look anything up
--- @field fetchPage (fun(url: CiteWebUrl): CiteWebPage|nil)|nil  Asks the site about the page
--- @field template CiteWebTemplate|nil  Defaults to the one in Module:CiteWeb/config

--- Without `ok` or with `cited`, the fields after `sites` are absent.
--- @class CiteWebResult
--- @field ok boolean
--- @field cited number|nil  Index of the cited link to the same page
--- @field reason string|nil  `invalid` or `unsupported`, when not ok
--- @field sites string[]|nil  The supported hosts, when unsupported
--- @field template string
--- @field params table[]  `{ name, value }` pairs in the order they are written; plain text, except that `url` is safe in wikitext
--- @field titleParam string  The parameter that takes the title
--- @field title string  Empty when unknown
--- @field exact boolean  Whether the title came from the site, not the link
--- @field source string  What kind of page the link is, for display

--- @param sites CiteWebSite[]
--- @param host string
--- @return CiteWebSite|nil
local function findSite(sites, host)
	for _, site in ipairs(sites) do
		for _, siteHost in ipairs(site.hosts) do
			if host == siteHost or host:sub(-#siteHost - 1) == '.' .. siteHost then
				return site
			end
		end
	end
	return nil
end

--- @param query string
--- @param tracking table<string, boolean>
--- @return string[]
local function getQueryPairs(query, tracking)
	local kept = {}
	for pair in query:gmatch('[^&]+') do
		local name = pair:match('^[^=]*'):lower()
		if not TRACKING[name] and not tracking[name] and name:sub(1, 4) ~= 'utm_' then
			kept[#kept + 1] = pair
		end
	end
	return kept
end

--- @param pairs_ string[]
--- @return string
local function joinQuery(pairs_)
	return #pairs_ > 0 and '?' .. table.concat(pairs_, '&') or ''
end

--- Percent-encodes the characters that end a template parameter or an external
--- link early.
--- @param url string
--- @return string
local function encodeForWikitext(url)
	return (url:gsub('[%s|{}<>"\'%[%]]', function(char)
		return ('%%%02X'):format(char:byte())
	end))
end

--- @param link string
--- @return string|nil scheme  Nil when it is not a link
--- @return string authority
--- @return string path
--- @return string rest  The query and the fragment
local function split(link)
	link = mw.text.trim(link):gsub('&amp;', '&'):gsub('^%a[%w+.-]*://', string.lower)
	if not link:find('^%a[%w+.-]*://') then
		link = 'https://' .. link
	end
	local scheme, authority, path, rest = link:match('^(https?://)([^/?#]+)([^?#]*)(.*)$')
	if not authority or authority:find('[@%s]') or not authority:find('%.') then
		return nil
	end
	return scheme, authority, path, rest
end

--- @param link string
--- @param sites CiteWebSite[]
--- @return CiteWebUrl|nil
--- @return CiteWebSite|nil
local function read(link, sites)
	local scheme, authority, path, rest = split(link)
	if not scheme then
		return nil
	end

	local host = authority:lower():gsub(':%d+$', '')
	local site = findSite(sites, host)
	local bareHost = host:gsub('^www%.', '')
	local query, fragment = rest:match('^%??([^#]*)(.*)$')
	local kept = getQueryPairs(query, site and site.tracking or {})
	local cleaned = scheme .. authority .. path .. joinQuery(kept) .. fragment

	local segments = {}
	for segment in path:gmatch('[^/]+') do
		segments[#segments + 1] = segment
	end
	table.sort(kept)
	return {
		link = encodeForWikitext(cleaned),
		host = host,
		domain = bareHost,
		path = path,
		segments = segments,
		key = mw.uri.decode(bareHost .. path:gsub('/+$', '') .. joinQuery(kept) .. fragment, 'PATH'),
	},
		site
end

--- @param link string
--- @param sites CiteWebSite[]
--- @return CiteWebUrl|nil
--- @return CiteWebSite|nil
local function parse(link, sites)
	local url, site = read(link, sites)
	local canonical = site and site.getCanonicalLink and site.getCanonicalLink(url)
	if canonical and canonical ~= url.link then
		return read(canonical, sites)
	end
	return url, site
end

--- @param url CiteWebUrl
--- @param site CiteWebSite|nil
--- @return string
local function getPageKey(url, site)
	local key = site and site.getPageKey and site.getPageKey(url)
	-- The prefix keeps a site's own keys apart from those of other sites.
	return key and site.hosts[1] .. ' ' .. key or url.key
end

--- @param url CiteWebUrl
--- @return string
local function shorten(url)
	local short = url.link:gsub('^%a+://', ''):gsub('^[wW][wW][wW]%.', ''):gsub('/$', '')
	return mw.text.truncate(short, SHORT_LENGTH, '…', true)
end

--- @param url CiteWebUrl
--- @param site CiteWebSite|nil
--- @return CiteWebDescription
local function describe(url, site)
	return site and site.describe and site.describe(url) or {}
end

--- @return CiteWebSite[]
local function loadSites()
	local sites = {}
	for i, name in ipairs(config.sites) do
		sites[i] = require(name)
	end
	return sites
end

--- @param text any  What a site gave, which may be missing or not text
--- @return string|nil  Nil when there is nothing to show
local function cleanText(text)
	text = type(text) == 'string' and mw.text.trim(text) or ''
	return text ~= '' and text or nil
end

--- @param link string|nil
--- @param cited string[]|nil  Links the page already cites
--- @param sites CiteWebSite[]|nil  Defaults to the ones in Module:CiteWeb/config
--- @param template CiteWebTemplate|nil  Used when the site has none of its own
--- @return CiteWebResult
function p.resolve(link, cited, sites, template)
	if not sites then
		sites, template = loadSites(), config.template
	end
	local url, site = parse(link or '', sites)
	if not url then
		return { ok = false, reason = 'invalid' }
	end

	local key = getPageKey(url, site)
	for i, citedLink in ipairs(cited or {}) do
		local citedUrl, citedSite = parse(citedLink, sites)
		if citedUrl and getPageKey(citedUrl, citedSite) == key then
			return { ok = true, cited = i }
		end
	end

	template = site and site.template or template
	if not template then
		local hosts = {}
		for i, supported in ipairs(sites) do
			hosts[i] = supported.hosts[1]
		end
		return { ok = false, reason = 'unsupported', sites = hosts }
	end

	local description = describe(url, site)
	local page = site and site.fetchPage and site.fetchPage(url) or {}
	local found, author, published = cleanText(page.title), cleanText(page.author), cleanText(page.published)
	local title = found or description.title or ''
	local params = { { 'url', url.link }, { template.title, title } }
	if author and template.author then
		params[#params + 1] = { template.author, author }
	end
	if published and template.published then
		params[#params + 1] = { template.published, published }
	end
	params[#params + 1] = { template.date, os.date('!%Y-%m-%d') }
	return {
		ok = true,
		template = template.name,
		params = params,
		titleParam = template.title,
		title = title,
		exact = found ~= nil,
		source = description.label or url.domain,
	}
end

--- Makes a link safe to use in wikitext, without removing anything from it.
--- @param link string
--- @return string|nil  Nil when it is not a link
function p.escape(link)
	local scheme, authority, path, rest = split(link)
	return scheme and encodeForWikitext(scheme .. authority .. path .. rest)
end

--- What to show for a link, as far as the link itself tells.
--- @param link string
--- @param sites CiteWebSite[]|nil  Defaults to the ones in Module:CiteWeb/config
--- @return { link: string, short: string, domain: string, icon: table|nil, label: string|nil, title: string|nil, time: string|nil, unchanging: boolean|nil }|nil  Nil when it is not a link
function p.describe(link, sites)
	local url, site = parse(link, sites or loadSites())
	if not url then
		return nil
	end
	local description = describe(url, site)
	return {
		link = url.link,
		short = shorten(url),
		domain = url.domain,
		icon = site and site.icon,
		label = description.label,
		title = description.title ~= '' and description.title or nil,
		time = description.time,
		unchanging = description.unchanging,
	}
end

--- Entry point for the gadget. The first argument is the link, the others are
--- the links the page already cites. They arrive percent-encoded, so that no
--- character in them is read as wikitext.
--- @param frame table
--- @return string
function p.json(frame)
	local links = {}
	for i, link in ipairs(frame.args) do
		links[i] = mw.uri.decode(link, 'PATH')
	end
	return mw.text.jsonEncode(p.resolve(table.remove(links, 1), links))
end

return p
