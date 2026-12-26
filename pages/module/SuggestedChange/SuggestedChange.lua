require('strict')

--- Renders a reader's suggested change on a talk page and puts the page in the
--- queue category that matches the suggestion's status.

local CollapsibleCard = require('Module:CollapsibleCard')
local Icon = require('Module:Icon')

local p = {}

local STYLES = 'Module:SuggestedChange/styles.css'
-- A text fragment only has to be long enough to find the passage.
local FRAGMENT_WORDS = 8

--- @type table<string, { title: string, icon: string, category: string }>
local STATUSES = {
	open = { title = 'Open suggestion', icon = 'CdxIconClock.svg', category = 'Open suggestions' },
	done = { title = 'Suggestion done', icon = 'CdxIconSuccess.svg', category = 'Closed suggestions' },
	declined = { title = 'Suggestion declined', icon = 'CdxIconClear.svg', category = 'Closed suggestions' },
}

--- An unknown status counts as open, so a typo leaves the suggestion in the queue.
---
--- @param status string|nil
--- @return string key
--- @return table
local function resolveStatus(status)
	local key = mw.ustring.lower(status or '')
	if not STATUSES[key] then
		key = 'open'
	end
	return key, STATUSES[key]
end

--- Wraps the words of `text` that differ from `other`, between their shared
--- start and end, in `tag`.
---
--- @param text string
--- @param other string
--- @param tag 'ins'|'del'
--- @return string
local function mark(text, other, tag)
	local a = mw.text.split(text, ' ', true)
	local b = mw.text.split(other, ' ', true)
	local shortest = math.min(#a, #b)
	local first = 0
	while first < shortest and a[first + 1] == b[first + 1] do
		first = first + 1
	end
	local last = 0
	while last < shortest - first and a[#a - last] == b[#b - last] do
		last = last + 1
	end
	if first + last == #a then
		return text
	end
	local parts = {}
	if first > 0 then
		parts[#parts + 1] = table.concat(a, ' ', 1, first)
	end
	parts[#parts + 1] = string.format('<%s>%s</%s>', tag, table.concat(a, ' ', first + 1, #a - last), tag)
	if last > 0 then
		parts[#parts + 1] = table.concat(a, ' ', #a - last + 1, #a)
	end
	return table.concat(parts, ' ')
end

--- The part of a passage to look for in the article. MediaWiki decodes %2D, %2C
--- and %26 in links, and a bare hyphen, comma or ampersand has a meaning of its
--- own in a text fragment, so this is the longest run of words without one.
---
--- @param original string
--- @return string
local function fragmentText(original)
	local best, bestCount = '', 0
	-- Browsers match whole words, and a number with commas is one word.
	local text = mw.ustring.gsub(mw.text.decode(original), '%S*%d,%d%S*', ',')
	for run in mw.text.gsplit(text, '[-,&]') do
		local words = {}
		for word in mw.ustring.gmatch(run, '%S+') do
			if #words < FRAGMENT_WORDS then
				words[#words + 1] = word
			end
		end
		if #words > bestCount then
			best, bestCount = table.concat(words, ' '), #words
		end
	end
	return best
end

--- @param article mw.title
--- @param section string|nil
--- @param original string|nil
--- @return string
local function showUrl(article, section, original)
	local fragment = section and mw.uri.encode(mw.text.decode(section), 'PATH') or ''
	local text = original and fragmentText(original) or ''
	if text ~= '' then
		fragment = fragment .. ':~:text=' .. mw.uri.encode(text, 'PATH')
	end
	return article:fullUrl() .. (fragment ~= '' and '#' .. fragment or '')
end

--- @type table<string, string>
local ORIGINS = {
	template = 'Shown by a template',
	page = 'Whole page',
}

--- @param root mw.html
--- @param label string
--- @param value string
local function addRow(root, label, value)
	local row = root:tag('div'):addClass('t-suggested-change__row')
	row:tag('div'):addClass('t-suggested-change__label'):wikitext(label)
	row:tag('div'):addClass('t-suggested-change__value'):wikitext(value)
end

--- @param args table trimmed and without blanks, as Module:Arguments gives them
--- @param article mw.title
--- @return string
local function renderBody(args, article)
	local original = args.original
	local suggested = args.suggested
	local section = args.section
	local body = mw.html.create('div'):addClass('t-suggested-change__body')

	local remove = original and not suggested and args.remove
	if original then
		addRow(body, 'Original', (suggested or remove) and mark(original, suggested or '', 'del') or original)
	end
	if suggested then
		addRow(body, 'Suggested', original and mark(suggested, original, 'ins') or suggested)
	elseif remove then
		addRow(body, 'Suggested', 'Remove this text')
	end
	addRow(body, 'Reason', args.reason or 'None given')
	addRow(body, 'Source', args.source or 'None given')

	local links = body:tag('div'):addClass('t-suggested-change__links plainlinks')
	if original then
		links:tag('span'):wikitext(string.format('[%s Show in article]', showUrl(article, section, original)))
	end
	local revision = tonumber(args.revision)
	if revision then
		links:tag('span'):wikitext(string.format('[[Special:Diff/%d/cur|Article changes since]]', revision))
	end
	links
		:tag('span')
		:attr('data-gadget-suggestchangereview-section', section and mw.text.decode(section) or '')
		:wikitext(string.format('[%s Edit article]', article:fullUrl({ action = 'edit' })))
	if args.from == 'template' then
		body:tag('div')
			:addClass('t-suggested-change__hint')
			:wikitext('If the article does not contain this text, it comes from a template or the game data.')
	end

	return tostring(body)
end

--- @param args table
--- @param title mw.title the page the suggestion is on
--- @return string
local function render(args, title)
	local key, status = resolveStatus(args.status)

	local root = mw.html
		.create('div')
		:addClass('t-suggested-change')
		:attr('data-gadget-suggestchangereview-status', key)
		:wikitext(CollapsibleCard.render({
			title = Icon.render({
				icon = status.icon,
				mask = true,
				size = '1.25em',
				class = 't-suggested-change__icon t-suggested-change__icon--' .. key,
			}) .. status.title,
			description = ORIGINS[args.from],
			content = renderBody(args, title.subjectPageTitle or title),
			open = key == 'open',
		}))

	local result = tostring(root)
	if title.isTalkPage then
		-- Reader text should not turn up in search engines.
		result = result .. '__NOINDEX__' .. string.format('[[Category:%s]]', status.category)
	end
	return result
end

--- Wikitext entry point behind {{Suggested change}}.
---
--- @param frame mw.frame
--- @return string
function p.main(frame)
	local args = require('Module:Arguments').getArgs(frame)
	-- Module:Icon.render returns markup only, so its stylesheet is emitted here.
	return frame:extensionTag({ name = 'templatestyles', args = { src = 'Module:Icon/styles.css' } })
		.. frame:extensionTag({ name = 'templatestyles', args = { src = STYLES } })
		.. render(args, mw.title.getCurrentTitle())
end

-- Test-only exports. Not part of the public API.
p._internal = {
	resolveStatus = resolveStatus,
	mark = mark,
	fragmentText = fragmentText,
	render = render,
}

return p
