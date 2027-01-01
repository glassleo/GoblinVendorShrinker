-- The search box matches the way players know from the auction house: by name, ignoring case,
-- with each word found anywhere in it, in any order. A few short words stand for how items
-- bind instead.
local addonName, GVS = ...

local KEYWORDS = { -- the tooltip lines each one looks for
	boe = {"ITEM_BIND_ON_EQUIP"},
	bop = {"ITEM_BIND_ON_PICKUP"},
	bou = {"ITEM_BIND_ON_USE"},
	quest = {"ITEM_BIND_QUEST"},
	boa = {
		"ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT", "ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP",
		"ITEM_ACCOUNTBOUND", "ITEM_ACCOUNTBOUND_UNTIL_EQUIP",
	},
}

local function TooltipHasOneOf(link, globalNames)
	if not link then return false end

	for _, text in ipairs(GVS.TooltipLines(link)) do
		for _, globalName in ipairs(globalNames) do
			if text == _G[globalName] then return true end
		end
	end
	return false
end

-- Returns a function that tells if an item matches, given its name and link, or nil if
-- everything does
function GVS.CompileSearch(query)
	local words = {}
	for word in query:lower():gmatch("%S+") do words[#words + 1] = word end
	if #words == 0 then return nil end

	return function(name, link)
		name = name and name:lower()
		for _, word in ipairs(words) do
			if KEYWORDS[word] then
				if not TooltipHasOneOf(link, KEYWORDS[word]) then return false end
			elseif not (name and name:find(word, 1, true)) then
				return false
			end
		end
		return true
	end
end
