require('strict')

--- @module CiteWeb/YouTube
--- What is specific to citing YouTube: the site module for Module:CiteWeb/Link.

local Util = require('Module:CiteWeb/Util')

local DATA_SOURCE = 'YouTubeData'
local OEMBED_SOURCE = 'YouTube'
local WATCH = 'https://www.youtube.com/watch?v='

--- @type CiteWebSite
local p = {
	hosts = { 'youtube.com', 'youtu.be' },
	-- `si` identifies whoever shared the link.
	tracking = { si = true, feature = true, pp = true },
}

--- First path segments that a video ID follows.
local PLAYERS = { embed = true, live = true, shorts = true, v = true }

--- What /embed/ takes in place of a video ID, with the same length.
local NOT_VIDEOS = { videoseries = true, live_stream = true }

--- Seconds in each unit of a start time such as 1h2m3s.
local UNITS = { h = 3600, m = 60, s = 1, [''] = 1 }

--- @param url CiteWebUrl
--- @return string|nil
local function getVideoId(url)
	local id
	if url.host == 'youtu.be' then
		id = url.segments[1]
	elseif PLAYERS[url.segments[1]] then
		id = url.segments[2]
	elseif url.segments[1] == 'watch' then
		-- Other pages, such as /redirect, have a `v` that is not their subject.
		id = url.link:match('[?&]v=([^&#]+)')
	end
	-- Some links have `&` in place of the first `?`.
	id = id and id:match('^[%w_-]+')
	return id and #id == 11 and not NOT_VIDEOS[id] and id or nil
end

--- @param url CiteWebUrl
--- @return number|nil  In seconds
local function getStart(url)
	local start = url.link:match('[?&#]t=(%w+)') or url.link:match('[?&]start=(%d+)') or ''
	local seconds = 0
	for number, unit in start:gmatch('(%d+)([hms]?)') do
		seconds = seconds + number * UNITS[unit]
	end
	return seconds > 0 and seconds or nil
end

--- @param seconds number
--- @return string
local function formatTime(seconds)
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds / 60) % 60
	if hours > 0 then
		return ('%d:%02d:%02d'):format(hours, minutes, seconds % 60)
	end
	return ('%d:%02d'):format(minutes, seconds % 60)
end

--- @param url CiteWebUrl
--- @return string|nil
function p.getCanonicalLink(url)
	local id = getVideoId(url)
	if not id then
		return nil
	end
	local start = getStart(url)
	-- A link to one comment under the video.
	local comment = url.link:match('[?&]lc=([^&#]+)')
	return WATCH .. id .. (comment and '&lc=' .. comment or '') .. (start and '&t=' .. start .. 's' or '')
end

--- @param url CiteWebUrl
--- @return CiteWebDescription
function p.describe(url)
	local isVideo = getVideoId(url) ~= nil
	local start = isVideo and getStart(url)
	return { label = 'YouTube', time = start and formatTime(start) or nil, unchanging = isVideo }
end

--- @param id string
--- @return CiteWebPage|nil
local function fetchFromData(id)
	local reply = Util.fetchJson(DATA_SOURCE, 'videos', {
		part = 'snippet',
		id = id,
		fields = 'items/snippet(title,channelTitle,publishedAt)',
	})
	-- A video that is private or gone gives an empty list.
	local video = reply and type(reply.items) == 'table' and reply.items[1]
	local snippet = video and video.snippet
	return snippet
		and {
			title = snippet.title,
			author = snippet.channelTitle,
			published = tostring(snippet.publishedAt):match('^%d%d%d%d%-%d%d%-%d%d'),
		}
end

--- @param id string
--- @return CiteWebPage|nil
local function fetchFromOembed(id)
	local reply = Util.fetchJson(OEMBED_SOURCE, 'oembed', { format = 'json', url = WATCH .. id })
	return reply and { title = reply.title, author = reply.author_name }
end

--- @param url CiteWebUrl
--- @return CiteWebPage|nil
function p.fetchPage(url)
	local id = getVideoId(url)
	-- The Data API has a daily quota and oEmbed does not.
	return id and (fetchFromData(id) or fetchFromOembed(id)) or nil
end

return p
