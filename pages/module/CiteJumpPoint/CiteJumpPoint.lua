require('strict')

--- @module CiteJumpPoint
--- Renders a citation of an article in Jump Point magazine: its title and
--- authors, the issue and pages it is on, and when the issue was published.

local Layout = require('Module:CiteWeb/Layout')
local Rsi = require('Module:CiteWeb/RSI')

local p = {}

local BUCKET = 'jump_point_issue'
local AUTHOR_PARAMS = { 'author', 'author1', 'author2', 'author3' }

--- The number of an issue as its page writes it, such as `06-10`.
--- @param args table
--- @return string|nil  Nil when it is missing or not an issue number
function p.getIssue(args)
	-- Some citations have the whole number in `volume`.
	for _, text in ipairs({ args.issue or '', args.volume or '', (args.volume or '') .. '-' .. (args.month or '') }) do
		local volume, number = text:match('^(%d+)%s*[-.]%s*(%d+)$')
		if volume then
			return ('%02d-%02d'):format(tonumber(volume), tonumber(number))
		end
	end
	return nil
end

--- @param issue string
--- @return string|nil  As YYYY-MM-DD; nil when the issue has no page yet
local function fetchPublished(issue)
	-- A citation without a date is better than a script error.
	local ok, rows = pcall(function()
		return mw.ext.bucket(BUCKET).select('published').where({ 'issue_number', '=', issue }).limit(1).run()
	end)
	local published = ok and type(rows) == 'table' and rows[1] and rows[1].published
	return published ~= '' and published or nil
end

--- @param args table
--- @return string|nil
local function formatAuthors(args)
	local links = {}
	for _, param in ipairs(AUTHOR_PARAMS) do
		for name in (args[param] or ''):gmatch('[^,]+') do
			name = mw.text.trim(name)
			if name ~= '' then
				links[#links + 1] = name:find('[[', 1, true) and name or '[[' .. name .. ']]'
			end
		end
	end
	return #links > 0 and table.concat(links, ', ') or nil
end

--- @param args table
--- @return string|nil
local function formatPages(args)
	local pages = args.pages or args.startpage or args.endpage
	if not pages then
		return nil
	end
	if not args.pages and args.endpage then
		pages = pages .. '-' .. args.endpage
	end
	pages = pages:gsub('%f[%d]0+(%d)', '%1'):gsub('%-+', '–'):gsub('%s*–%s*', '–')
	local first, last = pages:match('^(%d+)–(%d+)$')
	if first and first == last then
		pages = first
	end
	return (pages:find('^%d+$') and 'p. ' or 'pp. ') .. pages
end

--- @param args table
--- @return string
function p.render(args)
	local title = args.title or args.text
	if not title then
		return Layout.formatError('The title is missing')
	end
	local issue = p.getIssue(args)
	if not issue then
		return Layout.formatError('The issue is missing or is not a number such as 06-10')
	end

	local pages = formatPages(args)
	local published = fetchPublished(issue)
	local date = args.accessdate or args['access-date']

	local details = { formatAuthors(args) }
	details[#details + 1] = ('<span class="t-cite-web__issue">[[Jump Point Issue %s|Jump Point %s]]%s</span>'):format(
		issue,
		issue,
		pages and ', ' .. pages or ''
	)
	if published then
		details[#details + 1] = Layout.formatDate('Published ' .. published)
	elseif date then
		details[#details + 1] = Layout.formatDate('Retrieved ' .. date)
	end
	return Layout.render({ class = 'jump-point', icon = Rsi.icon, title = title, details = details })
end

--- @param frame table
--- @return string
function p.main(frame)
	return p.render(require('Module:Arguments').getArgs(frame))
end

return p
