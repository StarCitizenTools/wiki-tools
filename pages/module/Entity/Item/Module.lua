require('strict')

--- @module Entity/Item/Module
--- Vehicle module subtype. Items with API type=="Module" are equipped to a
--- vehicle to change its function (e.g. Aurora Mk II combat/cargo modules,
--- Apollo medical-bay modules, Retaliator front/rear modules). Resolves the
--- owning vehicle(s) and contributes the vehicle link(s), the `Vehicle modules`
--- type category plus the owning vehicles' series category, a "for the
--- <vehicle>" short description, and a queryable `vehicle` structured-data
--- property.
---
--- JumpDrive / MiningModifier display as "Jump module" / "Mining module" but
--- carry their own distinct API `type` strings, so only Aurora/Apollo/
--- Retaliator-style vehicle modules (type=="Module") route here.

local item = require('Module:Entity/Item')
local sectionBuilder = require('Module:Entity/SectionBuilder')
local store = require('Module:Entity/Store')

local p = {}

--- @type string
p.parent = 'Entity/Item'

--- Resolves the owning vehicle name(s) for a module. Prefers the API
--- `vehicles` relation (the Item endpoint includes it) — each entry's `name`
--- is the real wiki vehicle title, and a module shared across variants lists
--- them all (e.g. an Apollo module returns both `Apollo Medivac` and
--- `Apollo Triage`). Falls back to `related_items.set_name` only when
--- `vehicles` is empty, which is the case for some modules (Aurora,
--- Retaliator return an empty `vehicles` array). Returns an ordered,
--- de-duplicated list of non-empty names, or {} when nothing resolves.
--- Nil-safe.
---
--- @param apiData table|nil
--- @return string[]
local function resolveVehicles(apiData)
	local out, seen = {}, {}
	local vehicles = apiData and apiData.vehicles
	if type(vehicles) == 'table' then
		for _, v in ipairs(vehicles) do
			local name = type(v) == 'table' and v.name or nil
			if type(name) == 'string' and name ~= '' and not seen[name] then
				seen[name] = true
				table.insert(out, name)
			end
		end
	end
	if #out == 0 then
		local related = apiData and apiData.related_items
		local setName = type(related) == 'table' and related.set_name or nil
		if type(setName) == 'string' and setName ~= '' then
			table.insert(out, setName)
		end
	end
	return out
end

--- @param ctx EntityHookContext
--- @return { name: string, category: string }
function p.getTypeInfo(ctx)
	return { name = 'Vehicle module', category = 'Vehicle modules' }
end

--- @param value any
--- @return boolean
local function nonEmpty(value)
	return type(value) == 'string' and value ~= ''
end

--- The vehicle categories a module joins, from each owning vehicle's stored row
--- (`rows`, Store.resolvePages' map). Every vehicle's series category,
--- "<manufacturer> <series>" as Module:Entity/Vehicle builds it, because every
--- page in a series carries it. A variant category only for a module that fits
--- exactly one vehicle, and only when that vehicle does not set `novariant`,
--- since a vehicle that does has no such category. A vehicle with no stored row
--- contributes nothing, so a vehicle the wiki has no page for (the Apollo Triage
--- Wikelo Sneak Special) never yields a red category. Pure.
---
--- @param vehicles string[]
--- @param rows table<string, table>
--- @return string[]
local function vehicleCategories(vehicles, rows)
	local cats, seen = {}, {}
	local function add(name)
		if not seen[name] then
			seen[name] = true
			cats[#cats + 1] = name
		end
	end
	for _, vehicle in ipairs(vehicles) do
		local row = rows[vehicle]
		if row and nonEmpty(row.manufacturer) and nonEmpty(row.series) then
			add(row.manufacturer .. ' ' .. row.series)
		end
	end
	local only = #vehicles == 1 and rows[vehicles[1]]
	if only and only.novariant ~= true then
		add(nonEmpty(only.name) and only.name or vehicles[1])
	end
	return cats
end

--- Reads the owning vehicles' stored series and variant settings, which the API
--- does not carry: a change to a vehicle's series reaches its modules only when
--- each module page is next parsed.
---
--- @param ctx EntityHookContext
--- @return string[]
function p.getCategories(ctx)
	local vehicles = resolveVehicles(ctx.apiData)
	if #vehicles == 0 then
		return {}
	end
	return vehicleCategories(vehicles, store.resolvePages(vehicles))
end

--- Adds a Vehicle row linking the owning vehicle(s) to the General section
--- (Assembly.mergeSections appends it after Item's rows; chain is root-first).
--- Pluralises the label when a module serves more than one vehicle. Collapses
--- when no vehicle resolves.
---
--- @param ctx EntityHookContext
--- @return EntitySectionEntry[]
function p.getSections(ctx)
	local apiData = ctx.apiData
	local vehicles = resolveVehicles(apiData)
	if #vehicles == 0 then
		return {}
	end
	local links = {}
	for _, name in ipairs(vehicles) do
		links[#links + 1] = '[[' .. name .. ']]'
	end
	local items = {}
	sectionBuilder.push(items, #vehicles > 1 and 'Vehicles' or 'Vehicle', table.concat(links, ', '))
	return sectionBuilder.build(sectionBuilder.section({
		key = 'general',
		items = items,
	}))
end

--- Short description tuned for modules: "Vehicle module for the <vehicle>"
--- (Oxford-joined when more than one). Falls back to Item's
--- "<type> by <manufacturer>" form when no vehicle resolves.
---
--- @param ctx EntityHookContext
--- @return string
function p.getShortDescription(ctx)
	local apiData = ctx.apiData
	local vehicles = resolveVehicles(apiData)
	if #vehicles > 0 then
		return 'Vehicle module for the ' .. mw.text.listToText(vehicles)
	end
	return item.getShortDescription(ctx)
end

--- Stores the owning vehicle(s) as a queryable property so a vehicle page can
--- list its modules in the reverse direction later. A single vehicle stores a
--- scalar; multiple store a list (multi-valued). Omitted when none resolve.
---
--- @param ctx EntityHookContext
--- @return table<string, any>
function p.getStructuredData(ctx)
	local apiData = ctx.apiData
	local vehicles = resolveVehicles(apiData)
	if #vehicles == 0 then
		return {}
	end
	return { vehicle = #vehicles == 1 and vehicles[1] or vehicles }
end

-- Test-only exports. Not part of the public API.
p._internal = {
	resolveVehicles = resolveVehicles,
	vehicleCategories = vehicleCategories,
}

return p
