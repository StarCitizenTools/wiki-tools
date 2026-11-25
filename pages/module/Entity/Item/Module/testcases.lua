require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local suite = ScribuntoUnit:new()
local Module = require('Module:Entity/Item/Module')
local item = require('Module:Entity/Item')
local helpers = Module._internal
local bucketLib = require('mw.ext.bucket')

--- Hook context for direct hook calls (Module:Entity/Types EntityHookContext).
local function ctx(apiData, args, resolved)
	return { apiData = apiData, args = args or {}, resolved = resolved }
end

-- An item shaped like the Aurora Mk II DM Module: empty vehicles array, owning
-- vehicle resolved from related_items.set_name (the fallback path).
local function moduleWithSet()
	return {
		name = 'Aurora Mk II DM Module',
		type = 'Module',
		vehicles = {},
		related_items = { set_name = 'Aurora Mk II' },
	}
end

-- An item shaped like an Apollo module: populated vehicles relation listing
-- both variants (and a cruder set_name that must NOT win).
local function moduleWithVehicles()
	return {
		name = 'Apollo Tier 1 Module Left',
		type = 'Module',
		vehicles = { { name = 'Apollo Medivac' }, { name = 'Apollo Triage' } },
		related_items = { set_name = 'Apollo Tier' },
	}
end

-- resolveVehicles

function suite:testResolveVehiclesFromVehiclesRelation()
	local v = helpers.resolveVehicles(moduleWithVehicles())
	self:assertEquals(2, #v)
	self:assertEquals('Apollo Medivac', v[1])
	self:assertEquals('Apollo Triage', v[2])
end

function suite:testResolveVehiclesPrefersVehiclesOverSetName()
	-- set_name 'Apollo Tier' must be ignored when vehicles is populated.
	local v = helpers.resolveVehicles(moduleWithVehicles())
	self:assertEquals('Apollo Medivac', v[1])
end

function suite:testResolveVehiclesFallsBackToSetName()
	local v = helpers.resolveVehicles(moduleWithSet())
	self:assertEquals(1, #v)
	self:assertEquals('Aurora Mk II', v[1])
end

function suite:testResolveVehiclesDedupesAndSkipsEmpty()
	local v = helpers.resolveVehicles({
		vehicles = { { name = 'Shiv' }, { name = '' }, { name = 'Shiv' }, { foo = 1 } },
	})
	self:assertEquals(1, #v)
	self:assertEquals('Shiv', v[1])
end

function suite:testResolveVehiclesNoneResolvable()
	self:assertEquals(0, #helpers.resolveVehicles({ name = 'X' }))
	self:assertEquals(0, #helpers.resolveVehicles({ vehicles = {}, related_items = {} }))
	self:assertEquals(0, #helpers.resolveVehicles({ vehicles = 'nope' }))
	self:assertEquals(0, #helpers.resolveVehicles(nil))
end

-- getTypeInfo

function suite:testGetTypeInfoIsVehicleModules()
	local info = Module.getTypeInfo(ctx(moduleWithVehicles(), {}))
	self:assertEquals('Vehicle module', info.name)
	self:assertEquals('Vehicle modules', info.category)
	self:assertEquals(nil, info.categories)
end

-- vehicleCategories

local GALAXY = { name = 'Galaxy', manufacturer = 'Roberts Space Industries', series = 'Galaxy', novariant = true }
local GHOST = { name = 'F7C-S Hornet Ghost Mk I', manufacturer = 'Anvil Aerospace', series = 'F7 Hornet' }

function suite:testVehicleCategoriesSeriesOnlyWhenNovariant()
	self:assertDeepEquals(
		{ 'Roberts Space Industries Galaxy' },
		helpers.vehicleCategories({ 'Galaxy' }, { Galaxy = GALAXY })
	)
end

function suite:testVehicleCategoriesExclusiveModuleKeepsVariant()
	self:assertDeepEquals(
		{ 'Anvil Aerospace F7 Hornet', 'F7C-S Hornet Ghost Mk I' },
		helpers.vehicleCategories({ 'F7C-S Hornet Ghost Mk I' }, { ['F7C-S Hornet Ghost Mk I'] = GHOST })
	)
end

function suite:testVehicleCategoriesSharedModuleSeriesOnceNoVariants()
	local medivac = { name = 'Apollo Medivac', manufacturer = 'Roberts Space Industries', series = 'Apollo' }
	local triage = { name = 'Apollo Triage', manufacturer = 'Roberts Space Industries', series = 'Apollo' }
	-- The third vehicle has no page, so no row and nothing from it.
	self:assertDeepEquals(
		{ 'Roberts Space Industries Apollo' },
		helpers.vehicleCategories(
			{ 'Apollo Medivac', 'Apollo Triage', 'Apollo Triage Wikelo Sneak Special' },
			{ ['Apollo Medivac'] = medivac, ['Apollo Triage'] = triage }
		)
	)
end

function suite:testVehicleCategoriesNoSeriesVariantOnly()
	self:assertDeepEquals(
		{ 'Cutter Scout' },
		helpers.vehicleCategories({ 'Cutter Scout' }, { ['Cutter Scout'] = { manufacturer = 'Drake Interplanetary' } })
	)
end

function suite:testVehicleCategoriesNoRowContributesNothing()
	self:assertDeepEquals({}, helpers.vehicleCategories({ 'Galaxy' }, {}))
end

-- getCategories

function suite:testGetCategoriesReadsOwningVehiclesRows()
	bucketLib._reset()
	bucketLib._setRows('entity', {
		{
			page_name = 'Galaxy',
			name = 'Galaxy',
			manufacturer = 'Roberts Space Industries',
			['vehicle.series'] = 'Galaxy',
			['vehicle.novariant'] = true,
		},
	})
	local cats = Module.getCategories(ctx({ vehicles = { { name = 'Galaxy' } } }, {}))
	self:assertDeepEquals({ 'Roberts Space Industries Galaxy' }, cats)
	bucketLib._reset()
end

function suite:testGetCategoriesNoVehicleSkipsBucket()
	bucketLib._reset()
	self:assertDeepEquals({}, Module.getCategories(ctx({ type = 'Module' }, {})))
	self:assertEquals(0, #bucketLib._chains)
end

-- getSections

function suite:testGetSectionsSingleVehicle()
	local sections = Module.getSections(ctx(moduleWithSet(), {}))
	self:assertEquals(1, #sections)
	self:assertEquals('general', sections[1].key)
	self:assertEquals('Vehicle', sections[1].items[1].label)
	self:assertEquals('[[Aurora Mk II]]', sections[1].items[1].content)
end

function suite:testGetSectionsMultipleVehicles()
	local sections = Module.getSections(ctx(moduleWithVehicles(), {}))
	self:assertEquals('Vehicles', sections[1].items[1].label)
	self:assertEquals('[[Apollo Medivac]], [[Apollo Triage]]', sections[1].items[1].content)
end

function suite:testGetSectionsNoVehicle()
	self:assertEquals(0, #Module.getSections(ctx({ type = 'Module' }, {})))
end

-- getShortDescription

function suite:testGetShortDescriptionSingleVehicle()
	local apiData = moduleWithSet()
	local typeInfo = Module.getTypeInfo(ctx(apiData, {}))
	self:assertEquals(
		'Vehicle module for the Aurora Mk II',
		Module.getShortDescription({ apiData = apiData, args = {}, typeInfo = typeInfo })
	)
end

function suite:testGetShortDescriptionMultipleVehicles()
	local apiData = moduleWithVehicles()
	local typeInfo = Module.getTypeInfo(ctx(apiData, {}))
	self:assertEquals(
		'Vehicle module for the Apollo Medivac and Apollo Triage',
		Module.getShortDescription({ apiData = apiData, args = {}, typeInfo = typeInfo })
	)
end

function suite:testGetShortDescriptionNoVehicleDelegatesToItem()
	-- No vehicle → defer to Item's "<type> by <manufacturer>" composer; assert
	-- it matches Item's own output for the same inputs (delegation).
	local apiData = { type = 'Module' }
	local typeInfo = Module.getTypeInfo(ctx(apiData, {}))
	local shortDescCtx = { apiData = apiData, args = {}, typeInfo = typeInfo }
	local expected = item.getShortDescription(shortDescCtx)
	self:assertEquals(expected, Module.getShortDescription(shortDescCtx))
end

-- getStructuredData

function suite:testGetStructuredDataSingleVehicleScalar()
	self:assertEquals('Aurora Mk II', Module.getStructuredData(ctx(moduleWithSet(), {})).vehicle)
end

function suite:testGetStructuredDataMultipleVehiclesList()
	local v = Module.getStructuredData(ctx(moduleWithVehicles(), {})).vehicle
	self:assertEquals(2, #v)
	self:assertEquals('Apollo Medivac', v[1])
	self:assertEquals('Apollo Triage', v[2])
end

function suite:testGetStructuredDataNoVehicle()
	self:assertEquals(nil, Module.getStructuredData(ctx({ type = 'Module' }, {})).vehicle)
end

return suite
