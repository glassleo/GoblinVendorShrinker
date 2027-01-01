-- The sort button of the EllesmereUI style. It looks and behaves like the one on
-- EllesmereUI's own vendor window, and with EllesmereUI installed it shares its setting.
local addonName, GVS = ...

local CHOICES = { -- {mode, label}
	{"default", "Default"},
	{"name", "Name (A-Z)"},
	{"priceAsc", "Price (Low to High)"},
	{"priceDesc", "Price (High to Low)"},
	{"quality", "Item Quality"},
	{"usable", "Usable First"},
}

local function Localized(text)
	return EllesmereUI and EllesmereUI.L and EllesmereUI.L(text) or text
end

local function Settings()
	if EllesmereUI and EllesmereUIDB then return EllesmereUIDB, "merchantListSort" end
	return GVS.db, "sort"
end

-- "default" in every other style
function GVS.SortMode()
	if GVS.ActiveStyle() ~= "ellesmere" then return "default" end

	local db, key = Settings()
	for _, choice in ipairs(CHOICES) do
		if choice[1] == db[key] then return choice[1] end
	end
	return "default"
end

local function SetSortMode(mode)
	local db, key = Settings()
	db[key] = mode ~= "default" and mode or nil
end


--[[ Sorting ]]

local function Name(a, b)
	if strcmputf8i then return strcmputf8i(a.name, b.name) end
	return a.name == b.name and 0 or a.name < b.name and -1 or 1
end

-- Things that don't cost money at all go last, in either direction
local function Price(a, b, descending)
	if a.price == b.price then return 0 end
	if not a.price then return 1 end
	if not b.price then return -1 end
	if descending then return b.price - a.price end
	return a.price - b.price
end

local COMPARE = {
	name = Name,
	priceAsc = Price,
	priceDesc = function(a, b) return Price(a, b, true) end,
	quality = function(a, b) return b.quality - a.quality end,
	usable = function(a, b) return a.restricted - b.restricted end,
}

local function Describe(index)
	local info = C_MerchantFrame.GetItemInfo(index) or {}
	local link = GetMerchantItemLink(index)
	local price = info.price
	if info.hasExtendedCost and price == 0 then price = nil end
	local restricted = info.isUsable == false
		or (info.isPurchasable == false and info.numAvailable ~= 0)

	return {
		index = index,
		name = info.name or "",
		price = price,
		quality = link and select(3, C_Item.GetItemInfo(link)) or -1,
		restricted = restricted and 1 or 0,
	}
end

-- Puts a list of vendor item indexes in the chosen order
function GVS.Sort(indexes)
	local compare = COMPARE[GVS.SortMode()]
	if not compare then return end

	local items = {}
	for number, index in ipairs(indexes) do items[number] = Describe(index) end
	table.sort(items, function(a, b)
		local order = compare(a, b)
		if order == 0 then return a.index < b.index end
		return order < 0
	end)
	for number, item in ipairs(items) do indexes[number] = item.index end
end


--[[ The button ]]

local function Paint(button)
	local r, g, b = 0.65, 0.65, 0.65
	if GVS.SortMode() ~= "default" and EllesmereUI and EllesmereUI.GetAccentColor then
		r, g, b = EllesmereUI.GetAccentColor()
	end
	button.Icon:SetVertexColor(r, g, b)
end

local function OpenMenu(button, onChange)
	local function Pick(mode)
		if mode == GVS.SortMode() then return end
		SetSortMode(mode)
		Paint(button)
		onChange()
	end

	if EllesmereUI and EllesmereUI.ShowContextMenu then
		if EllesmereUI.HideWidgetTooltip then EllesmereUI.HideWidgetTooltip() end
		local choices = {}
		for number, choice in ipairs(CHOICES) do
			choices[number] = {
				text = Localized(choice[2]),
				noLoc = true,
				isActive = choice[1] == GVS.SortMode(),
				onClick = function() Pick(choice[1]) end,
			}
		end
		EllesmereUI.ShowContextMenu(button, choices, {below = true, fontKey = "blizzardSkin"})
		return
	end

	MenuUtil.CreateContextMenu(button, function(_, root)
		for _, choice in ipairs(CHOICES) do
			root:CreateRadio(choice[2], function() return GVS.SortMode() == choice[1] end,
				function() Pick(choice[1]) end)
		end
	end)
end

local function OnEnter(button)
	if EllesmereUI and EllesmereUI.ShowWidgetTooltip then
		EllesmereUI.ShowWidgetTooltip(button, Localized("Sort items"))
	else
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:SetText("Sort items")
	end
end

local function OnLeave()
	if EllesmereUI and EllesmereUI.HideWidgetTooltip then EllesmereUI.HideWidgetTooltip() end
	GameTooltip:Hide()
end

function GVS.CreateSortButton(parent, onChange)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(22, 22)
	button:SetPoint("RIGHT", MerchantFrame, "TOPRIGHT", -11, -42)

	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetTexture(EllesmereUI and "Interface\\AddOns\\EllesmereUI\\media\\icons\\settings.png"
		or "Interface\\Buttons\\UI-OptionsButton")
	button.Icon:SetSize(14, 14)
	button.Icon:SetPoint("CENTER")

	button:SetScript("OnClick", function(self) OpenMenu(self, onChange) end)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", OnLeave)
	GVS.Skin("sortbutton", button)
	Paint(button)
	return button
end
