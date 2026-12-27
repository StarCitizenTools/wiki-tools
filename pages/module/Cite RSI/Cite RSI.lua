require('strict')

--- @module Cite RSI
--- Module:Cite web for links to robertsspaceindustries.com, which may leave out
--- the domain.

local citeWeb = require('Module:Cite web')

local p = {}

local SITE = 'robertsspaceindustries.com'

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
	return citeWeb.render(args)
end

--- @param frame table
--- @return string
function p.main(frame)
	return p.render(require('Module:Arguments').getArgs(frame))
end

return p
