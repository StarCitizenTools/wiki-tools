require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local jpm = require('Module:JumpPointMagazine')

local bucketLib = require('mw.ext.bucket')

local suite = ScribuntoUnit:new()

--- Issue 04-11's arguments as its page passes them.
local HOMEMAKING = {
	image = 'Jump Point Issue 04-11 Cover.jpg',
	title = 'Homemaking',
	total_number = '48',
	number = '04-11',
	year = 'Four',
	published = '2016-11-19',
	pages = '59',
	editor_and_writer = 'David Ladyman',
	correspondents = 'Ben Lesnick',
}

function suite:testReadArgsTreatsBlankAsAbsent()
	local args = jpm.readArgs({ title = '  ', number = ' 04-11 ', layout = '' })
	self:assertEquals(nil, args.title)
	self:assertEquals('04-11', args.number)
	self:assertEquals(nil, args.layout)
	self:assertEquals(nil, args.pages)
end

function suite:testNormaliseDate()
	self:assertEquals('2016-11-19', jpm.normaliseDate('2016-11-19'))
	self:assertEquals('2013-03-09', jpm.normaliseDate('2013-3-9'))
	self:assertEquals(nil, jpm.normaliseDate('November 2016'))
	self:assertEquals(nil, jpm.normaliseDate(nil))
end

function suite:testLongDate()
	self:assertEquals('December 21, 2012', jpm.longDate('2012-12-21'))
	self:assertEquals('March 9, 2013', jpm.longDate('2013-03-09'))
	self:assertEquals(nil, jpm.longDate('2013-13-09'))
	self:assertEquals(nil, jpm.longDate(nil))
end

function suite:testPeopleLinks()
	self:assertEquals('[[David Ladyman]]', jpm.peopleLinks('David Ladyman'))
	self:assertEquals('[[Michael Morlan]], [[Ben Lesnick]]', jpm.peopleLinks('Michael Morlan, Ben Lesnick'))
	self:assertEquals(
		'[[Mark Skelton]], [[Chris Smith]], [[Patrick Thomas]]',
		jpm.peopleLinks('Mark Skelton, Chris Smith and Patrick Thomas')
	)
	self:assertEquals(
		'[[Ben Lesnick|Ben]], [[Andrew Anderson]]',
		jpm.peopleLinks('[[Ben Lesnick|Ben]], Andrew Anderson')
	)
	self:assertEquals(nil, jpm.peopleLinks(' , '))
	self:assertEquals(nil, jpm.peopleLinks(nil))
end

function suite:testRow()
	self:assertDeepEquals({
		title = 'Homemaking',
		issue_number = '04-11',
		total_number = 48,
		publication_year = 'Four',
		published = '2016-11-19',
		pages = 59,
	}, jpm.row(jpm.readArgs(HOMEMAKING)))
end

function suite:testRowLeavesAnUnreadableCountEmpty()
	local row = jpm.row(jpm.readArgs({ title = 'Homemaking', pages = '?', total_number = 'unknown' }))
	self:assertEquals(nil, row.pages)
	self:assertEquals(nil, row.total_number)
end

function suite:testPutWritesOneRow()
	bucketLib._reset()
	jpm.put(jpm.readArgs(HOMEMAKING))
	self:assertEquals(1, #bucketLib._puts)
	self:assertEquals('jump_point_issue', bucketLib._puts[1].bucket)
	self:assertEquals('04-11', bucketLib._puts[1].data.issue_number)
end

function suite:testInfoboxData()
	self:assertDeepEquals({
		title = 'Homemaking',
		subtitle = 'Issue 04-11',
		image = 'Jump Point Issue 04-11 Cover.jpg',
		sections = {
			{
				columns = 2,
				items = {
					{ label = 'Published', content = 'November 19, 2016' },
					{ label = 'Pages', content = '59' },
				},
			},
			{
				label = 'Editorial team',
				columns = 2,
				items = {
					{ label = 'Editor & Writer', content = '[[David Ladyman]]' },
					{ label = 'Correspondents', content = '[[Ben Lesnick]]' },
				},
			},
		},
	}, jpm.infoboxData(jpm.readArgs(HOMEMAKING), 'Jump Point Issue 04-11'))
end

function suite:testInfoboxDataWithoutArguments()
	self:assertDeepEquals(
		{ title = 'Jump Point Issue 04-11', sections = {} },
		jpm.infoboxData(jpm.readArgs({}), 'Jump Point Issue 04-11')
	)
end

function suite:testInfoboxDataShowsAnUnreadableDateAsWritten()
	local data = jpm.infoboxData(jpm.readArgs({ published = 'Winter 2016' }), 'Jump Point Issue 04-11')
	self:assertDeepEquals({ { label = 'Published', content = 'Winter 2016' } }, data.sections[1].items)
end

function suite:testCategories()
	self:assertEquals(
		'[[Category:Jump Point (magazine)]][[Category:Jump Point Year Four]]',
		jpm.categories(jpm.readArgs(HOMEMAKING))
	)
	self:assertEquals('[[Category:Jump Point (magazine)]]', jpm.categories(jpm.readArgs({})))
end

--- The Bucket fields `title`'s manifest declares, as a set.
--- @param title string
--- @return table<string, boolean>
local function manifestFields(title)
	local fields = {}
	for _, def in pairs(mw.loadJsonData(title)) do
		if type(def) == 'table' and def.field then
			fields[def.field] = true
		end
	end
	return fields
end

-- put() writes inside pcall, so a row key the manifest (and so the generated
-- Bucket schema) lacks would fail without any error on the page.
function suite:testRowKeysAreManifestFields()
	local fields = manifestFields('Module:JumpPointMagazine/properties.json')
	local keys = 0
	for key in pairs(jpm.row(jpm.readArgs(HOMEMAKING))) do
		keys = keys + 1
		self:assertTrue(
			fields[key] == true,
			"row key '" .. key .. "' is not a field of Module:JumpPointMagazine/properties.json"
		)
	end
	self:assertTrue(keys > 0)
end

return suite
