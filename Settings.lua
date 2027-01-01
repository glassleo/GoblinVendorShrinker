local addonName, GVS = ...

GVS.TITLE = "Goblin Vendor Shrinker"

GVS.defaults = {
	size = "medium",
	money = "coins",
	thousands = "comma",
	unavailableColor = "ffff0000",
	grayLearned = true,

	-- When the quantity box asks before buying. 0 turns a limit off.
	confirm = true,
	confirmStack = false,
	confirmCount = 200,
	confirmMoney = 1000 * 10000, -- in copper
	confirmCurrency = true,
}

-- The rows always fill the same height, so bigger rows means fewer of them
local SIZES = {
	small = {
		count = 14, height = 21, icon = 17, step = 5, nameLines = 2,
		nameFont = "GameFontNormalSmall", priceFont = "NumberFontNormal",
	},
	medium = {
		count = 10, height = 29.4, icon = 24, step = 4, nameLines = 2,
		nameFont = "GameFontNormalSmall2", priceFont = "NumberFontNormal",
	},
	large = {
		count = 7, height = 42, icon = 34, step = 3, nameLines = 3,
		nameFont = "GameFontNormal", priceFont = "NumberFontNormalLarge",
	},
}

function GVS.Size()
	return SIZES[GVS.db.size] or SIZES[GVS.defaults.size]
end

function GVS.UnavailableRGB()
	return CreateColorFromHexString(GVS.db.unavailableColor):GetRGB()
end

function GVS.LoadSettings()
	GoblinVendorShrinkerDB = GoblinVendorShrinkerDB or {}
	GVS.db = setmetatable(GoblinVendorShrinkerDB, {__index = GVS.defaults})
end

-- Only choices that differ from the defaults are written to disk
function GVS.PruneSettings()
	for key, value in pairs(GVS.defaults) do
		if rawget(GVS.db, key) == value then GVS.db[key] = nil end
	end
end
