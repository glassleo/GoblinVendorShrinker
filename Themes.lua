-- The look that goes with EllesmereUI. Its own skinning functions do the work on our
-- widgets, and the vendor window is laid out as on its own. Otherwise the window keeps
-- the game's look, with a more modern background.
local addonName, GVS = ...

local active = false -- decided once, when loading

-- EllesmereUI can keep the vendor window in the game's own art (its Blizzard style), or
-- leave it alone altogether. Its flat look doesn't belong there.
local function Wanted()
	if not (EllesmereUI and EllesmereUI.RegisterSkin) then return false end

	local style = EllesmereUI.GetBlizzWindowStyle and EllesmereUI.GetBlizzWindowStyle("merchant")
	return style ~= "blizzard" and style ~= "off"
end

function GVS.UsesEllesmere()
	return active
end


--[[ Drawing ]]

-- EllesmereUI's colors, with the panel color replaced by the user's own
local palette = {panel = {0.11, 0.10, 0.09, 1}, border = {0.22, 0.21, 0.20, 1}}
local drawn = setmetatable({}, {__mode = "k"}) -- nothing is stored on the game's frames

-- Remembers that a region is one of ours
local function Ours(region)
	drawn[region] = true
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
	local back = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	back:SetAllPoints()
	back:SetColorTexture(unpack(color))
	Ours(back)
	Edges(frame, frame, palette.border)
end

local function Invisible(region)
	if region then region:SetAlpha(0) end
end

-- Hides the game's art on a frame, but not its text
local function Strip(frame)
	if not frame then return end

	for _, region in ipairs({frame:GetRegions()}) do
		if region:IsObjectType("Texture") and not drawn[region] then Invisible(region) end
	end
	Invisible(frame.NineSlice)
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

local footerShown = false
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
	if GVS.UsesMasque() then
		GVS.MasqueAdd(art, {Icon = art.icon})
		back:SetAlpha(0)
		for _, edge in ipairs(art.edges) do edge:SetAlpha(0) end
	end
	return art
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
	for _, name in ipairs(REPAIRS) do
		local button = _G[name]
		if button then
			if not GVS.UsesMasque() then Fill(button, palette.panel) end

			local icon = button.Icon or button.icon
			if icon then
				icon:ClearAllPoints()
				icon:SetPoint("CENTER")
				icon:SetSize(FOOTER_ICON, FOOTER_ICON)
			end
		end
	end

	-- The buyback slot becomes a square like the others, without its name and price
	local item, button = MerchantBuyBackItem, MerchantBuyBackItemItemButton
	Strip(item)
	Invisible(MerchantBuyBackItemName)
	Invisible(MerchantBuyBackItemMoneyFrame)
	button:ClearAllPoints()
	button:SetAllPoints(item)
	sold = CreateSold(button)

	-- EllesmereUI fades every texture on the window it skins, so the lines get a frame of their own
	local layer = CreateFrame("Frame", nil, MerchantFrame)
	layer:SetAllPoints()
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

	footerFunds:SetPoint("BOTTOMRIGHT", money, "TOPRIGHT", 0, 4)
	footerFunds:SetTextColor(0.55, 0.55, 0.55)
	footerFunds:SetText("Available funds")
	Ours(footerFunds)
	footerDivider:SetSize(1, 24)

	footerShown = true
	-- The game moves its buttons back whenever it refreshes them
	hooksecurefunc("MerchantFrame_UpdateRepairButtons", SeatFooter)
	hooksecurefunc("MerchantFrame_UpdateMerchantInfo", SeatFooter)
	hooksecurefunc("MerchantFrame_UpdateBuybackInfo", SeatFooter)
	SeatFooter()
end


--[[ Putting it together ]]

local painter -- nil until EllesmereUI has handed over its functions
local waiting = {} -- everything to paint until then
local fontPath, fontOutline
local fonts = {}

local function Paint(request)
	local kind, first, second = unpack(request)
	if painter[kind] then pcall(painter[kind], first, second) end
end

-- Paints a widget to match. Does nothing with the game's look.
function GVS.Skin(kind, first, second)
	if not active then return end

	local request = {kind, first, second}
	if painter then Paint(request) else waiting[#waiting + 1] = request end
end

-- The size of the text in EllesmereUI's own lists, which the user can change
local function TextSize()
	local bags = EllesmereUI._bagsDB
	return bags and bags.profile and bags.profile.bagListFontSize or 11
end

-- The name of the font object to use where the game would use `name`
function GVS.Font(name)
	local price = active and name:match("^NumberFont") -- no larger than EllesmereUI's text
	if not fontPath and not price then return name end

	local own = fonts[name]
	if not own then
		own = "GoblinVendorShrinker_" .. name
		local font = CreateFont(own)
		font:CopyFontObject(_G[name])
		local path, size, flags = font:GetFont()
		if price then size = TextSize() + (name == "NumberFontNormalLarge" and 2 or 0) end
		font:SetFont(fontPath or path, size, fontOutline or flags)
		fonts[name] = own
	end
	return own
end

local function Painter(S)
	-- What we draw ourselves takes the user's panel color
	if S.GetPanelColor then palette.panel = {S.GetPanelColor()} end

	return {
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
		row = EllesmereRow,
		scrollbar = EllesmereScrollBar,
	}
end

-- In the game's look, the vendor window takes the dark background of the character panel's
-- currency tab, which also takes the place of the stone shelf above the money
local function ModernWindow()
	if MerchantFrameInset then
		local art = MerchantFrameInset:CreateTexture(nil, "BACKGROUND", nil, 1)
		art:SetAllPoints()
		art:SetAtlas("character-panel-background")
	end

	-- The game shows and hides this with the tabs, so it is made see-through instead
	Invisible(MerchantFrameBottomLeftBorder)
end

-- Call before creating anything. `onReady` is called when fonts and colors are known.
function GVS.LoadStyle(onReady)
	active = Wanted()
	if not active then
		ModernWindow()
		return
	end

	EllesmereUI.RegisterSkin(addonName, function(S)
		painter = Painter(S)
		fontPath, fontOutline = S.GetFont()
		pcall(EllesmereFooter)
		for _, request in ipairs(waiting) do Paint(request) end
		wipe(waiting)
		onReady()
	end)
end
