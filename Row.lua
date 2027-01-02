-- One line of the list
local addonName, GVS = ...

local GAP = 4
local COST_ICON, COST_GAP = 17, 2
local GRAY = "|cffbfbfbf"
local SHORT = "|cffff2020"


--[[ One part of a non-gold price: "25 [icon]" ]]

local function OnCostEnter(cost)
	GameTooltip:SetOwner(cost, "ANCHOR_RIGHT")
	GameTooltip:SetMerchantCostItem(cost.index, cost.slot)
end

local function OnCostLeave()
	GameTooltip:Hide()
	ResetCursor()
end

local function CreateCost(row)
	local cost = CreateFrame("Frame", nil, row)
	cost:SetHeight(COST_ICON)

	cost.icon = cost:CreateTexture(nil, "ARTWORK")
	cost.icon:SetSize(COST_ICON, COST_ICON)
	cost.icon:SetPoint("RIGHT")

	cost.amount = cost:CreateFontString(nil, "ARTWORK", "NumberFontNormal")
	cost.amount:SetPoint("RIGHT", cost.icon, "LEFT", -COST_GAP, 0)

	cost:SetScript("OnEnter", OnCostEnter)
	cost:SetScript("OnLeave", OnCostLeave)
	return cost
end


local RowMixin = {}

-- Lines the costs up to the left of the gold price, and returns the leftmost thing
function RowMixin:SetCosts(costs)
	local leftmost = self.priceFrame
	for slot = #costs, 1, -1 do
		local data = costs[slot]
		local cost = self.costs[slot]
		if not cost then
			cost = CreateCost(self)
			self.costs[slot] = cost
		end

		cost.index, cost.slot = self:GetID(), slot
		cost:EnableMouse(self.interactive)
		cost.icon:SetTexture(data.texture)
		cost.amount:SetFontObject(GVS.Font(self.size.priceFont))
		cost.amount:SetText((data.short and SHORT or "") .. GVS.Number(data.amount))
		cost:SetWidth(cost.amount:GetStringWidth() + COST_GAP + COST_ICON)

		cost:ClearAllPoints()
		cost:SetPoint("RIGHT", leftmost, "LEFT")
		cost:Show()
		leftmost = cost
	end

	for slot = #costs + 1, #self.costs do
		self.costs[slot]:Hide()
	end
	return leftmost
end

-- Masque skins buttons, so with it the icon sits in a button of its own
function RowMixin:SetIconButton(on)
	if on and not self.iconButton then
		local button = CreateFrame("Button", nil, self)
		button:EnableMouse(false)
		button:SetPoint("LEFT", 2, 0)
		button:SetSize(self.size.icon, self.size.icon)
		button.icon = button:CreateTexture(nil, "BORDER")
		button.icon:SetAllPoints()
		button.IconBorder = button:CreateTexture(nil, "OVERLAY")
		button.IconBorder:SetAllPoints()
		button.IconBorder:SetTexture("Interface\\Common\\WhiteIconFrame")
		self.iconButton = button
		GVS.MasqueAdd(button, {Icon = button.icon, IconBorder = button.IconBorder})
	end

	local button = self.iconButton
	if button then button:SetShown(on) end
	self.plainIcon:SetShown(not on)
	self.plainBorder:SetShown(not on)
	self.icon = on and button.icon or self.plainIcon
	self.iconSpace = on and button or self.plainIcon
end

function RowMixin:SetSizing(size)
	self.size = size
	self:SetHeight(size.height)
	self:SetIconButton(GVS.UsesMasque())
	if self.iconButton then
		self.iconButton:SetSize(size.icon, size.icon)
		GVS.MasqueResize(self.iconButton)
	end
	self.plainIcon:SetSize(size.icon, size.icon)
	self.label:SetFontObject(GVS.Font(size.nameFont))
	self.label:SetMaxLines(size.nameLines)
	self.priceFrame:SetFont(GVS.Font(size.priceFont))
end

function RowMixin:SetShade(shown)
	self.shade:SetShown(shown)
	if not shown then return end

	local r, g, b = GVS.UnavailableRGB()
	self.shade:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.3), CreateColor(r, g, b, 0))
end

-- The quantity box shows its total the same way
GVS.LayOutCosts = RowMixin.SetCosts

-- The outline in the item's quality color, as the game's own item buttons have it. On an item
-- that can't be had it takes the color for those instead.
function RowMixin:SetOutline(quality, gray, unavailable)
	local r, g, b = C_Item.GetItemQualityColor(quality)
	if gray then r, g, b = 0.5, 0.5, 0.5 end
	if unavailable then r, g, b = GVS.UnavailableRGB() end

	local plain = self.icon == self.plainIcon
	local wanted = GVS.db.qualityBorder
	-- EllesmereUI's look has thin edges of its own, which Masque's skin replaces
	for _, edge in ipairs(self.qualityEdges or {}) do
		edge:SetColorTexture(r, g, b)
		edge:SetShown(plain and wanted)
	end

	local border = not plain and self.iconButton.IconBorder or not self.qualityEdges and self.plainBorder
	self.plainBorder:SetShown(border == self.plainBorder)
	if border then
		border:SetShown(wanted and (unavailable or quality >= 1)) -- poor items have none
		border:SetVertexColor(r, g, b)
	end
end

-- `item` is a table like the ones from GVS.ReadMerchantItem
function RowMixin:Display(item, costs)
	local style = GVS.Style(item.kind)
	local gray = style == "gray" or style == "fadegray"
	self:SetAlpha((style == "fade" or style == "fadegray") and 0.5 or 1)

	self:SetShade(item.unavailable)

	self.icon:SetTexture(item.texture)
	self:SetOutline(item.quality, gray, item.unavailable)
	self.icon:SetDesaturated(gray)
	if item.unusable then
		local r, g, b = GVS.UnavailableRGB()
		self.icon:SetVertexColor(r * 0.9, g * 0.9, b * 0.9)
	else
		self.icon:SetVertexColor(1, 1, 1)
	end

	local name = item.name or "<Loading item data>"
	local stock = item.stock > -1 and ("[" .. item.stock .. "] ") or ""
	local stack = item.stack > 1 and (" x" .. item.stack) or ""
	if gray then
		self.label:SetText(GRAY .. stock .. name .. stack .. "|r")
	else
		local _, _, _, hex = C_Item.GetItemQualityColor(item.quality)
		self.label:SetText(stock .. "|c" .. hex .. name .. "|r" .. stack)
	end

	self.priceFrame:SetPrice(item.price)
	local costEdge = self:SetCosts(costs)

	-- The name ends where the price begins, so a long one wraps
	self.label:ClearAllPoints()
	self.label:SetPoint("LEFT", self.iconSpace or self.icon, "RIGHT", GAP, 0)
	self.label:SetPoint("RIGHT", costEdge, "LEFT", -GAP, 0)
end

-- The shape of the currency tab's highlight: soft white under the mouse, or tinted. Returns
-- its pieces.
local function CreateHighlight(row, layer, alpha)
	local function Piece(atlas)
		local piece = row:CreateTexture(nil, layer)
		piece:SetAtlas(atlas)
		piece:SetAlpha(alpha)
		return piece
	end

	local left = Piece("charactercreate-customize-dropdown-linemouseover-side")
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetWidth(6)

	local right = Piece("charactercreate-customize-dropdown-linemouseover-side")
	right:SetTexCoord(1, 0, 0, 1)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	right:SetWidth(6)

	local middle = Piece("charactercreate-customize-dropdown-linemouseover-middle")
	middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
	middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
	return {left, right, middle}
end


--[[ Gold on a row: held on the item the quantity box is open for, and under a pressed mouse
     button, and flashing when the item is bought ]]

local marked -- the vendor's index of that item
local merchantRows = {}

local function CreateGold(row)
	local pieces
	if GVS.UsesEllesmere() then
		local fill = row:CreateTexture(nil, "BACKGROUND")
		fill:SetAllPoints()
		fill:SetColorTexture(1, 0.82, 0, 0.1)
		pieces = {fill}
	else
		pieces = CreateHighlight(row, "BACKGROUND", 0.22)
		for _, piece in ipairs(pieces) do
			piece:SetDesaturated(true)
			piece:SetVertexColor(1, 0.82, 0)
		end
	end
	for _, piece in ipairs(pieces) do piece:SetDrawLayer("BACKGROUND", 2) end -- over the red
	return pieces
end

local function SetShownAll(pieces, shown)
	for _, piece in ipairs(pieces) do piece:SetShown(shown) end
end

local function ShowMark(row)
	SetShownAll(row.mark, row:GetID() == marked)
end

-- Gold that is there only while wanted: `row.flash`
local function CreateFlash(row)
	row.flash = CreateGold(row)
	for _, piece in ipairs(row.flash) do
		piece:Hide()
		local group = piece:CreateAnimationGroup()
		local fade = group:CreateAnimation("Alpha")
		fade:SetFromAlpha(piece:GetAlpha())
		fade:SetToAlpha(0)
		fade:SetDuration(0.25)
		group:SetScript("OnFinished", function() piece:Hide() end)
		piece.fade = group
	end
end

local function Press(row, down)
	for _, piece in ipairs(row.flash) do
		piece.fade:Stop()
		piece:SetShown(down)
	end
end

-- The row of an item that is being bought lights up and fades
function GVS.FlashBought(index)
	for _, row in ipairs(merchantRows) do
		if row:GetID() == index and row:IsShown() then
			Press(row, true)
			for _, piece in ipairs(row.flash) do piece.fade:Play() end
		end
	end
end

-- Marks the row showing the vendor's item at `index`, or none
function GVS.MarkBuying(index)
	marked = index
	for _, row in ipairs(merchantRows) do ShowMark(row) end
end

local scratchItem, scratchCosts = {}, {}

function RowMixin:ShowMerchantItem(index)
	local item = GVS.ReadMerchantItem(index, scratchItem)
	self:SetID(index)
	self:Display(item, GVS.ReadCosts(index, scratchCosts))

	-- Rows change items as the list scrolls, so the mark goes by the item
	if not self.mark then
		self.mark = CreateGold(self)
		merchantRows[#merchantRows + 1] = self
	end
	ShowMark(self)

	-- MerchantFrame_ConfirmExtendedItemCost and item dragging read these from the button,
	-- under the names the game's own buttons use
	self.link, self.texture = item.link, item.texture
	self.name, self.price = item.name, item.price
	self.extendedCost = item.extendedCost or nil
	self.showNonrefundablePrompt = not C_MerchantFrame.IsMerchantItemRefundable(index)

	self:Show()
	-- Scrolling puts another item under the mouse
	if GameTooltip:IsOwned(self) then GVS.OnRowEnter(self) end
end

-- `interactive` is false for the rows in the options preview
function GVS.CreateRow(parent, interactive)
	local row = Mixin(CreateFrame("Button", nil, parent), RowMixin)
	row.interactive = interactive
	row.costs = {}

	row.shade = row:CreateTexture(nil, "BACKGROUND")
	row.shade:SetAllPoints()
	row.shade:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")

	row.icon = row:CreateTexture(nil, "BORDER")
	row.icon:SetPoint("LEFT", 2, 0)
	row.plainIcon = row.icon

	row.plainBorder = row:CreateTexture(nil, "ARTWORK")
	row.plainBorder:SetAllPoints(row.plainIcon)
	row.plainBorder:SetTexture("Interface\\Common\\WhiteIconFrame")

	row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	row.label:SetJustifyH("LEFT")

	row.priceFrame = GVS.CreatePrice(row)
	row.priceFrame:SetPoint("RIGHT", -4, 0)

	if interactive then
		if GVS.UsesEllesmere() then
			row:SetHighlightTexture("Interface\\HelpFrame\\HelpFrameButton-Highlight")
		else
			CreateHighlight(row, "HIGHLIGHT", 0.1)
		end

		row:RegisterForClicks("AnyUp")
		row:RegisterForDrag("LeftButton")
		row:SetScript("OnClick", GVS.OnRowClick)
		row:SetScript("OnDragStart", GVS.OnRowDragStart)
		row:SetScript("OnReceiveDrag", GVS.SellCursorItem)
		row:SetScript("OnEnter", GVS.OnRowEnter)
		row:SetScript("OnLeave", GVS.OnRowLeave)
		row:SetScript("OnHide", GVS.CloseQuantityBox)
		CreateFlash(row)
		row:SetScript("OnMouseDown", function(self) Press(self, true) end)
		row:SetScript("OnMouseUp", function(self) Press(self, false) end)
	else
		row:EnableMouse(false)
	end

	GVS.Skin("row", row)

	return row
end
