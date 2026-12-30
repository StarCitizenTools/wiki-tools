require('strict')

--- @module Entity/Location
--- Location kind: entities backed by the game-data /api/locations endpoint
--- (star systems, planets, moons, stations, …). Six leaves render it:
--- SolarSystem (StarSystem), jump points (JumpPoint), stars (Star), planets
--- and moons (Body), asteroid formations (Belt, reached only through
--- |family=) and places (Place: stations, outposts, landing zones and the
--- venues inside them). matches() claims exactly the records a leaf renders.
--- Jump-point gates are recognised by name, because the locations API types
--- them 'Anomaly', a token shared with wreck sites (see isJumpPointRecord).
--- Wreck sites and plain Asteroid records stay unclaimed. This module is kind
--- identity only; the starmap vocabulary, the starmap bridges the leaves'
--- enrich hooks call, and the rows they share live in
--- Module:Entity/Location/Vocabulary, /Starmap and /Display.

local subtypeResolver = require('Module:Entity/SubtypeResolver')

local p = {}

--- Canonical kind name, exposed as Data.get(args).kind (non-empty and
--- unique, enforced by the Registry conformance test).
p.name = 'Location'

--- Kind-declared pages (Template:Location injects |kind=Location) render
--- through the editorial fork when no location record resolves — the entry
--- path for the ~84 lore systems that exist only in the starmap.
p.editorialMode = true

--- @type string
p.parent = 'Entity/Base'

--- Family token → leaf loader (see Module:Entity/SubtypeResolver). The
--- tokens are the leaves' p.family tags and the values a curated |family=
--- may name on a record-less page.
local LOCATION_SUBTYPE_MAP = {
	starsystem = function()
		return require('Module:Entity/Location/StarSystem')
	end,
	jumppoint = function()
		return require('Module:Entity/Location/JumpPoint')
	end,
	star = function()
		return require('Module:Entity/Location/Star')
	end,
	body = function()
		return require('Module:Entity/Location/Body')
	end,
	belt = function()
		return require('Module:Entity/Location/Belt')
	end,
	place = function()
		return require('Module:Entity/Location/Place')
	end,
}

--- The leaf a kind-declared page with neither a |uuid= nor a |family= resolves
--- to: the lore star systems that exist only in the starmap.
p.defaultFamily = 'starsystem'

--- @return EntityApiConfig[]
function p.getApiConfigs()
	return {
		{
			name = 'StarCitizenWikiAPI',
			endpoint = 'locations/%s',
			params = { locale = 'en_EN' },
			responseDataPath = 'data',
		},
	}
end

--- The literal name suffix that separates a jump-point gate from every other
--- Anomaly-typed record. One constant so the length arithmetic below cannot
--- drift from the text.
local JUMP_POINT_SUFFIX = 'Jump Point'

--- Is this location record a jump-point gate? The locations API types jump
--- points as 'Anomaly', a token it shares with records that are NOT jump
--- points (the "Stanton-Pyro Jump Point Wreck Site"), so the type alone cannot
--- dispatch; a gate's name either ends exactly in "Jump Point" (every record
--- but one) or begins exactly with "Jump Point " (the one upstream misnaming,
--- "Jump Point Pyro Castra" — a real Pyro gate whose page still deserves its
--- record). Exact anchored matches, never a substring one: the wreck site
--- carries the words mid-name (neither anchor) and stays unresolved.
--- Case-sensitive and untrimmed BY DESIGN: the API emits the title-case
--- 'Jump Point' form with no trailing whitespace on every observed record,
--- and normalizing here would loosen the gate beyond observed data. The ONE
--- predicate recordFamily uses to tell a gate from every other Anomaly-typed
--- record, so matches() and resolveSubtype() cannot drift.
--- @param apiData table|nil
--- @return boolean
local function isJumpPointRecord(apiData)
	if type(apiData) ~= 'table' or type(apiData.type) ~= 'table' then
		return false
	end
	-- The unambiguous token: a handful of records (the Stanton-side gates) are
	-- typed 'JumpPoint' outright — no name check needed or wanted there, since
	-- repurposed gates carry STALE names ("Stanton - Magnus Jump Point" is the
	-- in-game Stanton - Nyx gate; its parent object, Nyx Gateway, is the
	-- truth). Name anchors below apply only to the ambiguous 'Anomaly' token.
	if apiData.type.name == 'JumpPoint' then
		return true
	end
	if apiData.type.name ~= 'Anomaly' or type(apiData.name) ~= 'string' then
		return false
	end
	return apiData.name:sub(-#JUMP_POINT_SUFFIX) == JUMP_POINT_SUFFIX
		or apiData.name:sub(1, #JUMP_POINT_SUFFIX + 1) == JUMP_POINT_SUFFIX .. ' '
end

--- Record types the Place leaf renders. Plain 'Asteroid' is absent on purpose:
--- those records are formation clusters, not places anyone travels to.
local PLACE_TYPES = {
	Outpost = true,
	Outpost_InvalidQT = true,
	Manmade = true,
	Manmade_VisibleOnInteraction = true,
	LandingZone = true,
	PointOfInterest = true,
	NavPoint = true,
	Asteroid_ValidQT = true,
}

--- Family token of a typed location record: 'jumppoint' for a gate,
--- 'starsystem' for a SolarSystem record, 'star' for a Star record, 'body' for a
--- Planet or Moon record, 'place' for a station, outpost, landing zone or
--- venue, false for a typed record no leaf models (wreck sites, plain
--- asteroids), nil when the record carries no type table at all (no record, or
--- the editorial fork's empty apiData).
--- @param apiData table|nil
--- @return string|false|nil
local function recordFamily(apiData)
	if type(apiData) ~= 'table' or type(apiData.type) ~= 'table' then
		return nil
	end
	if isJumpPointRecord(apiData) then
		return 'jumppoint'
	end
	if apiData.type.name == 'SolarSystem' then
		return 'starsystem'
	end
	-- Only three stars are in the game (Stanton, Pyro, Nyx); every other star
	-- page is record-less and reaches the Star leaf through a curated |family=.
	if apiData.type.name == 'Star' then
		return 'star'
	end
	-- One leaf serves both: a moon differs from a planet only in what its
	-- parent is, which is a value rather than a shape.
	if apiData.type.name == 'Planet' or apiData.type.name == 'Moon' then
		return 'body'
	end
	if PLACE_TYPES[apiData.type.name] then
		return 'place'
	end
	return false
end

--- Positive identification: a location signature (`respawn_location_type`, a
--- field no item, vehicle, commodity, mission, or blueprint record carries)
--- AND a record one of this kind's leaves renders. Nil-safe, strict boolean,
--- order-independent — the declared-kind gate offers a record of any kind to
--- matches(), and a kind claims a record exactly when it can render it.
---
--- @param apiData table|nil
--- @return boolean
function p.matches(apiData)
	return apiData ~= nil and apiData.respawn_location_type ~= nil and type(recordFamily(apiData)) == 'string'
end

--- Refine to the family leaf. A typed record decides alone: its family token
--- (see recordFamily), or nil for a record no leaf models — a declared kind
--- or a |family= arg never rescues a wreck site. With no typed record (the
--- editorial fork), the curated |family= names the leaf when it is one this
--- kind maps (the starmap-only tunnels declare `jumppoint`); otherwise a
--- kind-declared page with no |uuid= takes the StarSystem default. A |uuid=
--- whose record is missing could be any location, so it resolves nothing and the
--- page renders as a plain location; an undeclared page resolves nothing too.
--- @param apiData table|nil
--- @param args table|nil
--- @return table|nil leaf module
function p.resolveSubtype(apiData, args)
	local family = recordFamily(apiData)
	if family == nil then
		family = subtypeResolver.familyArg(args)
		if
			(family == nil or LOCATION_SUBTYPE_MAP[family] == nil)
			and type(args) == 'table'
			and args.kind ~= nil
			and (args.uuid == nil or args.uuid == '')
		then
			family = p.defaultFamily
		end
	end
	return subtypeResolver.resolve(family or nil, LOCATION_SUBTYPE_MAP)
end

--- Editorial fields every location leaf renders in its Lore section:
--- API-absent, pure-editorial. Leaf-specific fields live on the leaves and
--- merge over this fragment (Module:Entity/Assembly.mergeEditorialManifests).
--- @return table
function p.getEditorialManifest()
	return {
		discoveredin = { arg = 'discoveredin', property = 'Discovered in' },
		discoveredby = { arg = 'discoveredby', property = 'Discovered by' },
		historicalnames = { arg = 'historicalnames' },
	}
end

-- Test-only exports. Not part of the public API.
p._internal = {
	isJumpPointRecord = isJumpPointRecord,
	recordFamily = recordFamily,
	LOCATION_SUBTYPE_MAP = LOCATION_SUBTYPE_MAP,
}

return p
