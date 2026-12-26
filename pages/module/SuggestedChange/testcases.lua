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

function suite:testMarkWrapsOnlyTheDifferentWords()
	self:assertEquals(
		'designed <ins>C8</ins> Pisces snub',
		I.mark('designed C8 Pisces snub', 'designed Pisces snub', 'ins')
	)
	self:assertEquals('designed Pisces snub', I.mark('designed Pisces snub', 'designed C8 Pisces snub', 'del'))
	self:assertEquals('a <del>b</del> c', I.mark('a b c', 'a x c', 'del'))
end

function suite:testMarkRepeatedWordsDoNotOverlap()
	self:assertEquals('the <ins>the</ins>', I.mark('the the', 'the', 'ins'))
	self:assertEquals('the', I.mark('the', 'the the', 'del'))
end

function suite:testMarkWholeText()
	self:assertEquals('<del>old</del>', I.mark('old', 'new', 'del'))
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
	self:assertTrue(contains(html, 'a <ins>c</ins>'))
	self:assertTrue(contains(html, 'Special:Diff/12/cur'))
	self:assertTrue(contains(html, 'Edit article'))
end

function suite:testRemovalIsSpelledOut()
	local html = I.render({ original = 'a b', remove = 'yes', from = 'text' }, TALK)
	self:assertTrue(contains(html, '<del>a b</del>'))
	self:assertTrue(contains(html, 'Remove this text'))
	self:assertFalse(contains(I.render({ original = 'a b' }, TALK), 'Remove this text'))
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
	self:assertTrue(contains(html, 'Shown by a template'))
	self:assertTrue(contains(html, 'it comes from a template or the game data'))
end

function suite:testOffTalkPagesNothingIsCategorised()
	local html = I.render({ original = 'a' }, { isTalkPage = false, subjectPageTitle = ARTICLE })
	self:assertFalse(contains(html, 'Category:'))
	self:assertFalse(contains(html, '__NOINDEX__'))
end

return suite
