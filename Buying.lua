-- What clicking, dragging and hovering a row does
local addonName, GVS = ...

local DELAY = 0.15 -- the server drops purchases that come too fast

local queue = {}
local waiting = false

-- Buys the next stack in line, then waits before the one after
local function BuyNext()
	local order = queue[1]
	if not order or GetMerchantItemLink(order.index) ~= order.link then
		wipe(queue)
		waiting = false
		return
	end

	local amount = math.min(order.left, order.perCall)
	BuyMerchantItem(order.index, amount)
	order.left = order.left - amount
	if order.left <= 0 then table.remove(queue, 1) end

	waiting = true
	C_Timer.After(DELAY, BuyNext)
end

function GVS.Buy(index, quantity)
	local link = GetMerchantItemLink(index)
	local info = C_MerchantFrame.GetItemInfo(index)
	local stock = info and info.numAvailable or -1
	if stock > 0 then quantity = math.min(quantity, stock) end
	if not link or quantity <= 0 then return end

	GVS.FlashBought(index)

	-- Currencies have no stacks, so they are bought all at once
	local perCall = link:match("currency:") and quantity
		or math.max(GetMerchantItemMaxStack(index), 1)
	queue[#queue + 1] = {index = index, link = link, left = quantity, perCall = perCall}
	if not waiting then BuyNext() end
end

local function BuyVendorStack(index)
	if not GetMerchantItemLink(index) then return end

	local info = C_MerchantFrame.GetItemInfo(index)
	GVS.BuyOrAsk(index, info and info.stackCount or 1)
end

local function BuyFullStack(index)
	local link = GetMerchantItemLink(index)
	if not link then return end

	local name, _, _, _, _, maxStack = GVS.ItemInfo(link)
	if name then GVS.BuyOrAsk(index, maxStack) else BuyVendorStack(index) end
end

-- Cheap barter, such as handing over holiday trinkets, doesn't need a "are you sure?"
local function NeedsConfirmation(index)
	local id = GetMerchantItemID(index)
	if id and C_Heirloom.IsItemHeirloom(id) then return true end

	for slot = 1, GetMerchantItemCostInfo(index) do
		local _, _, link, currencyName = GetMerchantItemCostItem(index, slot)
		if currencyName then return true end

		if link then
			local quality = select(3, C_Item.GetItemInfo(link))
			if not quality or quality >= Enum.ItemQuality.Uncommon then return true end
		end
	end
	return false
end


--[[ Row scripts ]]

-- A bag item held on the cursor is sold by clicking or dropping it on the list, as on the
-- rest of the vendor window. Returns whether there was one.
function GVS.SellCursorItem()
	if not CursorHasItem() then return false end

	-- The game asks first about some things, such as ones that can still be refunded
	local refund = MerchantFrame.refundItem
	if not (refund and ContainerFrame_GetExtendedPriceString(refund,
		MerchantFrame.refundItemEquipped)) then
		PickupMerchantItem(0)
	end
	return true
end

function GVS.OnRowClick(row, button)
	if GVS.SellCursorItem() then return end
	-- The other mouse buttons buy nothing
	if button ~= "LeftButton" and button ~= "RightButton" then return end

	local index = row:GetID()
	local barter = GetMerchantItemCostInfo(index) > 0

	-- The quantity box shows what is paid, so it opens for barter too
	if IsAltKeyDown() and GVS.db.altClick == "off" then
		return -- nothing, so that a stray Alt-Click costs nothing
	elseif IsAltKeyDown() and GVS.db.altClick == "dialog" then
		GVS.OpenQuantityBox(row, index, true)
	elseif IsAltKeyDown() and not barter then
		BuyFullStack(index)
	elseif button == "RightButton" and IsShiftKeyDown() then
		GVS.OpenQuantityBox(row, index)
	elseif IsModifiedClick() then
		-- As on the game's own buttons: linking in chat or trying on comes first, and
		-- otherwise Shift-Click asks how many
		if not HandleModifiedItemClick(GetMerchantItemLink(index))
			and IsModifiedClick("SPLITSTACK") then
			GVS.OpenQuantityBox(row, index)
		end
	elseif barter and NeedsConfirmation(index) then
		MerchantFrame_ConfirmExtendedItemCost(row)
	else
		BuyVendorStack(index)
	end
end

function GVS.OnRowDragStart(row)
	MerchantFrame.extendedCost, MerchantFrame.highPrice = nil, nil
	PickupMerchantItem(row:GetID())
	if row.extendedCost then
		MerchantFrame.extendedCost = row
	elseif GVS.db.confirm and GVS.db.confirmPrice and (row.price or 0) > GVS.db.confirmMoney then
		MerchantFrame.highPrice = row -- the game asks when it is dropped in a bag
	end
end

function GVS.OnRowEnter(row)
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetMerchantItem(row:GetID())
	GameTooltip_ShowCompareItem(GameTooltip)
	MerchantFrame.itemHover = row:GetID()

	if IsModifiedClick("DRESSUP") then ShowInspectCursor() else ResetCursor() end
end

function GVS.OnRowLeave()
	GameTooltip:Hide()
	ResetCursor()
	MerchantFrame.itemHover = nil
end
