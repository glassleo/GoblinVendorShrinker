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

	function element:InitFrame(frame)
		holder = frame
		preview:SetParent(holder)
		preview:ClearAllPoints()
		preview:SetPoint("TOPLEFT", holder, "TOP", -46, 0)
		preview:Show()
		preview:Update()
	end

	Settings.RegisterInitializer(category, element)

	local function Update()
		preview:Update()
		if holder then holder:SetHeight(preview:GetHeight()) end
	end

	return Update
end

local GOLD = 10000 -- copper

-- "Price Over": whether to ask, and from how much gold
local function AddPriceLimit(category, register)
	local enabled = register("confirmPrice", "Price Over", Settings.VarType.Boolean)
	local amount = register("confirmMoney", "Price Over Amount", Settings.VarType.Number)
	local element = Settings.CreateElementInitializer("GoblinVendorShrinkerMoneyTemplate", {
		name = "Price Over",
		tooltip = "Asks for confirmation when the price is higher than this amount of gold.",
	})
	local row

	local function Show()
		local on = GVS.db.confirmPrice
		row.check:SetChecked(on)
		row.input:SetEnabled(on)
		row.input:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5)
		row.input:SetText(tostring(math.floor(GVS.db.confirmMoney / GOLD)))
	end

	local function Build(frame)
		frame.check = CreateFrame("CheckButton", nil, frame, "SettingsCheckboxTemplate")
		frame.check:SetPoint("LEFT", frame, "CENTER", -80, 0)
		frame.check:SetScript("OnClick", function(self)
			enabled:SetValue(self:GetChecked() and true or false)
		end)

		local input = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
		input:SetSize(80, 22)
		input:SetPoint("LEFT", frame.check, "RIGHT", 12, 0)
		input:SetAutoFocus(false)
		input:SetNumeric(true)
		input:SetMaxLetters(8)
		input:SetScript("OnTextChanged", function(self, userInput)
			local gold = userInput and tonumber(self:GetText())
			if gold then amount:SetValue(gold * GOLD) end
		end)
		input:SetScript("OnEnterPressed", input.ClearFocus)
		input:SetScript("OnEscapePressed", input.ClearFocus)
		-- A field left empty goes back to the last amount
		input:SetScript("OnEditFocusLost", Show)
		frame.input = input

		local unit = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		unit:SetPoint("LEFT", input, "RIGHT", 6, 0)
		unit:SetText("Gold")
	end

	function element:InitFrame(frame)
		frame:Init(self) -- the label and tooltip, as on the game's own rows
		row = frame
		if not frame.check then Build(frame) end
		Show()
	end

	Settings.RegisterInitializer(category, element)

	-- The Defaults button changes the settings without going through the row
	local function Changed()
		if row and not row.input:HasFocus() then Show() end
	end
	enabled:SetValueChangedCallback(Changed)
	amount:SetValueChangedCallback(Changed)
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

	Dropdown("size", "Size", "Sets the size of the rows in the vendor list.",
		{{"small", "Small"}, {"medium", "Medium"}, {"large", "Large"}})

	local formats = {}
	for _, format in ipairs(GVS.moneyFormats) do
		formats[#formats + 1] = {format, GVS.MoneyString(SAMPLE_AMOUNT, format)}
	end
	Dropdown("money", "Money Format", "Sets how gold, silver and copper prices are shown.", formats)

	Dropdown("thousands", "Large Numbers", "Sets how thousands are separated in large numbers.", {
		{"comma", GVS.Number(SAMPLE_AMOUNT, "comma")},
		{"space", GVS.Number(SAMPLE_AMOUNT, "space")},
	})

	Settings.CreateColorSwatch(category,
		Register("unavailableColor", "Unavailable Items", Settings.VarType.String),
		"Sets the highlight color for items you can't use.")

	local styles = {
		{"normal", "Show Normally"},
		{"gray", "Gray Out"},
		{"fade", "Fade Out"},
		{"fadegray", "Fade and Gray Out"},
		{"hide", "Hide"},
	}
	Dropdown("learnedStyle", "Collected Cosmetics",
		"Sets how mounts, pets, toys and transmog you have already "
			.. "collected are shown. Also applies to recipes and heirlooms you already have.",
		styles)
	Dropdown("decorStyle", "Owned Decor", "Sets how house decor you already own is shown.", styles)

	updatePreview = AddPreview(category)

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
		CreateSettingsListSectionHeaderInitializer("Large Purchases"))

	Checkbox("confirm", "Confirm Large Purchases",
		"Asks for confirmation before the quantity window makes a large purchase, as set below.")
	Checkbox("confirmStack", "More Than One Stack",
		"Asks for confirmation when buying more than a full stack.")
	Limit("confirmCount", "More Items Than",
		"Asks for confirmation when buying more than this many items.",
		{20, 50, 100, 200, 500, 1000, 5000},
		function(count) return GVS.Number(count) end)
	AddPriceLimit(category, Register)
	Checkbox("confirmCurrency", "Other Currencies",
		"Asks for confirmation when the price includes currencies other than gold, or items.")
	Settings.RegisterAddOnCategory(category)

	SLASH_GOBLINVENDORSHRINKER1 = "/gvs"
	SlashCmdList.GOBLINVENDORSHRINKER = function()
		Settings.OpenToCategory(category:GetID())
	end
end
