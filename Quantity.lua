-- The box for buying any number of an item, and asking first when that is a lot
local addonName, GVS = ...

local WIDTH, HEIGHT = 296, 262
local VALUE_X = 104 -- where the values start, to the right of their labels
local ARROW = "Interface\\Buttons\\UI-SpellbookIcon-"
local NO_LIMIT = 10000 -- when nothing else limits the number
local LAST_BAG = 5 -- the backpack is 0, the reagent bag 5
local REAGENT_BAG = 5
local CONFIRM = "GOBLINVENDORSHRINKER_CONFIRM"


--[[ How many the player can get ]]

-- What the vendor asks for the item at `index`, for `stack` of them
local function ReadPrice(index)
	local info = C_MerchantFrame.GetItemInfo(index)
	if not info then return nil end

	local costs = GVS.ReadCosts(index, {})
	return {
		money = info.price or 0,
		stack = math.max(info.stackCount or 1, 1),
		stock = info.numAvailable or -1,
		costs = costs,
	}
end

local function CanAfford(price)
	local most = price.stock >= 0 and price.stock or math.huge

	if price.money > 0 then
		most = math.min(most, math.floor(GetMoney() * price.stack / price.money))
	end
	for _, cost in ipairs(price.costs) do
		if cost.amount > 0 then
			most = math.min(most, math.floor(cost.owned * price.stack / cost.amount))
		end
	end
	return most
end

local function RoomInBags(link, maxStack)
	local itemID = C_Item.GetItemInfoInstant(link)
	local family = C_Item.GetItemFamily(link) or 0
	local isReagent = select(17, C_Item.GetItemInfo(link))

	local room = 0
	for bag = 0, LAST_BAG do
		local free, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
		local accepts
		if bag == REAGENT_BAG then
			accepts = isReagent
		else
			accepts = bagFamily == 0 or bit.band(family, bagFamily or 0) ~= 0
		end
		if accepts then room = room + free * maxStack end

		-- Stacks that aren't full yet take more
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local held = C_Container.GetContainerItemInfo(bag, slot)
			if held and held.itemID == itemID then
				room = room + math.max(maxStack - held.stackCount, 0)
			end
		end
	end
	return room
end

-- Returns how many fit, and the item's stack size (nil for currencies)
local function CanHold(link)
	local currencyID = tonumber(link:match("currency:(%d+)"))
	if currencyID then
		local currency = C_CurrencyInfo.GetCurrencyInfo(currencyID)
		local cap = currency and currency.maxQuantity or 0
		if cap > 0 then return math.max(cap - currency.quantity, 0) end
		return math.huge
	end

	local name, _, _, _, _, maxStack = GVS.ItemInfo(link)
	if not name then return math.huge end

	for _, text in ipairs(GVS.TooltipLines(link)) do
		if text == ITEM_UNIQUE then
			return math.max(1 - C_Item.GetItemCount(link, true), 0), maxStack
		end
	end
	return RoomInBags(link, maxStack), maxStack
end


--[[ Asking first ]]

-- `total` is the price of the whole purchase
local function IsLarge(quantity, maxStack, money, hasCosts)
	local db = GVS.db
	if not db.confirm then return false end

	return (db.confirmStack and maxStack ~= nil and quantity > maxStack)
		or (db.confirmItems and quantity > db.confirmCount)
		or (db.confirmPrice and money > db.confirmMoney)
		or (db.confirmCurrency and hasCosts)
		or false
end

StaticPopupDialogs[CONFIRM] = {
	text = "Buy %s \195\151 %s?",
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, purchase)
		-- The vendor may have changed its list while the question was open
		if GetMerchantItemLink(purchase.index) == purchase.link then
			GVS.Buy(purchase.index, purchase.quantity)
		end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}


--[[ The box ]]

local box

local function Total(amount, quantity)
	return math.ceil(amount * quantity / box.price.stack)
end

local function Limit()
	return math.min(box.affordable, box.room, NO_LIMIT)
end

-- Shows a price in a line, starting at the same place as the other values
local function ShowPrice(line, money, costs)
	line.priceFrame:SetPrice(money)
	GVS.LayOutCosts(line, costs)

	-- Costs in other currencies are laid out to the left of the gold, which makes room for them
	local width = 0
	for slot = 1, #costs do width = width + line.costs[slot]:GetWidth() end
	line.priceFrame:ClearAllPoints()
	line.priceFrame:SetPoint("LEFT", VALUE_X + width, 0)
end

local function ShowPrices()
	local unit, total = {}, {}
	for slot, cost in ipairs(box.price.costs) do
		local amount = Total(cost.amount, box.quantity)
		unit[slot] = {texture = cost.texture, amount = cost.amount}
		total[slot] = {texture = cost.texture, amount = amount, short = cost.owned < amount}
	end

	-- The vendor's own price, which may be for several
	local stack = box.price.stack
	box.unit.label:SetText(stack > 1 and "Price per " .. GVS.Number(stack) or "Unit Price")
	ShowPrice(box.unit, box.price.money, unit)
	ShowPrice(box.total, Total(box.price.money, box.quantity), total)
end

-- Keeps the number between 1 and the most possible (0 when none are)
local function SetQuantity(quantity, keepText)
	local most = Limit()
	box.quantity = math.min(math.max(quantity, 1), most)

	if not keepText then
		box.input:SetText(tostring(box.quantity))
	end

	box.less:SetEnabled(box.quantity > 1)
	box.more:SetEnabled(box.quantity < most)
	box.max:SetEnabled(most > 0)
	local stackable = box.maxStack ~= nil and box.maxStack > 1
	box.stack:SetEnabled(stackable and most > 0)
	box.buy:SetEnabled(box.quantity > 0)

	local changed = box.quantity ~= math.min(box.price.stack, most)
	box.reset:SetEnabled(changed)
	box.reset:SetAlpha(changed and 1 or 0.4)

	-- The buttons say what they will do
	box.stack:SetText(stackable and "Stack (" .. GVS.Number(box.maxStack) .. ")" or "Stack")
	box.max:SetText("Max (" .. GVS.Number(most) .. ")")
	box.buy:SetText(box.quantity > 0 and "Buy " .. GVS.Number(box.quantity) or "Buy")
	ShowPrices()
end

local function Recount()
	box.price = ReadPrice(box.index) or box.price
	box.affordable = CanAfford(box.price)
	box.room, box.maxStack = CanHold(box.link)
end

-- The next whole vendor stack up or down
local function Step(direction)
	local size, quantity = box.price.stack, box.quantity
	if direction > 0 then
		SetQuantity((math.floor(quantity / size) + 1) * size)
	else
		SetQuantity((math.ceil(quantity / size) - 1) * size)
	end
end

-- What the Stack button adds: enough to top off a stack in the bags, or a whole one
local function StackStep()
	local rest = box.room < math.huge and (box.room - box.quantity) % box.maxStack or 0
	return rest > 0 and rest or box.maxStack, rest
end

local function Buy()
	if box.quantity < 1 then return end

	local money = Total(box.price.money, box.quantity)
	local purchase = {index = box.index, link = box.link, quantity = box.quantity}
	local large = IsLarge(box.quantity, box.maxStack, money, #box.price.costs > 0)
	local name = box.name
	box:Hide()

	if large then
		StaticPopup_Show(CONFIRM, GVS.Number(purchase.quantity), name, purchase)
	else
		GVS.Buy(purchase.index, purchase.quantity)
	end
end

local function Number(value)
	return value < math.huge and GVS.Number(value) or "no limit"
end

local function ShowMaxHelp(button)
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:AddDoubleLine("Maximum", Number(Limit()))
	GameTooltip:AddDoubleLine("You can afford", Number(box.affordable), 1, 1, 1, 1, 1, 1)
	GameTooltip:AddDoubleLine("You have room for", Number(box.room), 1, 1, 1, 1, 1, 1)
	if box.price.stock >= 0 then
		GameTooltip:AddDoubleLine("Vendor has", Number(box.price.stock), 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:Show()
end

local function ShowStackHelp(button)
	if not box.maxStack then return end

	local step, rest = StackStep()
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:AddDoubleLine("Click to add", Number(step))
	GameTooltip:AddDoubleLine("Right-click to remove", Number(step))
	GameTooltip:AddDoubleLine("Stack size", Number(box.maxStack), 1, 1, 1, 1, 1, 1)
	if rest > 0 then
		GameTooltip:AddDoubleLine("Fills up a stack", Number(rest), 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:Show()
end

local function CreateButton(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

-- A round page arrow, like in the spellbook. `way` is "PrevPage" or "NextPage".
local function CreateArrow(parent, way, onClick)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(26, 26)
	button:SetNormalTexture(ARROW .. way .. "-Up")
	button:SetPushedTexture(ARROW .. way .. "-Down")
	button:SetDisabledTexture(ARROW .. way .. "-Disabled")
	button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	button:SetScript("OnClick", onClick)
	return button
end

local function CreateInput(parent)
	local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	input:SetSize(80, 22)
	input:SetAutoFocus(false)
	input:SetNumeric(true)
	input:SetMaxLetters(5)
	input:SetJustifyH("CENTER")
	input:SetFontObject("GameFontHighlightLarge")
	input:SetAltArrowKeyMode(false)
	input:SetScript("OnEnterPressed", Buy)
	input:SetScript("OnEscapePressed", function() box:Hide() end)
	input:SetScript("OnArrowPressed", function(_, key)
		Step((key == "UP" or key == "RIGHT") and 1 or -1)
	end)
	input:SetScript("OnTextChanged", function(self, typedByPlayer)
		if not typedByPlayer then return end

		-- An empty field is left alone, so a new number can be typed
		local typed = tonumber(self:GetText())
		SetQuantity(typed or 1, not typed or typed <= Limit())
	end)
	return input
end

-- A label at `y` below the top, right-aligned like the auction house's
local function CreateLabel(parent, text, y)
	local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("RIGHT", parent, "TOPLEFT", VALUE_X - 10, y)
	label:SetText(text)
	return label
end

-- A labeled line that shows a price
local function CreatePriceLine(parent, text, y)
	local line = CreateFrame("Frame", nil, parent)
	line:SetHeight(20)
	line:SetPoint("LEFT", parent, "TOPLEFT", 0, y)
	line:SetPoint("RIGHT", parent, "TOPRIGHT", 0, y)
	line.label = CreateLabel(parent, text, y)

	line.priceFrame = GVS.CreatePrice(line)
	line.priceFrame:SetFont(GVS.Font("NumberFontNormal"))
	line.costs, line.interactive = {}, false
	line.size = {priceFont = "NumberFontNormal"}
	return line
end

-- The item's round icon and name, as at the top of the auction house's buying panel
local function CreateHeader(parent)
	local header = CreateFrame("Frame", nil, parent)
	header:SetSize(258, 62)

	if not GVS.UsesEllesmere() then
		local art = header:CreateTexture(nil, "BACKGROUND")
		art:SetAllPoints()
		art:SetAtlas("auctionhouse-itemheaderframe")
	end

	local item = CreateFrame("Button", nil, header, "CircularGiantItemButtonTemplate")
	item:SetPoint("LEFT", 8, 0)
	item:SetScale(0.9)
	item:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetMerchantItem(box.index)
		GameTooltip:Show()
	end)
	item:SetScript("OnLeave", GameTooltip_Hide)
	header.item = item

	header.name = header:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	header.name:SetPoint("LEFT", item, "RIGHT", 10, 0)
	header.name:SetPoint("RIGHT", -10, 0)
	header.name:SetJustifyH("LEFT")
	header.name:SetMaxLines(2)
	return header
end

-- A window of the game's own kind, laid out like the auction house's buying panel
local function CreateBox()
	box = CreateFrame("Frame", "GoblinVendorShrinkerQuantityFrame", UIParent,
		"DefaultPanelFlatTemplate")
	box:Hide()
	box:SetSize(WIDTH, HEIGHT)
	box:SetFrameStrata("DIALOG")
	box:SetToplevel(true)
	box:SetClampedToScreen(true)
	box:EnableMouse(true)
	box:SetTitle("Buy")
	GVS.Skin("window", box)

	local close = CreateFrame("Button", nil, box, "UIPanelCloseButtonDefaultAnchors")
	GVS.Skin("close", close)

	local inset = CreateFrame("Frame", nil, box, "InsetFrameTemplate")
	inset:SetPoint("TOPLEFT", 9, -24)
	inset:SetPoint("BOTTOMRIGHT", -6, 7)
	GVS.Skin("panel", inset)
	if not GVS.UsesEllesmere() then
		local art = inset:CreateTexture(nil, "BACKGROUND", nil, 1)
		art:SetPoint("TOPLEFT", 2, -2)
		art:SetPoint("BOTTOMRIGHT", -2, 2)
		art:SetAtlas("auctionhouse-background-buy-commodities")
	end

	box.header = CreateHeader(inset)
	box.header:SetPoint("TOP", 0, -6)

	CreateLabel(inset, "Quantity", -90)
	box.less = CreateArrow(inset, "PrevPage", function() Step(-1) end)
	box.less:SetPoint("LEFT", inset, "TOPLEFT", VALUE_X - 4, -90)
	local input = CreateInput(inset)
	input:SetPoint("LEFT", box.less, "RIGHT", 8, 0)
	box.input = input
	GVS.Skin("editbox", input)
	box.more = CreateArrow(inset, "NextPage", function() Step(1) end)
	box.more:SetPoint("LEFT", input, "RIGHT", 4, 0)

	-- Back to what the box opened with: one purchase from the vendor
	box.reset = CreateFrame("Button", nil, inset)
	box.reset:SetSize(20, 20)
	box.reset:SetPoint("LEFT", box.more, "RIGHT", 4, 0)
	box.reset:SetNormalAtlas("common-icon-undo")
	box.reset:SetHighlightAtlas("common-icon-undo", "ADD")
	box.reset:SetScript("OnClick", function() SetQuantity(box.price.stack) end)
	box.reset:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Reset Quantity")
		GameTooltip:Show()
	end)
	box.reset:SetScript("OnLeave", GameTooltip_Hide)

	box.stack = CreateButton(inset, "Stack", 82, function(_, button)
		local step = StackStep()
		SetQuantity(box.quantity + (button == "RightButton" and -step or step))
		ShowStackHelp(box.stack)
	end)
	box.stack:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	box.stack:SetPoint("LEFT", inset, "TOPLEFT", VALUE_X - 2, -116)
	box.stack:SetScript("OnEnter", ShowStackHelp)
	box.stack:SetScript("OnLeave", GameTooltip_Hide)

	box.max = CreateButton(inset, "Max", 82, function() SetQuantity(Limit()) end)
	box.max:SetPoint("LEFT", box.stack, "RIGHT", 4, 0)
	box.max:SetScript("OnEnter", ShowMaxHelp)
	box.max:SetScript("OnLeave", GameTooltip_Hide)

	box.unit = CreatePriceLine(inset, "Unit Price", -148)
	box.total = CreatePriceLine(inset, "Total Price", -174)

	box.buy = CreateButton(inset, "Buy", 168, Buy)
	box.buy:SetPoint("LEFT", inset, "TOPLEFT", VALUE_X - 2, -206)

	GVS.Skin("arrow", box.less, "<")
	GVS.Skin("arrow", box.more, ">")
	for _, button in ipairs({box.stack, box.max, box.buy}) do
		GVS.Skin("button", button)
	end

	box:SetScript("OnEvent", function()
		Recount()
		SetQuantity(box.quantity)
	end)
	box:SetScript("OnShow", function(self)
		self:RegisterEvent("PLAYER_MONEY")
		self:RegisterEvent("BAG_UPDATE_DELAYED")
		self:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
	end)
	box:SetScript("OnHide", function(self)
		self:UnregisterAllEvents()
		self.input:ClearFocus()
		self.owner = nil
		GVS.MarkBuying(nil)
	end)
end

-- Opens the box to the right of the vendor window, level with `row`, for the vendor's item at `index`
function GVS.OpenQuantityBox(row, index)
	local link = GetMerchantItemLink(index)
	local price = link and ReadPrice(index)
	if not price then return end

	if not box then CreateBox() end
	box:Hide()
	StaticPopup_Hide(CONFIRM)

	box.owner, box.index, box.link, box.price = row, index, link, price
	local info = C_MerchantFrame.GetItemInfo(index)
	local _, quality = GVS.ItemInfo(link)
	local _, _, _, hex = C_Item.GetItemQualityColor(quality or 1)
	box.name = info.name or ""
	box.header.name:SetText("|c" .. hex .. box.name .. "|r")
	box.header.item.Icon:SetTexture(info.texture)
	box.header.item.IconBorder:SetDesaturated(true)
	-- The game's function returns a fourth value, which is no alpha
	local r, g, b = C_Item.GetItemQualityColor(quality or 1)
	box.header.item.IconBorder:SetVertexColor(r, g, b)
	box.header.item.IconBorder:Show()
	Recount()

	box:ClearAllPoints()
	-- Level with the row, but never reaching above the vendor window
	local _, middle = row:GetCenter()
	local over = middle + HEIGHT / 2 - MerchantFrame:GetTop()
	box:SetPoint("LEFT", row, "RIGHT", MerchantFrame:GetRight() - row:GetRight() + 4,
		-math.max(over, 0))
	box:Show()
	GVS.MarkBuying(index)
	SetQuantity(price.stack)
	box.input:SetFocus()
	box.input:HighlightText()
end

-- Closes the box if it belongs to `row`, or to any row when none is given
function GVS.CloseQuantityBox(row)
	if box and box:IsShown() and (not row or box.owner == row) then box:Hide() end
end

-- Closes everything to do with buying, when the vendor goes away
function GVS.StopBuying()
	GVS.CloseQuantityBox()
	StaticPopup_Hide(CONFIRM)
end
