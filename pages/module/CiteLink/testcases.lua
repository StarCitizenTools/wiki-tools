require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local citeLink = require('Module:CiteLink')
local suite = ScribuntoUnit:new()

local SITES = {
	{
		hosts = { 'video.example', 'v.example' },
		tracking = { si = true },
		getPageKey = function(url)
			return url.link:match('v=(%w+)') or url.path:match('^/(%w+)$')
		end,
		getCitation = function(url)
			return { template = 'Cite video', params = { { 'url', url.link } }, title = url.host }
		end,
	},
	{
		hosts = { 'news.example' },
		getCitation = function(url)
			return { template = 'Cite news', params = { { 'url', url.link } }, title = url.host }
		end,
	},
}

local function resolve(link, cited)
	return citeLink.resolve(link, cited, SITES)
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
	local ok, result = pcall(citeLink.json, {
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
