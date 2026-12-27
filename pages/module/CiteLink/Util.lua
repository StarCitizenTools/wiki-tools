require('strict')

--- @module CiteLink/Util
--- Helpers for the site modules of Module:CiteLink.

local p = {}

--- @return string  Today in the format citation templates take
function p.today()
	return os.date('!%Y-%m-%d')
end

--- Guesses a title from the words in a link.
--- @param slug string|nil
--- @return string  Empty when there are none, or when they are not UTF-8
function p.titleFromSlug(slug)
	if not slug then
		return ''
	end
	local title = mw.text.trim((mw.uri.decode(slug, 'PATH'):gsub('[-_%s]+', ' ')))
	-- The result is sent as JSON, which cannot hold anything else.
	if not mw.ustring.isutf8(title) then
		return ''
	end
	return mw.getContentLanguage():ucfirst(title)
end

--- Asks an Extension:Apiunto source for JSON.
--- @param source string
--- @param endpoint string
--- @return table|nil  Nil on any failure
function p.fetchJson(source, endpoint)
	-- fetch() raises on an unknown source, and answers a failed request with a
	-- plain sentence instead of JSON.
	local ok, reply = pcall(function()
		return mw.text.jsonDecode(mw.ext.Apiunto.fetch(source, endpoint))
	end)
	return ok and type(reply) == 'table' and reply or nil
end

return p
