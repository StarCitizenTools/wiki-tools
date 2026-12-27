require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local Link = require('Module:CiteWeb/Link')
local suite = ScribuntoUnit:new()

local SITES = {
	{
		hosts = { 'video.example', 'v.example' },
		tracking = { si = true },
		getPageKey = function(url)
			return url.link:match('v=(%w+)') or url.path:match('^/(%w+)$')
		end,
		template = { name = 'Cite video', title = 'name', author = 'by', date = 'seen' },
		fetchPage = function(url)
			return url.path == '/watch' and { title = ' Looked up ', author = 'Someone' } or { title = ' ', author = 5 }
		end,
	},
	{
		hosts = { 'news.example' },
		icon = { file = 'News.svg', label = 'News' },
		describe = function(url)
			return { label = 'Article', title = url.segments[1] or '', time = url.link:match('t=(%d+)') }
		end,
		fetchPage = function()
			return { author = 'Reporter' }
		end,
		template = { name = 'Cite news', title = 'title', date = 'date' },
	},
}

local function resolve(link, cited)
	return Link.resolve(link, cited, SITES)
end

local function cleaned(link)
	return resolve(link).params[1][2]
end

function suite:testEachLinkGoesToItsSite()
	self:assertEquals('Cite video', resolve('https://video.example/watch?v=1').template)
	self:assertEquals('Cite video', resolve('https://v.example/1').template)
	self:assertEquals('Cite news', resolve('https://WWW.News.example:443/a').template)
	self:assertTrue(resolve('https://news.example').ok)
end

function suite:testOtherSitesAreUnsupported()
	for _, link in ipairs({ 'https://example.org/', 'https://notnews.example/', 'https://news.example.org/' }) do
		local result = resolve(link)
		self:assertFalse(result.ok)
		self:assertEquals('unsupported', result.reason)
		self:assertDeepEquals({ 'video.example', 'news.example' }, result.sites)
	end
end

function suite:testDefaultTemplateCitesOtherSites()
	local template = { name = 'Cite web', title = 'title', date = 'date' }
	local result = Link.resolve('https://www.example.org/a', nil, SITES, template)
	self:assertTrue(result.ok)
	self:assertEquals('Cite web', result.template)
	self:assertEquals('', result.title)
	self:assertEquals('example.org', result.source)
	self:assertEquals('Cite news', Link.resolve('https://news.example/a', nil, SITES, template).template)
	self:assertEquals('invalid', Link.resolve('hello', nil, SITES, template).reason)
end

function suite:testCitation()
	local result = resolve('https://video.example/watch?v=1')
	self:assertDeepEquals({
		{ 'url', 'https://video.example/watch?v=1' },
		{ 'name', 'Looked up' },
		{ 'by', 'Someone' },
		{ 'seen', os.date('!%Y-%m-%d') },
	}, result.params)
	self:assertEquals('name', result.titleParam)
	self:assertTrue(result.exact)

	result = resolve('https://v.example/1')
	self:assertFalse(result.exact)
	self:assertEquals(3, #result.params)

	result = resolve('https://news.example/a')
	self:assertEquals('a', result.title)
	self:assertFalse(result.exact)
	self:assertEquals('Article', result.source)
	-- Its template takes no author.
	self:assertEquals(3, #result.params)
end

function suite:testDescribe()
	self:assertDeepEquals({
		link = 'https://news.example/a',
		short = 'news.example/a',
		domain = 'news.example',
		icon = { file = 'News.svg', label = 'News' },
		label = 'Article',
		title = 'a',
	}, Link.describe('https://news.example/a?utm_source=x', SITES))
	self:assertEquals(nil, Link.describe('https://news.example/', SITES).title)
	self:assertEquals('5', Link.describe('https://news.example/a?t=5', SITES).time)
	self:assertDeepEquals(
		{ link = 'https://www.example.org/a/', short = 'example.org/a', domain = 'example.org' },
		Link.describe('https://www.example.org/a/', SITES)
	)
	self:assertEquals(nil, Link.describe('hello', SITES))
end

function suite:testLongLinksAreShortened()
	-- The runner counts bytes, so the exact length differs from the wiki.
	local short = Link.describe('https://example.org/' .. ('a'):rep(80), SITES).short
	self:assertStringContains('^example%.org/a+…$', short)
	self:assertEquals(
		'example.org/' .. ('a'):rep(44),
		Link.describe('https://example.org/' .. ('a'):rep(44), SITES).short
	)
end

function suite:testInvalidLinks()
	for _, link in ipairs({ '', 'hello', 'javascript://x', 'https://', 'https://a@news.example/' }) do
		self:assertEquals('invalid', resolve(link).reason)
	end
	self:assertEquals('invalid', resolve(nil).reason)
end

function suite:testLinksAreCleaned()
	self:assertEquals('https://news.example/a', cleaned(' news.example/a '))
	self:assertEquals('https://news.example/A', cleaned('HTTPS://news.example/A'))
	self:assertEquals('https://news.example/a?b=1#top', cleaned('https://news.example/a?b=1&utm_source=x&fbclid=y#top'))
	self:assertEquals('https://news.example/a?si=1', cleaned('https://news.example/a?si=1'))
	self:assertEquals('https://v.example/1', cleaned('https://v.example/1?si=1'))
	self:assertEquals('https://news.example/a?b=1&c=2', cleaned('https://news.example/a?b=1&amp;utm_source=x&amp;c=2'))
end

function suite:testLinkCannotBreakOutOfTheTemplate()
	self:assertEquals(
		'https://news.example/a%7Ctext=x%7D%7D%5B%5Bb%5D%5D%20%3Ci%3E%27%27',
		cleaned("https://news.example/a|text=x}}[[b]] <i>''")
	)
end

function suite:testPageThatIsAlreadyCited()
	local cited =
		{ 'not a link', 'http://www.news.example/a/?c=2&b=1', 'https://v.example/7', 'https://other.example/x' }
	self:assertEquals(2, resolve('https://news.example/a?b=1&c=2&utm_source=x', cited).cited)
	self:assertEquals(3, resolve('https://video.example/watch?v=7', cited).cited)
	self:assertEquals(4, resolve('https://other.example/x', cited).cited)
	self:assertEquals(nil, resolve('https://news.example/a?b=1', cited).cited)
	self:assertEquals(nil, resolve('https://news.example/7', cited).cited)
end

function suite:testJsonDecodesTheGadgetsArguments()
	local encode = mw.text.jsonEncode
	mw.text.jsonEncode = function(value)
		return value
	end
	local ok, result = pcall(Link.json, {
		args = {
			'https%3A%2F%2Fother.example%2F%3Fa%3D1%2B2',
			'https%3A%2F%2Fa.example',
			'other.example%2F%3Fa%3D1%2B2',
		},
	})
	mw.text.jsonEncode = encode
	self:assertTrue(ok)
	self:assertEquals(2, result.cited)
end

return suite
