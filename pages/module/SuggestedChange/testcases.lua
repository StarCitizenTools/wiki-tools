require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local SuggestedChange = require('Module:SuggestedChange')
local I = SuggestedChange._internal

local suite = ScribuntoUnit:new()

local ARTICLE = {
	fullUrl = function(_, query)
		return 'https://wiki.test/Carrack' .. (query and '?action=edit' or '')
	end,
}
local TALK = { isTalkPage = true, subjectPageTitle = ARTICLE }

local function contains(text, part)
	return text:find(part, 1, true) ~= nil
end

function suite:testStatusIsCaseInsensitive()
	self:assertEquals('done', (I.resolveStatus('Done')))
	self:assertEquals('declined', (I.resolveStatus('DECLINED')))
end

function suite:testUnknownStatusStaysInTheQueue()
	self:assertEquals('open', (I.resolveStatus('dnoe')))
	self:assertEquals('open', (I.resolveStatus(nil)))
end

function suite:testDiffMarksOnlyTheDifferentWords()
	self:assertEquals('designed <ins>C8</ins> Pisces snub', I.diff('designed Pisces snub', 'designed C8 Pisces snub'))
	self:assertEquals('a <del>b</del> c', I.diff('a b c', 'a c'))
	self:assertEquals('a <del>b</del> <ins>x</ins> c', I.diff('a b c', 'a x c'))
end

function suite:testDiffRepeatedWordsDoNotOverlap()
	self:assertEquals('the <ins>the</ins>', I.diff('the', 'the the'))
	self:assertEquals('the <del>the</del>', I.diff('the the', 'the'))
end

function suite:testDiffWholeText()
	self:assertEquals('<del>old</del> <ins>new</ins>', I.diff('old', 'new'))
	self:assertEquals('<del>a b</del>', I.diff('a b', ''))
	self:assertEquals('<ins>a b</ins>', I.diff('', 'a b'))
end

function suite:testFragmentAvoidsCharactersWithAMeaning()
	self:assertEquals('standing status as the', I.fragmentText('its long-standing status as the, go-to'))
	self:assertEquals(
		'one two three four five six seven eight',
		I.fragmentText('one two three four five six seven eight nine')
	)
	self:assertEquals('a [b] c', I.fragmentText('a &#91;b&#93; c'))
end

function suite:testOpenSuggestion()
	local html =
		I.render({ status = 'open', original = 'a b', suggested = 'a c', revision = '12', from = 'text' }, TALK)
	self:assertTrue(contains(html, '[[Category:Open suggestions]]'))
	self:assertTrue(contains(html, '__NOINDEX__'))
	self:assertTrue(contains(html, 'Open suggestion<'))
	self:assertTrue(contains(html, 'open="yes"'))
	self:assertTrue(contains(html, 'a <del>b</del> <ins>c</ins>'))
	self:assertTrue(contains(html, 'Special:Diff/12/cur'))
	self:assertTrue(contains(html, 'Edit article'))
end

function suite:testRemovalIsSpelledOut()
	local html = I.render({ original = 'a b', remove = 'yes', from = 'text' }, TALK)
	self:assertTrue(contains(html, '<del>a b</del>'))
	self:assertTrue(contains(html, '>Remove<'))
	self:assertFalse(contains(I.render({ original = 'a b' }, TALK), '>Remove<'))
end

function suite:testMissingAnswersAreLeftOut()
	local html = I.render({ reason = 'Too short', from = 'page' }, TALK)
	self:assertTrue(contains(html, '>Reason<'))
	self:assertFalse(contains(html, '>Source<'))
	self:assertFalse(contains(html, '>Text<'))
end

function suite:testFragmentSkipsNumbersWithCommas()
	self:assertEquals('aUEC at the dealer', I.fragmentText('cost 1,000 aUEC at the dealer'))
	self:assertEquals('', I.fragmentText('1,000'))
end

function suite:testClosedSuggestionFoldsAndLeavesTheQueue()
	local html = I.render({ status = 'declined', original = 'a', from = 'text' }, TALK)
	self:assertTrue(contains(html, '[[Category:Closed suggestions]]'))
	self:assertFalse(contains(html, 'Open suggestions'))
	self:assertTrue(contains(html, 'open="no"'))
end

function suite:testTemplateTextSaysWhereElseToLook()
	local html = I.render({ original = '6', from = 'template' }, TALK)
	self:assertTrue(contains(html, 'Edit article'))
	self:assertTrue(contains(html, 'may come from a template or the game data'))
end

function suite:testOffTalkPagesNothingIsCategorised()
	local html = I.render({ original = 'a' }, { isTalkPage = false, subjectPageTitle = ARTICLE })
	self:assertFalse(contains(html, 'Category:'))
	self:assertFalse(contains(html, '__NOINDEX__'))
end

return suite
