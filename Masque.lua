-- Masque skins for the item icons and the vendor window's buttons. Everything goes in one group,
-- so that one skin applies to all of it. Masque only ever gets buttons of our own: on the game's
-- buttons a copy lies on top, so turning the option off is just taking the copy away.
local addonName, GVS = ...

local GAME_BUTTONS = {
	"MerchantRepairItemButton", "MerchantRepairAllButton",
	"MerchantGuildBankRepairButton", "MerchantSellAllJunkButton",
}

local group
local added = setmetatable({}, {__mode = "k"}) -- nothing is stored on the game's frames
local atlases = {} -- icon texture -> the atlas it showed

function GVS.HasMasque()
	if not group then
		local Masque = LibStub and LibStub("Masque", true)
		group = Masque and Masque:Group(GVS.TITLE)
	end
	return group ~= nil
end

function GVS.UsesMasque()
	return GVS.db.masque and GVS.HasMasque()
end

-- Masque crops an icon by its texture coordinates, which would show the whole sheet that an
-- atlas is cut from. This moves the crop back inside the atlas. Call it exactly once after all
-- of the buttons have been skinned, as a second call would crop what is already cropped.
local function FitAtlas(icon)
	local info = atlases[icon] and C_Texture.GetAtlasInfo(atlases[icon])
	if not info or group.db and group.db.Disabled then return end

	local ulx, uly, llx, lly, urx, ury, lrx, lry = icon:GetTexCoord()
	local left, width = info.leftTexCoord, info.rightTexCoord - info.leftTexCoord
	local top, height = info.topTexCoord, info.bottomTexCoord - info.topTexCoord
	icon:SetTexture(info.file or info.filename)
	icon:SetTexCoord(left + ulx * width, top + uly * height, left + llx * width, top + lly * height,
		left + urx * width, top + ury * height, left + lrx * width, top + lry * height)
end

local function FitAtlases()
	for icon in pairs(atlases) do FitAtlas(icon) end
end

local watching = false

function GVS.MasqueAdd(button, regions)
	if added[button] or not GVS.HasMasque() then return end
	added[button] = true

	group:AddButton(button, regions, "Item")

	if not watching and group.RegisterCallback then
		watching = true
		-- A change of skin in Masque's options skins everything again
		group:RegisterCallback(function() C_Timer.After(0, FitAtlases) end)
	end
end

-- After a size change
function GVS.MasqueResize(button)
	if added[button] and group.ReSkin then group:ReSkin(button) end
end


--[[ The copies on the game's buttons ]]

local copies = {} -- the game's button -> our copy
local alphas = setmetatable({}, {__mode = "k"}) -- region -> how see-through it was before

-- Makes a region of the game's see-through, or puts it back
local function Conceal(region, concealed)
	if not region then return end

	if concealed then
		alphas[region] = alphas[region] or region:GetAlpha()
		region:SetAlpha(0)
	elseif alphas[region] then
		region:SetAlpha(alphas[region])
		alphas[region] = nil
	end
end

-- Masque works out the size of everything from the button's own. A button that only takes its
-- size from its anchors has none until it has been laid out, which leaves the textures drawn
-- at the size of their files, so the size is given outright.
local function SizeCopy(copy, button)
	local width, height = button:GetSize()
	if not width or width == 0 then width, height = 36, 36 end
	if copy.width == width and copy.height == height then return false end

	copy.width, copy.height = width, height
	copy:SetSize(width, height)
	return true
end

-- A button that looks like `button` and lies on it. The mouse goes through to the game's.
local function CreateCopy(button)
	local copy = CreateFrame("Button", nil, button)
	copy:SetPoint("CENTER")
	SizeCopy(copy, button)
	copy:SetFrameLevel(button:GetFrameLevel() + 5)
	copy:EnableMouse(false)
	copy:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	copy:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

	copy.icon = copy:CreateTexture(nil, "BORDER")
	copy.icon:SetAllPoints()

	-- A button that is off (nothing to buy back) does not light up or go down
	button:HookScript("OnEnter", function() if button:IsEnabled() then copy:LockHighlight() end end)
	button:HookScript("OnLeave", function() copy:UnlockHighlight() end)
	button:HookScript("OnMouseDown", function()
		if button:IsEnabled() then copy:SetButtonState("PUSHED") end
	end)
	button:HookScript("OnMouseUp", function() copy:SetButtonState("NORMAL") end)
	return copy
end

local function CopyRepair(button)
	local copy = CreateCopy(button)
	local icon = button.Icon or button.icon
	local atlas = icon and icon.GetAtlas and icon:GetAtlas()
	if atlas then
		copy.icon:SetAtlas(atlas)
		atlases[copy.icon] = atlas
	elseif icon then
		copy.icon:SetTexture(icon:GetTexture())
	end

	-- The game grays the icon out when there is nothing to do
	if icon then
		copy.icon:SetDesaturated(icon:IsDesaturated())
		hooksecurefunc(icon, "SetDesaturated", function(_, gray) copy.icon:SetDesaturated(gray) end)
		hooksecurefunc(icon, "SetDesaturation", function(_, gray) copy.icon:SetDesaturation(gray) end)
	end

	GVS.MasqueAdd(copy, {Icon = copy.icon})
	return copy
end

-- The last thing sold: its icon, count and quality, with a small arrow to tell it apart
local function CopyBuyback(button)
	local copy = CreateCopy(button)
	copy.Count = copy:CreateFontString(nil, "ARTWORK", "NumberFontNormal")
	copy.Count:SetPoint("BOTTOMRIGHT", -3, 3)
	copy.IconBorder = copy:CreateTexture(nil, "OVERLAY")
	copy.IconBorder:SetAllPoints()
	copy.IconBorder:SetTexture("Interface\\Common\\WhiteIconFrame")
	copy.arrow = copy:CreateTexture(nil, "OVERLAY", nil, 2)
	copy.arrow:SetAtlas("common-icon-undo")

	GVS.MasqueAdd(copy, {Icon = copy.icon, Count = copy.Count, IconBorder = copy.IconBorder})
	return copy
end

local function ShowSold(copy)
	local index = GetNumBuybackItems()
	local texture, quantity
	if index > 0 then
		local _
		_, texture, _, quantity = GetBuybackItemInfo(index)
	end

	copy.icon:SetTexture(texture)
	copy.icon:SetShown(texture ~= nil)
	copy.Count:SetText((quantity or 0) > 1 and quantity or "")

	-- Common items have an outline too, as on the game's own button
	local link = texture and GetBuybackItemLink(index)
	local quality = link and select(3, C_Item.GetItemInfo(link))
	copy.IconBorder:SetShown(GVS.db.qualityBorder and (quality or 0) >= 1)
	if quality then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		copy.IconBorder:SetVertexColor(r, g, b)
	end

	copy.arrow:SetDesaturated(not texture)
	if not texture then -- the last thing may just have been bought back under the mouse
		copy:UnlockHighlight()
		copy:SetButtonState("NORMAL")
	end
	copy.arrow:ClearAllPoints()
	if texture then
		copy.arrow:SetSize(14, 14)
		copy.arrow:SetPoint("TOPRIGHT", -2, -2)
	else
		copy.arrow:SetSize(20, 20)
		copy.arrow:SetPoint("CENTER")
	end
end

-- Shows or removes the copies as the option says
local function Refresh()
	local on = GVS.UsesMasque()
	local buyback = MerchantBuyBackItemItemButton

	for _, name in ipairs(GAME_BUTTONS) do
		local button = _G[name]
		if button and on and not copies[button] then copies[button] = CopyRepair(button) end
	end
	if buyback and on and not copies[buyback] then copies[buyback] = CopyBuyback(buyback) end

	for button, copy in pairs(copies) do
		copy:SetShown(on)
		for _, region in ipairs({button:GetRegions()}) do
			if region:IsObjectType("Texture") or region:IsObjectType("FontString") then
				Conceal(region, on)
			end
		end
	end

	if copies[buyback] then
		Conceal(buyback.UndoFrame, on)
		Conceal(MerchantBuyBackItemSlotTexture, on)
		Conceal(GVS.soldArt, on) -- EllesmereUI's look draws its own
		ShowSold(copies[buyback])
	end

	if on then
		-- The game gives the repair buttons their size when a vendor is opened, and a copy is
		-- skinned again only when that has changed
		for button, copy in pairs(copies) do
			if SizeCopy(copy, button) or not copy.skinned then
				copy.skinned = true
				if group.ReSkin then group:ReSkin(copy) end
				FitAtlas(copy.icon)
			end
		end
	end
end

local pending, hooked = false, false

-- A frame from now, when the game and Masque are done
local function RefreshSoon()
	if pending then return end
	pending = true

	C_Timer.After(0, function()
		pending = false
		Refresh()
	end)
end

-- The repair and junk buttons, and the buyback button
function GVS.SkinVendorButtons()
	if not GVS.HasMasque() then return end

	-- The game sizes and repaints its buttons as the vendor is used
	if not hooked then
		hooked = true
		hooksecurefunc("MerchantFrame_UpdateRepairButtons", RefreshSoon)
		hooksecurefunc("MerchantFrame_UpdateMerchantInfo", RefreshSoon)
	end
	Refresh()
	RefreshSoon()
end
