local addonName, GVS = ...

local ROW_WIDTH, PADDING = 296, 4
local SAMPLE_AMOUNT = 1234567
local SAMPLES = {
	{
		name = "Refreshing Spring Water", quality = 1, price = 25,
		texture = "Interface\\Icons\\INV_Drink_07",
	},
	{
		name = "Traveler's Backpack", quality = 2, price = 12000,
		texture = "Interface\\Icons\\INV_Misc_Bag_08",
	},
	{
		name = "Enchanted Greatsword of the Fallen Kings", quality = 3, price = 12345075,
		texture = "Interface\\Icons\\INV_Sword_04",
		unusable = true, unavailable = true,
	},
	{
		name = "Timely Buzzbee", quality = 4, price = 0, kind = "learned",
		itemID = 232624, currencyID = 1166, amount = 5000,
	},
	{
		name = "Ornate Lantern", quality = 1, price = 500000, kind = "decor",
		texture = "Interface\\Icons\\INV_Misc_Lantern_01",
	},
}
for _, sample in ipairs(SAMPLES) do
	sample.stock, sample.stack = -1, 1
end

local function CreatePreview()
	local box = CreateFrame("Frame", nil, UIParent, "InsetFrameTemplate")
	box:Hide()
	box:SetWidth(ROW_WIDTH + PADDING * 2)
	GVS.Skin("panel", box)

	local rows = {}
	for number in ipairs(SAMPLES) do
		rows[number] = GVS.CreateRow(box, false)
		rows[number]:SetWidth(ROW_WIDTH)
	end

	function box:Update()
		local size = GVS.Size()
		local shown = 0
		for number, sample in ipairs(SAMPLES) do
			local row = rows[number]
			row:SetShown(GVS.Style(sample.kind) ~= "hide")
			if row:IsShown() then shown = shown + 1 end
			row:SetPoint("TOPLEFT", PADDING, -PADDING - math.max(shown - 1, 0) * size.height)
			row:SetSizing(size)

			local costs = {}
			if sample.currencyID then
				local currency = C_CurrencyInfo.GetCurrencyInfo(sample.currencyID)
				costs[1] = {texture = currency and currency.iconFileID, amount = sample.amount}
				sample.texture = C_Item.GetItemIconByID(sample.itemID)
			end
			row:Display(sample, costs)
		end
		self:SetHeight(size.height * shown + PADDING * 2)
	end

	box:Update()
	return box
end

local function AddPreview(category)
	local preview = CreatePreview()
	local element = Settings.CreateElementInitializer(
		"GoblinVendorShrinkerPreviewTemplate", {name = "Preview"})
	local holder

	function element:GetExtent()
		return preview:GetHeight()
	end

	local function Place()
		preview:SetParent(holder)
		preview:ClearAllPoints()
		preview:SetPoint("TOPLEFT", holder, "TOP", -46, 0)
		preview:Show()
		preview:Update()
	end

	function element:InitFrame(frame)
		holder = frame
		Place()
	end

	Settings.RegisterInitializer(category, element)

	local function Update()
		preview:Update()
		if holder then holder:SetHeight(preview:GetHeight()) end
	end

	-- A new style needs new rows
	local function Rebuild()
		preview:Hide()
		preview = CreatePreview()
		if holder then
			Place()
			Update()
		end
	end

	return Update, Rebuild
end

function GVS.RegisterOptions(onChange, onStyle)
	local category = Settings.RegisterVerticalLayoutCategory(GVS.TITLE)
	local updatePreview, rebuildPreview

	local function Changed()
		onChange()
		updatePreview()
	end

	local function Register(key, label, kind)
		local setting = Settings.RegisterAddOnSetting(category,
			"GoblinVendorShrinker_" .. key, key, GVS.db, kind, label, GVS.defaults[key])
		setting:SetValueChangedCallback(Changed)
		return setting
	end

	local function Dropdown(key, label, tooltip, choices)
		local setting = Register(key, label, Settings.VarType.String)
		Settings.CreateDropdown(category, setting, function()
			local container = Settings.CreateControlTextContainer()
			for _, choice in ipairs(choices) do container:Add(choice[1], choice[2]) end
			return container:GetData()
		end, tooltip)
	end

	Settings.RegisterInitializer(category, CreateSettingsListSectionHeaderInitializer("Appearance"))

	local style = Settings.RegisterAddOnSetting(category, "GoblinVendorShrinker_style", "style",
		GVS.db, Settings.VarType.String, "Style", GVS.defaults.style)
	style:SetValueChangedCallback(function()
		onStyle()
		rebuildPreview()
	end)
	Settings.CreateDropdown(category, style, function()
		local container = Settings.CreateControlTextContainer()
		for _, choice in ipairs(GVS.styles) do
			local value, label = choice[1], choice[2]
			-- Say what Automatic has found
			if value == "auto" then
				for _, other in ipairs(GVS.styles) do
					if other[1] == GVS.AutoStyle() then label = label .. ": " .. other[2] end
				end
			end
			container:Add(value, label)
		end
		return container:GetData()
	end, "Match the look of another interface. It doesn't have to be installed.")

	Dropdown("size", "Size", "The size of the rows in the vendor list",
		{{"small", "Small"}, {"medium", "Medium"}, {"large", "Large"}})

	local formats = {}
	for _, format in ipairs(GVS.moneyFormats) do
		formats[#formats + 1] = {format, GVS.MoneyString(SAMPLE_AMOUNT, format)}
	end
	Dropdown("money", "Money format", "How gold, silver and copper prices are shown", formats)

	Dropdown("thousands", "Large numbers", "How thousands are separated in large prices", {
		{"comma", GVS.Number(SAMPLE_AMOUNT, "comma")},
		{"space", GVS.Number(SAMPLE_AMOUNT, "space")},
	})

	Settings.CreateColorSwatch(category,
		Register("unavailableColor", "Unavailable items", Settings.VarType.String),
		"The highlight for items you can't use")

	local styles = {
		{"normal", "Show normally"},
		{"gray", "Gray out"},
		{"fade", "Fade out"},
		{"fadegray", "Fade and gray out"},
		{"hide", "Hide"},
	}
	Dropdown("learnedStyle", "Collected cosmetics",
		"How to show mounts, pets, toys and transmog you have already "
			.. "collected. Recipes and heirlooms you already have are shown the same way.",
		styles)
	Dropdown("decorStyle", "Owned decor", "How to show house decor you already own", styles)

	updatePreview, rebuildPreview = AddPreview(category)

	local function Checkbox(key, label, tooltip)
		Settings.CreateCheckbox(category,
			Register(key, label, Settings.VarType.Boolean), tooltip)
	end

	local function Limit(key, label, tooltip, values, format)
		local setting = Register(key, label, Settings.VarType.Number)
		Settings.CreateDropdown(category, setting, function()
			local container = Settings.CreateControlTextContainer()
			container:Add(0, "Never")
			for _, value in ipairs(values) do container:Add(value, format(value)) end
			return container:GetData()
		end, tooltip)
	end

	Settings.RegisterInitializer(category,
		CreateSettingsListSectionHeaderInitializer("Large purchases"))

	Checkbox("confirm", "Ask before large purchases",
		"Ask before the quantity box buys a lot, by the rules below")
	Checkbox("confirmStack", "More than one stack", "Ask when buying more than a full stack")
	Limit("confirmCount", "More items than", "Ask when buying more than this many",
		{20, 50, 100, 200, 500, 1000, 5000},
		function(count) return GVS.Number(count) end)
	Limit("confirmMoney", "Price over", "Ask when the gold price is higher than this",
		{100000, 500000, 1000000, 5000000, 10000000, 50000000, 100000000, 500000000},
		function(copper) return GVS.Number(copper / 10000) .. " gold" end)
	Checkbox("confirmCurrency", "Paying with anything but gold",
		"Ask when the price includes other currencies or items")
	Settings.RegisterAddOnCategory(category)
end
