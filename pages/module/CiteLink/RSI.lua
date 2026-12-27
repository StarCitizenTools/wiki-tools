require('strict')

--- @module CiteLink/RSI
--- Cites pages on robertsspaceindustries.com for Module:CiteLink.

local Util = require('Module:CiteLink/Util')

local SITE = 'robertsspaceindustries.com'
local API_SOURCE = 'StarCitizenWikiAPI'
--- Appended by RSI to the titles of some Comm-Links.
local TITLE_SUFFIX = '%s*|%s*Star Citizen%s*$'

--- @type CiteLinkSite
local p = {
	hosts = { SITE },
	-- A referral code pays whoever posted the link.
	tracking = { referral = true },
}

--- @param endpoint string
--- @return string|nil
local function fetchTitle(endpoint)
	local reply = Util.fetchJson(API_SOURCE, endpoint)
	local title = reply and type(reply.data) == 'table' and reply.data.title
	if type(title) ~= 'string' then
		return nil
	end
	title = mw.text.trim((title:gsub(TITLE_SUFFIX, '')))
	return title ~= '' and title or nil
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

--- @param url CiteLinkUrl
--- @return nil
--- @return string|nil slug
local function parseLastSegment(url)
	return nil, ((url.segments[#url.segments] or ''):gsub('%.%w+$', ''))
end

--- @class CiteLinkRsiKind
--- @field source string  Shown to the editor
--- @field segment string|nil  Path segment that marks the kind
--- @field parse fun(url: CiteLinkUrl): string|nil, string|nil  The ID by which RSI finds the page, and the words in the link
--- @field endpoint string|nil  Where the API has the title, for an ID

--- @type CiteLinkRsiKind[]
local KINDS = {
	{
		source = 'Comm-Link',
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
		source = 'Galactapedia',
		segment = 'galactapedia',
		endpoint = 'galactapedia/',
		parse = function(url)
			local article = url.segments[(indexOf(url.segments, 'article') or #url.segments) + 1]
			return (article or ''):match('^(%w+)%-?(.*)$')
		end,
	},
	{
		source = 'Spectrum',
		segment = 'spectrum',
		parse = function(url)
			local thread = indexOf(url.segments, 'thread')
			return nil, thread and url.segments[thread + 1]
		end,
	},
	{
		source = 'Starmap',
		segment = 'starmap',
		-- These links differ only in codes such as STANTON.PLANETS.STANTONIII.
		parse = function()
			return nil, nil
		end,
	},
	{ source = 'Pledge Store', segment = 'pledge', parse = parseLastSegment },
	{ source = 'Issue Council', segment = 'issue-council', parse = parseLastSegment },
}

--- @type CiteLinkRsiKind
local KNOWLEDGE_BASE = {
	source = 'Knowledge Base',
	parse = function(url)
		return url.path:match('/articles/(%d+)%-?([^/]*)')
	end,
}

--- @type CiteLinkRsiKind
local OTHER = { source = 'RSI page', parse = parseLastSegment }

--- @param url CiteLinkUrl
--- @return CiteLinkRsiKind
local function getKind(url)
	if url.host == 'support.' .. SITE then
		return KNOWLEDGE_BASE
	end
	for _, kind in ipairs(KINDS) do
		if indexOf(url.segments, kind.segment) then
			return kind
		end
	end
	return OTHER
end

--- @param url CiteLinkUrl
--- @return string
function p.getPageKey(url)
	local kind = getKind(url)
	local id = kind.parse(url)
	if id then
		return kind.source .. ' ' .. id
	end
	-- The language is optional: /en/pledge and /pledge are one page.
	return (url.key:gsub('^([^/]+)/%l%l/', '%1/'))
end

--- @param url CiteLinkUrl
--- @return CiteLinkCitation
function p.getCitation(url)
	local kind = getKind(url)
	local id, slug = kind.parse(url)
	local found = id and kind.endpoint and fetchTitle(kind.endpoint .. id)
	local title = found or Util.titleFromSlug(slug)
	return {
		template = 'Cite RSI',
		params = {
			{ 'url', url.link },
			{ 'text', title },
			{ 'accessdate', Util.today() },
		},
		titleParam = 'text',
		title = title,
		exact = not not found,
		source = kind.source,
	}
end

return p
