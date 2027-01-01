-- The box for buying any number of an item, and asking first when that is a lot
local addonName, GVS = ...

local WIDTH, HEIGHT = 240, 206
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

local function ShowTotal()
	local costs = {}
	for slot, cost in ipairs(box.price.costs) do
		local amount = Total(cost.amount, box.quantity)
		costs[slot] = {texture = cost.texture, amount = amount, short = cost.owned < amount}
	end

	box.total.priceFrame:SetPrice(Total(box.price.money, box.quantity))
	GVS.LayOutCosts(box.total, costs)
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

	-- The buttons say what they will do
	box.stack:SetText(stackable and "Stack (" .. GVS.Number(box.maxStack) .. ")" or "Stack")
	box.max:SetText("Max (" .. GVS.Number(most) .. ")")
	box.buy:SetText(box.quantity > 0 and "Buy " .. GVS.Number(box.quantity) or "Buy")
	ShowTotal()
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
	button:SetSize(30, 30)
	button:SetNormalTexture(ARROW .. way .. "-Up")
	button:SetPushedTexture(ARROW .. way .. "-Down")
	button:SetDisabledTexture(ARROW .. way .. "-Disabled")
	button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	button:SetScript("OnClick", onClick)
	return button
end

local function CreateInput(parent)
	local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	input:SetSize(74, 22)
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

-- The strip at the bottom of the window with the total price
local function CreateTotal(parent)
	local total = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	total:SetHeight(28)

	local label = total:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	label:SetPoint("LEFT", 8, 0)
	label:SetText("Total")

	total.priceFrame = GVS.CreatePrice(total)
	total.priceFrame:SetFont(GVS.Font("NumberFontNormal"))
	total.priceFrame:SetPoint("RIGHT", -8, 0)
	total.costs, total.interactive = {}, false
	total.size = {priceFont = "NumberFontNormal"}
	return total
end

-- A window like the game's own, with the item's icon as its portrait
local function CreateBox()
	box = CreateFrame("Frame", "GoblinVendorShrinkerQuantityFrame", UIParent,
		"ButtonFrameTemplate")
	box:Hide()
	box:SetSize(WIDTH, HEIGHT)
	box:SetFrameStrata("DIALOG")
	box:SetToplevel(true)
	box:SetClampedToScreen(true)
	box:EnableMouse(true)
	box:SetTitle("Buy")

	box.itemName = box:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	box.itemName:SetPoint("TOPLEFT", 64, -26)
	box.itemName:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", -10, -58)
	box.itemName:SetMaxLines(2)

	GVS.Skin("window", box)
	GVS.Skin("close", box.CloseButton)

	local inset = box.Inset
	local input = CreateInput(inset)
	input:SetPoint("TOP", 2, -14)
	box.input = input
	GVS.Skin("editbox", input)

	box.less = CreateArrow(inset, "PrevPage", function() Step(-1) end)
	box.less:SetPoint("RIGHT", input, "LEFT", -12, 0)
	box.more = CreateArrow(inset, "NextPage", function() Step(1) end)
	box.more:SetPoint("LEFT", input, "RIGHT", 8, 0)

	box.stack = CreateButton(inset, "Stack", 104, function(_, button)
		local step = StackStep()
		SetQuantity(box.quantity + (button == "RightButton" and -step or step))
		ShowStackHelp(box.stack)
	end)
	box.stack:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	box.stack:SetPoint("TOPRIGHT", inset, "TOP", -2, -48)
	box.stack:SetScript("OnEnter", ShowStackHelp)
	box.stack:SetScript("OnLeave", GameTooltip_Hide)

	box.max = CreateButton(inset, "Max", 104, function() SetQuantity(Limit()) end)
	box.max:SetPoint("TOPLEFT", inset, "TOP", 2, -48)
	box.max:SetScript("OnEnter", ShowMaxHelp)
	box.max:SetScript("OnLeave", GameTooltip_Hide)

	box.total = CreateTotal(inset)
	box.total:SetPoint("BOTTOMLEFT", 6, 6)
	box.total:SetPoint("BOTTOMRIGHT", -6, 6)

	-- These sit in the window's button bar
	box.buy = CreateButton(box, "Buy", 112, Buy)
	box.buy:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -1, 4)
	local cancel = CreateButton(box, "Cancel", 112, function() box:Hide() end)
	cancel:SetPoint("BOTTOMLEFT", box, "BOTTOM", 1, 4)

	GVS.Skin("arrow", box.less, "<")
	GVS.Skin("arrow", box.more, ">")
	GVS.Skin("panel", box.total)
	for _, button in ipairs({box.stack, box.max, box.buy, cancel}) do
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
	box.itemName:SetText("|c" .. hex .. box.name .. "|r")
	box:SetPortraitToAsset(info.texture)
	Recount()

	box:ClearAllPoints()
	box:SetPoint("LEFT", row, "RIGHT", MerchantFrame:GetRight() - row:GetRight() + 4, 0)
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
