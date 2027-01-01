-- The sort button and its menu, which take the look of the chosen style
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


--[[ Our own menu, for a style we draw ourselves ]]

local MENU_WIDTH, LINE_HEIGHT, MENU_PAD = 160, 18, 5
local menu

local function CreateMenu(palette)
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:Hide()
	frame:SetSize(MENU_WIDTH, #CHOICES * LINE_HEIGHT + 2 * MENU_PAD)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame.palette = palette

	local border = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	border:SetAllPoints()
	border:SetColorTexture(unpack(palette.border))
	local back = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
	back:SetPoint("TOPLEFT", 1, -1)
	back:SetPoint("BOTTOMRIGHT", -1, 1)
	back:SetColorTexture(unpack(palette.panel))

	frame.lines = {}
	for number, choice in ipairs(CHOICES) do
		local line = CreateFrame("Button", nil, frame)
		line:SetHeight(LINE_HEIGHT)
		line:SetPoint("TOPLEFT", 1, -MENU_PAD - (number - 1) * LINE_HEIGHT)
		line:SetPoint("RIGHT", -1, 0)

		local hover = line:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.08)

		line.label = line:CreateFontString(nil, "ARTWORK", GVS.Font("GameFontHighlightSmall"))
		line.label:SetPoint("LEFT", 9, 0)
		line.label:SetText(choice[2])
		line.mode = choice[1]
		line:SetScript("OnClick", function(self)
			frame:Hide()
			frame.pick(self.mode)
		end)
		frame.lines[number] = line
	end

	-- A click anywhere else closes it
	frame:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
	frame:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
	frame:SetScript("OnEvent", function(self)
		if not self:IsMouseOver() and not self.owner:IsMouseOver() then self:Hide() end
	end)
	return frame
end

local function ToggleMenu(button, palette, pick)
	if menu and menu:IsShown() then
		menu:Hide()
		return
	end
	if not menu or menu.palette ~= palette then menu = CreateMenu(palette) end

	menu.owner, menu.pick = button, pick
	for _, line in ipairs(menu.lines) do
		local r, g, b = 1, 1, 1
		if line.mode == GVS.SortMode() then r, g, b = unpack(palette.accent) end
		line.label:SetTextColor(r, g, b)
	end
	menu:ClearAllPoints()
	menu:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -2)
	menu:Show()
end


--[[ The button ]]

-- EllesmereUI's own pieces are used when that style is on and it is installed
local function Ellesmere()
	return GVS.ActiveStyle() == "ellesmere" and EllesmereUI or nil
end

-- The icon takes the style's accent color while a sort order is chosen
local function Paint(button)
	local r, g, b = 0.65, 0.65, 0.65
	if button.bare then r, g, b = 1, 1, 1 end
	if GVS.SortMode() ~= "default" then
		local theirs = Ellesmere()
		if theirs and theirs.GetAccentColor then
			r, g, b = theirs.GetAccentColor()
		else
			r, g, b = GVS.AccentColor()
		end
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

	local theirs = Ellesmere()
	if theirs and theirs.ShowContextMenu then
		if theirs.HideWidgetTooltip then theirs.HideWidgetTooltip() end
		local choices = {}
		for number, choice in ipairs(CHOICES) do
			choices[number] = {
				text = Localized(choice[2]),
				noLoc = true,
				isActive = choice[1] == GVS.SortMode(),
				onClick = function() Pick(choice[1]) end,
			}
		end
		theirs.ShowContextMenu(button, choices, {below = true, fontKey = "blizzardSkin"})
		return
	end

	local palette = GVS.OwnPalette()
	if palette then
		ToggleMenu(button, palette, Pick)
		return
	end

	-- The game's menu, which other interfaces restyle along with the rest of theirs
	MenuUtil.CreateContextMenu(button, function(_, root)
		for _, choice in ipairs(CHOICES) do
			root:CreateRadio(choice[2], function() return GVS.SortMode() == choice[1] end,
				function() Pick(choice[1]) end)
		end
	end)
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

-- `beside` is the search box
function GVS.CreateSortButton(parent, beside, onChange)
	-- In the game's own look it is a bare gear, like the settings button in the spellbook
	local bare = GVS.ActiveStyle() == "default"
	local button = CreateFrame("Button", nil, parent, not bare and "UIPanelButtonTemplate" or nil)
	button.bare = bare
	button:SetSize(22, 22)
	if GVS.ActiveStyle() == "ellesmere" then
		-- In the corner, where EllesmereUI has it
		button:SetPoint("RIGHT", MerchantFrame, "TOPRIGHT", -11, -42)
	else
		button:SetPoint("LEFT", beside, "RIGHT", 4, 0)
	end

	button.Icon = button:CreateTexture(nil, "OVERLAY")
	button.Icon:SetTexture(Ellesmere() and "Interface\\AddOns\\EllesmereUI\\media\\icons\\settings.png"
		or "Interface\\Buttons\\UI-OptionsButton")
	button.Icon:SetSize(14, 14)
	button.Icon:SetPoint("CENTER")
	if bare then
		button.Icon:SetAtlas("questlog-icon-setting", true)

		local glow = button:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAtlas("questlog-icon-setting", true)
		glow:SetPoint("CENTER")
		glow:SetBlendMode("ADD")
		glow:SetAlpha(0.4)
	end

	button:SetScript("OnClick", function(self) OpenMenu(self, onChange) end)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", OnLeave)
	button:SetScript("OnHide", function()
		if menu then menu:Hide() end
	end)
	GVS.Skin("sortbutton", button)
	Paint(button)
	return button
end
