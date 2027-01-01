-- The scrolling list that takes the place of the vendor's pages
local addonName, GVS = ...

local HEIGHT = 294
local MARGIN = 21 -- how much narrower the list is than the vendor window
local SCROLLBAR_SPACE = 19


--[[ Search box ]]

local HELP = { -- {left, right}
	{"Search by item name"},
	{" "},
	{"Also try", "bop  boe  bou  boa  quest"},
	{" ", "q=epic  q>=3"},
	{" ", "ilvl>600"},
	{" ", "t:mail  tt:mount"},
	{" ", "n:cloth  s:tank"},
	{"Combine", "a & b: both"},
	{" ", "a | b: either"},
	{" ", "!a: not a"},
}

-- The game tooltip is shared by the whole interface, so its fonts are put back afterwards
local savedFonts = {}

local function RestoreTooltipFonts()
	for line, font in pairs(savedFonts) do line:SetFontObject(font) end
	wipe(savedFonts)
end

local function SetTooltipFont(line, font)
	if not line or not line:GetFontObject() then return end

	savedFonts[line] = line:GetFontObject()
	line:SetFontObject(font)
end

local function ShowSearchHelp(box)
	RestoreTooltipFonts()
	GameTooltip:SetOwner(box, "ANCHOR_BOTTOMRIGHT")

	for _, line in ipairs(HELP) do
		if line[2] then
			GameTooltip:AddDoubleLine(line[1], line[2], nil, nil, nil, 1, 1, 1)
		else
			GameTooltip:AddLine(line[1])
		end
	end

	for number = 1, GameTooltip:NumLines() do
		local font = number == 1 and GameTooltipText or GameTooltipTextSmall
		SetTooltipFont(_G["GameTooltipTextLeft" .. number], font)
		SetTooltipFont(_G["GameTooltipTextRight" .. number], font)
	end
	GameTooltip:Show()
end

local function CreateSearchBox(list)
	local box = CreateFrame("EditBox", nil, list, "SearchBoxTemplate")
	box:SetSize(105, 22)
	if GVS.ActiveStyle() == "ellesmere" then
		-- There is no portrait in the corner here, so the box lines up with the rows
		box:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 6, 14)
		box:SetWidth(156)
		if box.Instructions then box.Instructions:SetText("Search Items...") end
	else
		box:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 55, 14)
		box:SetWidth(78) -- leaves room for the sort button before the class filter
	end

	-- The template has scripts of its own, so ours are added to them
	box:HookScript("OnEnter", ShowSearchHelp)
	box:HookScript("OnLeave", function()
		GameTooltip:Hide()
		RestoreTooltipFonts()
	end)
	box:HookScript("OnTextChanged", function(self)
		list:SetQuery(self:GetText())
	end)
	GVS.Skin("editbox", box)
	return box
end


--[[ The list ]]

local ListMixin = {}

function ListMixin:Filter()
	GVS.awaitingData = false
	wipe(self.matches)

	local matches = GVS.CompileSearch(self.query)
	local hides = GVS.HidesOwned()
	for index = 1, GetMerchantNumItems() do
		local link = GetMerchantItemLink(index)
		local hidden = hides and link and GVS.Style(GVS.OwnedKind(link)) == "hide"
		if not hidden and (not matches or matches(link)) then
			self.matches[#self.matches + 1] = index
		end
	end
	GVS.Sort(self.matches)
	self.listed = GetMerchantNumItems()
	self.stale = false
end

function ListMixin:Draw()
	self:SetScript("OnUpdate", nil)
	if self.stale or self.listed ~= GetMerchantNumItems() then
		self:Filter()
	else
		GVS.awaitingData = false
	end

	local size, total = GVS.Size(), #self.matches
	if size.height ~= self.rowHeight then self:PlaceRows(size) end
	local hidden = math.max(total - size.count, 0)
	self.offset = math.min(self.offset, hidden)
	self:UpdateScrollBar(size, total, hidden)

	-- Some interfaces make the vendor window wider
	local full = MerchantFrame:GetWidth() - MARGIN
	self:SetWidth(full)
	local width = hidden > 0 and full - SCROLLBAR_SPACE or full
	for slot = 1, math.max(size.count, #self.rows) do
		local index = slot <= size.count and self.matches[self.offset + slot]
		local row = self.rows[slot]

		if index then
			if not row then
				row = GVS.CreateRow(self, true)
				row:SetPoint("TOPLEFT", 0, -(slot - 1) * size.height)
				row:SetSizing(size)
				self.rows[slot] = row
			end
			row:SetWidth(width)
			row:ShowMerchantItem(index)
		elseif row then
			row:Hide()
		end
	end

	-- Redraw once the game has loaded what was missing
	if GVS.awaitingData then
		self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
	else
		self:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
	end
end

-- Draws on the next frame, however many times this is called before then
function ListMixin:QueueDraw()
	self:SetScript("OnUpdate", self.Draw)
end

-- For when the items that should be listed may have changed
function ListMixin:Invalidate()
	self.stale = true
	self:QueueDraw()
end

function ListMixin:SetQuery(query)
	if query == self.query then return end

	self.query = query
	self:Invalidate()
end

function ListMixin:UpdateScrollBar(size, total, hidden)
	local bar = self.scrollBar

	self.syncing = true -- our own changes are not the player scrolling
	bar:SetVisibleExtentPercentage(hidden > 0 and size.count / total or 1)
	bar:SetPanExtentPercentage(hidden > 0 and math.min(size.step / hidden, 1) or 0)
	bar:SetScrollPercentage(hidden > 0 and self.offset / hidden or 0)
	bar:SetShown(hidden > 0)
	self.syncing = false
end

function ListMixin:OnScrolled(percentage)
	if self.syncing then return end

	local hidden = math.max(#self.matches - GVS.Size().count, 0)
	local offset = math.floor(percentage * hidden + 0.5)
	if offset == self.offset then return end

	self.offset = offset
	self:Draw()
end

-- The rows' height depends on the chosen size and on how tall the list is
function ListMixin:PlaceRows(size)
	self.rowHeight = size.height
	self:SetHeight(GVS.ListHeight(HEIGHT))
	for slot, row in ipairs(self.rows) do
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(slot - 1) * size.height)
		row:SetSizing(size)
	end
end

-- After a change in the options
function ListMixin:ApplySettings()
	self.stale = true -- what is hidden may have changed
	self:PlaceRows(GVS.Size())
	if self:IsVisible() then self:Draw() end
end

-- Events that change what the player owns, knows or can buy
local PLAYER_EVENTS = {
	"BAG_UPDATE_DELAYED", "CURRENCY_DISPLAY_UPDATE", "NEW_RECIPE_LEARNED", "NEW_MOUNT_ADDED",
	"NEW_PET_ADDED", "NEW_TOY_ADDED", "HEIRLOOMS_UPDATED", "TRANSMOG_COLLECTION_UPDATED",
	"HOUSING_STORAGE_UPDATED", "HOUSE_DECOR_ADDED_TO_CHEST",
}

--[[ Vendor windows that other addons have widened ]]

-- GW2 UI, for one, shows twice as many of the game's item slots in a window twice as wide.
-- The list replaces those slots, so on the tab for buying they are hidden and the window
-- gets its usual width back. The buyback tab is left as the other addon wants it.
local fitting = false
local wideWidth

local function FitBuyTab()
	local slots = MERCHANT_ITEMS_PER_PAGE or 10
	if slots <= 10 or MerchantFrame.selectedTab ~= 1 then return end

	-- The first ten are hidden along with the eleventh
	for number = 11, slots do
		local item = _G["MerchantItem" .. number]
		if item then item:Hide() end
	end

	local usual = MerchantFrame.gwHeader and 360 or 336
	if MerchantFrame:GetWidth() > usual then
		wideWidth = MerchantFrame:GetWidth()
		MerchantFrame:SetWidth(usual)
	end
end

local function RestoreBuybackTab()
	if not wideWidth then return end

	MerchantFrame:SetWidth(wideWidth)
	-- GW2 UI centers its three buyback columns by the width, which was still narrow then
	if C_AddOns.IsAddOnLoaded("GW2_UI") then
		MerchantItem1:ClearAllPoints()
		MerchantItem1:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT",
			(wideWidth - 3 * MerchantItem1:GetWidth() - 100) / 2, -105)
	end
end

-- Waits until a frame after the vendor first opens, so that our hooks run after the others'
local function FitWindow()
	if fitting then return end
	fitting = true

	C_Timer.After(0, function()
		hooksecurefunc("MerchantFrame_UpdateMerchantInfo", FitBuyTab)
		hooksecurefunc("MerchantFrame_UpdateBuybackInfo", RestoreBuybackTab)
		FitBuyTab()
	end)
end

local function OnShow(list)
	list:RegisterEvent("MERCHANT_UPDATE")
	list:RegisterEvent("MERCHANT_FILTER_ITEM_UPDATE")
	for _, event in ipairs(PLAYER_EVENTS) do list:RegisterEvent(event) end

	-- The game only knows how much decor is in storage while a catalog search exists
	list.catalog = C_HousingCatalog.CreateCatalogSearcher()

	GVS.ForgetPlayerState()
	list.offset = 0
	list.searchBox:SetText("")
	list.query = ""
	list.stale = true
	list:Draw()
	-- And again on the next frame, when the window has its final width
	FitWindow()
	list:QueueDraw()
end

local function OnHide(list)
	GVS.StopBuying()
	list:UnregisterAllEvents()
	list:SetScript("OnUpdate", nil)
end

local function OnEvent(list, event)
	if event == "GET_ITEM_INFO_RECEIVED" then
		-- Only a search or hiding depends on item data for what is listed
		if list.query ~= "" or GVS.HidesOwned() or GVS.SortMode() == "quality" then list.stale = true end
		list:QueueDraw()
	elseif event == "MERCHANT_UPDATE" or event == "MERCHANT_FILTER_ITEM_UPDATE" then
		GVS.ForgetPlayerState()
		list:Invalidate()
	else
		GVS.ForgetPlayerState()
		if GVS.HidesOwned() then list.stale = true end
		list:QueueDraw()
	end
end

function GVS.CreateList()
	-- A child of the buyback button, so it is only shown on the tab for buying
	local list = Mixin(CreateFrame("Frame", nil, MerchantBuyBackItem), ListMixin)
	list:Hide()
	list:SetSize(MerchantFrame:GetWidth() - MARGIN, HEIGHT)
	list:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 8, -67)
	list.rows, list.matches, list.offset, list.query = {}, {}, 0, ""

	local bar = CreateFrame("EventFrame", nil, list, "MinimalScrollBar")
	bar:SetPoint("TOPRIGHT", -5, -2)
	bar:SetPoint("BOTTOMRIGHT", -5, 2)
	bar.wheelPanScalar = 1 -- the default moves two steps at a time
	bar:RegisterCallback("OnScroll", list.OnScrolled, list)
	list.scrollBar = bar
	GVS.Skin("scrollbar", bar)

	list.searchBox = CreateSearchBox(list)

	GVS.CreateSortButton(list, list.searchBox, function()
		list.offset = 0
		list:Invalidate()
	end)

	-- Guild Wars 2 names the money at the bottom of its vendor window
	if GVS.ActiveStyle() == "gw2" then
		local funds = list:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		funds:SetPoint("RIGHT", MerchantMoneyFrame, "LEFT", -6, 0)
		funds:SetText("Available funds")
	end

	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, direction)
		if bar:IsShown() then bar:OnMouseWheel(direction) end
	end)
	list:SetScript("OnShow", OnShow)
	list:SetScript("OnHide", OnHide)
	list:SetScript("OnEvent", OnEvent)
	-- The window may be given its width after the list has drawn itself
	MerchantFrame:HookScript("OnSizeChanged", function() list:QueueDraw() end)
	list:Show()

	return list
end


--[[ Making room in the vendor window ]]

local function ShowItemSlots(shown)
	for number = 1, 10 do
		_G["MerchantItem" .. number]:SetShown(shown)
	end
end

function GVS.TidyVendorWindow()
	-- The first ten item buttons move under the eleventh, which only the buyback tab shows
	for number = 1, 10 do
		_G["MerchantItem" .. number]:SetParent(MerchantItem11)
	end

	-- They are hidden outright on the tab for buying too. That is how EllesmereUI tells that
	-- another addon lists the items, and leaves out its own search box, headings and footer.
	hooksecurefunc("MerchantFrame_UpdateMerchantInfo", function() ShowItemSlots(false) end)
	hooksecurefunc("MerchantFrame_UpdateBuybackInfo", function() ShowItemSlots(true) end)

	local attic = CreateFrame("Frame")
	attic:Hide()
	MerchantNextPageButton:SetParent(attic)
	MerchantPrevPageButton:SetParent(attic)
	MerchantPageText:SetParent(attic)

	-- Anchored by its far corner, it stays put when switching tabs. GW2 UI places it itself.
	if not C_AddOns.IsAddOnLoaded("GW2_UI") then
		MerchantBuyBackItem:ClearAllPoints()
		MerchantBuyBackItem:SetPoint("BOTTOMRIGHT", -7, 33)
	end

	-- The game keeps shrinking the stack size on the buyback button
	local button = MerchantBuyBackItemItemButton
	local function FullSizeCount() button.Count:SetScale(1) end
	hooksecurefunc(button, "SetItemButtonScale", FullSizeCount)
	FullSizeCount()
end
