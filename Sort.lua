-- The sort button and its menu
local addonName, GVS = ...

local CHOICES = { -- {mode, label, detail in yellow}
	{"default", "Default"},
	{"name", "Name", "A-Z"},
	{"priceAsc", "Price", "Low to High"},
	{"priceDesc", "Price", "High to Low"},
	{"quality", "Item Quality"},
	{"usable", "Usable First"},
}

local function Localized(text)
	return EllesmereUI and EllesmereUI.L and EllesmereUI.L(text) or text
end

local function Text(choice)
	local text, detail = Localized(choice[2]), choice[3]
	if detail then text = text .. "  |cffffd100" .. Localized(detail) .. "|r" end
	return text
end

function GVS.SortMode()
	for _, choice in ipairs(CHOICES) do
		if choice[1] == GVS.db.sort then return choice[1] end
	end
	return "default"
end

local function SetSortMode(mode)
	GVS.db.sort = mode ~= "default" and mode or nil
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
		-- Asked through GVS, so the list is sorted again once the item has loaded
		quality = link and select(2, GVS.ItemInfo(link)) or -1,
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

-- EllesmereUI's own pieces are used when its look is on
local function Ellesmere()
	return GVS.UsesEllesmere() and EllesmereUI or nil
end

-- The icon takes an accent color while a sort order is chosen
local function Paint(button)
	local theirs = Ellesmere()
	local shade = theirs and 0.65 or 1
	local r, g, b = shade, shade, shade
	if GVS.SortMode() ~= "default" then
		r, g, b = 1, 0.82, 0 -- the game's gold
		if theirs and theirs.GetAccentColor then r, g, b = theirs.GetAccentColor() end
	end
	button.Icon:SetVertexColor(r, g, b)
end

local function Pick(button, mode, onChange)
	if mode == GVS.SortMode() then return end
	SetSortMode(mode)
	Paint(button)
	onChange()
end

-- EllesmereUI's menu closes again when it is asked for while open
local function OpenEllesmereMenu(button, onChange)
	if EllesmereUI.HideWidgetTooltip then EllesmereUI.HideWidgetTooltip() end
	local choices = {}
	for number, choice in ipairs(CHOICES) do
		choices[number] = {
			text = Text(choice),
			noLoc = true,
			isActive = choice[1] == GVS.SortMode(),
			onClick = function() Pick(button, choice[1], onChange) end,
		}
	end
	EllesmereUI.ShowContextMenu(button, choices, {below = true, fontKey = "blizzardSkin"})
end

local function OnEnter(button)
	local theirs = Ellesmere()
	if theirs and theirs.ShowWidgetTooltip then
		theirs.ShowWidgetTooltip(button, Localized("Sort items"))
	else
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:SetText("Sort items")
		GameTooltip:Show()
	end
end

local function OnLeave()
	local theirs = Ellesmere()
	if theirs and theirs.HideWidgetTooltip then theirs.HideWidgetTooltip() end
	GameTooltip:Hide()
end

function GVS.CreateSortButton(parent, onChange)
	-- In the game's look it is a bare gear, like the settings button in the spellbook
	local theirs = Ellesmere()
	-- The game's menu needs its own kind of button, which closes it again on a second click
	local button = CreateFrame(theirs and "Button" or "DropdownButton", nil, parent,
		theirs and "UIPanelButtonTemplate" or nil)
	button:SetSize(22, 22)
	button.Icon = button:CreateTexture(nil, "OVERLAY")
	button.Icon:SetPoint("CENTER")

	if theirs then
		-- In the corner, where EllesmereUI has it
		button:SetPoint("RIGHT", MerchantFrame, "TOPRIGHT", -11, -42)
		button.Icon:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\icons\\settings.png")
		button.Icon:SetSize(14, 14)
	else
		-- Right of the class filter, which gives up some width for it and for the search box
		local filter = MerchantFrame.FilterDropdown
		filter:ClearAllPoints()
		filter:SetPoint("TOPRIGHT", MerchantFrame, "TOPRIGHT", -35, -30)
		filter:SetWidth(130)
		button:SetPoint("LEFT", filter, "RIGHT", 2, 0)
		button.Icon:SetAtlas("questlog-icon-setting", true)

		local glow = button:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAtlas("questlog-icon-setting", true)
		glow:SetPoint("CENTER")
		glow:SetBlendMode("ADD")
		glow:SetAlpha(0.4)
	end

	if theirs then
		button:SetScript("OnClick", function(self) OpenEllesmereMenu(self, onChange) end)
	else
		button:SetupMenu(function(_, root)
			for _, choice in ipairs(CHOICES) do
				root:CreateRadio(Text(choice), function() return GVS.SortMode() == choice[1] end,
					function() Pick(button, choice[1], onChange) end)
			end
		end)
	end
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", OnLeave)
	GVS.Skin("sortbutton", button)
	Paint(button)
	return button
end
