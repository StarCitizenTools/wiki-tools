require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local citeGame = require('Module:CiteGame')
local suite = ScribuntoUnit:new()

--- The wikitext without its HTML tags.
local function render(args)
	return (citeGame.render(args):gsub('<[^>]+>', ''):gsub('&nbsp;', ' '))
end

local LINK = '[[Update:Star Citizen Alpha 4.8.0|Alpha 4.8.0]]'

function suite:testDefaults()
	self:assertEquals(
		'In-game survey · ' .. LINK .. ' · Retrieved 2026-05-15',
		render({ build = '4.8.0', accessdate = '2026-05-15' })
	)
	self:assertEquals('In-game survey', render({}))
end

function suite:testText()
	self:assertEquals(
		'Plaque at [[Maria Pure of Heart]] · ' .. LINK,
		render({ text = 'Plaque at [[Maria Pure of Heart]]', build = '4.8.0' })
	)
	self:assertEquals('Datamine', render({ title = 'Datamine' }))
end

function suite:testEveryWayToWriteAnAlphaBuild()
	for _, build in ipairs({
		'4.8.0',
		'Alpha 4.8.0',
		'alpha 4.8.0',
		'Star Citizen Alpha 4.8.0',
		'[[Star Citizen Alpha 4.8.0]]',
		'[[Star Citizen Alpha 4.8.0|Alpha 4.8.0]]',
		'[[Update:Star Citizen Alpha 4.8.0]]',
		'[[Update:Star Citizen Alpha 4.8.0|Alpha 4.8]]',
		'[[:Update:Star Citizen Alpha 4.8.0|Alpha 4.8.0]]',
		'[[Alpha 4.8.0|4.8.0]]',
	}) do
		self:assertEquals(LINK, citeGame.formatBuild(build))
	end
	self:assertEquals('[[Update:Star Citizen Alpha 3.22.0a|Alpha 3.22.0a]]', citeGame.formatBuild('3.22.0a'))
end

function suite:testBuildWithoutAPatchNumberLinksToTheFirstPatch()
	self:assertEquals('[[Update:Star Citizen Alpha 4.2.0|Alpha 4.2]]', citeGame.formatBuild('Alpha 4.2'))
end

function suite:testOtherBuildsStayAsWritten()
	for _, build in ipairs({
		'Pyro Preview Channel',
		'Pyro Tech Preview (v8816750)',
		'[[Star Citizen Alpha 5.0 PTU]]',
		'[[Update:Star Citizen Alpha 3.24.3|Alpha 3.24.3 PTU.942088]]',
		-- The link and its label name different builds.
		'[[Star Citizen Alpha 4.1.0|Alpha 3.15.1]]',
	}) do
		self:assertEquals(build, citeGame.formatBuild(build))
	end
end

function suite:testGame()
	self:assertEquals('In-game survey · ' .. LINK, render({ build = '4.8.0', game = 'Star Citizen' }))
	self:assertEquals('In-game survey · Squadron 42 1.0.0', render({ build = '1.0.0', game = 'Squadron 42' }))
	self:assertEquals('In-game survey · Squadron 42', render({ game = 'Squadron 42' }))
end

return suite
