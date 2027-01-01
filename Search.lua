-- The search box's little query language. A query is compiled once into a test, which is
-- then run on every item.
local addonName, GVS = ...

local function Contains(text, wanted)
	return text ~= nil and text:lower():find(wanted, 1, true) ~= nil
end

local function NameHas(wanted)
	return function(link)
		return Contains((GVS.ItemInfo(link)), wanted)
	end
end

local function KindHas(wanted)
	return function(link)
		local name, _, _, class, subclass, _, slot = GVS.ItemInfo(link)
		if not name then return false end
		return Contains(class, wanted) or Contains(subclass, wanted) or Contains(_G[slot], wanted)
	end
end

local function TooltipHas(wanted)
	return function(link)
		for _, text in ipairs(GVS.TooltipLines(link)) do
			if Contains(text, wanted) then return true end
		end
		return false
	end
end


--[[ Binding and quest items, by tooltip line ]]

local BINDINGS = {
	boe = {"ITEM_BIND_ON_EQUIP"},
	bop = {"ITEM_BIND_ON_PICKUP"},
	bou = {"ITEM_BIND_ON_USE"},
	quest = {"ITEM_BIND_QUEST"},
	boa = {
		"ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT", "ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP",
		"ITEM_ACCOUNTBOUND", "ITEM_ACCOUNTBOUND_UNTIL_EQUIP",
	},
}

local function TooltipIsOneOf(globalNames)
	local wanted = {}
	for _, globalName in ipairs(globalNames) do
		if _G[globalName] then wanted[_G[globalName]] = true end
	end

	return function(link)
		for _, text in ipairs(GVS.TooltipLines(link)) do
			if wanted[text] then return true end
		end
		return false
	end
end


--[[ Comparisons: quality and item level ]]

local function Same(a, b) return a == b end
local function Different(a, b) return a ~= b end

local OPERATORS = {
	[":"] = Same, ["="] = Same, ["=="] = Same,
	["!="] = Different, ["~="] = Different,
	["<"] = function(a, b) return a < b end,
	[">"] = function(a, b) return a > b end,
	["<="] = function(a, b) return a <= b end,
	[">="] = function(a, b) return a >= b end,
}

local function QualityNumber(text)
	if tonumber(text) then return tonumber(text) end

	for quality = 0, 8 do
		local label = _G["ITEM_QUALITY" .. quality .. "_DESC"]
		if label and label:lower() == text then return quality end
	end
end

local function QualityIs(compare, wanted)
	return function(link)
		local name, quality = GVS.ItemInfo(link)
		return name ~= nil and wanted ~= nil and compare(quality, wanted)
	end
end

local function LevelIs(compare, wanted)
	return function(link)
		local name, _, level = GVS.ItemInfo(link)
		return name ~= nil and level ~= nil and compare(level, wanted)
	end
end


--[[ Equipment sets ]]

-- The set with this name, or else one whose name starts with it
local function FindSet(wanted)
	local partial
	for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs()) do
		local name = C_EquipmentSet.GetEquipmentSetInfo(setID):lower()
		if name == wanted then return setID end
		if name:sub(1, #wanted) == wanted then partial = setID end
	end
	return partial
end

local function InSet(wanted)
	local setID = FindSet(wanted)
	local items = {}
	for _, itemID in pairs(setID and C_EquipmentSet.GetItemIDs(setID) or {}) do
		items[itemID] = true
	end

	return function(link)
		return items[C_Item.GetItemInfoInstant(link)] == true
	end
end


--[[ Compiling ]]

local function CompileWord(word)
	local operator, value = word:match("^q([:=!~<>]+)(%w+)$")
	if OPERATORS[operator] then
		return QualityIs(OPERATORS[operator], QualityNumber(value))
	end

	operator, value = word:match("^ilvl([:=!~<>]+)(%d+)$")
	if OPERATORS[operator] then
		return LevelIs(OPERATORS[operator], tonumber(value))
	end

	if BINDINGS[word] then return TooltipIsOneOf(BINDINGS[word]) end

	local prefix, rest = word:match("^(%a+):(.+)$")
	if prefix == "n" then return NameHas(rest) end
	if prefix == "t" then return KindHas(rest) end
	if prefix == "tt" then return TooltipHas(rest) end
	if prefix == "s" then return InSet(rest) end

	local byKind, byName = KindHas(word), NameHas(word)
	return function(link) return byKind(link) or byName(link) end
end

local function CompileTerm(term)
	local negated = term:match("^!(.+)$")
	if not negated then return CompileWord(term) end

	local test = CompileWord(negated)
	return function(link) return not test(link) end
end

-- Returns a function that tells if an item link matches, or nil if everything does
function GVS.CompileSearch(query)
	local choices = {}
	for choice in query:lower():gmatch("[^|]+") do
		local tests = {}
		for term in choice:gmatch("[^&]+") do
			term = strtrim(term)
			if term ~= "" then tests[#tests + 1] = CompileTerm(term) end
		end
		if #tests > 0 then choices[#choices + 1] = tests end
	end

	if #choices == 0 then return nil end

	return function(link)
		if not link then return false end

		for _, tests in ipairs(choices) do
			local passed = true
			for _, test in ipairs(tests) do
				if not test(link) then
					passed = false
					break
				end
			end
			if passed then return true end
		end
		return false
	end
end
