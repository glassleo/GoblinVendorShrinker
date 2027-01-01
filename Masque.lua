-- Masque skins for the item icons and the vendor window's buttons. Everything goes in one group,
-- so that one skin applies to all of it.
local addonName, GVS = ...

local RELOAD = "GOBLINVENDORSHRINKER_RELOAD"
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
local function FitAtlases()
	if group.db and group.db.Disabled then return end

	for icon, atlas in pairs(atlases) do
		local info = C_Texture.GetAtlasInfo(atlas)
		if info then
			local ulx, uly, llx, lly, urx, ury, lrx, lry = icon:GetTexCoord()
			local left, width = info.leftTexCoord, info.rightTexCoord - info.leftTexCoord
			local top, height = info.topTexCoord, info.bottomTexCoord - info.topTexCoord
			icon:SetTexture(info.file or info.filename)
			icon:SetTexCoord(left + ulx * width, top + uly * height,
				left + llx * width, top + lly * height,
				left + urx * width, top + ury * height,
				left + lrx * width, top + lry * height)
		end
	end
end

local function Refit()
	if group.ReSkin then group:ReSkin() end
	FitAtlases()
end

local pending = false

-- Skins everything again a frame from now, when the game and Masque are done
local function RefitSoon()
	if pending then return end
	pending = true

	C_Timer.After(0, function()
		pending = false
		Refit()
	end)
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

-- The repair and junk buttons, and the buyback button
local hooked = false

function GVS.SkinVendorButtons()
	if not GVS.UsesMasque() then return end

	for _, name in ipairs(GAME_BUTTONS) do
		local button = _G[name]
		if button and not added[button] then
			local icon = button.Icon or button.icon
			-- The slot art behind the icon would show around the skin
			for _, region in ipairs({button:GetRegions()}) do
				if region:IsObjectType("Texture") and region ~= icon
					and region ~= button:GetPushedTexture() and region ~= button:GetHighlightTexture() then
					region:SetAlpha(0)
				end
			end
			local atlas = icon and icon.GetAtlas and icon:GetAtlas()
			if atlas then atlases[icon] = atlas end
			GVS.MasqueAdd(button, {Icon = icon})
		end
	end

	-- With EllesmereUI's look the buyback button is our own drawing, added where it is made
	local button = MerchantBuyBackItemItemButton
	if not GVS.UsesEllesmere() and button then
		if MerchantBuyBackItemSlotTexture then MerchantBuyBackItemSlotTexture:SetAlpha(0) end
		GVS.MasqueAdd(button, {Icon = button.icon or button.Icon})

		-- The undo arrow moves to the corner, clear of the icon and the skin's border
		local arrow = button.UndoFrame and button.UndoFrame.Arrow
		if arrow then
			arrow:ClearAllPoints()
			arrow:SetPoint("TOPRIGHT", -2, -2)
			arrow:SetSize(14, 14)
		end
	end

	-- The game gives the repair buttons their size when the vendor is opened, after the first
	-- skinning
	if not hooked then
		hooked = true
		hooksecurefunc("MerchantFrame_UpdateRepairButtons", RefitSoon)
	end
	RefitSoon()
end

-- After the option is changed. Our own icons follow at once. The game's buttons can't be put
-- back without a reload, and EllesmereUI's footer is only drawn once.
function GVS.MasqueChanged()
	if GVS.db.masque and not GVS.UsesEllesmere() then
		GVS.SkinVendorButtons()
		return
	end

	StaticPopupDialogs[RELOAD] = StaticPopupDialogs[RELOAD] or {
		text = "Reload the interface to finish changing Masque for the vendor's buttons.",
		button1 = RELOADUI,
		button2 = CANCEL,
		OnAccept = function() ReloadUI() end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
	}
	StaticPopup_Show(RELOAD)
end
