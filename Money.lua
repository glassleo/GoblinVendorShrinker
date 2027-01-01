local addonName, GVS = ...

local GOLD, SILVER = 10000, 100
local HUGE_GOLD = 100000 * GOLD -- from here on, the text formats only show gold

local GOLD_TINT, SILVER_TINT, COPPER_TINT = "|cffffd700", "|cffc7c7cf", "|cffeda55f"

local function Split(copper)
	return math.floor(copper / GOLD), math.floor(copper / SILVER) % 100, copper % 100
end

-- `style` is "comma" or "space", and defaults to the player's choice
function GVS.Number(amount, style)
	if (style or GVS.db.thousands) ~= "space" then return BreakUpLargeNumbers(amount) end

	local text, found = tostring(amount), nil
	repeat
		text, found = text:gsub("^(%d+)(%d%d%d)", "%1 %2")
	until found == 0
	return text
end

-- Drops copper from 1 gold and silver from 100 gold, without rounding
local function Truncate(copper)
	if copper >= 100 * GOLD then return copper - copper % GOLD end
	if copper >= GOLD then return copper - copper % SILVER end
	return copper
end

-- 12.50.07
local function Dotted(copper)
	local gold, silver, bronze = Split(copper)
	local full = GetCVarBool("colorblindMode") -- never leaves out trailing zeros

	local parts = {}
	local function Add(tint, value)
		local pattern = #parts > 0 and "%02d" or "%d"
		parts[#parts + 1] = tint .. string.format(pattern, value)
	end

	if gold > 0 then
		parts[1] = GOLD_TINT .. GVS.Number(gold)
		if full or (copper < HUGE_GOLD and (silver > 0 or bronze > 0)) then
			Add(SILVER_TINT, silver)
			if full or bronze > 0 then Add(COPPER_TINT, bronze) end
		end
	elseif silver > 0 then
		if not full and bronze == 0 then parts[1] = GOLD_TINT .. "0" end
		Add(SILVER_TINT, silver)
		if full or bronze > 0 then Add(COPPER_TINT, bronze) end
	else
		Add(COPPER_TINT, bronze)
	end

	return table.concat(parts, ".|r") .. "|r"
end

-- 12g 50s 7c
local function Lettered(copper)
	local gold, silver, bronze = Split(copper)
	if copper >= HUGE_GOLD then silver, bronze = 0, 0 end

	local parts = {}
	if gold > 0 then parts[#parts + 1] = GOLD_TINT .. GVS.Number(gold) .. "g|r" end
	if silver > 0 then parts[#parts + 1] = SILVER_TINT .. silver .. "s|r" end
	if bronze > 0 then parts[#parts + 1] = COPPER_TINT .. bronze .. "c|r" end
	return table.concat(parts, " ")
end

GVS.moneyFormats = {"coins", "short", "dotted", "lettered"}

local writers = {dotted = Dotted, lettered = Lettered}

-- A price as one string. Used where coins can't be separate textures.
function GVS.MoneyString(copper, format)
	if writers[format] then return writers[format](copper) end
	if format == "short" then copper = Truncate(copper) end

	local text = GetMoneyString(copper)
	return (text:gsub("^%d+", function(number) return GVS.Number(tonumber(number)) end))
end


--[[ The price shown on a row ]]

local COINS = { -- right to left
	{atlas = "coin-copper", unit = 1, wrap = 100},
	{atlas = "coin-silver", unit = SILVER, wrap = 100},
	{atlas = "coin-gold", unit = GOLD},
}
local NUMBER_GAP, PAIR_GAP = 2, 4

-- Coins are textures of their own, because the game misjudges the width of text with icons
-- in it, which makes the columns uneven
local PriceMixin = {}

function PriceMixin:SetFont(font)
	if font == self.font then return end
	self.font = font

	self.text:SetFontObject(font)
	local _, height = self.text:GetFont()
	self.coinSize = math.floor(height + 0.5) - 1

	for _, coin in ipairs(self.coins) do
		coin.number:SetFontObject(font)
		coin.icon:SetSize(self.coinSize, self.coinSize)
	end

	-- Every number column is at least two digits wide
	local number = self.coins[1].number
	number:SetText("00")
	self.columnWidth = number:GetStringWidth()
end

function PriceMixin:PlaceCoins(copper)
	local offset, width = 0, 0
	for index, info in ipairs(COINS) do
		local coin = self.coins[index]
		local amount = math.floor(copper / info.unit)
		if info.wrap then amount = amount % info.wrap end

		if amount > 0 then
			coin.icon:SetPoint("RIGHT", -offset, 0)
			local numberAt = offset + self.coinSize + NUMBER_GAP
			coin.number:SetPoint("RIGHT", -numberAt, 0)
			coin.number:SetText(GVS.Number(amount))
			coin.icon:Show()
			coin.number:Show()

			local numberWidth = coin.number:GetStringWidth()
			width = numberAt + numberWidth
			offset = numberAt + math.max(self.columnWidth, numberWidth) + PAIR_GAP
		end
	end
	return width
end

function PriceMixin:SetPrice(copper)
	for _, coin in ipairs(self.coins) do
		coin.icon:Hide()
		coin.number:Hide()
	end
	self.text:SetText("")

	local width = 0
	if copper > 0 then
		local format = GVS.db.money
		if writers[format] or GetCVarBool("colorblindMode") then
			self.text:SetText(GVS.MoneyString(copper, format))
			width = self.text:GetStringWidth()
		else
			width = self:PlaceCoins(format == "short" and Truncate(copper) or copper)
		end
	end
	self:SetWidth(math.max(width, 1))
end

function GVS.CreatePrice(parent)
	local price = Mixin(CreateFrame("Frame", nil, parent), PriceMixin)
	price:SetSize(1, 16)

	price.text = price:CreateFontString(nil, "ARTWORK", "NumberFontNormal")
	price.text:SetPoint("RIGHT")

	price.coins = {}
	for index, info in ipairs(COINS) do
		local icon = price:CreateTexture(nil, "ARTWORK")
		icon:SetAtlas(info.atlas)
		price.coins[index] = {
			icon = icon,
			number = price:CreateFontString(nil, "ARTWORK", "NumberFontNormal"),
		}
	end

	return price
end
