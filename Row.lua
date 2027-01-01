-- One line of the list
local addonName, GVS = ...

local GAP = 4
local COST_ICON, COST_GAP = 17, 2
local ARROW = "Interface\\PaperDollInfoFrame\\UI-GearManager-FlyoutButton"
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
		cost.amount:SetFontObject(self.size.priceFont)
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

function RowMixin:SetSizing(size)
	self.size = size
	self:SetHeight(size.height)
	self.icon:SetSize(size.icon, size.icon)
	self.label:SetFontObject(size.nameFont)
	self.label:SetMaxLines(size.nameLines)
	self.priceFrame:SetFont(size.priceFont)

	local hasArrow = GVS.db.splitting ~= "click"
	self.arrow:SetShown(hasArrow)
	self.priceFrame:ClearAllPoints()
	if hasArrow then
		self.priceFrame:SetPoint("RIGHT", self.arrow, "LEFT", -2, 0)
	else
		self.priceFrame:SetPoint("RIGHT", self, "RIGHT", -4, 0)
	end
end

function RowMixin:SetShade(shown)
	self.shade:SetShown(shown)
	if not shown then return end

	local r, g, b = GVS.UnavailableRGB()
	self.shade:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.3), CreateColor(r, g, b, 0))
end

-- `item` is a table like the ones from GVS.ReadMerchantItem
function RowMixin:Display(item, costs)
	local gray = item.learned and GVS.db.grayLearned

	self:SetShade(item.unavailable)

	self.icon:SetTexture(item.texture)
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
	self.label:SetPoint("LEFT", self.icon, "RIGHT", GAP, 0)
	self.label:SetPoint("RIGHT", costEdge, "LEFT", -GAP, 0)
end

local scratchItem, scratchCosts = {}, {}

function RowMixin:ShowMerchantItem(index)
	local item = GVS.ReadMerchantItem(index, scratchItem)
	self:SetID(index)
	self:Display(item, GVS.ReadCosts(index, scratchCosts))

	-- MerchantFrame_ConfirmExtendedItemCost and item dragging read these from the button,
	-- under the names the game's own buttons use
	self.link, self.texture = item.link, item.texture
	self.name, self.price = item.name, item.price
	self.extendedCost = item.extendedCost or nil
	self.showNonrefundablePrompt = not C_MerchantFrame.IsMerchantItemRefundable(index)

	self:Show()
end

local function CreateArrow(row)
	local arrow = CreateFrame("Button", nil, row)
	arrow:SetSize(10.5, 21)
	arrow:SetPoint("RIGHT")

	-- The texture points down, these coordinates turn it to point right
	arrow:SetNormalTexture(ARROW)
	arrow:GetNormalTexture():SetTexCoord(
		0.15625, 0.5, 0.84375, 0.5, 0.15625, 0, 0.84375, 0)
	arrow:SetHighlightTexture(ARROW)
	arrow:GetHighlightTexture():SetTexCoord(
		0.15625, 1, 0.84375, 1, 0.15625, 0.5, 0.84375, 0.5)

	arrow:SetScript("OnClick", function(self) GVS.OpenQuantityBox(self, row:GetID()) end)
	arrow:SetScript("OnHide", GVS.CloseQuantityBox)
	return arrow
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

	row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	row.label:SetJustifyH("LEFT")

	row.priceFrame = GVS.CreatePrice(row)
	row.arrow = CreateArrow(row)

	if interactive then
		row:SetHighlightTexture("Interface\\HelpFrame\\HelpFrameButton-Highlight")
		row:GetHighlightTexture():SetTexCoord(0, 1, 0, 0.578125)

		row:RegisterForClicks("AnyUp")
		row:RegisterForDrag("LeftButton")
		row:SetScript("OnClick", GVS.OnRowClick)
		row:SetScript("OnDragStart", GVS.OnRowDragStart)
		row:SetScript("OnEnter", GVS.OnRowEnter)
		row:SetScript("OnLeave", GVS.OnRowLeave)
		row:SetScript("OnHide", GVS.CloseQuantityBox)
	else
		row:EnableMouse(false)
		row.arrow:EnableMouse(false)
	end

	return row
end
