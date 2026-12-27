require('strict')

--- @module CiteWeb/RSI
--- What is specific to citing robertsspaceindustries.com: the site module for
--- Module:CiteWeb/Link, and the entry point of Template:Cite RSI.

local Util = require('Module:CiteWeb/Util')

local SITE = 'robertsspaceindustries.com'
local API_SOURCE = 'StarCitizenWikiAPI'
--- Appended by RSI to the titles of some Comm-Links.
local TITLE_SUFFIX = '%s*|%s*Star Citizen%s*$'

--- @type CiteWebSite
local p = {
	hosts = { SITE },
	-- A referral code pays whoever posted the link.
	tracking = { referral = true },
	icon = { file = 'RSIsite.svg', label = 'RSI' },
	template = { name = 'Cite RSI', title = 'text', date = 'accessdate' },
}

--- Words that stay in lower case inside a name.
local MINOR_WORDS = {
	a = true,
	an = true,
	['and'] = true,
	at = true,
	but = true,
	by = true,
	['for'] = true,
	from = true,
	['in'] = true,
	nor = true,
	of = true,
	on = true,
	['or'] = true,
	the = true,
	to = true,
	up = true,
}

--- Writes a guessed title as a name, such as "Church of the Journey".
--- @param title string
--- @return string
local function toName(title)
	local language = mw.getContentLanguage()
	return (
		title:gsub('%S+', function(word)
			if MINOR_WORDS[word] then
				return word
			end
			-- Planets are numbered: "Pyro IV".
			return word:find('^[ivx]+$') and word:upper() or language:ucfirst(word)
		end)
	)
end

--- @param segments string[]
--- @param name string
--- @return number|nil
local function indexOf(segments, name)
	for i, segment in ipairs(segments) do
		if segment:lower() == name then
			return i
		end
	end
	return nil
end

--- @param url CiteWebUrl
--- @return nil
--- @return string|nil slug
local function parseLastSegment(url)
	local segment = url.segments[#url.segments] or ''
	-- /en is the home page in one language.
	if #url.segments == 1 and segment:find('^%l%l$') then
		return nil, nil
	end
	-- A file extension, but not the end of a version such as 3.18.
	return nil, (segment:gsub('%.%a%w*$', ''))
end

--- @class CiteWebRsiKind
--- @field label string|nil  Shown to readers
--- @field host string|nil  Host that marks the kind
--- @field segment string|nil  Path segment that marks the kind
--- @field parse fun(url: CiteWebUrl): string|nil, string|nil  The ID by which RSI finds the page, and the words in the link
--- @field format (fun(title: string): string)|nil  Improves a title guessed from the link
--- @field endpoint string|nil  Where the API has the title, for an ID

--- @type CiteWebRsiKind[]
local KINDS = {
	{
		label = 'Knowledge Base',
		host = 'support.' .. SITE,
		parse = function(url)
			return url.path:match('/articles/(%d+)%-?([^/]*)')
		end,
	},
	{
		label = 'Comm-Link',
		segment = 'comm-link',
		endpoint = 'comm-links/',
		parse = function(url)
			-- The channel before the number is optional in old links.
			for i = indexOf(url.segments, 'comm-link') + 1, #url.segments do
				local id, slug = url.segments[i]:match('^(%d+)%-?(.*)$')
				if id then
					return id, slug
				end
			end
		end,
	},
	{
		label = 'Galactapedia',
		segment = 'galactapedia',
		format = toName,
		endpoint = 'galactapedia/',
		parse = function(url)
			local article = url.segments[(indexOf(url.segments, 'article') or #url.segments) + 1]
			return (article or ''):match('^(%w+)%-?(.*)$')
		end,
	},
	{
		label = 'Spectrum',
		segment = 'spectrum',
		parse = function(url)
			local thread = indexOf(url.segments, 'thread')
			return nil, thread and url.segments[thread + 1]
		end,
	},
	{
		label = 'Starmap',
		segment = 'starmap',
		-- These links differ only in codes such as STANTON.PLANETS.STANTONIII.
		parse = function()
			return nil, nil
		end,
	},
	{ label = 'Pledge Store', segment = 'pledge', parse = parseLastSegment },
	{ label = 'Issue Council', host = 'issue-council.' .. SITE, segment = 'issue-council', parse = parseLastSegment },
}

--- @type CiteWebRsiKind
local OTHER = { parse = parseLastSegment }

--- @param url CiteWebUrl
--- @return CiteWebRsiKind
local function getKind(url)
	for _, kind in ipairs(KINDS) do
		if url.host == kind.host or kind.segment and indexOf(url.segments, kind.segment) then
			return kind
		end
	end
	return OTHER
end

--- @param url CiteWebUrl
--- @return string
function p.getPageKey(url)
	local kind = getKind(url)
	local id = kind.parse(url)
	if id then
		return kind.label .. ' ' .. id
	end
	-- The language is optional: /en/pledge and /pledge are one page.
	return (url.key:gsub('^([^/]+)/%l%l/', '%1/'))
end

--- @param url CiteWebUrl
--- @return CiteWebDescription
function p.describe(url)
	local kind = getKind(url)
	local _, slug = kind.parse(url)
	local title = Util.titleFromSlug(slug)
	return { label = kind.label, title = kind.format and kind.format(title) or title }
end

--- @param url CiteWebUrl
--- @return CiteWebPage|nil
function p.fetchPage(url)
	local kind = getKind(url)
	local id = kind.parse(url)
	local reply = id and kind.endpoint and Util.fetchJson(API_SOURCE, kind.endpoint .. id)
	local title = reply and type(reply.data) == 'table' and reply.data.title
	if type(title) ~= 'string' then
		return nil
	end
	title = mw.text.trim((title:gsub(TITLE_SUFFIX, '')))
	return title ~= '' and { title = title } or nil
end

--- @param args table
--- @return string
function p.render(args)
	-- Some citations have a label after the link, separated by a space.
	local url = (args.url or args[1] or ''):gsub('^/+', ''):gsub('%s.*', '')
	if url ~= '' and not url:find('^%a+://') and not url:lower():find(SITE, 1, true) then
		url = 'https://' .. SITE .. '/' .. url
	end
	args.url = url ~= '' and url or nil
	-- Citations that give both have the wording for readers in `text`.
	args.title = args.text or args.title
	-- Not at the top, because Module:CiteWeb loads this module.
	return require('Module:CiteWeb').render(args)
end

--- @param frame table
--- @return string
function p.main(frame)
	return p.render(require('Module:Arguments').getArgs(frame))
end

return p
