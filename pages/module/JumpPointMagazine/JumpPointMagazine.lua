require('strict')

--- @module JumpPointMagazine
--- Renders a Jump Point issue page's infobox and categories for
--- {{JumpPointMagazine}}, stores the issue in the `jump_point_issue` Bucket
--- table, and lists those rows as the per-volume tables on Jump Point (magazine).

local infobox = require('Module:InfoboxLua')

local p = {}

local BUCKET = 'jump_point_issue'
local TEXT_PARAMS = {
	'image',
	'title',
	'number',
	'total_number',
	'year',
	'published',
	'pages',
	'editor_and_writer',
	'copy_editor',
	'layout',
	'correspondents',
}
local MONTHS = {
	'January',
	'February',
	'March',
	'April',
	'May',
	'June',
	'July',
	'August',
	'September',
	'October',
	'November',
	'December',
}

--- @class JumpPointArgs
--- @field image string|nil
--- @field title string|nil
--- @field number string|nil  volume-issue, zero-padded (`04-11`)
--- @field total_number string|nil
--- @field year string|nil  the volume as a word (`Four`)
--- @field published string|nil
--- @field pages string|nil
--- @field editor_and_writer string|nil
--- @field copy_editor string|nil
--- @field layout string|nil
--- @field correspondents string|nil

--- @class JumpPointRow
--- @field title string|nil
--- @field issue_number string|nil
--- @field total_number number|nil
--- @field publication_year string|nil
--- @field published string|nil  ISO YYYY-MM-DD
--- @field pages number|nil

--- @param value any
--- @return string|nil
local function clean(value)
	if type(value) ~= 'string' then
		return nil
	end
	local trimmed = mw.text.trim(value)
	if trimmed == '' then
		return nil
	end
	return trimmed
end

--- Normalises the template arguments. A blank value counts as absent.
--- @param raw table
--- @return JumpPointArgs
function p.readArgs(raw)
	local args = {}
	for _, name in ipairs(TEXT_PARAMS) do
		args[name] = clean(raw[name])
	end
	return args
end

--- The first year-month-day date in a value, zero-padded to YYYY-MM-DD.
--- @param value string|nil
--- @return string|nil
function p.normaliseDate(value)
	if value == nil then
		return nil
	end
	local year, month, day = value:match('(%d%d%d%d)%-(%d%d?)%-(%d%d?)')
	if year == nil then
		return nil
	end
	return string.format('%s-%02d-%02d', year, tonumber(month), tonumber(day))
end

--- An ISO date as the infobox shows it (`December 21, 2012`).
--- @param iso string|nil
--- @return string|nil
function p.longDate(iso)
	if iso == nil then
		return nil
	end
	local year, month, day = iso:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
	local name = month and MONTHS[tonumber(month)]
	if name == nil then
		return nil
	end
	return string.format('%s %d, %s', name, tonumber(day), year)
end

--- A list of people as links. Names are separated by commas or `and`; a name
--- already written as a link stays as written.
--- @param value string|nil
--- @return string|nil
function p.peopleLinks(value)
	if value == nil then
		return nil
	end
	local links = {}
	for _, name in ipairs(mw.text.split((value:gsub('%s+and%s+', ',')), ',', true)) do
		name = mw.text.trim(name)
		if name ~= '' then
			links[#links + 1] = name:find('[[', 1, true) and name or ('[[' .. name .. ']]')
		end
	end
	if #links == 0 then
		return nil
	end
	return table.concat(links, ', ')
end

--- The stored row for an issue.
--- @param args JumpPointArgs
--- @return JumpPointRow
function p.row(args)
	return {
		title = args.title,
		issue_number = args.number,
		total_number = tonumber(args.total_number),
		publication_year = args.year,
		published = p.normaliseDate(args.published),
		pages = tonumber(args.pages),
	}
end

--- Stores the page's row. Main namespace only: an issue infobox on a /doc or a
--- sandbox is not an issue anyone lists, and its row would outlive the test page.
--- @param args JumpPointArgs
function p.put(args)
	if mw.title.getCurrentTitle().namespace ~= 0 then
		return
	end
	pcall(function()
		mw.ext.bucket(BUCKET).put(p.row(args))
	end)
end

--- A two-column section of the fields that have a value; nil when none has.
--- @param label string|nil
--- @param fields table[]  { label, content } pairs, content nil when empty
--- @return table|nil  a Module:InfoboxLua section
local function section(label, fields)
	local items = {}
	for _, field in ipairs(fields) do
		if field[2] ~= nil then
			items[#items + 1] = { label = field[1], content = field[2] }
		end
	end
	if #items == 0 then
		return nil
	end
	return { label = label, columns = 2, items = items }
end

--- The InfoboxLua data for {{JumpPointMagazine}}. Empty fields are omitted. A
--- date the module cannot read is shown as written.
--- @param args JumpPointArgs
--- @param pageText string  the current page's title, without namespace
--- @return table  Module:InfoboxLua's `data` (see its README)
function p.infoboxData(args, pageText)
	local sections = {}
	sections[#sections + 1] = section(nil, {
		{ 'Published', p.longDate(p.normaliseDate(args.published)) or args.published },
		{ 'Pages', args.pages },
	})
	sections[#sections + 1] = section('Editorial team', {
		{ 'Editor & Writer', p.peopleLinks(args.editor_and_writer) },
		{ 'Copy Editor', p.peopleLinks(args.copy_editor) },
		{ 'Layout', p.peopleLinks(args.layout) },
		{ 'Correspondents', p.peopleLinks(args.correspondents) },
	})
	return {
		title = args.title or pageText,
		subtitle = args.number and ('Issue ' .. args.number),
		image = args.image,
		sections = sections,
	}
end

--- The category wikitext {{JumpPointMagazine}} places on the page.
--- @param args JumpPointArgs
--- @return string
function p.categories(args)
	local categories = '[[Category:Jump Point (magazine)]]'
	if args.year then
		categories = categories .. '[[Category:Jump Point Year ' .. args.year .. ']]'
	end
	return categories
end

--- {{JumpPointMagazine}}'s entry point: stores the issue's row and renders the
--- infobox and categories.
--- @param frame frame
--- @return string
function p.main(frame)
	local args = p.readArgs(frame:getParent().args)
	p.put(args)
	return infobox.render(p.infoboxData(args, mw.title.getCurrentTitle().text)) .. p.categories(args)
end

--- Entry point for the per-volume tables on Jump Point (magazine): Module:DataGrid/Static
--- rooted on this module's bucket. Issue pages hold no Entity row, so a query
--- left to root on `entity` returns nothing at all, with no error and no
--- empty-table message.
--- @param frame frame
--- @return string
function p.table(frame)
	-- Required here, not at the top: every issue page renders this module for its
	-- infobox alone, and the table modules load Module:DataGrid, Module:BucketQuery
	-- and the AG Grid helpers behind them.
	return require('Module:DataGrid/Static').main(frame, { primary = BUCKET })
end

return p
