-- What we know about the things a vendor sells. Answers are remembered, but never ones that
-- were worked out before the game had loaded the item.
local addonName, GVS = ...

local BLUEPRINT_ICONS = {[1001489] = true, [1001490] = true, [1001491] = true}

-- Set when something was asked about an item the game is still loading
GVS.awaitingData = false

function GVS.ItemInfo(link)
	local name, _, quality, level, _, class, subclass, maxStack, slot, icon, _, classID =
		C_Item.GetItemInfo(link)
	if not name then
		GVS.awaitingData = true
		return nil
	end
	return name, quality, level, class, subclass, maxStack, slot, icon, classID
end

local tooltips = {}

-- The left side of each tooltip line, as a list
function GVS.TooltipLines(link)
	local lines = tooltips[link]
	if lines then return lines end

	lines = {}
	local data = C_TooltipInfo.GetHyperlink(link)
	for _, line in ipairs(data and data.lines or {}) do
		if line.leftText then lines[#lines + 1] = line.leftText end
	end

	if GVS.ItemInfo(link) then tooltips[link] = lines end
	return lines
end

local function TooltipSays(link, wanted)
	for _, text in ipairs(GVS.TooltipLines(link)) do
		if text == wanted then return true end
	end
	return false
end


--[[ Learned and collected ]]

local collectible = {} -- link -> can this kind of item be learned at all
local learned = {} -- link -> true, learning is never undone
local unlearned, missingRank, decorOwned = {}, {}, {} -- cleared when the player's things change

function GVS.ForgetPlayerState()
	wipe(unlearned)
	wipe(missingRank)
	wipe(decorOwned)
	wipe(tooltips)
end

local function IsCollectible(id, link)
	local answer = collectible[link]
	if answer ~= nil then return answer end

	local name, _, _, _, _, _, _, icon, classID = GVS.ItemInfo(link)
	answer = not not (
		C_Heirloom.IsItemHeirloom(id)
		or C_MountJournal.GetMountFromItem(id)
		or C_PetJournal.GetPetInfoByItemID(id)
		or select(2, C_ToyBox.GetToyInfo(id))
		or C_Item.IsCosmeticItem(link)
		or C_Item.GetItemLearnTransmogSet(link)
		or classID == Enum.ItemClass.Recipe
		or BLUEPRINT_ICONS[icon]
	)

	if name then collectible[link] = answer end
	return answer
end

local function PlayerHas(id, link)
	if C_Heirloom.IsItemHeirloom(id) and C_Heirloom.PlayerHasHeirloom(id) then return true end

	local mount = C_MountJournal.GetMountFromItem(id)
	if mount and select(11, C_MountJournal.GetMountInfoByID(mount)) then return true end

	local species = select(13, C_PetJournal.GetPetInfoByItemID(id))
	if species and C_PetJournal.GetNumCollectedInfo(species) > 0 then return true end

	if PlayerHasToy(id) then return true end

	if C_Item.IsCosmeticItem(link) and C_TransmogCollection.PlayerHasTransmogByItemInfo(link) then
		return true
	end

	-- Recipes and transmog sets only say so in their tooltip
	return TooltipSays(link, ITEM_SPELL_KNOWN)
end

function GVS.IsLearned(link)
	if learned[link] then return true end
	if unlearned[link] then return false end

	local id = C_Item.GetItemInfoInstant(link)
	if not id or not IsCollectible(id, link) then return false end

	if PlayerHas(id, link) then
		learned[link] = true
		return true
	end

	if GVS.ItemInfo(link) then unlearned[link] = true end
	return false
end

-- Decor for the house counts as owned when there is at least one in storage or placed
function GVS.OwnsDecor(link)
	local owned = decorOwned[link]
	if owned ~= nil then return owned end

	local id = C_Item.GetItemInfoInstant(link)
	if not id or not C_Item.IsDecorItem(id) then return false end

	local entry = C_HousingCatalog.GetCatalogEntryInfoByItem(id)
	if not entry then return false end

	owned = (entry.totalNumStored or 0) + (entry.totalNumPlaced or 0)
		+ (entry.remainingRedeemable or 0) > 0
	decorOwned[link] = owned
	return owned
end

-- Returns "learned", "recipe", "decor" or nil
function GVS.OwnedKind(link)
	if GVS.IsLearned(link) then
		local classID = select(12, C_Item.GetItemInfo(link))
		return classID == Enum.ItemClass.Recipe and "recipe" or "learned"
	end
	if GVS.OwnsDecor(link) then return "decor" end
end

-- Whether the list leaves the item out. A known recipe that doesn't bind when picked up is
-- still listed, as it can be bought for someone else.
function GVS.Hides(link)
	local kind = GVS.OwnedKind(link)
	if GVS.Choice(kind) ~= "hide" then return false end
	return kind ~= "recipe" or select(14, C_Item.GetItemInfo(link)) == Enum.ItemBind.OnAcquire
end

-- Moves what the player already has behind the rest, keeping the order within both
function GVS.KnownLast(indexes)
	local known, count = {}, 0
	for _, index in ipairs(indexes) do
		local link = GetMerchantItemLink(index)
		if link and GVS.OwnedKind(link) then
			known[#known + 1] = index
		else
			count = count + 1
			indexes[count] = index
		end
	end
	for number, index in ipairs(known) do indexes[count + number] = index end
end

-- A recipe that can't be learned before the previous rank of it
function GVS.NeedsEarlierRank(link)
	local answer = missingRank[link]
	if answer == nil then
		local name, _, _, _, _, _, _, _, classID = GVS.ItemInfo(link)
		if not name then return false end

		answer = classID == Enum.ItemClass.Recipe
			and TooltipSays(link, TOOLTIP_SUPERCEDING_SPELL_NOT_KNOWN)
		missingRank[link] = answer
	end
	return answer
end


--[[ The vendor's list ]]

-- The name the item is listed under
function GVS.ItemName(index)
	local info = C_MerchantFrame.GetItemInfo(index)
	if not info then return nil end
	if info.currencyID then
		return (CurrencyContainerUtil.GetCurrencyContainerInfo(
			info.currencyID, info.numAvailable, info.name, info.texture))
	end
	return info.name
end

-- Fills `out` with everything a row needs to show the vendor's item at `index`
function GVS.ReadMerchantItem(index, out)
	local info = C_MerchantFrame.GetItemInfo(index)
	local link = GetMerchantItemLink(index)

	local name = info and info.name
	local texture = info and info.texture
	local stock = info and info.numAvailable or -1
	if info and info.currencyID then
		name, texture, stock = CurrencyContainerUtil.GetCurrencyContainerInfo(
			info.currencyID, stock, name, texture)
	end

	local quality = 1
	if link then
		local _, found = GVS.ItemInfo(link)
		quality = found or 1
	end

	-- Unusable items are tinted. Unavailable ones also include recipes that need an earlier
	-- rank first, and get a highlighted row.
	local kind
	if link then kind = GVS.OwnedKind(link) end

	-- Decor can be bought again, so owning it doesn't change whether it is available
	local unusable, unavailable = false, false
	if kind ~= "learned" and kind ~= "recipe" then
		unusable = not (info and info.isPurchasable and info.isUsable)
		unavailable = unusable or (link ~= nil and GVS.NeedsEarlierRank(link))
	end

	out.index, out.link = index, link
	out.name, out.texture, out.quality = name, texture, quality
	out.price = info and info.price or 0
	out.stack = info and info.stackCount or 1
	out.stock = stock
	out.extendedCost = info and info.hasExtendedCost or false
	out.kind = kind
	out.unusable, out.unavailable = unusable, unavailable
	return out
end

local function CurrencyOwned(link, name)
	local id = link and tonumber(link:match("currency:(%d+)"))
	if id then
		local currency = C_CurrencyInfo.GetCurrencyInfo(id)
		return currency and currency.quantity
	end

	for _, currencyID in ipairs(C_MerchantFrame.GetMerchantCurrencies() or {}) do
		local currency = C_CurrencyInfo.GetCurrencyInfo(currencyID)
		if currency and currency.name == name then return currency.quantity end
	end
end

-- The non-gold price of the item at `index`, added to `out` as {texture, amount, short}
function GVS.ReadCosts(index, out)
	wipe(out)
	for slot = 1, GetMerchantItemCostInfo(index) do
		local texture, amount, link, currencyName = GetMerchantItemCostItem(index, slot)

		local owned
		if link and link:match("item:%d+") then
			owned = C_Item.GetItemCount(link, true)
		elseif link or currencyName then
			owned = CurrencyOwned(link, currencyName)
		end

		out[slot] = {
			texture = texture,
			amount = amount,
			owned = owned or 0,
			short = (link or currencyName) and (owned or 0) < amount or false,
		}
	end
	return out
end
