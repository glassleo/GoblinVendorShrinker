-- The Buyback tab as a list like the vendor's, in place of the game's grid of slots
local addonName, GVS = ...

local SLOTS = 12 -- how many sold things the game remembers
local MARGIN = 21 -- how much narrower the list is than the vendor window

local function OnClick(row, button)
	if GVS.SellCursorItem() then return end
	if button ~= "LeftButton" and button ~= "RightButton" then return end

	if IsModifiedClick() then
		HandleModifiedItemClick(GetBuybackItemLink(row:GetID()))
	else
		BuybackItem(row:GetID())
	end
end

local function OnEnter(row)
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetBuybackItem(row:GetID())
	GameTooltip_ShowCompareItem(GameTooltip)

	if IsModifiedClick("DRESSUP") then ShowInspectCursor() else ResetCursor() end
end

local function OnLeave()
	GameTooltip:Hide()
	ResetCursor()
end

local item = {}

local function ShowItem(row, index)
	local name, texture, price, quantity, _, usable = GetBuybackItemInfo(index)
	local link = GetBuybackItemLink(index)
	local _, quality
	if link then _, quality = GVS.ItemInfo(link) end

	item.name, item.texture, item.quality = name, texture, quality or 1
	item.price, item.stack, item.stock = price or 0, quantity or 1, -1
	item.unusable = usable == false

	row:SetID(index)
	row:Display(item, {})
	row:Show()
	-- Buying something back moves the next thing up under the mouse
	if GameTooltip:IsOwned(row) then OnEnter(row) end
end

-- All the slots have to fit, so large rows are made lower here
local function Size()
	local size = GVS.Size()
	-- EllesmereUI's footer names the money above it, which takes more room
	local height = (GVS.UsesEllesmere() and 330 or 348) / SLOTS
	if size.height <= height then return size end

	local fitted = {}
	for key, value in pairs(size) do fitted[key] = value end
	fitted.height = height
	fitted.icon = math.min(size.icon, height - 2)
	fitted.nameLines = 2
	return fitted
end

function GVS.CreateBuybackList()
	local list = CreateFrame("Frame", nil, MerchantFrame)
	list:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 8, -67)
	list:SetHeight(1)
	list:Hide()

	local rows = {}

	local function Draw()
		local size = Size()
		local width = MerchantFrame:GetWidth() - MARGIN
		list:SetWidth(width)

		local count = GetNumBuybackItems()
		for index = 1, math.max(count, #rows) do
			local row = rows[index]
			if index <= count then
				if not row then
					row = GVS.CreateRow(list, true)
					row:SetScript("OnClick", OnClick)
					row:SetScript("OnEnter", OnEnter)
					row:SetScript("OnLeave", OnLeave)
					row:SetScript("OnDragStart", nil)
					row:SetScript("OnHide", nil)
					rows[index] = row
				end
				row:SetPoint("TOPLEFT", 0, -(index - 1) * size.height)
				row:SetSizing(size)
				row:SetWidth(width)
				ShowItem(row, index)
			elseif row then
				row:Hide()
			end
		end
	end

	hooksecurefunc("MerchantFrame_UpdateBuybackInfo", function()
		list:Show()
		Draw()
	end)
	hooksecurefunc("MerchantFrame_UpdateMerchantInfo", function() list:Hide() end)
	MerchantFrame:HookScript("OnSizeChanged", function()
		if list:IsShown() then Draw() end
	end)
	return list
end


--[[ The game's own buyback button does nothing while there is nothing to buy back ]]

function GVS.UpdateBuybackButton()
	local button = MerchantBuyBackItemItemButton
	if not button then return end

	button:SetEnabled(GetNumBuybackItems() > 0) -- no click and no highlight
end


--[[ The border on the game's own buyback button, on the vendor tab ]]

local hidden = false -- whether it is us that took it away

function GVS.UpdateBuybackBorder()
	local button = MerchantBuyBackItemItemButton
	local border = button and button.IconBorder
	if not border then return end

	if not GVS.db.qualityBorder then
		if border:IsShown() then hidden = true end
		border:Hide()
	elseif hidden then
		hidden = false
		border:Show()
	end
end
