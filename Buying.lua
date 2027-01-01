-- What clicking, dragging and hovering a row does
local addonName, GVS = ...

local SPLIT_LIMIT = 250

function GVS.Buy(index, quantity)
	local info = C_MerchantFrame.GetItemInfo(index)
	local stock = info and info.numAvailable or -1
	if stock > 0 then quantity = math.min(quantity, stock) end

	local perCall = math.max(GetMerchantItemMaxStack(index), 1)
	while quantity > 0 do
		local amount = math.min(quantity, perCall)
		BuyMerchantItem(index, amount)
		quantity = quantity - amount
	end
end

local function BuyVendorStack(index)
	if not GetMerchantItemLink(index) then return end

	local info = C_MerchantFrame.GetItemInfo(index)
	GVS.Buy(index, info and info.stackCount or 1)
end

local function BuyFullStack(index)
	local link = GetMerchantItemLink(index)
	if not link then return end

	local name, _, _, _, _, maxStack = GVS.ItemInfo(link)
	if name then GVS.Buy(index, maxStack) else BuyVendorStack(index) end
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


--[[ The quantity box ]]

-- The index is kept from when the box opened, since the row may have scrolled since then
local function OnSplit(owner, quantity)
	GVS.Buy(owner.splitIndex, quantity)
end

function GVS.OpenQuantityBox(owner, index)
	if not GetMerchantItemLink(index) then return end

	owner.splitIndex, owner.SplitStack = index, OnSplit
	StackSplitFrame:OpenStackSplitFrame(SPLIT_LIMIT, owner, "LEFT", "RIGHT")
end

function GVS.CloseQuantityBox(owner)
	if StackSplitFrame.owner == owner and StackSplitFrame:IsShown() then
		StackSplitFrame:Hide()
	end
end


--[[ Row scripts ]]

function GVS.OnRowClick(row, button)
	local index = row:GetID()
	local barter = GetMerchantItemCostInfo(index) > 0

	if IsAltKeyDown() and not barter then
		BuyFullStack(index)
	elseif button == "RightButton" and IsShiftKeyDown() and GVS.db.splitting ~= "button" then
		GVS.OpenQuantityBox(row, index)
	elseif IsModifiedClick() then
		HandleModifiedItemClick(GetMerchantItemLink(index))
	elseif barter and NeedsConfirmation(index) then
		MerchantFrame_ConfirmExtendedItemCost(row)
	else
		BuyVendorStack(index)
	end
end

function GVS.OnRowDragStart(row)
	MerchantFrame.extendedCost = nil
	PickupMerchantItem(row:GetID())
	if row.extendedCost then MerchantFrame.extendedCost = row end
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
