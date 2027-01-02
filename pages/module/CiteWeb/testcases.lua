require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local citeWeb = require('Module:CiteWeb')
local suite = ScribuntoUnit:new()

local RSI = 'https://robertsspaceindustries.com/'

--- The wikitext without its HTML tags.
local function render(args)
	return (citeWeb.render(args):gsub('<[^>]+>', ''):gsub('&nbsp;', ' '))
end

function suite:testAllParts()
	self:assertEquals(
		'[https://www.example.org/a A page] · Someone · example.org · Published 2019-05-06 · Retrieved 2026-12-27 · [https://archive.example/1 Archived] 2020-01-02',
		render({
			url = 'https://www.example.org/a',
			title = 'A page',
			author = 'Someone',
			date = '2019-05-06',
			accessdate = '2026-12-27',
			archiveurl = 'https://archive.example/1',
			archivedate = '2020-01-02',
		})
	)
end

function suite:testVideo()
	self:assertEquals(
		'[https://www.youtube.com/watch?v=n1Fjctpk2qU&t=395s North Star] (6:35) · Star Citizen · YouTube · Published 2022-11-03',
		render({
			url = 'https://youtu.be/n1Fjctpk2qU?t=395',
			title = 'YouTube: North Star',
			author = 'Star Citizen',
			date = '2022-11-03',
			accessdate = '2026-12-27',
		})
	)
	self:assertEquals(
		'[https://www.youtube.com/watch?v=n1Fjctpk2qU youtube.com/watch?v&#61;n1Fjctpk2qU] · YouTube',
		render({ url = 'https://youtu.be/n1Fjctpk2qU' })
	)
end

function suite:testVideoShowsOneDate()
	local function dates(url, date)
		return render({ url = url, title = 'T', date = date, accessdate = '2026-12-27' }):match('YouTube · (.*)$')
	end
	self:assertEquals('Published 2022-11-03', dates('https://youtu.be/n1Fjctpk2qU', '2022-11-03'))
	self:assertEquals('Retrieved 2026-12-27', dates('https://youtu.be/n1Fjctpk2qU'))
	self:assertEquals(
		'Published 2022-11-03 · Retrieved 2026-12-27',
		dates('https://www.youtube.com/playlist?list=PL1', '2022-11-03')
	)
end

function suite:testWikipediaNames()
	self:assertEquals(
		render({
			'https://example.org/a',
			accessdate = '1',
			archiveurl = 'https://archive.example/1',
			archivedate = '2',
		}),
		render({
			'https://example.org/a',
			['access-date'] = '1',
			['archive-url'] = 'https://archive.example/1',
			['archive-date'] = '2',
		})
	)
end

function suite:testOnlyALink()
	self:assertEquals('[https://www.example.org/a/ example.org/a]', render({ url = 'https://www.example.org/a/' }))
	self:assertEquals('[https://example.org/a example.org/a]', render({ 'example.org/a' }))
end

function suite:testKnownSiteShowsItsLogoLabelAndGuessedTitle()
	local args = { url = RSI .. 'pledge/ships/x/Ranger-TR' }
	self:assertEquals('[' .. RSI .. 'pledge/ships/x/Ranger-TR Ranger TR] · Pledge Store', render(args))
	self:assertStringContains('class="t-cite-web__icon t-cite-web__icon--rsi"', citeWeb.render(args), true)
end

function suite:testLabelIsNotRepeated()
	local link = RSI .. 'galactapedia/article/RAdk7jx5Kv-a'
	for title, expected in pairs({
		['Galactapedia: 987'] = '987',
		['galactapedia:987'] = '987',
		['Galactapedia:'] = 'Galactapedia:',
		['Galactapedia 987'] = 'Galactapedia 987',
	}) do
		self:assertStringContains(
			link .. ' ' .. expected .. '] · Galactapedia',
			render({ url = link, title = title }),
			true
		)
	end
end

function suite:testTitleCannotEndTheLinkEarly()
	self:assertEquals(
		'[https://example.org/a &#91;All Backers&#93; Alpha one] · example.org',
		render({ url = 'https://example.org/a', title = '[All Backers] Alpha\none' })
	)
end

function suite:testArchiveLinkIsMadeSafeButKeptWhole()
	local function archive(url)
		return render({ url = 'https://example.org/a', title = 'T', archiveurl = url })
	end
	self:assertStringContains(
		'[https://archive.example/a?utm_source=x%5B1%5D Archived]',
		archive('archive.example/a?utm_source=x[1]'),
		true
	)
	self:assertStringContains('This is not a link: hello', archive('hello'), true)
end

function suite:testArchiveDateComesFromTheWaybackLink()
	local function archived(archiveUrl, archiveDate)
		return render({ url = 'https://example.org/a', title = 'T', archiveurl = archiveUrl, archivedate = archiveDate }):match(
			'Archived%](.*)$'
		)
	end
	local copy = 'https://web.archive.org/web/20181031052425/https://example.org/a'
	self:assertEquals(' 2018-10-31', archived(copy))
	self:assertEquals(' 2018-10-31', archived('http://web.archive.org/web/20181031052425im_/https://example.org/a'))
	self:assertEquals(' 2020-01-02', archived(copy, '2020-01-02'))
	self:assertEquals('', archived('https://web.archive.org/web/2018/https://example.org/a'))
	self:assertEquals('', archived('https://archive.example/web/20181031052425/'))
end

function suite:testDeadLinkLeadsToTheCopy()
	local copy = 'https://web.archive.org/web/20181031052425/https://example.org/a'
	local expected = '[' .. copy .. ' T] · example.org · Archived 2018-10-31 · [https://example.org/a Original]'
	for _, name in ipairs({ 'urlstatus', 'url-status' }) do
		for _, status in ipairs({ 'dead', 'Dead' }) do
			self:assertEquals(
				expected,
				render({ url = 'https://example.org/a', title = 'T', archiveurl = copy, [name] = status })
			)
		end
	end
	self:assertEquals(
		'[https://example.org/a T] · example.org · [' .. copy .. ' Archived] 2018-10-31',
		render({ url = 'https://example.org/a', title = 'T', archiveurl = copy, urlstatus = 'live' })
	)
end

--- Runs fn as if the citation were on an article, or on another page.
local function onPage(isContentPage, fn)
	local getCurrentTitle = mw.title.getCurrentTitle
	mw.title.getCurrentTitle = function()
		return { isContentPage = isContentPage }
	end
	local ok, result = pcall(fn)
	mw.title.getCurrentTitle = getCurrentTitle
	if not ok then
		error(result, 0)
	end
	return result
end

function suite:testDeadLinkWithoutACopy()
	local function dead(isContentPage, archiveUrl)
		return onPage(isContentPage, function()
			return render({ url = 'https://example.org/a', title = 'T', archiveurl = archiveUrl, urlstatus = 'dead' })
		end)
	end
	local category = '[[Category:Pages with unarchived dead links]]'
	local citation = '[https://example.org/a T] · example.org · Dead link'
	self:assertEquals(citation .. category, dead(true))
	self:assertEquals(citation, dead(false))
	self:assertEquals(
		'[https://example.org/a T] · example.org · This is not a link: hello · Dead link' .. category,
		dead(true, 'hello')
	)
	self:assertNotStringContains(category, dead(true, 'https://archive.example/1'), true)
end

function suite:testErrors()
	self:assertStringContains('class="error"', citeWeb.render({}), true)
	self:assertEquals('The link is missing', render({}))
	self:assertStringContains('This is not a link', render({ url = 'hello' }), true)
end

return suite
