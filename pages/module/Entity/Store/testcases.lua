require('strict')

local ScribuntoUnit = require('Module:ScribuntoUnit')
local Store = require('Module:Entity/Store')
local bucketLib = require('mw.ext.bucket')

local suite = ScribuntoUnit:new()

local MANIFEST = {
	['%kinds'] = { Vehicle = { 'entity', 'vehicle', 'vehicle_stats' }, Item = { 'entity', 'item_component' } },
	['Uuid'] = { type = 'TEXT', bucket = 'entity', field = 'uuid', index = true },
	['Name'] = { type = 'TEXT', bucket = 'entity', field = 'name' },
	['Size'] = { type = 'INTEGER', bucket = 'entity', field = 'size', index = true },
	['Image'] = { type = 'TEXT', bucket = 'entity', field = 'image' },
	['Effects'] = { type = 'TEXT', bucket = 'entity', field = 'effects', index = true, repeated = true },
	['Mass'] = { type = 'INTEGER', bucket = 'vehicle', field = 'mass' },
	['Role'] = { type = 'TEXT', bucket = 'vehicle', field = 'role', index = true },
	['Scm speed'] = {
		type = 'DOUBLE',
		bucket = { Item = 'item_component', Vehicle = 'vehicle_stats' },
		field = 'scm_speed',
	},
	['Maximum temperature'] = {
		type = 'DOUBLE',
		bucket = 'item_component',
		field = 'maximum_temperature',
	},
	['Modifier laser instability'] = {
		type = 'DOUBLE',
		bucket = 'item_tool',
		field = 'modifier_laser_instability',
	},
}

local COMPANY_MANIFEST = {
	['%kinds'] = { Company = { 'entity', 'company' } },
	Industry = { type = 'TEXT', bucket = 'company', field = 'industry', index = true, repeated = true },
	['Subject type'] = { type = 'TEXT', bucket = 'entity', field = 'subject_type', index = true },
}

-- Mirrors Module:WearableSet/properties.json's shape (not its full field list):
-- the third manifest Store searches, kind-keyed like Vehicle/Item above.
local WEARABLE_MANIFEST = {
	['%kinds'] = { ['Wearable set'] = { 'entity', 'wearable_set' } },
	Classification = { type = 'TEXT', bucket = 'wearable_set', field = 'classification', index = true },
	['Maximum temperature'] = { type = 'DOUBLE', bucket = 'wearable_set', field = 'max_temperature' },
}

-- ScribuntoUnit (pages/module/ScribuntoUnit) has no automatic per-test fixture
-- hook: `runSuite` only invokes functions named `test*`. The runner also never
-- reloads modules between suites, so a bare `Store._internal.setManifests(...)`
-- would leak the fake manifests into every suite that requires Store
-- afterwards. withManifest() installs the fake manifests and a clean bucketLib
-- recorder for the duration of `fn`, then always restores the real manifests
-- (setManifests(nil), which re-triggers the lazy properties.json loads) before
-- propagating any assertion failure from `fn`.
local function withManifest(fn)
	bucketLib._reset()
	Store._internal.setManifests({ MANIFEST, COMPANY_MANIFEST, WEARABLE_MANIFEST })
	local ok, err = pcall(fn)
	Store._internal.setManifests(nil)
	if not ok then
		error(err, 0)
	end
end

function suite:testSelfIdentity()
	withManifest(function()
		bucketLib._setRows('entity', { { page_name = 'Test', uuid = 'abc-123', kind = 'Vehicle' } })
		local uuid, kind = Store.selfIdentity()
		self:assertEquals('abc-123', uuid)
		self:assertEquals('Vehicle', kind)
		self:assertEquals(1, #bucketLib._chains)
		local chain = bucketLib._chains[1]
		self:assertDeepEquals({ 'page_name', 'uuid', 'kind' }, chain.select)
		self:assertDeepEquals({ { 'page_name', '=', 'Test' } }, chain.where)
		self:assertEquals(10, chain.limit)
	end)
end

function suite:testSelfUuidReturnsOnlyTheUuid()
	withManifest(function()
		bucketLib._setRows('entity', { { page_name = 'Test', uuid = 'abc-123', kind = 'Vehicle' } })
		self:assertEquals(1, select('#', Store.selfUuid()))
		self:assertEquals('abc-123', Store.selfUuid())
	end)
end

function suite:testSelfIdentityKindWithoutUuid()
	withManifest(function()
		bucketLib._setRows('entity', { { page_name = 'Test', uuid = '', kind = 'Vehicle' } })
		local uuid, kind = Store.selfIdentity()
		self:assertEquals(nil, uuid)
		self:assertEquals('Vehicle', kind)
	end)
end

function suite:testSelfIdentityMissing()
	withManifest(function()
		self:assertEquals(nil, Store.selfIdentity())
	end)
end

--- selfIdentity runs on every {{Entity}} invocation; a Bucket infrastructure
--- failure must degrade to nil (already a valid answer), not error the page.
function suite:testSelfIdentityContainsBucketFailure()
	withManifest(function()
		bucketLib._failNext = true
		self:assertEquals(nil, Store.selfIdentity())
	end)
end

--- The write side only ever puts rows for main-namespace pages, so a Talk:/
--- Template:/... page sharing a mainspace entity's title text must not read
--- that entity's uuid as its own.
function suite:testSelfIdentityNonMainNamespaceIsNil()
	withManifest(function()
		bucketLib._setRows('entity', { { page_name = 'Test', uuid = 'abc-123' } })
		local originalGetCurrentTitle = mw.title.getCurrentTitle
		mw.title.getCurrentTitle = function()
			return { namespace = 2, nsText = 'User', text = 'Test', fullText = 'User:Test' }
		end
		local ok, err = pcall(function()
			self:assertEquals(nil, Store.selfIdentity())
			self:assertEquals(0, #bucketLib._chains)
		end)
		mw.title.getCurrentTitle = originalGetCurrentTitle
		if not ok then
			error(err, 0)
		end
	end)
end

function suite:testSelfValue()
	withManifest(function()
		bucketLib._setRows('wearable_set', { { page_name = 'Test', classification = 'Heavy armor' } })
		self:assertEquals('Heavy armor', Store.selfValue('Classification'))
		local chain = bucketLib._chains[1]
		self:assertEquals('wearable_set', chain.bucket)
		self:assertDeepEquals({ 'page_name', 'classification' }, chain.select)
		self:assertDeepEquals({ { 'page_name', '=', 'Test' } }, chain.where)
		self:assertEquals(10, chain.limit)
	end)
end

--- Bucket matches page_name case-insensitively, so the query returns the row
--- of a title that differs only in case; that row is another page's.
function suite:testSelfValueSkipsACaseVariantRow()
	withManifest(function()
		bucketLib._setRows('wearable_set', {
			{ page_name = 'TEST', classification = 'Light armor' },
			{ page_name = 'Test', classification = 'Heavy armor' },
		})
		self:assertEquals('Heavy armor', Store.selfValue('Classification'))
	end)
end

function suite:testSelfIdentityIsNilWhenOnlyACaseVariantHasARow()
	withManifest(function()
		bucketLib._setRows('entity', { { page_name = 'TEST', uuid = 'abc-123' } })
		self:assertEquals(nil, Store.selfIdentity())
	end)
end

function suite:testSelfValueMissing()
	withManifest(function()
		self:assertEquals(nil, Store.selfValue('Classification'))
	end)
end

--- selfValue is a best-effort caller like selfIdentity: a Bucket infrastructure
--- failure must degrade to nil, not error the page.
function suite:testSelfValueContainsBucketFailure()
	withManifest(function()
		bucketLib._failNext = true
		self:assertEquals(nil, Store.selfValue('Classification'))
	end)
end

--- selfValues is the repeated-field counterpart: a repeated column comes back
--- as an array, which selfValue rejects, so a caller that wants one needs this.
function suite:testSelfValuesReturnsTheList()
	withManifest(function()
		bucketLib._setRows(
			'wearable_set',
			{ { page_name = 'Test', classification = { 'Heavy armor', 'Light armor' } } }
		)
		self:assertDeepEquals({ 'Heavy armor', 'Light armor' }, Store.selfValues('Classification'))
	end)
end

--- A single-valued column is not a list, so selfValues declines it rather than
--- wrapping it: the two accessors must not silently cover for each other.
function suite:testSelfValuesRejectsAScalar()
	withManifest(function()
		bucketLib._setRows('wearable_set', { { page_name = 'Test', classification = 'Heavy armor' } })
		self:assertEquals(nil, Store.selfValues('Classification'))
	end)
end

function suite:testSelfValuesDropsEmptyEntriesAndNilsAnEmptyList()
	withManifest(function()
		bucketLib._setRows(
			'wearable_set',
			{ { page_name = 'Test', classification = { 'Heavy armor', '', 'Light armor' } } }
		)
		self:assertDeepEquals({ 'Heavy armor', 'Light armor' }, Store.selfValues('Classification'))
	end)
	withManifest(function()
		bucketLib._setRows('wearable_set', { { page_name = 'Test', classification = {} } })
		self:assertEquals(nil, Store.selfValues('Classification'))
	end)
end

--- Same best-effort contract as selfValue: infrastructure failure degrades to
--- nil rather than erroring the page.
function suite:testSelfValuesContainsBucketFailure()
	withManifest(function()
		bucketLib._failNext = true
		self:assertEquals(nil, Store.selfValues('Classification'))
	end)
end

--- An unresolvable displayName is nil with no query attempted, the same as an
--- unresolvable kind for resolve() itself.
function suite:testSelfValueUnresolvableIsNil()
	withManifest(function()
		self:assertEquals(nil, Store.selfValue('No such property'))
		self:assertEquals(0, #bucketLib._chains)
	end)
end

function suite:testResolveUuidsBatchesAndMaps()
	withManifest(function()
		bucketLib._setRows('entity', {
			{ uuid = 'u1', page_name = 'A', image = 'A.png' },
			{ uuid = 'u2', page_name = 'B' },
		})
		local uuids = {}
		for i = 1, 60 do
			uuids[i] = 'u' .. i
		end
		local map = Store.resolveUuids(uuids)
		self:assertEquals(2, #bucketLib._chains)
		self:assertEquals(50, #bucketLib._chains[1].where[1])
		self:assertDeepEquals({ page = 'A', image = 'A.png' }, map.u1)
		self:assertDeepEquals({ page = 'B' }, map.u2)
		self:assertEquals(nil, map.u3)
	end)
end

function suite:testResolveUuidsEmpty()
	withManifest(function()
		self:assertDeepEquals({}, Store.resolveUuids({}))
		self:assertEquals(0, #bucketLib._chains)
	end)
end

function suite:testResolvePagesMapsJoinedFields()
	withManifest(function()
		bucketLib._setRows('entity', {
			{
				page_name = 'Avenger Titan',
				name = 'Avenger Titan',
				manufacturer = 'Aegis Dynamics',
				image = 'Avenger Titan.png',
				['vehicle.role'] = 'Combat',
				['vehicle.series'] = 'Avenger',
				['vehicle.novariant'] = true,
			},
			{ page_name = 'Freelancer', name = 'Freelancer' },
		})
		local map = Store.resolvePages({ 'Avenger Titan', 'Freelancer' })
		local chain = bucketLib._chains[1]
		self:assertDeepEquals({
			'page_name',
			'name',
			'manufacturer',
			'image',
			'vehicle.role',
			'vehicle.series',
			'vehicle.novariant',
		}, chain.select)
		self:assertDeepEquals({ { 'vehicle', 'vehicle.page_name', 'entity.page_name' } }, chain.join)
		self:assertDeepEquals({
			name = 'Avenger Titan',
			manufacturer = 'Aegis Dynamics',
			role = 'Combat',
			image = 'Avenger Titan.png',
			series = 'Avenger',
			novariant = true,
		}, map['Avenger Titan'])
		self:assertDeepEquals({ name = 'Freelancer' }, map['Freelancer'])
	end)
end

function suite:testResolvePagesBatches()
	withManifest(function()
		local names = {}
		for i = 1, 51 do
			names[i] = 'Page ' .. i
		end
		Store.resolvePages(names)
		self:assertEquals(2, #bucketLib._chains)
		self:assertEquals(50, #bucketLib._chains[1].where[1])
		self:assertEquals(50, bucketLib._chains[1].limit)
		self:assertEquals(1, #bucketLib._chains[2].where[1])
		self:assertEquals(1, bucketLib._chains[2].limit)
	end)
end

function suite:testResolvePagesEmpty()
	withManifest(function()
		self:assertDeepEquals({}, Store.resolvePages({}))
		self:assertEquals(0, #bucketLib._chains)
	end)
end

--- Each batch is its own pcall, unlike resolveUuids (loud, contained by its
--- caller): a Bucket failure on one batch must still yield an empty map, not
--- a red error, since its readers call it directly with no pcall of their own.
function suite:testResolvePagesContainsBucketFailure()
	withManifest(function()
		bucketLib._failNext = true
		self:assertDeepEquals({}, Store.resolvePages({ 'Avenger Titan' }))
	end)
end

--- Store must resolve `mw.ext.bucket` fresh on every call, not cache the table
--- `require('mw.ext.bucket')` returned at module load. Swap in a second, distinct
--- recorder as mw.ext.bucket and confirm the chain lands there, not on the
--- module-load-time recorder the suites hold as `bucketLib`.
function suite:testUsesMwExtBucketNotRequire()
	local originalMwExtBucket = mw.ext.bucket
	local secondRecorder = { _chains = {} }
	local function secondBuilder(name)
		local chain = { bucket = name, select = {}, where = {}, limit = nil }
		secondRecorder._chains[#secondRecorder._chains + 1] = chain
		local b = {}
		function b.select(...)
			for _, s in ipairs({ ... }) do
				chain.select[#chain.select + 1] = s
			end
			return b
		end
		function b.where(...)
			for _, w in ipairs({ ... }) do
				chain.where[#chain.where + 1] = w
			end
			return b
		end
		function b.limit(n)
			chain.limit = n
			return b
		end
		function b.run()
			return {}
		end
		return b
	end
	setmetatable(secondRecorder, {
		__call = function(_, name)
			return secondBuilder(name)
		end,
	})

	bucketLib._reset()
	mw.ext.bucket = secondRecorder
	local ok, err = pcall(function()
		Store.selfIdentity()
		self:assertEquals(1, #secondRecorder._chains)
		self:assertEquals(0, #bucketLib._chains)
	end)
	mw.ext.bucket = originalMwExtBucket
	if not ok then
		error(err, 0)
	end
end

--- pageValue reads ANOTHER page's row: a place with no location record
--- inherits its curated parent's stored Jurisdiction through it.
function suite:testPageValueReadsTheNamedPage()
	withManifest(function()
		bucketLib._setRows('wearable_set', { { page_name = 'Area18', classification = 'Heavy armor' } })
		self:assertEquals('Heavy armor', Store.pageValue('Area18', 'Classification'))
		local chain = bucketLib._chains[1]
		self:assertDeepEquals({ { 'page_name', '=', 'Area18' } }, chain.where)
		self:assertEquals(10, chain.limit)
	end)
end

function suite:testPageValueIgnoresEmptyPage()
	withManifest(function()
		bucketLib._setRows('wearable_set', { { page_name = 'Area18', classification = 'Heavy armor' } })
		self:assertEquals(nil, Store.pageValue('', 'Classification'))
		self:assertEquals(nil, Store.pageValue(nil, 'Classification'))
	end)
end

--- The runner's mw.title.new always answers namespace 0, so the guard is
--- exercised through a title that reports another namespace.
function suite:testPageValueIgnoresNonMainspace()
	withManifest(function()
		bucketLib._setRows('wearable_set', { { page_name = 'Area18', classification = 'Heavy armor' } })
		local saved = mw.title.new
		mw.title.new = function(text)
			return { text = text, namespace = 10 }
		end
		local ok, value = pcall(Store.pageValue, 'Template:Area18', 'Classification')
		mw.title.new = saved
		self:assertTrue(ok, tostring(value))
		self:assertEquals(nil, value)
	end)
end

function suite:testPageValueContainsBucketFailure()
	withManifest(function()
		bucketLib._failNext = true
		self:assertEquals(nil, Store.pageValue('Area18', 'Classification'))
	end)
end

--- StructuredData stores a PAGE value as its redirect target, so a lookup by
--- a redirect's own title must follow it or it finds no row.
function suite:testPageValueFollowsARedirect()
	withManifest(function()
		bucketLib._setRows('wearable_set', { { page_name = 'Area18', classification = 'Heavy armor' } })
		local saved = mw.title.new
		mw.title.new = function(text)
			return { text = text, namespace = 0, redirectTarget = { text = 'Area18', namespace = 0 } }
		end
		local ok, value = pcall(Store.pageValue, 'Area 18', 'Classification')
		mw.title.new = saved
		self:assertTrue(ok, tostring(value))
		self:assertEquals('Heavy armor', value)
		self:assertDeepEquals({ { 'page_name', '=', 'Area18' } }, bucketLib._chains[1].where)
	end)
end

return suite
