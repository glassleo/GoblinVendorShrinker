-- The box for buying any number of an item, and asking first when that is a lot
local addonName, GVS = ...

local WIDTH, HEIGHT = 272, 282
local MARGIN = 12 -- at the sides of what is in the window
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

-- Buys `quantity` of the vendor's item at `index` for gold, asking first when that is a lot.
-- For clicks on the list, which don't go through the quantity box.
function GVS.BuyOrAsk(index, quantity)
	local link = GetMerchantItemLink(index)
	local info = link and C_MerchantFrame.GetItemInfo(index)
	if not info then return end

	-- A limited item can't be bought beyond what is left of it
	local stock = info.numAvailable or -1
	if stock > 0 then quantity = math.min(quantity, stock) end

	local _, _, _, _, _, maxStack = GVS.ItemInfo(link)
	local money = math.ceil((info.price or 0) * quantity / math.max(info.stackCount or 1, 1))
	if IsLarge(quantity, maxStack, money, false) then
		StaticPopup_Show(CONFIRM, GVS.Number(quantity), info.name or "",
			{index = index, link = link, quantity = quantity})
	else
		GVS.Buy(index, quantity)
	end
end

--[[ The box ]]

local box

local function Total(amount, quantity)
	return math.ceil(amount * quantity / box.price.stack)
end

local function Limit()
	return math.min(box.affordable, box.room, NO_LIMIT)
end

local function ShowPrice(line, money, costs)
	line.priceFrame:SetPrice(money)
	GVS.LayOutCosts(line, costs) -- other currencies go to the left of the gold
end

-- The quantity in stacks, to two decimals: 5 of a stack of 20 is 0.25. Items that don't
-- stack get a dash.
local function StackCount(quantity, size)
	if not size or size <= 1 then return "-" end

	local hundredths = math.floor(quantity * 100 / size + 0.5)
	if quantity > 0 then hundredths = math.max(hundredths, 1) end -- never "0" for something

	local text = GVS.Number(math.floor(hundredths / 100))
	local part = hundredths % 100
	if part == 0 then return text end
	return text .. "." .. (string.format("%02d", part):gsub("0$", ""))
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
	box.stacks.count:SetText(StackCount(box.quantity, box.maxStack))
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
	-- A currency for sale, and an item the game hasn't loaded, have no stack size
	local stackable = box.maxStack ~= nil and box.maxStack > 1
	box.fewerStacks:SetShown(stackable)
	box.moreStacks:SetShown(stackable)
	box.fewerStacks:SetEnabled(box.quantity > 1)
	box.moreStacks:SetEnabled(box.quantity < most)
	box.max:SetEnabled(most > 0)
	box.stack:SetEnabled(stackable and most > 0)
	box.buy:SetEnabled(box.quantity > 0)

	local changed = box.quantity ~= math.min(box.price.stack, most)
	box.reset:SetEnabled(changed)
	box.reset:GetNormalTexture():SetDesaturated(not changed)
	box.reset:SetAlpha(changed and 1 or 0.3)

	-- The buttons say what they will do
	box.stack:SetText(stackable and GVS.Number(box.maxStack) or "Stack")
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

-- The vendor's list can change while the box is open, which moves another item to its index
local function Gone()
	return GetMerchantItemLink(box.index) ~= box.link
end

local function Buy()
	if box.quantity < 1 then return end
	if Gone() then
		box:Hide()
		return
	end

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

local function CreateButton(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

-- The smaller buttons under the field. In the Blizzard look they are the game's quiet silver
-- buttons, so that the gold arrows and the red Buy button stand out.
local function CreateQuietButton(parent, text, width, onClick)
	if GVS.UsesEllesmere() then return CreateButton(parent, text, width, onClick) end

	local button = CreateFrame("Button", nil, parent, "UIMenuButtonStretchTemplate")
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
	-- Taller than the template's field, for the large number; its border art has to follow
	input:SetSize(140, 26)
	for _, piece in ipairs({input.Left, input.Middle, input.Right}) do
		piece:SetHeight(26)
	end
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
		SetQuantity(typed or 1, not typed or (typed >= 1 and typed <= Limit()))
	end)
	return input
end

-- A line like on a receipt: a label on the left and a price on the right
local function CreatePriceLine(parent, text, y)
	local line = CreateFrame("Frame", nil, parent)
	line:SetHeight(20)
	line:SetPoint("LEFT", parent, "TOPLEFT", MARGIN, y)
	line:SetPoint("RIGHT", parent, "TOPRIGHT", -MARGIN, y)

	line.label = line:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	line.label:SetPoint("LEFT", 4, 0)
	line.label:SetText(text)

	line.priceFrame = GVS.CreatePrice(line)
	line.priceFrame:SetPoint("RIGHT", -4, 0)
	line.priceFrame:SetFont(GVS.Font("NumberFontNormal"))
	line.costs, line.interactive = {}, false
	line.size = {priceFont = "NumberFontNormal"}
	return line
end

-- The item's round icon and name, as at the top of the auction house's buying panel
local function CreateHeader(parent)
	local header = CreateFrame("Frame", nil, parent)
	header:SetSize(WIDTH - 15 - MARGIN, 62)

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

	local input = CreateInput(inset)
	input:SetPoint("CENTER", inset, "TOP", 2, -90)
	box.input = input
	GVS.Skin("editbox", input)

	box.less = CreateArrow(inset, "PrevPage", function() Step(-1) end)
	box.less:SetPoint("RIGHT", input, "LEFT", -8, 0)
	box.more = CreateArrow(inset, "NextPage", function() Step(1) end)
	box.more:SetPoint("LEFT", input, "RIGHT", 4, 0)

	box.stack = CreateQuietButton(inset, "Stack", 80, function() SetQuantity(box.maxStack) end)
	box.stack:SetPoint("RIGHT", inset, "TOP", -22, -118)

	box.max = CreateQuietButton(inset, "Maximum", 80, function() SetQuantity(Limit()) end)
	box.max:SetPoint("LEFT", inset, "TOP", 22, -118)
	box.max:SetScript("OnEnter", ShowMaxHelp)
	box.max:SetScript("OnLeave", GameTooltip_Hide)

	-- Back to what the box opened with, one purchase from the vendor. It sits between
	-- the Stack and Maximum buttons.
	box.reset = CreateFrame("Button", nil, inset)
	box.reset:SetSize(20, 20)
	box.reset:SetPoint("CENTER", inset, "TOP", 0, -118)
	box.reset:SetNormalAtlas("common-icon-undo")
	box.reset:SetHighlightAtlas("common-icon-undo", "ADD")
	box.reset:SetScript("OnClick", function() SetQuantity(box.price.stack) end)

	local line = inset:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint("LEFT", inset, "TOPLEFT", MARGIN, -138)
	line:SetPoint("RIGHT", inset, "TOPRIGHT", -MARGIN, -138)
	line:SetColorTexture(1, 1, 1, 0.15)

	-- How many stacks the quantity comes to, on the receipt's first line
	box.stacks = CreatePriceLine(inset, "Stacks", -154)
	box.stacks.priceFrame:Hide()
	box.stacks.count = box.stacks:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	-- Arrows around it add or remove a stack. The count has a set width, so they stay put.
	box.moreStacks = CreateArrow(box.stacks, "NextPage", function()
		SetQuantity(box.quantity + box.maxStack)
	end)
	box.moreStacks:SetSize(20, 20)
	box.moreStacks:SetPoint("RIGHT", 0, 0)
	box.stacks.count:SetPoint("RIGHT", box.moreStacks, "LEFT", -2, 0)
	box.stacks.count:SetWidth(44)
	box.fewerStacks = CreateArrow(box.stacks, "PrevPage", function()
		SetQuantity(box.quantity - box.maxStack)
	end)
	box.fewerStacks:SetSize(20, 20)
	box.fewerStacks:SetPoint("RIGHT", box.stacks.count, "LEFT", -2, 0)
	GVS.Skin("arrow", box.fewerStacks, "<")
	GVS.Skin("arrow", box.moreStacks, ">")

	box.unit = CreatePriceLine(inset, "Unit Price", -176)
	box.total = CreatePriceLine(inset, "Total Price", -198)

	box.buy = CreateButton(inset, "Buy", WIDTH - 15 - 2 * MARGIN, Buy)
	box.buy:SetPoint("CENTER", inset, "TOP", 0, -228)

	GVS.Skin("arrow", box.less, "<")
	GVS.Skin("arrow", box.more, ">")
	for _, button in ipairs({box.stack, box.max, box.buy}) do
		GVS.Skin("button", button)
	end

	box:SetScript("OnEvent", function()
		if Gone() then
			box:Hide()
			return
		end
		Recount()
		SetQuantity(box.quantity)
	end)
	box:SetScript("OnShow", function(self)
		self:RegisterEvent("PLAYER_MONEY")
		self:RegisterEvent("BAG_UPDATE_DELAYED")
		self:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
		self:RegisterEvent("MERCHANT_UPDATE")
		self:RegisterEvent("MERCHANT_FILTER_ITEM_UPDATE")
		self:RegisterEvent("GET_ITEM_INFO_RECEIVED") -- for the stack size of a new item
	end)
	box:SetScript("OnHide", function(self)
		self:UnregisterAllEvents()
		self.input:ClearFocus()
		self.owner = nil
		GVS.MarkBuying(nil)
	end)
end

-- Opens the box to the right of the vendor window, level with `row`, for the vendor's item at
-- `index`. It starts on one purchase from the vendor, or on a full stack with `fullStack`.
function GVS.OpenQuantityBox(row, index, fullStack)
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
	-- Level with the row, but never reaching above or below the vendor window
	local _, middle = row:GetCenter()
	local half = HEIGHT / 2
	local level = math.min(math.max(middle, MerchantFrame:GetBottom() + half),
		MerchantFrame:GetTop() - half)
	box:SetPoint("LEFT", row, "RIGHT", MerchantFrame:GetRight() - row:GetRight() + 4,
		level - middle)
	box:Show()
	GVS.MarkBuying(index)
	SetQuantity(fullStack and box.maxStack or price.stack)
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
