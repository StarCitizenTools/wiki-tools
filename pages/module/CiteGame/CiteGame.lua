require('strict')

--- @module CiteGame
--- Renders a citation of something seen in the game: what it was, in which
--- build, and when.

local Layout = require('Module:CiteWeb/Layout')

local p = {}

local DEFAULT_GAME = 'Star Citizen'
local DEFAULT_TITLE = 'In-game survey'

--- @param text string  A page title or a label, such as `Star Citizen Alpha 4.8.0`
--- @return string|nil  The version of an Alpha build, or nil for anything else
local function parseVersion(text)
	local version = mw.text.trim(text):lower():gsub('^:?update:', ''):gsub('^star citizen ', ''):gsub('^alpha ', '')
	return version:match('^%d+%.%d+%l?$') or version:match('^%d+%.%d+%.%d+%l?$')
end

--- Update pages are named with all three numbers.
--- @param version string
--- @return string
local function toFullVersion(version)
	return version:find('^%d+%.%d+$') and version .. '.0' or version
end

--- Links an Alpha build to its update page, however it was written.
--- @param build string
--- @return string  Any other build stays as it was written
function p.formatBuild(build)
	local target, label = build:match('^%[%[([^%[%]|]+)|?([^%[%]|]*)%]%]$')
	local version = parseVersion(target or build)
	if not version then
		return build
	end
	if label and label ~= '' then
		-- Only the editor knows which one is right when they differ.
		local shown = parseVersion(label)
		if not shown or toFullVersion(shown) ~= toFullVersion(version) then
			return build
		end
	end
	return ('[[Update:Star Citizen Alpha %s|Alpha %s]]'):format(toFullVersion(version), version)
end

--- @param args table
--- @return string
function p.render(args)
	local date = args.accessdate or args['access-date']
	local details = {}
	if args.game and args.game ~= DEFAULT_GAME then
		-- The update pages are those of Star Citizen.
		details[1] = args.game .. (args.build and ' ' .. args.build or '')
	elseif args.build then
		details[1] = p.formatBuild(args.build)
	end
	if date then
		details[#details + 1] = Layout.formatDate('Retrieved ' .. date)
	end
	return Layout.render({ class = 'game', title = args.text or args.title or DEFAULT_TITLE, details = details })
end

--- @param frame table
--- @return string
function p.main(frame)
	return p.render(require('Module:Arguments').getArgs(frame))
end

return p
