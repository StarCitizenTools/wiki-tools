require('strict')

--- @module CiteWeb/Layout
--- The look that every citation template shares: a logo, the title, and then
--- the details in a subtle color.

local p = {}

--- @class CiteLayout
--- @field class string  Kind of source, as a class on the <cite>
--- @field icon { class: string, label: string }|nil  Logo in front; the class is one from Module:CiteWeb/styles.css
--- @field title string  Wikitext
--- @field note string|nil  Wikitext that belongs to the title, shown before the details
--- @field details string[]  Wikitext of each part after the title

--- @param text string
--- @return string
function p.formatDate(text)
	return '<span class="t-cite-web__date">' .. text .. '</span>'
end

--- @param message string
--- @return string
function p.formatError(message)
	return '<strong class="error">' .. message .. '</strong>'
end

--- @param citation CiteLayout
--- @return string
function p.render(citation)
	local root = mw.html.create('cite'):addClass('citation'):addClass(citation.class)
	if citation.icon then
		root:tag('span')
			:addClass('t-cite-web__icon')
			:addClass(citation.icon.class)
			:attr('role', 'img')
			:attr('aria-label', citation.icon.label)
			:attr('title', citation.icon.label)
	end
	root:wikitext(citation.title)
	-- The first space does not break, to keep what follows with the title.
	local trail = citation.note and '&nbsp;' .. citation.note or ''
	if #citation.details > 0 then
		trail = trail .. '&nbsp;· ' .. table.concat(citation.details, ' · ')
	end
	if trail ~= '' then
		root:tag('span'):addClass('t-cite-web__details'):wikitext(trail)
	end

	return mw.getCurrentFrame():extensionTag({
		name = 'templatestyles',
		args = { src = 'Module:CiteWeb/styles.css' },
	}) .. tostring(root)
end

return p
