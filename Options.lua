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
		name = "Recipe: Hearty Feast", quality = 1, price = 40000, kind = "recipe",
		texture = "Interface\\Icons\\INV_Scroll_03",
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

	-- The same background as the vendor window has
	if not GVS.UsesEllesmere() then
		local art = box:CreateTexture(nil, "BACKGROUND", nil, 1)
		art:SetAllPoints()
		art:SetAtlas("character-panel-background")
	end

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
			row:SetShown(GVS.Choice(sample.kind) ~= "hide")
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

-- The preview stands beside the options window, next to whichever option is being changed,
-- for as long as our page is the one shown
local function AddPreview(layout)
	-- A small window of its own, framed like the game's other panels
	local panel = CreateFrame("Frame", nil, SettingsPanel, "DefaultPanelFlatTemplate")
	panel:Hide()
	panel:SetPoint("TOPLEFT", SettingsPanel, "TOPRIGHT", 2, -40)
	panel:SetClampedToScreen(true) -- over the window's edge on a narrow screen
	panel:EnableMouse(true) -- clicks don't go through to the world
	panel:SetTitle("Preview")
	GVS.Skin("window", panel)

	local preview = CreatePreview()
	preview:SetParent(panel)
	preview:SetPoint("TOPLEFT", 14, -30)
	preview:Show()

	local function Update()
		preview:Update()
		panel:SetSize(preview:GetWidth() + 24, preview:GetHeight() + 40)
	end

	-- The search results are a layout of their own
	hooksecurefunc(SettingsPanel, "DisplayLayout", function(_, shown)
		panel:SetShown(shown == layout)
		if panel:IsShown() then Update() end
	end)

	return Update
end

-- A limit with a checkbox and a field for its value: {name, tooltip, enabled, value}, where
-- the last two are setting keys. `scale` is what is saved for each 1 typed, and `unit` is
-- written after the field.
local function AddLimit(category, register, limit)
	local enabled = register(limit.enabled, limit.name, Settings.VarType.Boolean)
	local value = register(limit.value, limit.name .. " Amount", Settings.VarType.Number)
	local element = Settings.CreateElementInitializer("GoblinVendorShrinkerLimitTemplate",
		{name = limit.name, tooltip = limit.tooltip})
	local scale = limit.scale or 1
	local row

	local function Show()
		local on = GVS.db[limit.enabled]
		local shade = on and 1 or 0.5
		row.check:SetChecked(on)
		row.input:SetEnabled(on)
		row.input:SetTextColor(shade, shade, shade)
		row.input:SetText(tostring(math.floor(GVS.db[limit.value] / scale)))
		row.unit:SetText(limit.unit or "")
	end

	-- What the row does for the limit it currently shows. The settings list hands the same
	-- frames to different rows.
	local actions = {
		check = function(on) enabled:SetValue(on) end,
		type = function(number) value:SetValue(number * scale) end,
		show = Show,
	}

	local function Build(frame)
		frame.check = CreateFrame("CheckButton", nil, frame, "SettingsCheckboxTemplate")
		frame.check:SetPoint("LEFT", frame, "CENTER", -80, 0)
		frame.check:SetScript("OnClick", function(self)
			frame.actions.check(self:GetChecked() and true or false)
		end)

		local input = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
		input:SetSize(80, 22)
		input:SetPoint("LEFT", frame.check, "RIGHT", 12, 0)
		input:SetAutoFocus(false)
		input:SetNumeric(true)
		input:SetMaxLetters(8)
		input:SetScript("OnTextChanged", function(self, userInput)
			local number = userInput and tonumber(self:GetText())
			if number then frame.actions.type(number) end
		end)
		input:SetScript("OnEnterPressed", input.ClearFocus)
		input:SetScript("OnEscapePressed", input.ClearFocus)
		-- A field left empty goes back to the last value
		input:SetScript("OnEditFocusLost", function() frame.actions.show() end)
		frame.input = input

		frame.unit = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		frame.unit:SetPoint("LEFT", input, "RIGHT", 6, 0)
	end

	function element:InitFrame(frame)
		frame:Init(self) -- the label and tooltip, as on the game's own rows
		row = frame
		if not frame.check then Build(frame) end
		frame.actions = actions
		Show()
	end

	Settings.RegisterInitializer(category, element)

	-- The Defaults button changes the settings without going through the row
	local function Changed()
		if row and row.actions == actions and not row.input:HasFocus() then Show() end
	end
	enabled:SetValueChangedCallback(Changed)
	value:SetValueChangedCallback(Changed)
end

-- Puts something of ours to the right of a row's checkbox. The settings list hands the same
-- frames to different rows, so it is taken away again with the row.
local function AddBeside(row, create)
	local extra

	hooksecurefunc(row, "InitFrame", function(_, frame)
		extra = extra or create(frame)
		extra:SetParent(frame)
		extra:ClearAllPoints()
		extra:SetPoint("LEFT", frame.Checkbox, "RIGHT", 8, 0)
		extra:Show()
	end)

	hooksecurefunc(row, "Resetter", function()
		if extra then extra:Hide() end
	end)
end

local function CreateWarning(frame)
	local label = frame:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
	label:SetText("Masque is not installed")
	return label
end

-- Masque's options window, opened on our group of buttons
local function OpenMasque()
	local dialog = LibStub("AceConfigDialog-3.0", true)
	if dialog then
		dialog:Open("Masque")
		dialog:SelectGroup("Masque", "Skins", GVS.TITLE)
	else
		HideUIPanel(SettingsPanel)
		SlashCmdList.MASQUE("")
	end
end

local function CreateSkinButton(frame)
	local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	button:SetSize(110, 22)
	button:SetText("Choose Skin")
	button:SetScript("OnClick", OpenMasque)
	return button
end

function GVS.RegisterOptions(onChange)
	local category, layout = Settings.RegisterVerticalLayoutCategory(GVS.TITLE)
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

	-- Without Masque the checkbox is there but grayed out and unchecked, on a value of its own
	-- so that the player's choice is kept for when Masque is back
	local has = GVS.HasMasque()
	local masque = Settings.RegisterAddOnSetting(category, "GoblinVendorShrinker_masque",
		"masque", has and GVS.db or {masque = false}, Settings.VarType.Boolean, "Use Masque",
		has and GVS.defaults.masque)
	masque:SetValueChangedCallback(function()
		Changed()
		GVS.SkinVendorButtons()
	end)
	local checkbox = Settings.CreateCheckbox(category, masque, has
		and "Skins the item icons and the vendor's buttons with Masque. The skin is chosen in "
			.. "Masque's own options."
		or "Masque is not installed or not enabled, so this can't be turned on.\n\nMasque is "
			.. "an addon that changes how buttons and icons look, so that the skin you pick "
			.. "there is used by all of your addons. Install and enable it to use this option.")
	if not has then
		checkbox:AddModifyPredicate(function() return false end)
		AddBeside(checkbox, CreateWarning)
	else
		AddBeside(checkbox, CreateSkinButton)
	end

	local border = Settings.RegisterAddOnSetting(category, "GoblinVendorShrinker_qualityBorder",
		"qualityBorder", GVS.db, Settings.VarType.Boolean, "Quality Borders",
		GVS.defaults.qualityBorder)
	border:SetValueChangedCallback(function()
		Changed()
		GVS.SkinVendorButtons()
		GVS.RepaintSold()
		GVS.UpdateBuybackBorder()
	end)
	Settings.CreateCheckbox(category, border,
		"Outlines item icons in the color of the item's quality.")

	Dropdown("size", "Size", "Sets the size of the rows in the vendor list.",
		{{"small", "Small"}, {"medium", "Medium"}, {"large", "Large"}})

	local formats = {}
	for _, format in ipairs(GVS.moneyFormats) do
		formats[#formats + 1] = {format, GVS.MoneyString(SAMPLE_AMOUNT, format)}
	end
	Dropdown("money", "Money Format", "Sets how gold, silver and copper prices are shown.", formats)

	Settings.CreateColorSwatch(category,
		Register("unavailableColor", "Unavailable Items", Settings.VarType.String),
		"Sets the highlight color for items you can't use.")

	Settings.RegisterInitializer(category,
		CreateSettingsListSectionHeaderInitializer("Collected Items"))

	local choices = {{"normal", "Show Normally"}, {"gray", "Mute"}, {"hide", "Hide"}}
	Dropdown("learnedStyle", "Cosmetics and Heirlooms",
		"Sets what is done with mounts, pets, toys, transmog and heirlooms you have already "
			.. "collected.", choices)
	Dropdown("recipeStyle", "Known Recipes",
		"Sets what is done with recipes you already know. Hide only hides recipes that bind when "
			.. "picked up. Others can be bought for someone else, and are muted.", choices)
	Dropdown("decorStyle", "Owned Decor",
		"Sets what is done with decor that you own at least one copy of.", choices)
	Dropdown("ownedLook", "Muted Look", "Sets how muted items look.", {
		{"gray", "Gray"},
		{"fade", "Faded"},
		{"fadegray", "Gray and Faded"},
	})

	Settings.CreateCheckbox(category,
		Register("knownLast", "Known Items Last", Settings.VarType.Boolean),
		"Moves items you have already collected, learned or own as decor to the bottom of the "
			.. "vendor list.")

	updatePreview = AddPreview(layout)

	local function Checkbox(key, label, tooltip)
		Settings.CreateCheckbox(category,
			Register(key, label, Settings.VarType.Boolean), tooltip)
	end

	Settings.RegisterInitializer(category, CreateSettingsListSectionHeaderInitializer("Buying"))
	Dropdown("altClick", "Alt-Click", "Sets what Alt-Click does on an item.", {
		{"dialog", "Open Buy Window"},
		{"buy", "Buy Full Stack Directly"},
		{"off", "Off"},
	})

	Settings.RegisterInitializer(category,
		CreateSettingsListSectionHeaderInitializer("Large Purchases"))
	Settings.RegisterInitializer(category, Settings.CreateElementInitializer(
		"GoblinVendorShrinkerPurchaseNoteTemplate", {name = "Large Purchases"}))

	Checkbox("confirm", "Confirm Large Purchases",
		"Asks for confirmation before making a large purchase, as set below.")
	Checkbox("confirmStack", "More Than One Stack",
		"Asks for confirmation when buying more than a full stack.")
	AddLimit(category, Register, {
		name = "More Items Than",
		tooltip = "Asks for confirmation when buying more than this many items.",
		enabled = "confirmItems", value = "confirmCount",
	})
	AddLimit(category, Register, {
		name = "Price Over",
		tooltip = "Asks for confirmation when the price is higher than this amount of gold.",
		enabled = "confirmPrice", value = "confirmMoney",
		scale = 10000, unit = "Gold", -- saved in copper
	})
	Checkbox("confirmCurrency", "Other Currencies",
		"Asks for confirmation when the price includes currencies other than gold, or items.")
	Settings.RegisterAddOnCategory(category)

	SLASH_GOBLINVENDORSHRINKER1 = "/gvs"
	SlashCmdList.GOBLINVENDORSHRINKER = function()
		Settings.OpenToCategory(category:GetID())
	end
end
