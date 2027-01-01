local addonName, GVS = ...

local function Start()
	GVS.LoadSettings()
	GVS.TidyVendorWindow()

	local list = GVS.CreateList()
	GVS.RegisterOptions(function() list:ApplySettings() end)

	-- Picking a class or spec in the vendor's filter changes what is sold
	hooksecurefunc("SetMerchantFilter", function()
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
	elseif name == addonName then
		self:UnregisterEvent("ADDON_LOADED")
		Start()
	end
end)
