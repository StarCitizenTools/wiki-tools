require('strict')

local JPM = {}

local Date = require('Module:Date')._Date
local Infobox = require('Module:InfoboxNeue')
local config = mw.loadJsonData('Module:JumpPointMagazine/config.json')

--- Does string start with x
-- @param str string
-- @param prefix string
-- @return boolean
local function startsWith(str, prefix)
	return string.sub(str, 1, string.len(prefix)) == prefix
end

--- Does string end with x
-- @param str string
-- @param suffix string
-- @return boolean
local function endsWith(str, suffix)
	return string.sub(str, -string.len(suffix)) == suffix
end

-- @param str string
local function trim(str)
	return (str:gsub('^%s*(.-)%s*$', '%1'))
end

--- Split a string with seperator
-- @param str string Input
-- @param sep string Seperator
local function split(str, sep)
	local matches = {}
	for str in string.gmatch(str, '([^' .. sep .. ']+)') do
		table.insert(matches, string.gsub(str, '%b()', '') or '')
	end
	return matches
end

-- @param categories table Plain text categories in array
local function convertCategories(categories)
	local mapped = {}
	for _, category in pairs(categories) do
		if category ~= nil then
			if string.sub(category, 1, 2) ~= '[[' then
				category = string.format('[[Category:%s]]', category)
			end

			table.insert(mapped, category)
		end
	end
	return table.concat(mapped)
end

local BUCKET = 'jump_point_issue'

--- Bucket's callable library, resolved at call time rather than captured at
--- load: requiring it hands back a non-callable copy on the wiki, and a bare
--- `bucket` global fails the undeclared-global scan.
local function bucketLib()
	return mw.ext.bucket
end

--- The Bucket row for one issue. Pure, and fed the values `main` has already
--- normalised, so the stored row and the rendered infobox cannot disagree about
--- a date or a page count. A number that did not parse stores as nil rather than
--- zero, so an unknown count reads as an empty cell instead of a real 0.
-- @param values table the module's normalised value table
-- @return table row
function JPM.buildRow(values)
	return {
		title = values['title'],
		issue_number = values['number'],
		total_number = tonumber(values['total_number']),
		publication_year = values['year'],
		published = values['published'],
		pages = tonumber(values['pages']),
	}
end

--- Stores the row for the current page. Main namespace only, matching
--- Module:Maintenance: an issue infobox on a /doc or a sandbox is not an issue
--- anyone lists, and its row would outlive the test page. Wrapped in pcall so a
--- Bucket failure never takes the infobox down with it.
-- @param row table
-- @return boolean stored
local function put(row)
	if mw.title.getCurrentTitle().namespace ~= 0 then
		return false
	end
	return (pcall(function()
		bucketLib()(BUCKET).put(row)
	end))
end

-- @param frame table https://www.mediawiki.org/wiki/Extension:Scribunto/Lua_reference_manual#Frame_object
function JPM.main(frame)
	local args = frame:getParent().args
	local infobox = Infobox:new({ placeholderImage = config['placeholder_image'] })

	--- The idea of this mega table is to get all data, then set it in the infobox, better organization.
	local mega = {
		['image'] = nil,
		['title'] = nil,
		['total_number'] = nil,
		['number'] = nil,
		['#number'] = nil,
		['year'] = nil,
		['published'] = nil,
		['#published'] = nil,
		['pages'] = {},
		['editor_and_writer'] = nil,
		['#editor_and_writer'] = nil,
		['copy_editor'] = nil,
		['#copy_editor'] = '',
		['layout'] = nil,
		['#layout'] = '',
		['correspondents'] = nil,
		['#correspondents'] = '',
		['categories'] = {},
	}

	table.insert(mega['categories'], 'Jump Point (magazine)') -- Default category for JP magazines

	mega['image'] = args['image']
	mega['title'] = args['title']
	mega['total_number'] = args['total_number']
	mega['number'] = args['number']
	if mega['title'] == nil and mega['number'] == nil then
		return infobox:renderInfobox(infobox:renderMessage({
			title = 'ERROR',
			desc = 'Invalid or missing parameters.',
		}))
	end

	mega['#number'] = mega['number']
	--- Add 'Issue ' to start of `#number`
	if startsWith(mega['#number'], 'Issue ') == false then
		mega['#number'] = 'Issue ' .. mega['#number']
	end

	mega['year'] = args['year']
	if mega['year'] ~= nil then
		table.insert(mega['categories'], 'Jump Point Year ' .. mega['year'])
	end

	mega['published'] = args['published']
	if mega['published'] ~= nil then
		mega['published'] = Date(mega['published']):text('ymd')
		mega['#published'] = Date(mega['published']):text('mdy')
	end

	mega['pages'] = args['pages']
	if mega['pages'] ~= nil and tonumber(mega['pages']) then
		mega['pages'] = tonumber(mega['pages'])
		mega['#pages'] = tostring(mega['pages'])
	else
		mega['#pages'] = '?'
	end

	mega['editor_and_writer'] = args['editor_and_writer']
	if
		mega['editor_and_writer'] ~= nil
		and startsWith(mega['editor_and_writer'], '[[') == false
		and endsWith(mega['editor_and_writer'], ']]') == false
	then
		mega['#editor_and_writer'] = '[[' .. mega['editor_and_writer'] .. ']]'
	end

	mega['copy_editor'] = args['copy_editor']
	if
		mega['copy_editor'] ~= nil
		and startsWith(mega['copy_editor'], '[[') == false
		and endsWith(mega['copy_editor'], ']]') == false
	then
		local list = split(mega['copy_editor'], ',')
		for i, v in ipairs(list) do
			mega['#copy_editor'] = mega['#copy_editor'] .. '[[' .. trim(v) .. ']]'
			if i < #list then
				mega['#copy_editor'] = mega['#copy_editor'] .. ', '
			end
		end
	end

	mega['layout'] = args['layout']
	if
		mega['layout'] ~= nil
		and startsWith(mega['layout'], '[[') == false
		and endsWith(mega['layout'], ']]') == false
	then
		local list = split(mega['layout'], ',')
		for i, v in ipairs(list) do
			mega['#layout'] = mega['#layout'] .. '[[' .. trim(v) .. ']]'
			if i < #list then
				mega['#layout'] = mega['#layout'] .. ', '
			end
		end
	end

	mega['correspondents'] = args['correspondents']
	if
		mega['correspondents'] ~= nil
		and startsWith(mega['correspondents'], '[[') == false
		and endsWith(mega['correspondents'], ']]') == false
	then
		local list = split(mega['correspondents'], ',')
		for i, v in ipairs(list) do
			mega['#correspondents'] = mega['#correspondents'] .. '[[' .. trim(v) .. ']]'
			if i < #list then
				mega['#correspondents'] = mega['#correspondents'] .. ', '
			end
		end
	end

	infobox:renderImage(mega['image'])
	infobox:renderHeader({
		title = mega['title'],
		subtitle = mega['#number'],
	})
	infobox:renderSection({
		content = {
			infobox:renderItem({
				label = 'Published',
				data = mega['#published'],
			}),
			infobox:renderItem({
				label = 'Pages',
				data = mega['#pages'],
			}),
		},
		col = 2,
	})
	infobox:renderSection({
		title = 'Editorial team',
		content = {
			infobox:renderItem({
				label = 'Editor & Writer',
				data = mega['#editor_and_writer'],
			}),
			infobox:renderItem({
				label = 'Copy Editor',
				data = mega['#copy_editor'],
			}),
			infobox:renderItem({
				label = 'Layout',
				data = mega['#layout'],
			}),
			infobox:renderItem({
				label = 'Correspondents',
				data = mega['#correspondents'],
			}),
		},
		col = 2,
	})

	put(JPM.buildRow(mega))

	return tostring(infobox:renderInfobox(nil, mega['title'])) .. convertCategories(mega['categories'])
end

--- Entry point for the per-volume tables on Jump Point (magazine). Takes
--- Module:DataGrid/Static's own arguments, with the base table overridden:
--- issue pages hold no Entity row, so a query left to root on `entity` returns
--- nothing at all, with no error and no empty-table message.
---
--- Required here rather than at module load: every issue page renders this
--- module for its infobox alone, and the table modules pull in Module:DataGrid,
--- Module:BucketQuery and the AG Grid helpers behind them.
-- @param frame table https://www.mediawiki.org/wiki/Extension:Scribunto/Lua_reference_manual#Frame_object
-- @return string
function JPM.table(frame)
	return require('Module:DataGrid/Static').main(frame, { primary = BUCKET })
end

return JPM
