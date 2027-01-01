-- Makes the vendor list, and the vendor window around it, look like other interfaces.
--
-- When the chosen interface is installed, its own skinning functions do the work where it
-- has them, and it keeps skinning the vendor window itself. When it isn't installed, we
-- draw a flat look in its colors, using nothing but plain color textures.
local addonName, GVS = ...

GVS.styles = {
	{"auto", "Automatic"},
	{"default", "Blizzard (Default)"},
	{"ellesmere", "EllesmereUI"},
	{"elvui", "ElvUI"},
	{"gw2", "GW2 UI"},
	{"ndui", "NDui"},
	{"aurora", "Aurora"},
}

local function ClassColor()
	local _, class = UnitClass("player")
	local color = C_ClassColor.GetClassColor(class)
	return {color.r, color.g, color.b}
end

-- The interfaces that Automatic can match. Whole interfaces come before Aurora, which only
-- restyles Blizzard's windows.
local INSTALLED = {
	{"ellesmere", function() return EllesmereUI ~= nil end},
	{"elvui", function() return ElvUI ~= nil end},
	{"gw2", function() return C_AddOns.IsAddOnLoaded("GW2_UI") end},
	{"ndui", function() return NDui ~= nil end},
	{"aurora", function() return Aurora ~= nil end},
}

-- EllesmereUI can keep the vendor window in the game's own art (its Blizzard style), or
-- leave it alone altogether. Its flat look doesn't belong there.
local function EllesmereKeepsGameArt()
	local style = EllesmereUI and EllesmereUI.GetBlizzWindowStyle
		and EllesmereUI.GetBlizzWindowStyle("merchant")
	return style == "blizzard" or style == "off"
end

-- The style of the installed interface
function GVS.AutoStyle()
	for _, interface in ipairs(INSTALLED) do
		if interface[2]() then
			if interface[1] == "ellesmere" and EllesmereKeepsGameArt() then return "default" end
			return interface[1]
		end
	end
	return "default"
end

-- The style to draw
function GVS.ActiveStyle()
	if GVS.db.style == "auto" then return GVS.AutoStyle() end
	if GVS.db.style == "ellesmere" and EllesmereKeepsGameArt() then return "default" end
	return GVS.db.style
end

-- Colors for when we draw a style ourselves
local PALETTES = {
	ellesmere = {
		back = {0.069, 0.058, 0.047, 0.95}, panel = {0.11, 0.10, 0.09, 1},
		border = {0.22, 0.21, 0.20, 1}, accent = {12/255, 210/255, 157/255},
	},
	elvui = {
		back = {0.06, 0.06, 0.06, 0.9}, panel = {0.1, 0.1, 0.1, 1},
		border = {0, 0, 0, 1}, accent = {0.09, 0.52, 0.82}, font = "Fonts\\ARIALN.TTF",
	},
	gw2 = {
		back = {0.08, 0.07, 0.06, 0.95}, panel = {0.15, 0.13, 0.11, 1},
		border = {0.36, 0.30, 0.20, 1}, accent = {1, 0.82, 0.45},
	},
	ndui = {
		back = {0.04, 0.04, 0.04, 0.8}, panel = {0.09, 0.09, 0.09, 0.9},
		border = {0, 0, 0, 1},
	},
	aurora = {
		back = {0.03, 0.03, 0.03, 0.9}, panel = {0.12, 0.12, 0.12, 0.9},
		border = {0.24, 0.24, 0.24, 1},
	},
}


--[[ Drawing a flat look ]]

local palette
local drawn = setmetatable({}, {__mode = "k"}) -- nothing is stored on the game's frames

-- Our own widgets are simply built again when the style changes. The game's vendor window
-- stays, so what we do to it is noted down to be undone.
local undo = {}
local noting = false

local function Note(revert)
	if noting then undo[#undo + 1] = revert end
end

-- Remembers that a region is one of ours
local function Ours(region)
	drawn[region] = true
	Note(function() region:Hide() end)
	return region
end

local function Edges(owner, around, color)
	local edges = {}
	for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
		local edge = owner:CreateTexture(nil, "BORDER")
		edge:SetColorTexture(unpack(color))
		if side == "TOP" or side == "BOTTOM" then
			edge:SetPoint(side .. "LEFT", around)
			edge:SetPoint(side .. "RIGHT", around)
			edge:SetHeight(1)
		else
			edge:SetPoint("TOP" .. side, around)
			edge:SetPoint("BOTTOM" .. side, around)
			edge:SetWidth(1)
		end
		edges[#edges + 1] = Ours(edge)
	end
	return edges
end

-- Gives `frame` a plain background and a one pixel border
local function Fill(frame, color)
	if drawn[frame] then return drawn[frame] end

	local back = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	back:SetAllPoints()
	back:SetColorTexture(unpack(color))
	Ours(back)

	drawn[frame] = Edges(frame, frame, palette.border)
	Note(function() drawn[frame] = nil end)
	return drawn[frame]
end

local function Color(edges, color)
	for _, edge in ipairs(edges) do edge:SetColorTexture(unpack(color)) end
end

local function Invisible(region)
	if not region then return end

	local alpha = region:GetAlpha()
	Note(function() region:SetAlpha(alpha) end)
	region:SetAlpha(0)
end

-- Hides the game's art on a frame, but not its text
local function Strip(frame)
	if not frame then return end

	for _, region in ipairs({frame:GetRegions()}) do
		if region:IsObjectType("Texture") and not drawn[region] then Invisible(region) end
	end
	Invisible(frame.NineSlice)
end

local function StripButton(button)
	for _, part in ipairs({"Left", "Middle", "Right"}) do Invisible(button[part]) end
	Invisible(button:GetNormalTexture())
	Invisible(button:GetPushedTexture())
	Invisible(button:GetDisabledTexture())
	Invisible(button:GetHighlightTexture())
end

local function Hover(button, edges)
	button:HookScript("OnEnter", function() Color(edges, palette.accent) end)
	button:HookScript("OnLeave", function() Color(edges, palette.border) end)
end

local function Label(button, text)
	local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	label:SetPoint("CENTER")
	label:SetText(text)
	Ours(label)
end

local flat = {}

function flat.window(frame)
	Strip(frame)
	Strip(frame.Inset)
	Invisible(frame.PortraitContainer)
	Fill(frame, palette.back)
end

function flat.panel(frame)
	Strip(frame)
	Fill(frame, palette.panel)
end

function flat.button(button)
	StripButton(button)
	Hover(button, Fill(button, palette.panel))
end

function flat.editbox(box)
	for _, part in ipairs({"Left", "Middle", "Right"}) do Invisible(box[part]) end
	Fill(box, palette.panel)
end

function flat.dropdown(dropdown)
	Invisible(dropdown.Background)
	Fill(dropdown, palette.panel)
end

function flat.scrollbar(bar)
	for _, part in ipairs({bar.Back, bar.Forward, bar.Track}) do Strip(part) end

	local thumb = bar.Track and bar.Track.Thumb
	if thumb then
		Strip(thumb)
		local strip = thumb:CreateTexture(nil, "ARTWORK")
		strip:SetAllPoints()
		strip:SetColorTexture(palette.accent[1], palette.accent[2], palette.accent[3], 0.8)
		Ours(strip)
	end
end

function flat.close(button)
	StripButton(button)
	Label(button, "\195\151")
end

function flat.arrow(button, text)
	StripButton(button)
	Hover(button, Fill(button, palette.panel))
	Label(button, text)
end

function flat.icon(texture, owner)
	local coords = {texture:GetTexCoord()}
	Note(function() texture:SetTexCoord(unpack(coords)) end)
	texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Edges(owner, texture, palette.border)
end

function flat.row(row)
	local highlight = row:GetHighlightTexture()
	if highlight then
		highlight:SetTexCoord(0, 1, 0, 1)
		highlight:SetColorTexture(1, 1, 1, 0.08)
	end
	flat.icon(row.icon, row)
end

-- Guild Wars 2's own vendor list shades every other line, and its hover fades out to the right
local rowsMade = setmetatable({}, {__mode = "k"})

local function GuildWarsRow(row)
	local parent = row:GetParent() or row
	rowsMade[parent] = (rowsMade[parent] or 0) + 1

	local stripe = row:CreateTexture(nil, "BACKGROUND", nil, -2)
	stripe:SetAllPoints()
	stripe:SetColorTexture(0, 0, 0, rowsMade[parent] % 2 == 1 and 0.35 or 0.15)

	local highlight = row:GetHighlightTexture()
	if highlight then
		highlight:SetTexCoord(0, 1, 0, 1)
		highlight:SetColorTexture(1, 1, 1, 1)
		highlight:SetGradient("HORIZONTAL", CreateColor(0.8, 0.9, 1, 0.18), CreateColor(0.8, 0.9, 1, 0))
	end
end

-- The tabs under the vendor window, with a line under the selected one
local tabLines = {}
local tabsHooked = false

local function MarkTab()
	for id, line in pairs(tabLines) do line:SetShown(id == MerchantFrame.selectedTab) end
end

local function FlatTabs()
	for _, tab in ipairs({MerchantFrameTab1, MerchantFrameTab2}) do
		Strip(tab)
		Fill(tab, palette.back)

		local line = tab:CreateTexture(nil, "OVERLAY")
		line:SetPoint("BOTTOMLEFT", 1, 1)
		line:SetPoint("BOTTOMRIGHT", -1, 1)
		line:SetHeight(2)
		line:SetColorTexture(unpack(palette.accent))
		tabLines[tab:GetID()] = Ours(line)
	end
	Note(function() wipe(tabLines) end)

	if not tabsHooked then
		hooksecurefunc("PanelTemplates_SetTab", MarkTab)
		tabsHooked = true
	end
	MarkTab()
end

-- The whole vendor window, for when no other interface is skinning it
function flat.vendor()
	flat.window(MerchantFrame)
	Strip(MerchantFrameInset)
	Strip(MerchantMoneyInset)
	Strip(MerchantMoneyBg)
	Strip(MerchantExtraCurrencyInset)
	Strip(MerchantExtraCurrencyBg)
	flat.close(MerchantFrameCloseButton)
	if MerchantFrame.FilterDropdown then flat.dropdown(MerchantFrame.FilterDropdown) end
	FlatTabs()

	Strip(MerchantBuyBackItem)
	Invisible(MerchantBuyBackItemItemButton:GetNormalTexture())
	flat.icon(MerchantBuyBackItemItemButtonIconTexture, MerchantBuyBackItemItemButton)
end


--[[ Rows as in EllesmereUI's own vendor window ]]

local ellesmereRows = setmetatable({}, {__mode = "k"})

-- Every other line is shaded, and each icon has a border in the item's quality color
local function EllesmereRow(row)
	local parent = row:GetParent() or row
	ellesmereRows[parent] = (ellesmereRows[parent] or 0) + 1

	if ellesmereRows[parent] % 2 == 0 then
		local stripe = row:CreateTexture(nil, "BACKGROUND", nil, -2)
		stripe:SetAllPoints()
		stripe:SetColorTexture(1, 1, 1, 0.035)
	end

	local highlight = row:GetHighlightTexture()
	if highlight then
		highlight:SetTexCoord(0, 1, 0, 1)
		highlight:SetColorTexture(1, 1, 1, 0.08)
	end

	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.qualityEdges = Edges(row, row.icon, palette.border)
end


-- The scroll bar as in EllesmereUI's bag window: only a thin, faint thumb. The arrows are
-- faded away, so the thumb may travel over their places too.
local function EllesmereScrollBar(bar)
	if not bar.Track then return end

	for _, part in ipairs({bar.Back, bar.Forward, bar.Track}) do Strip(part) end

	local groove = bar.Track:CreateTexture(nil, "BACKGROUND")
	groove:SetPoint("TOP")
	groove:SetPoint("BOTTOM")
	groove:SetWidth(4)
	groove:SetColorTexture(1, 1, 1, 0.06)
	Ours(groove)

	local thumb = bar.Track.Thumb
	if thumb then
		Strip(thumb)
		local line = thumb:CreateTexture(nil, "ARTWORK")
		line:SetPoint("TOP")
		line:SetPoint("BOTTOM")
		line:SetWidth(4)
		line:SetColorTexture(1, 1, 1, 0.25)
		Ours(line)
	end

	if bar.Back then bar.Back:Hide() end
	if bar.Forward then bar.Forward:Hide() end
	bar.Track:ClearAllPoints()
	bar.Track:SetPoint("TOP", bar, "TOP")
	bar.Track:SetPoint("BOTTOM", bar, "BOTTOM")
end


--[[ The vendor window as EllesmereUI lays it out ]]

local FOOTER_SIZE, FOOTER_GAP, FOOTER_LEFT, FOOTER_ICON = 30, 5, 10, 23
local FOOTER_BOTTOM, CURRENCY_BOTTOM = 12, 35 -- higher when the vendor also shows currencies
local REPAIRS = {
	"MerchantRepairItemButton", "MerchantRepairAllButton",
	"MerchantGuildBankRepairButton", "MerchantSellAllJunkButton",
}

local footerShown = false -- only with the EllesmereUI style
local footerHooked = false
local footerRule, footerDivider, footerFunds
local sold -- our own picture of the last thing sold

-- The list reaches down to the line above the footer. The game's own layout leaves room
-- for less.
function GVS.ListHeight(usual)
	if not footerShown then return usual end

	local currencies = MerchantExtraCurrencyInset
	local bottom = currencies and currencies:IsShown() and CURRENCY_BOTTOM or FOOTER_BOTTOM
	return math.max((MerchantFrame:GetHeight() or 0) - 67 - (bottom + FOOTER_SIZE + 9) - 4, usual)
end

local function PaintSold()
	local index = GetNumBuybackItems()
	local texture
	if index > 0 then texture = select(2, GetBuybackItemInfo(index)) end

	sold.icon:SetTexture(texture)
	sold.icon:SetShown(texture ~= nil)
	sold.undo:ClearAllPoints()
	if texture then
		sold.undo:SetSize(16, 16)
		sold.undo:SetPoint("TOPRIGHT", -2, -2)
	else
		sold.undo:SetSize(22, 22)
		sold.undo:SetPoint("CENTER")
	end

	local link = texture and GetBuybackItemLink(index)
	local quality = link and select(3, C_Item.GetItemInfo(link))
	local r, g, b = unpack(palette.border)
	if quality then r, g, b = C_Item.GetItemQualityColor(quality) end
	for _, edge in ipairs(sold.edges) do edge:SetColorTexture(r, g, b) end
end

-- Everything the game draws on the button is hidden, and a square like EllesmereUI's
-- own is drawn on top
local function CreateSold(button)
	for _, region in ipairs({button:GetRegions()}) do
		if region:IsObjectType("Texture") and not drawn[region] then Invisible(region) end
	end
	for _, part in ipairs({"icon", "IconBorder", "UndoFrame", "Count"}) do
		Invisible(button[part])
	end
	Invisible(MerchantBuyBackItemItemButtonIconTexture)
	Invisible(button:GetNormalTexture())
	Invisible(button:GetPushedTexture())
	Invisible(button:GetHighlightTexture())

	local art = CreateFrame("Frame", nil, button)
	art:SetAllPoints()
	Note(function() art:Hide() end)

	local back = art:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(unpack(palette.panel))

	art.icon = art:CreateTexture(nil, "ARTWORK")
	art.icon:SetPoint("TOPLEFT", 1, -1)
	art.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	art.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	art.undo = art:CreateTexture(nil, "OVERLAY")
	art.undo:SetAtlas("common-icon-undo")
	art.edges = Edges(art, art, palette.border)
	return art
end

-- Notes where a region of the game's is, before moving it
local function NotePlace(region)
	local width, height = region:GetWidth(), region:GetHeight()
	local points = {}
	for number = 1, region:GetNumPoints() or 0 do
		points[number] = {region:GetPoint(number)}
	end
	Note(function()
		region:ClearAllPoints()
		for _, point in ipairs(points) do region:SetPoint(unpack(point)) end
		if width then region:SetSize(width, height) end
	end)
end

local function Seat(region, x, bottom)
	region:ClearAllPoints()
	region:SetPoint("BOTTOMLEFT", MerchantFrame, "BOTTOMLEFT", x, bottom)
	region:SetSize(FOOTER_SIZE, FOOTER_SIZE)
end

-- The repair buttons, a divider and the last thing sold, as one row of equal squares
local function SeatFilter()
	local filter = MerchantFrame.FilterDropdown
	if not filter then return end

	filter:ClearAllPoints()
	filter:SetPoint("RIGHT", MerchantFrame, "TOPRIGHT", -39, -42) -- left of the sort button
	filter:SetSize(120, 22)
end

local function SeatFooter()
	if not footerShown then return end

	SeatFilter()

	PaintSold()
	local buying = MerchantFrame.selectedTab == 1
	footerRule:SetShown(buying)
	footerDivider:SetShown(false)
	if not buying then return end

	local currencies = MerchantExtraCurrencyInset
	local bottom = currencies and currencies:IsShown() and CURRENCY_BOTTOM or FOOTER_BOTTOM
	footerRule:ClearAllPoints()
	footerRule:SetPoint("BOTTOMLEFT", MerchantFrame, "BOTTOMLEFT", FOOTER_LEFT, bottom + FOOTER_SIZE + 9)
	footerRule:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMRIGHT", -FOOTER_LEFT, bottom + FOOTER_SIZE + 9)

	local x = FOOTER_LEFT
	for _, name in ipairs(REPAIRS) do
		local button = _G[name]
		if button and button:IsShown() then
			Seat(button, x, bottom)
			x = x + FOOTER_SIZE + FOOTER_GAP
		end
	end

	if x > FOOTER_LEFT then
		footerDivider:SetShown(true)
		footerDivider:ClearAllPoints()
		footerDivider:SetPoint("BOTTOMLEFT", MerchantFrame, "BOTTOMLEFT", x, bottom + 3)
		x = x + FOOTER_GAP + 1
	end
	Seat(MerchantBuyBackItem, x, bottom)
end

local function Line(layer)
	local line = layer:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(0.7, 0.7, 0.7, 0.25)
	Ours(line)
	return line
end

local function EllesmereFooter()
	noting = true

	for _, name in ipairs(REPAIRS) do
		local button = _G[name]
		if button then
			NotePlace(button)
			Fill(button, palette.panel)

			local icon = button.Icon or button.icon
			if icon then
				NotePlace(icon)
				icon:ClearAllPoints()
				icon:SetPoint("CENTER")
				icon:SetSize(FOOTER_ICON, FOOTER_ICON)
			end
		end
	end

	-- The buyback slot becomes a square like the others, without its name and price
	local item, button = MerchantBuyBackItem, MerchantBuyBackItemItemButton
	NotePlace(item)
	NotePlace(button)
	Strip(item)
	Invisible(MerchantBuyBackItemName)
	Invisible(MerchantBuyBackItemMoneyFrame)
	button:ClearAllPoints()
	button:SetAllPoints(item)
	sold = CreateSold(button)
	if MerchantFrame.FilterDropdown then NotePlace(MerchantFrame.FilterDropdown) end

	-- EllesmereUI fades every texture on the window it skins, so the lines get a frame of their own
	local layer = CreateFrame("Frame", nil, MerchantFrame)
	layer:SetAllPoints()
	Note(function() layer:Hide() end)
	footerRule, footerDivider = Line(layer), Line(layer)
	footerRule:SetHeight(1)
	-- Named as on EllesmereUI's own vendor window
	footerFunds = layer:CreateFontString(nil, "ARTWORK", GVS.Font("GameFontNormalSmall"))

	-- The game's money display has larger text, so the money is written like the prices
	Invisible(MerchantMoneyFrame)
	local money = GVS.CreatePrice(layer)
	money:SetFont(GVS.Font("NumberFontNormal"))
	money:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMRIGHT", -14, FOOTER_BOTTOM)
	money:SetPrice(GetMoney())
	layer:RegisterEvent("PLAYER_MONEY")
	layer:SetScript("OnEvent", function() money:SetPrice(GetMoney()) end)
	Note(function() layer:UnregisterAllEvents() end)

	footerFunds:SetPoint("BOTTOMRIGHT", money, "TOPRIGHT", 0, 4)
	footerFunds:SetTextColor(0.55, 0.55, 0.55)
	footerFunds:SetText("Available funds")
	Ours(footerFunds)
	footerDivider:SetSize(1, 24)

	noting = false

	footerShown = true
	if not footerHooked then
		footerHooked = true
		-- The game moves its buttons back whenever it refreshes them
		hooksecurefunc("MerchantFrame_UpdateRepairButtons", SeatFooter)
		hooksecurefunc("MerchantFrame_UpdateMerchantInfo", SeatFooter)
		hooksecurefunc("MerchantFrame_UpdateBuybackInfo", SeatFooter)
	end
	SeatFooter()
end


--[[ Interfaces that are installed ]]

-- Each one calls `ready` with the functions that replace ours
local hosts = {}

-- EllesmereUI takes one registration, so keep what it hands over for later changes
local ellesmere -- its skinning functions
local ellesmereWaiting -- called when they arrive
local ellesmereRegistered = false

function hosts.ellesmere(ready)
	if not (EllesmereUI and EllesmereUI.RegisterSkin) then return false end

	ellesmereWaiting = function(S)
		local r, g, b = S.GetAccentColor()
		palette.accent = {r, g, b}
		-- What we draw ourselves takes the user's panel color
		if S.GetPanelColor then palette.panel = {S.GetPanelColor()} end
		ready({
			window = function(frame)
				S.Shell(frame)
				Invisible(frame.PortraitContainer)
			end,
			panel = function(frame) S.Panel(frame, {inset = true}) end,
			button = S.Button,
			editbox = S.EditBox,
			sortbutton = function(button) S.Button(button, {"Icon"}) end,
			close = S.CloseButton,
			arrow = S.PageButton,
			icon = function(texture, owner) S.SquareIcon(texture, owner) end,
		}, S.GetFont())
	end

	if ellesmere then
		ellesmereWaiting(ellesmere)
	elseif not ellesmereRegistered then
		ellesmereRegistered = true
		EllesmereUI.RegisterSkin(addonName, function(S)
			ellesmere = S
			if ellesmereWaiting then ellesmereWaiting(S) end
		end)
	end
	return true
end

function hosts.elvui(ready)
	if not ElvUI then return false end

	local E = unpack(ElvUI)
	local S = E:GetModule("Skins")
	ready({
		window = function(frame) S:HandlePortraitFrame(frame) end,
		panel = function(frame) S:HandleFrame(frame, true, "Transparent") end,
		button = function(button) S:HandleButton(button) end,
		editbox = function(box) S:HandleEditBox(box) end,
		scrollbar = function(bar) S:HandleTrimScrollBar(bar) end,
		close = function(button) S:HandleCloseButton(button) end,
		arrow = function(button, text)
			S:HandleNextPrevButton(button, text == "<" and "left" or "right")
		end,
		icon = function(texture) S:HandleIcon(texture, true) end,
	}, E.media.normFont)
	return true
end

-- GW2 UI has a skinning interface for other addons (AddonSkinIntegrationReadMe.md in GW2 UI),
-- and adds methods of its own to every frame and texture
function hosts.gw2(ready)
	if not (C_AddOns.IsAddOnLoaded("GW2_UI") and GW2_ADDON) then return false end

	local GW = GW2_ADDON
	ready({
		window = function(frame)
			GW.HandlePortraitFrame(frame)
			-- The same header and background as the vendor window has
			GW.CreateFrameHeaderWithBody(frame, frame:GetTitleText(), nil, {frame.Inset})
			local header = frame.gwHeader
			header.BGLEFT:SetWidth(frame:GetWidth() - 20)
			header.windowIcon:SetSize(48, 48)
			header.windowIcon:ClearAllPoints()
			header.windowIcon:SetPoint("CENTER", header, "BOTTOMLEFT", 30, 19)
		end,
		panel = function(frame)
			frame:GwStripTextures()
			if frame.NineSlice then frame.NineSlice:Hide() end
			frame:GwCreateBackdrop(GW.BackdropTemplates.DefaultWithSmallBorder, true)
		end,
		button = function(button) button:GwSkinButton(false, true) end,
		editbox = function(box) GW.SkinTextBox(box.Middle, box.Left, box.Right) end,
		scrollbar = function(bar) GW.HandleTrimScrollBar(bar) end,
		close = function(button)
			button:GwSkinButton(true)
			button:SetSize(20, 20)
		end,
		arrow = function(button, text)
			GW.HandleNextPrevButton(button, text == "<" and "left" or "right")
		end,
		icon = function(texture)
			texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			texture:GwCreateBackdrop(GW.BackdropTemplates.ColorableBorderOnly, true)
		end,
		row = function(row)
			row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			row.icon:GwCreateBackdrop(GW.BackdropTemplates.ColorableBorderOnly, true)
			GuildWarsRow(row)
		end,
	}, UNIT_NAME_FONT)
	return true
end

function hosts.ndui(ready)
	if not NDui then return false end

	local B = NDui[1]
	ready({
		window = function(frame) B.ReskinPortraitFrame(frame) end,
		button = function(button) B.Reskin(button) end,
		editbox = function(box) B.ReskinEditBox(box) end,
		scrollbar = function(bar) B.ReskinTrimScroll(bar) end,
		close = function(button) B.ReskinClose(button) end,
		arrow = function(button, text)
			B.ReskinArrow(button, text == "<" and "left" or "right")
		end,
		icon = function(texture) B.ReskinIcon(texture) end,
	})
	return true
end

function hosts.aurora(ready)
	if not (Aurora and Aurora.Skin) then return false end

	ready({
		button = function(button) Aurora.Skin.FrameTypeButton(button) end,
		editbox = function(box) Aurora.Skin.FrameTypeEditBox(box) end,
	})
	return true
end


--[[ Putting it together ]]

local painter -- nil until the style is ready
local ownDrawing = false
local waiting = {} -- everything to paint, for styles that are ready late
local fontPath, fontOutline
local fonts = {}

-- The colors of a style we draw ourselves, or nil when the game or another interface does
function GVS.OwnPalette()
	return ownDrawing and palette or nil
end

function GVS.AccentColor()
	if palette then return unpack(palette.accent) end
	return 1, 0.82, 0 -- the game's gold
end

local function Paint(request)
	local kind, first, second = unpack(request)
	local own = painter[kind]
	if own == nil then return end

	noting = kind == "vendor"
	-- If the other interface has changed its functions, draw it ourselves instead
	if not pcall(own, first, second) and own ~= flat[kind] and flat[kind] then
		pcall(flat[kind], first, second)
	end
	noting = false
end

-- Paints a widget in the chosen style. Does nothing with the default style.
function GVS.Skin(kind, first, second)
	if not palette then return end

	local request = {kind, first, second}
	waiting[#waiting + 1] = request
	if painter then Paint(request) end
end

-- The name of the font object to use where the game would use `name`
-- The size of the text in EllesmereUI's own lists, which the user can change
local function EllesmereTextSize()
	local bags = EllesmereUI and EllesmereUI._bagsDB
	return bags and bags.profile and bags.profile.bagListFontSize or 11
end

function GVS.Font(name)
	-- In the EllesmereUI style, prices are no larger than that
	local price = GVS.ActiveStyle() == "ellesmere" and name:match("^NumberFont")
	if not fontPath and not price then return name end

	local own = fonts[name]
	if not own then
		own = "GoblinVendorShrinker_" .. GVS.ActiveStyle() .. "_" .. name
		local font = _G[own] or CreateFont(own)
		font:CopyFontObject(_G[name])
		local path, size, flags = font:GetFont()
		if price then
			size = EllesmereTextSize() + (name == "NumberFontNormalLarge" and 2 or 0)
		end
		font:SetFont(fontPath or path, size, fontOutline or flags)
		fonts[name] = own
	end
	return own
end

local generation = 0 -- so a style that is ready late doesn't replace a newer choice

-- Takes back everything done to the vendor window
local function Revert()
	footerShown = false
	for number = #undo, 1, -1 do undo[number]() end
	wipe(undo)
end

-- Call before creating anything, also after a change of style. `onReady` is called when
-- fonts and colors are known.
function GVS.LoadStyle(onReady)
	Revert()
	generation = generation + 1
	local loading = generation
	painter, fontPath, fontOutline = nil, nil, nil
	ownDrawing = false
	wipe(waiting)
	wipe(fonts)

	local style = GVS.ActiveStyle()
	local colors = PALETTES[style]
	if not colors then
		palette = nil
		return
	end
	palette = {}
	for key, value in pairs(colors) do palette[key] = value end
	palette.accent = palette.accent or ClassColor()

	local function Ready(functions, font, outline, isOwn)
		if loading ~= generation then return end

		painter = {}
		for kind, paint in pairs(flat) do painter[kind] = paint end
		for kind, paint in pairs(functions) do painter[kind] = paint end
		-- The other interface skins the vendor window itself
		if not isOwn then painter.vendor = nil end
		if isOwn and style == "gw2" then
			painter.row = function(row)
				flat.icon(row.icon, row)
				GuildWarsRow(row)
			end
		end

		fontPath, fontOutline = font, outline
		ownDrawing = isOwn and true or false
		painter.sortbutton = painter.sortbutton or painter.button
		if style == "ellesmere" then
			painter.row = EllesmereRow
			painter.scrollbar = EllesmereScrollBar
			if not pcall(EllesmereFooter) then noting = false end
		end
		for _, request in ipairs(waiting) do Paint(request) end
		onReady()
	end

	local ok, hosted = pcall(hosts[style], Ready)
	if not (ok and hosted) then
		Ready({}, palette.font, nil, true)
		GVS.Skin("vendor")
	end
end
