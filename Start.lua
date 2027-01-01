local addonName, GVS = ...

local function Start()
	local list
	local function LoadStyle()
		GVS.LoadStyle(function()
			if list then list:ApplySettings() end
		end)
	end

	-- Everything of ours is built again in the new style
	local function ChangeStyle()
		list:Hide()
		list = nil
		GVS.DiscardQuantityBox()
		LoadStyle()
		list = GVS.CreateList()
	end

	GVS.MatchInstalledStyle()
	LoadStyle()
	GVS.TidyVendorWindow()

	list = GVS.CreateList()
	GVS.RegisterOptions(function() list:ApplySettings() end, ChangeStyle)

	-- Picking a class or spec in the vendor's filter changes what is sold
	hooksecurefunc("SetMerchantFilter", function()
		list.offset = 0
		list:Invalidate()
	end)

	-- EllesmereUI can put a list of its own in the same place
	if EllesmereUIDB and EllesmereUIDB.merchantShowAsList then
		print(GVS.TITLE .. ": turn off EllesmereUI's vendor list view, or the two will overlap.")
	end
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
