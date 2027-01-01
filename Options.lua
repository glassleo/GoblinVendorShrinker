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
		name = "Timely Buzzbee", quality = 4, price = 0, learned = true,
		itemID = 232624, currencyID = 1166, amount = 5000,
	},
}
for _, sample in ipairs(SAMPLES) do
	sample.stock, sample.stack = -1, 1
end

local function CreatePreview()
	local box = CreateFrame("Frame", nil, UIParent, "InsetFrameTemplate")
	box:Hide()
	box:SetWidth(ROW_WIDTH + PADDING * 2)

	local rows = {}
	for number in ipairs(SAMPLES) do
		rows[number] = GVS.CreateRow(box, false)
		rows[number]:SetWidth(ROW_WIDTH)
	end

	function box:Update()
		local size = GVS.Size()
		for number, sample in ipairs(SAMPLES) do
			local row = rows[number]
			row:SetPoint("TOPLEFT", PADDING, -PADDING - (number - 1) * size.height)
			row:SetSizing(size)

			local costs = {}
			if sample.currencyID then
				local currency = C_CurrencyInfo.GetCurrencyInfo(sample.currencyID)
				costs[1] = {texture = currency and currency.iconFileID, amount = sample.amount}
				sample.texture = C_Item.GetItemIconByID(sample.itemID)
			end
			row:Display(sample, costs)
		end
		self:SetHeight(size.height * #SAMPLES + PADDING * 2)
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

	function element:InitFrame(frame)
		holder = frame
		preview:SetParent(frame)
		preview:ClearAllPoints()
		preview:SetPoint("TOPLEFT", frame, "TOP", -46, 0)
		preview:Show()
		preview:Update()
	end

	Settings.RegisterInitializer(category, element)

	return function()
		preview:Update()
		if holder then holder:SetHeight(preview:GetHeight()) end
	end
end

function GVS.RegisterOptions(onChange)
	local category = Settings.RegisterVerticalLayoutCategory(GVS.TITLE)
	local updatePreview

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

	Settings.CreateCheckbox(category,
		Register("grayLearned", "Gray out learned items", Settings.VarType.Boolean),
		"Show items you have already learned or collected in gray")

	Dropdown("splitting", "Stack splitting", "How to choose the number of items to buy", {
		{"button", "Button"},
		{"click", "Shift-Right Click"},
		{"both", "Button or Shift-Right Click"},
	})

	updatePreview = AddPreview(category)
	Settings.RegisterAddOnCategory(category)
end
