require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local Link = require('Module:CiteWeb/Link')
local suite = ScribuntoUnit:new()

local WATCH = 'https://www.youtube.com/watch?v=n1Fjctpk2qU'

--- Runs fn with stand-ins for Apiunto and Scribunto's JSON decoder.
local function resolve(link, reply)
	local decode = mw.text.jsonDecode
	local asked = {}
	mw.ext.Apiunto = {
		fetch = function(source, endpoint, query)
			asked[#asked + 1] = { source, endpoint, query.id }
			return 'body'
		end,
	}
	mw.text.jsonDecode = function()
		return reply or error('not JSON')
	end
	local ok, result = pcall(Link.resolve, link)
	mw.ext.Apiunto, mw.text.jsonDecode = nil, decode
	if not ok then
		error(result, 0)
	end
	return result, asked
end

function suite:testVideoTakesTheTitleChannelAndDateFromYouTube()
	local result, asked = resolve('https://youtu.be/n1Fjctpk2qU?si=abc&t=395', {
		items = {
			{
				snippet = {
					title = 'Finding the North Star | Fall 2022',
					channelTitle = 'Star Citizen',
					publishedAt = '2022-11-03T19:00:12Z',
				},
			},
		},
	})
	self:assertDeepEquals({ { 'YouTube', 'videos', 'n1Fjctpk2qU' } }, asked)
	self:assertEquals('Cite web', result.template)
	self:assertDeepEquals({
		{ 'url', WATCH .. '&t=395s' },
		{ 'title', 'Finding the North Star | Fall 2022' },
		{ 'author', 'Star Citizen' },
		{ 'date', '2022-11-03' },
		{ 'accessdate', os.date('!%Y-%m-%d') },
	}, result.params)
	self:assertTrue(result.exact)
	self:assertEquals('YouTube', result.source)
end

function suite:testFailedLookupLeavesTheTitleEmpty()
	for _, reply in ipairs({ false, { items = {} } }) do
		local result = resolve(WATCH, reply)
		self:assertTrue(result.ok)
		self:assertFalse(result.exact)
		self:assertEquals('', result.title)
		self:assertEquals(3, #result.params)
	end
end

function suite:testEachKindOfVideoLinkIsFound()
	for _, link in ipairs({
		'https://youtu.be/n1Fjctpk2qU',
		'https://m.youtube.com/watch?app=desktop&v=n1Fjctpk2qU&list=PL1',
		'https://www.youtube.com/live/n1Fjctpk2qU?feature=shared',
		'https://youtube.com/shorts/n1Fjctpk2qU',
		'https://www.youtube.com/embed/n1Fjctpk2qU',
	}) do
		local _, asked = resolve(link)
		self:assertDeepEquals({ { 'YouTube', 'videos', 'n1Fjctpk2qU' } }, asked)
		self:assertEquals(1, Link.resolve(link, { WATCH }).cited, link)
	end
end

function suite:testVideoLinksGetOneForm()
	for link, expected in pairs({
		['http://youtu.be/n1Fjctpk2qU?si=abc'] = WATCH,
		['https://m.youtube.com/watch?app=desktop&v=n1Fjctpk2qU&list=PL1&index=4'] = WATCH,
		['https://www.youtube.com/live/n1Fjctpk2qU?t=1h2m3s'] = WATCH .. '&t=3723s',
		['https://www.youtube.com/watch?v=n1Fjctpk2qU#t=45'] = WATCH .. '&t=45s',
		['https://youtu.be/n1Fjctpk2qU?t=0'] = WATCH,
		['https://youtu.be/n1Fjctpk2qU&t=45'] = WATCH .. '&t=45s',
		['https://www.youtube.com/watch?v=n1Fjctpk2qU&lc=Ugx-1&t=5'] = WATCH .. '&lc=Ugx-1&t=5s',
		['https://www.youtube.com/playlist?list=PL1&si=abc'] = 'https://www.youtube.com/playlist?list=PL1',
		['https://www.youtube.com/@RobertsSpaceInd'] = 'https://www.youtube.com/@RobertsSpaceInd',
		['https://www.youtube.com/watch?v=n1Fjctpk2qU&amp;t=395'] = WATCH .. '&t=395s',
		['https://www.youtube.com/embed/videoseries?list=PL1'] = 'https://www.youtube.com/embed/videoseries?list=PL1',
		['https://www.youtube.com/embed/live_stream?channel=UC1'] = 'https://www.youtube.com/embed/live_stream?channel=UC1',
		['https://www.youtube.com/redirect?q=https%3A%2F%2Fexample.org&v=n1Fjctpk2qU'] = 'https://www.youtube.com/redirect?q=https%3A%2F%2Fexample.org&v=n1Fjctpk2qU',
	}) do
		self:assertEquals(expected, Link.describe(link).link, link)
	end
end

function suite:testOtherPagesAreNotLookedUp()
	for _, link in ipairs({
		'https://www.youtube.com/@RobertsSpaceInd',
		'https://www.youtube.com/',
		'https://youtu.be/',
	}) do
		local result, asked = resolve(link)
		self:assertEquals(0, #asked)
		self:assertEquals('YouTube', result.source)
	end
end

function suite:testStartTime()
	for start, expected in pairs({
		['?t=395'] = '6:35',
		['?t=76s'] = '1:16',
		['?t=12m28s'] = '12:28',
		['?t=1h2m3s'] = '1:02:03',
		['?t=3771'] = '1:02:51',
		['#t=45'] = '0:45',
		['?start=60'] = '1:00',
	}) do
		self:assertEquals(expected, Link.describe('https://youtu.be/n1Fjctpk2qU' .. start).time, start)
	end
	for _, start in ipairs({ '', '?t=0', '?t=x', '?list=1' }) do
		self:assertEquals(nil, Link.describe('https://youtu.be/n1Fjctpk2qU' .. start).time, start)
	end
end

function suite:testAnotherStartTimeIsAnotherCitation()
	self:assertEquals(1, Link.resolve(WATCH .. '&t=1m', { 'https://youtu.be/n1Fjctpk2qU?t=60' }).cited)
	local function isCited(link, cited)
		return Link.resolve(link, { cited }).cited ~= nil
	end
	self:assertFalse(isCited(WATCH .. '&t=60', WATCH))
	self:assertFalse(isCited(WATCH, WATCH:gsub('n1F', 'N1F')))
end

return suite
