local addonName, GVS = ...

GVS.TITLE = "Goblin Vendor Shrinker"

GVS.defaults = {
	size = "medium",
	masque = true, -- does nothing without Masque
	qualityBorder = true,
	money = "coins",
	unavailableColor = "ffff0000",
	-- What to do with what the player already has: "normal", "gray" or "hide"
	learnedStyle = "gray", -- cosmetics and heirlooms
	recipeStyle = "gray",
	decorStyle = "gray",
	knownLast = false, -- known and owned items go to the bottom of the list
	ownedLook = "fadegray", -- what grayed out means: "gray", "fade" or "fadegray"

	altClick = "dialog", -- "dialog" opens the quantity box on a full stack, "buy" buys it, "off" does nothing

	-- When to ask before buying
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
		count = 14, height = 21, icon = 19, step = 5, nameLines = 2,
		nameFont = "GameFontNormalSmall", priceFont = "NumberFontNormal",
	},
	medium = {
		count = 10, height = 29.4, icon = 27, step = 4, nameLines = 2,
		nameFont = "GameFontNormalSmall2", priceFont = "NumberFontNormal",
	},
	large = {
		count = 7, height = 42, icon = 36, step = 3, nameLines = 3,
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

local CHOICES = {learned = "learnedStyle", recipe = "recipeStyle", decor = "decorStyle"}

-- What the player wants done with things of a kind: "learned", "recipe", "decor" or nil for
-- something they don't have yet
function GVS.Choice(kind)
	return kind and GVS.db[CHOICES[kind]] or "normal"
end

-- How a listed thing of a kind looks: "normal", "gray", "fade" or "fadegray". Things set to be
-- hidden that are listed anyway are grayed out.
function GVS.Style(kind)
	if GVS.Choice(kind) == "normal" then return "normal" end
	return GVS.db.ownedLook
end

function GVS.HidesOwned()
	for _, key in pairs(CHOICES) do
		if GVS.db[key] == "hide" then return true end
	end
	return false
end

function GVS.UnavailableRGB()
	return CreateColorFromHexString(GVS.db.unavailableColor):GetRGB()
end

function GVS.LoadSettings()
	GoblinVendorShrinkerDB = GoblinVendorShrinkerDB or {}
	GVS.db = setmetatable(GoblinVendorShrinkerDB, {__index = GVS.defaults})

	-- Each kind used to have a look of its own
	for _, key in ipairs({"learnedStyle", "decorStyle"}) do
		local old = rawget(GVS.db, key)
		if old == "fade" or old == "fadegray" then
			GVS.db.ownedLook = rawget(GVS.db, "ownedLook") or old
			GVS.db[key] = nil
		end
	end

	GVS.db.thousands = nil -- no longer an option
	GVS.db.largeIcons, GVS.db.masqueLarge = nil, nil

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
