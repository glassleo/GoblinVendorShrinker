local addonName, GVS = ...

local function Start()
	local list
	GVS.LoadStyle(function()
		if list then list:ApplySettings() end
	end)
	GVS.TidyVendorWindow()
	GVS.SkinVendorButtons()
	-- The game shows the border again with every update
	hooksecurefunc("MerchantFrame_UpdateMerchantInfo", GVS.UpdateBuybackBorder)
	hooksecurefunc("MerchantFrame_UpdateMerchantInfo", GVS.UpdateBuybackButton)

	list = GVS.CreateList()
	GVS.CreateBuybackList()
	GVS.RegisterOptions(function() list:ApplySettings() end)

	-- Picking a class or spec in the vendor's filter changes what is sold
	hooksecurefunc("SetMerchantFilter", function()
		GVS.CloseQuantityBox() -- its item is no longer where it was
		list.offset = 0
		list:Invalidate()
	end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(self, event, name)
	if event == "PLAYER_LOGOUT" then
		GVS.PruneSettings()
	elseif event == "PLAYER_LOGIN" then
		-- By now the interfaces we may be matching have set themselves up
		Start()
	elseif name == addonName then
		self:UnregisterEvent("ADDON_LOADED")
		GVS.LoadSettings()
		if IsLoggedIn() then Start() else self:RegisterEvent("PLAYER_LOGIN") end
	end
end)
