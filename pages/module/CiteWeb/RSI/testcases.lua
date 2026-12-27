require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local Link = require('Module:CiteWeb/Link')
local Rsi = require('Module:CiteWeb/RSI')
local suite = ScribuntoUnit:new()

local RSI = 'https://robertsspaceindustries.com/'

--- Runs fn with stand-ins for Apiunto and Scribunto's JSON decoder, which the
--- headless runner does not have. A reply is the decoded table, or the raw
--- body of a response that is not JSON.
local function withReplies(replies, fn)
	local decode = mw.text.jsonDecode
	local asked = {}
	mw.ext.Apiunto = {
		fetch = function(source, endpoint)
			asked[#asked + 1] = source .. ':' .. endpoint
			return type(replies[endpoint]) == 'table' and endpoint or replies[endpoint] or 'Could not retrieve API Data'
		end,
	}
	mw.text.jsonDecode = function(body)
		return type(replies[body]) == 'table' and replies[body] or error('not JSON')
	end
	local ok, result = pcall(fn)
	mw.ext.Apiunto, mw.text.jsonDecode = nil, decode
	if not ok then
		error(result, 0)
	end
	return result, asked
end

local function resolve(link, replies, cited)
	return withReplies(replies or {}, function()
		return Link.resolve(link, cited)
	end)
end

local function param(result, name)
	for _, pair in ipairs(result.params) do
		if pair[1] == name then
			return pair[2]
		end
	end
end

function suite:testCommLinkTakesTheTitleFromTheApi()
	local link = RSI .. 'comm-link/transmission/17495-Anvil-Carrack-Flyable-Now'
	local result, asked = resolve(link, {
		['comm-links/17495'] = { data = { title = 'Anvil Carrack - Flyable Now' } },
	})
	self:assertEquals('StarCitizenWikiAPI:comm-links/17495', asked[1])
	self:assertEquals('Cite RSI', result.template)
	self:assertEquals('Anvil Carrack - Flyable Now', result.title)
	self:assertEquals('Anvil Carrack - Flyable Now', param(result, result.titleParam))
	self:assertEquals(link, param(result, 'url'))
	self:assertTrue(result.exact)
	self:assertEquals('Comm-Link', result.source)
end

function suite:testCommLinkWithoutChannelOrWithLanguage()
	for _, path in ipairs({ 'comm-link//14399-Star-Citizen-Patch-V100', 'en/comm-link/14399-Star-Citizen-Patch-V100' }) do
		local _, asked = resolve(RSI .. path)
		self:assertEquals('StarCitizenWikiAPI:comm-links/14399', asked[1])
	end
end

function suite:testStoreSuffixIsDroppedFromTheTitle()
	local result = resolve(RSI .. 'comm-link/transmission/21332-Aegis-Sabre-Raven-EX', {
		['comm-links/21332'] = { data = { title = 'Aegis Sabre Raven EX | Star Citizen' } },
	})
	self:assertEquals('Aegis Sabre Raven EX', result.title)
end

function suite:testGalactapedia()
	local result, asked = resolve(RSI .. 'galactapedia/article/0j46NP5eB3-p5-g-gladius', {
		['galactapedia/0j46NP5eB3'] = { data = { title = 'P5G Gladius' } },
	})
	self:assertEquals('StarCitizenWikiAPI:galactapedia/0j46NP5eB3', asked[1])
	self:assertEquals('P5G Gladius', result.title)
	self:assertTrue(result.exact)
end

function suite:testFailedLookupGuessesFromTheLink()
	local link = RSI .. 'comm-link/transmission/17495-Anvil-Carrack-Flyable-Now'
	for _, reply in ipairs({ 'Could not retrieve API Data', '', { message = 'Not found' }, { data = { title = '' } } }) do
		local result = resolve(link, { ['comm-links/17495'] = reply })
		self:assertTrue(result.ok)
		self:assertFalse(result.exact)
		self:assertEquals('Anvil Carrack Flyable Now', result.title)
	end
end

function suite:testMissingApiuntoGuessesFromTheLink()
	mw.ext.Apiunto = nil
	local result = Link.resolve(RSI .. 'galactapedia/article/RAdk7jx5Kv-aegis-dynamics')
	self:assertFalse(result.exact)
	self:assertEquals('Aegis Dynamics', result.title)
end

function suite:testOtherSectionsGuessWithoutAsking()
	for path, expected in pairs({
		['spectrum/community/SC/forum/1/thread/idris-update/123'] = { 'Spectrum', 'Idris update' },
		['en/pledge/ships/tumbril-ranger/Ranger-TR'] = { 'Pledge Store', 'Ranger TR' },
		['media/8srns703rujzbr/source/Hammerhead.pdf'] = { 'robertsspaceindustries.com', 'Hammerhead' },
		['starmap?location=STANTON.PLANETS.STANTONIII'] = { 'Starmap', '' },
		['spectrum/community/SC'] = { 'Spectrum', '' },
		[''] = { 'robertsspaceindustries.com', '' },
	}) do
		local result, asked = resolve(RSI .. path)
		self:assertEquals(0, #asked)
		self:assertEquals(expected[1], result.source)
		self:assertEquals(expected[2], result.title)
		self:assertFalse(result.exact)
	end
end

function suite:testBrokenEncodingLeavesTheTitleEmpty()
	for _, slug in ipairs({ 'caf%E9', 'writer%E2%80' }) do
		local result = resolve(RSI .. 'spectrum/community/SC/forum/1/thread/' .. slug)
		self:assertTrue(result.ok)
		self:assertEquals('', result.title)
	end
end

function suite:testKnowledgeBase()
	local result = resolve('https://support.robertsspaceindustries.com/hc/en-us/articles/360000668108-Flight-Guide')
	self:assertEquals('Knowledge Base', result.source)
	self:assertEquals('Flight Guide', result.title)
end

function suite:testIssueCouncilHasItsOwnHost()
	local link = 'https://issue-council.robertsspaceindustries.com/projects/STAR-CITIZEN/issues/STARC-7253'
	self:assertEquals('Issue Council', resolve(link).source)
end

function suite:testGuessedNames()
	for slug, expected in pairs({
		['church-of-the-journey'] = 'Church of the Journey',
		['the-war-of-hades-iv'] = 'The War of Hades IV',
		['r%C3%A9gn'] = 'Régn',
		['xi%27an-calendar'] = "Xi'an Calendar",
		['ignis-pyro-5a'] = 'Ignis Pyro 5a',
	}) do
		self:assertEquals(expected, Link.describe(RSI .. 'galactapedia/article/RAdk7jx5Kv-' .. slug).title)
	end
end

function suite:testGuessedTitleKeepsAVersionNumber()
	self:assertEquals('Alpha 3.18', Link.describe(RSI .. 'en/patch-notes/alpha-3.18').title)
end

function suite:testLanguageIsNotATitle()
	self:assertEquals(nil, Link.describe(RSI .. 'en/').title)
end

function suite:testDescribeAsksNothing()
	local page, asked = withReplies({}, function()
		return Link.describe(RSI .. 'galactapedia/article/RAdk7jx5Kv-aegis-dynamics')
	end)
	self:assertEquals(0, #asked)
	self:assertEquals('Galactapedia', page.label)
	self:assertEquals('Aegis Dynamics', page.title)
	self:assertEquals('RSI', page.icon.label)
end

function suite:testTrackingParametersAreRemoved()
	local result = resolve(RSI .. 'pledge/extras?product_id=65&utm_source=x&referral=STAR-AAAA-BBBB#top')
	self:assertEquals(RSI .. 'pledge/extras?product_id=65#top', param(result, 'url'))
	result = resolve(RSI .. 'enlist?referral=STAR-AAAA-BBBB')
	self:assertEquals(RSI .. 'enlist', param(result, 'url'))
end

function suite:testOtherSitesAreCitedWithoutATitle()
	for _, link in ipairs({
		'https://example.org/comm-link/x/17143-A',
		'https://notrobertsspaceindustries.com/comm-link/x/17143-A',
		'https://robertsspaceindustries.com.example.org/comm-link/x/17143-A',
	}) do
		local result, asked = resolve(link)
		self:assertEquals('Cite web', result.template)
		self:assertEquals('', result.title)
		self:assertFalse(result.exact)
		self:assertEquals(0, #asked)
	end
end

function suite:testLinksToTheSamePage()
	local carrack = RSI .. 'comm-link/transmission/17495-Anvil-Carrack-Flyable-Now'
	for _, links in ipairs({
		{ carrack, 'http://www.robertsspaceindustries.com/en/comm-link//17495-Other-Words?utm_source=x#top' },
		{ carrack, RSI .. 'comm-link/transmission/17495' },
		{ RSI .. 'galactapedia/article/RAdk7jx5Kv-aegis-dynamics', RSI .. 'galactapedia/article/RAdk7jx5Kv' },
		{ RSI .. 'en/pledge/ships/aegis-sabre/Sabre', RSI .. 'pledge/ships/aegis-sabre/Sabre/?referral=STAR-1' },
	}) do
		self:assertEquals(1, Link.resolve(links[1], { links[2] }).cited, links[2])
	end
end

function suite:testLinksToDifferentPages()
	for _, links in ipairs({
		{ RSI .. 'comm-link/transmission/17495-A', RSI .. 'comm-link/transmission/17496-A' },
		{ RSI .. 'galactapedia/article/RAdk7jx5Kv', RSI .. 'galactapedia/article/radk7jx5kv' },
		{ RSI .. 'spectrum/community/SC/forum/3/thread/hunt', RSI .. 'spectrum/community/SC/forum/3/thread/hunt/123' },
		{ RSI .. 'starmap?location=STANTON', RSI .. 'starmap?location=PYRO' },
	}) do
		self:assertEquals(nil, resolve(links[1], {}, { links[2] }).cited, links[2])
	end
end

local function linkOf(url)
	return Rsi.render({ url = url, text = 'T' }):match('%[(https?:%S+) T%]')
end

function suite:testDomainIsAddedWhenItIsMissing()
	for _, url in ipairs({
		'comm-link//17711-A',
		'/comm-link//17711-A',
		'https://robertsspaceindustries.com/comm-link//17711-A',
		'/https://robertsspaceindustries.com/comm-link//17711-A',
		'robertsspaceindustries.com/comm-link//17711-A',
	}) do
		self:assertEquals('https://robertsspaceindustries.com/comm-link//17711-A', linkOf(url))
	end
end

function suite:testOtherHostsAreKept()
	for _, url in ipairs({ 'https://example.org/a', 'https://support.robertsspaceindustries.com/hc/en-us/articles/1-A' }) do
		self:assertEquals(url, linkOf(url))
	end
end

function suite:testLinkCanBeTheFirstParameter()
	self:assertStringContains(
		'[https://robertsspaceindustries.com/pledge/Ranger-TR Ranger TR]',
		Rsi.render({ 'pledge/Ranger-TR' }),
		true
	)
end

function suite:testTextAfterTheLinkIsIgnored()
	self:assertEquals('https://robertsspaceindustries.com/starmap', linkOf('starmap Ark Starmap'))
end

function suite:testTextWinsOverTitle()
	self:assertStringContains(' For readers]', Rsi.render({ 'starmap', text = 'For readers', title = 'Other' }), true)
end

function suite:testMissingLink()
	self:assertStringContains('The link is missing', Rsi.render({}), true)
end

return suite
