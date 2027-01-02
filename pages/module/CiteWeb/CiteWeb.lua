require('strict')

--- @module CiteWeb
--- Renders a citation of a page on the web: its title, where it is, and when it
--- was retrieved.

local Layout = require('Module:CiteWeb/Layout')
local Link = require('Module:CiteWeb/Link')

local formatDate, formatError = Layout.formatDate, Layout.formatError

local CATEGORY_DEAD_LINK = '[[Category:Pages with unarchived dead links]]'

local p = {}

--- @param url string
--- @param text string
--- @return string
local function externalLink(url, text)
	return '[' .. url .. ' ' .. text .. ']'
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

--- @param link string
--- @return string|nil  The day a Wayback Machine copy was made, as YYYY-MM-DD
local function getCopyDate(link)
	local year, month, day = link:match('^https?://web%.archive%.org/web/(%d%d%d%d)(%d%d)(%d%d)')
	return year and year .. '-' .. month .. '-' .. day
end

--- @param args table
--- @return string
function p.render(args)
	local url = args.url or args[1]
	if not url then
		return formatError('The link is missing')
	end
	local page = Link.describe(url)
	if not page then
		return notALink(url)
	end

	local title = args.title or args.text or page.title
	local date = args.accessdate or args['access-date']
	local archiveUrl = args.archiveurl or args['archive-url']
	local archiveLink = archiveUrl and Link.escape(archiveUrl)
	local archiveDate = args.archivedate or args['archive-date'] or archiveLink and getCopyDate(archiveLink)
	local dead = (args.urlstatus or args['url-status'] or ''):lower() == 'dead'
	local unarchived = dead and not archiveLink

	local details = {}
	if args.author then
		details[#details + 1] = args.author
	end
	if page.label then
		details[#details + 1] = page.label
	elseif title then
		-- The short link starts with the domain.
		details[#details + 1] = page.domain
	end
	if args.date then
		details[#details + 1] = formatDate('Published ' .. args.date)
	end
	if date and not (args.date and page.unchanging) then
		details[#details + 1] = formatDate('Retrieved ' .. date)
	end
	if dead and archiveLink then
		details[#details + 1] = formatDate('Archived' .. (archiveDate and ' ' .. archiveDate or ''))
		details[#details + 1] = externalLink(page.link, 'Original')
	elseif archiveLink then
		details[#details + 1] = externalLink(archiveLink, 'Archived') .. (archiveDate and ' ' .. archiveDate or '')
	elseif archiveUrl then
		details[#details + 1] = notALink(archiveUrl)
	end
	if unarchived then
		details[#details + 1] = 'Dead link'
	end

	local citation = Layout.render({
		class = 'web',
		icon = page.icon,
		title = externalLink(
			dead and archiveLink or page.link,
			title and getLinkText(title, page.label) or mw.text.nowiki(page.short)
		),
		note = page.time and '(' .. page.time .. ')',
		details = details,
	})
	-- The examples on a template's page are not work for editors.
	if unarchived and mw.title.getCurrentTitle().isContentPage then
		citation = citation .. CATEGORY_DEAD_LINK
	end
	return citation
end

--- @param frame table
--- @return string
function p.main(frame)
	return p.render(require('Module:Arguments').getArgs(frame))
end

return p
