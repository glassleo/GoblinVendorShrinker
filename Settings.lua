local addonName, GVS = ...

GVS.TITLE = "Goblin Vendor Shrinker"

GVS.defaults = {
	size = "medium",
	money = "coins",
	thousands = "comma",
	unavailableColor = "ffff0000",
	-- How to show what the player already has: "normal", "gray", "fade", "fadegray" or "hide"
	learnedStyle = "fadegray",
	decorStyle = "fadegray",

	-- When the quantity box asks before buying
	confirm = true,
	confirmStack = false,
	confirmItems = true,
	confirmCount = 100,
	confirmPrice = true,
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

local LIST_HEIGHT = 294
local stretched = {} -- a size with rows made taller to fill a taller list

function GVS.Size()
	local size = SIZES[GVS.db.size] or SIZES[GVS.defaults.size]
	local height = GVS.ListHeight(LIST_HEIGHT)
	if height == LIST_HEIGHT then return size end

	for key, value in pairs(size) do stretched[key] = value end
	stretched.height = height / size.count
	return stretched
end

-- `kind` is "learned", "decor" or nil for something the player doesn't have yet
function GVS.Style(kind)
	if kind == "learned" then return GVS.db.learnedStyle end
	if kind == "decor" then return GVS.db.decorStyle end
	return "normal"
end

function GVS.HidesOwned()
	return GVS.db.learnedStyle == "hide" or GVS.db.decorStyle == "hide"
end

function GVS.UnavailableRGB()
	return CreateColorFromHexString(GVS.db.unavailableColor):GetRGB()
end

function GVS.LoadSettings()
	GoblinVendorShrinkerDB = GoblinVendorShrinkerDB or {}
	GVS.db = setmetatable(GoblinVendorShrinkerDB, {__index = GVS.defaults})

	-- Turning these limits off used to be saved as a value of 0
	for value, enabled in pairs({confirmCount = "confirmItems", confirmMoney = "confirmPrice"}) do
		if rawget(GVS.db, value) == 0 then
			GVS.db[value], GVS.db[enabled] = nil, false
		end
	end
end

-- Only choices that differ from the defaults are written to disk
function GVS.PruneSettings()
	for key, value in pairs(GVS.defaults) do
		if rawget(GVS.db, key) == value then GVS.db[key] = nil end
	end
end
