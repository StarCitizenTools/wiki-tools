require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local citeRsi = require('Module:Cite RSI')
local suite = ScribuntoUnit:new()

local function linkOf(url)
	return citeRsi.render({ url = url, text = 'T' }):match('%[(https?:%S+) T%]')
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
	for _, url in ipairs({ 'https://youtu.be/a', 'https://support.robertsspaceindustries.com/hc/en-us/articles/1-A' }) do
		self:assertEquals(url, linkOf(url))
	end
end

function suite:testLinkCanBeTheFirstParameter()
	self:assertStringContains(
		'[https://robertsspaceindustries.com/pledge/Ranger-TR Ranger TR]',
		citeRsi.render({ 'pledge/Ranger-TR' }),
		true
	)
end

function suite:testTextAfterTheLinkIsIgnored()
	self:assertEquals('https://robertsspaceindustries.com/starmap', linkOf('starmap Ark Starmap'))
end

function suite:testTextWinsOverTitle()
	self:assertStringContains(
		' For readers]',
		citeRsi.render({ 'starmap', text = 'For readers', title = 'Other' }),
		true
	)
end

function suite:testMissingLink()
	self:assertStringContains('The link is missing', citeRsi.render({}), true)
end

return suite
