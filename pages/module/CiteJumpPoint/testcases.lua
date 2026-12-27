require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local citeJumpPoint = require('Module:CiteJumpPoint')
local bucketLib = require('mw.ext.bucket')
local suite = ScribuntoUnit:new()

--- @param published string|nil  Nil for an issue without a page
local function setPublished(published)
	bucketLib._reset()
	bucketLib._setRows('jump_point_issue', { published and { published = published } })
end

--- The wikitext without its HTML tags.
local function render(args)
	return (citeJumpPoint.render(args):gsub('<[^>]+>', ''):gsub('&nbsp;', ' '))
end

local ISSUE = '[[Jump Point Issue 05-04|Jump Point 05-04]]'

function suite:testAllParts()
	setPublished('2017-04-22')
	self:assertEquals(
		'Banu Defender · [[Jan Urschel]] · ' .. ISSUE .. ', pp. 3–49 · Published 2017-04-22',
		render({ title = 'Banu Defender', author = 'Jan Urschel', issue = '05-04', pages = '3-49' })
	)
	self:assertStringContains('t-cite-web__icon--rsi', citeJumpPoint.render({ title = 'T', issue = '05-04' }), true)
end

function suite:testOldParameters()
	setPublished('2017-04-22')
	self:assertEquals(
		'Cutlass · [[Jim Martin]], [[Patrick Thomas]] · ' .. ISSUE .. ', pp. 3–28 · Published 2017-04-22',
		render({
			title = 'Cutlass',
			author1 = 'Jim Martin',
			author2 = 'Patrick Thomas',
			volume = '5',
			month = '4',
			startpage = '03',
			endpage = '28',
			accessdate = '2022-05-09',
		})
	)
end

function suite:testAuthors()
	self:assertStringContains(
		'T · [[Jim Martin]], [[Patrick Thomas]], [[A|B]] · ',
		render({ title = 'T', author = 'Jim Martin,Patrick Thomas, [[A|B]]', issue = '05-04' }),
		true
	)
end

function suite:testIssueNumbers()
	self:assertEquals('05-04', citeJumpPoint.getIssue({ issue = '5-4' }))
	self:assertEquals('02-01', citeJumpPoint.getIssue({ issue = '02.01' }))
	self:assertEquals('10-07', citeJumpPoint.getIssue({ volume = '10', month = '07' }))
	self:assertEquals('06-10', citeJumpPoint.getIssue({ volume = '06-10', month = 'October 2018' }))
	self:assertEquals(nil, citeJumpPoint.getIssue({ volume = '6', month = 'October' }))
	self:assertEquals(nil, citeJumpPoint.getIssue({ volume = '6' }))
end

function suite:testAsksForTheDateOfTheIssue()
	setPublished(nil)
	render({ title = 'T', volume = '5', month = '4' })
	self:assertDeepEquals({ { 'issue_number', '=', '05-04' } }, bucketLib._chains[1].where)
end

function suite:testPages()
	setPublished('2017-04-22')
	local function pages(args)
		args.title, args.issue = 'T', '05-04'
		return render(args):match('%]%](.-) · Published')
	end
	self:assertEquals(', p. 29', pages({ pages = '29' }))
	self:assertEquals(', p. 29', pages({ startpage = '29', endpage = '29' }))
	self:assertEquals(', p. 29', pages({ startpage = '29' }))
	self:assertEquals(', pp. 3–10', pages({ pages = '3 – 10' }))
	self:assertEquals(', pp. 3, 7–10', pages({ pages = '3, 7-10' }))
	self:assertEquals('', pages({}))
end

function suite:testAccessDateShowsOnlyWithoutAPublicationDate()
	setPublished('2017-04-22')
	local args = { title = 'T', issue = '05-04', accessdate = '2022-05-09' }
	self:assertStringContains('· Published 2017-04-22', render(args), true)
	setPublished(nil)
	self:assertStringContains('· Retrieved 2022-05-09', render(args), true)
	bucketLib._failNext = true
	self:assertStringContains('· Retrieved 2022-05-09', render(args), true)
end

function suite:testErrors()
	self:assertEquals('The title is missing', render({ issue = '05-04' }))
	self:assertStringContains('The issue is missing', render({ title = 'T' }), true)
	self:assertStringContains('class="error"', citeJumpPoint.render({}), true)
end

return suite
