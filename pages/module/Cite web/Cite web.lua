require('strict')

--- @module Cite web
--- Renders a citation of a page on the web: its title, where it is, and when it
--- was retrieved.

local citeLink = require('Module:CiteLink')

local p = {}

--- @param url string
--- @param text string
--- @return string
local function externalLink(url, text)
	return '[' .. url .. ' ' .. text .. ']'
end

--- @param message string
--- @return string
local function formatError(message)
	return '<strong class="error">' .. message .. '</strong>'
end

--- @param text string
--- @return string
local function notALink(text)
	return formatError('This is not a link: ' .. mw.text.nowiki(text))
end

--- @param title string
--- @param label string|nil
--- @return string
local function getLinkText(title, label)
	-- The label follows the title, so a title that starts with it repeats it.
	local prefix = label and label:lower() .. ':'
	if prefix and title:sub(1, #prefix):lower() == prefix and title:find('%S', #prefix + 1) then
		title = mw.text.trim(title:sub(#prefix + 1))
	end
	-- A bracket or a line break ends an external link early.
	return (title:gsub('%s+', ' '):gsub('[%[%]]', { ['['] = '&#91;', [']'] = '&#93;' }))
end

--- @param args table
--- @return string
function p.render(args)
	local url = args.url or args[1]
	if not url then
		return formatError('The link is missing')
	end
	local page = citeLink.describe(url)
	if not page then
		return notALink(url)
	end

	local title = args.title or args.text or page.title
	local date = args.accessdate or args['access-date']
	local archiveUrl = args.archiveurl or args['archive-url']
	local archiveDate = args.archivedate or args['archive-date']

	local details = {}
	if page.label then
		details[#details + 1] = page.label
	elseif title then
		-- The short link starts with the domain.
		details[#details + 1] = page.domain
	end
	if date then
		details[#details + 1] = '<span class="t-cite-web__date">Retrieved ' .. date .. '</span>'
	end
	if archiveUrl then
		local archiveLink = citeLink.escape(archiveUrl)
		if archiveLink then
			details[#details + 1] = externalLink(archiveLink, 'Archived') .. (archiveDate and ' ' .. archiveDate or '')
		else
			details[#details + 1] = notALink(archiveUrl)
		end
	end

	local root = mw.html.create('cite'):addClass('citation web')
	if page.icon then
		root:tag('span')
			:addClass('metadata t-cite-web__icon')
			:attr('title', page.icon.label)
			:wikitext(('[[File:%s|x11px|link=|alt=%s]]'):format(page.icon.file, page.icon.label))
	end
	root:wikitext(externalLink(page.link, title and getLinkText(title, page.label) or mw.text.nowiki(page.short)))
	if #details > 0 then
		root
			:tag('span')
			:addClass('t-cite-web__details')
			-- The first space does not break, to keep the separator with the title.
			:wikitext(
				'&nbsp;· ' .. table.concat(details, ' · ')
			)
	end

	return mw.getCurrentFrame():extensionTag({
		name = 'templatestyles',
		args = { src = 'Module:Cite web/styles.css' },
	}) .. tostring(root)
end

--- @param frame table
--- @return string
function p.main(frame)
	return p.render(require('Module:Arguments').getArgs(frame))
end

return p
