-- Makes the vendor list, and the vendor window around it, look like other interfaces.
--
-- When the chosen interface is installed, its own skinning functions do the work where it
-- has them, and it keeps skinning the vendor window itself. When it isn't installed, we
-- draw a flat look in its colors, using nothing but plain color textures.
local addonName, GVS = ...

GVS.styles = {
	{"default", "Default"},
	{"ellesmere", "EllesmereUI"},
	{"elvui", "ElvUI"},
	{"gw2", "GW2 UI"},
	{"ndui", "NDui"},
	{"aurora", "Aurora"},
}

local function ClassColor()
	local _, class = UnitClass("player")
	local color = C_ClassColor.GetClassColor(class)
	return {color.r, color.g, color.b}
end

-- Colors for when we draw a style ourselves
local PALETTES = {
	ellesmere = {
		back = {0.069, 0.058, 0.047, 0.95}, panel = {0.11, 0.10, 0.09, 1},
		border = {0.22, 0.21, 0.20, 1}, accent = {12/255, 210/255, 157/255},
	},
	elvui = {
		back = {0.06, 0.06, 0.06, 0.9}, panel = {0.1, 0.1, 0.1, 1},
		border = {0, 0, 0, 1}, accent = {0.09, 0.52, 0.82}, font = "Fonts\\ARIALN.TTF",
	},
	gw2 = {
		back = {0.08, 0.07, 0.06, 0.95}, panel = {0.15, 0.13, 0.11, 1},
		border = {0.36, 0.30, 0.20, 1}, accent = {1, 0.82, 0.45},
	},
	ndui = {
		back = {0.04, 0.04, 0.04, 0.8}, panel = {0.09, 0.09, 0.09, 0.9},
		border = {0, 0, 0, 1},
	},
	aurora = {
		back = {0.03, 0.03, 0.03, 0.9}, panel = {0.12, 0.12, 0.12, 0.9},
		border = {0.24, 0.24, 0.24, 1},
	},
}


--[[ Drawing a flat look ]]

local palette
local drawn = setmetatable({}, {__mode = "k"}) -- nothing is stored on the game's frames

local function Edges(owner, around, color)
	local edges = {}
	for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
		local edge = owner:CreateTexture(nil, "BORDER")
		edge:SetColorTexture(unpack(color))
		if side == "TOP" or side == "BOTTOM" then
			edge:SetPoint(side .. "LEFT", around)
			edge:SetPoint(side .. "RIGHT", around)
			edge:SetHeight(1)
		else
			edge:SetPoint("TOP" .. side, around)
			edge:SetPoint("BOTTOM" .. side, around)
			edge:SetWidth(1)
		end
		edges[#edges + 1] = edge
		drawn[edge] = true
	end
	return edges
end

-- Gives `frame` a plain background and a one pixel border
local function Fill(frame, color)
	if drawn[frame] then return drawn[frame] end

	local back = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	back:SetAllPoints()
	back:SetColorTexture(unpack(color))
	drawn[back] = true

	drawn[frame] = Edges(frame, frame, palette.border)
	return drawn[frame]
end

local function Color(edges, color)
	for _, edge in ipairs(edges) do edge:SetColorTexture(unpack(color)) end
end

local function Invisible(region)
	if region then region:SetAlpha(0) end
end

-- Hides the game's art on a frame, but not its text
local function Strip(frame)
	if not frame then return end

	for _, region in ipairs({frame:GetRegions()}) do
		if region:IsObjectType("Texture") and not drawn[region] then Invisible(region) end
	end
	Invisible(frame.NineSlice)
end

local function StripButton(button)
	for _, part in ipairs({"Left", "Middle", "Right"}) do Invisible(button[part]) end
	Invisible(button:GetNormalTexture())
	Invisible(button:GetPushedTexture())
	Invisible(button:GetDisabledTexture())
	Invisible(button:GetHighlightTexture())
end

local function Hover(button, edges)
	button:HookScript("OnEnter", function() Color(edges, palette.accent) end)
	button:HookScript("OnLeave", function() Color(edges, palette.border) end)
end

local function Label(button, text)
	local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	label:SetPoint("CENTER")
	label:SetText(text)
end

local flat = {}

function flat.window(frame)
	Strip(frame)
	Strip(frame.Inset)
	Invisible(frame.PortraitContainer)
	Fill(frame, palette.back)
end

function flat.panel(frame)
	Strip(frame)
	Fill(frame, palette.panel)
end

function flat.button(button)
	StripButton(button)
	Hover(button, Fill(button, palette.panel))
end

function flat.editbox(box)
	for _, part in ipairs({"Left", "Middle", "Right"}) do Invisible(box[part]) end
	Fill(box, palette.panel)
end

function flat.dropdown(dropdown)
	Invisible(dropdown.Background)
	Fill(dropdown, palette.panel)
end

function flat.scrollbar(bar)
	for _, part in ipairs({bar.Back, bar.Forward, bar.Track}) do Strip(part) end

	local thumb = bar.Track and bar.Track.Thumb
	if thumb then
		Strip(thumb)
		local strip = thumb:CreateTexture(nil, "ARTWORK")
		strip:SetAllPoints()
		strip:SetColorTexture(palette.accent[1], palette.accent[2], palette.accent[3], 0.8)
		drawn[strip] = true
	end
end

function flat.close(button)
	StripButton(button)
	Label(button, "\195\151")
end

function flat.arrow(button, text)
	StripButton(button)
	Hover(button, Fill(button, palette.panel))
	Label(button, text)
end

function flat.icon(texture, owner)
	texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Edges(owner, texture, palette.border)
end

function flat.row(row)
	local highlight = row:GetHighlightTexture()
	if highlight then
		highlight:SetTexCoord(0, 1, 0, 1)
		highlight:SetColorTexture(1, 1, 1, 0.08)
	end
	flat.icon(row.icon, row)
end

-- The tabs under the vendor window, with a line under the selected one
local function FlatTabs()
	local lines = {}
	for _, tab in ipairs({MerchantFrameTab1, MerchantFrameTab2}) do
		Strip(tab)
		Fill(tab, palette.back)

		local line = tab:CreateTexture(nil, "OVERLAY")
		line:SetPoint("BOTTOMLEFT", 1, 1)
		line:SetPoint("BOTTOMRIGHT", -1, 1)
		line:SetHeight(2)
		line:SetColorTexture(unpack(palette.accent))
		drawn[line] = true
		lines[tab:GetID()] = line
	end

	local function Mark()
		for id, line in pairs(lines) do line:SetShown(id == MerchantFrame.selectedTab) end
	end
	hooksecurefunc("PanelTemplates_SetTab", Mark)
	Mark()
end

-- The whole vendor window, for when no other interface is skinning it
function flat.vendor()
	flat.window(MerchantFrame)
	Strip(MerchantFrameInset)
	Strip(MerchantMoneyInset)
	Strip(MerchantMoneyBg)
	Strip(MerchantExtraCurrencyInset)
	Strip(MerchantExtraCurrencyBg)
	flat.close(MerchantFrameCloseButton)
	if MerchantFrame.FilterDropdown then flat.dropdown(MerchantFrame.FilterDropdown) end
	FlatTabs()

	Strip(MerchantBuyBackItem)
	Invisible(MerchantBuyBackItemItemButton:GetNormalTexture())
	flat.icon(MerchantBuyBackItemItemButtonIconTexture, MerchantBuyBackItemItemButton)
end


--[[ Interfaces that are installed ]]

-- Each one calls `ready` with the functions that replace ours
local hosts = {}

function hosts.ellesmere(ready)
	if not (EllesmereUI and EllesmereUI.RegisterSkin) then return false end

	EllesmereUI.RegisterSkin(addonName, function(S)
		local r, g, b = S.GetAccentColor()
		palette.accent = {r, g, b}
		ready({
			window = function(frame)
				S.Shell(frame)
				Invisible(frame.PortraitContainer)
			end,
			panel = function(frame) S.Panel(frame, {inset = true}) end,
			button = S.Button,
			editbox = S.EditBox,
			scrollbar = S.ScrollBar,
			close = S.CloseButton,
			arrow = S.PageButton,
			icon = function(texture, owner) S.SquareIcon(texture, owner) end,
		}, (S.GetFont()))
	end)
	return true
end

function hosts.elvui(ready)
	if not ElvUI then return false end

	local E = unpack(ElvUI)
	local S = E:GetModule("Skins")
	ready({
		window = function(frame) S:HandlePortraitFrame(frame) end,
		panel = function(frame) S:HandleFrame(frame, true, "Transparent") end,
		button = function(button) S:HandleButton(button) end,
		editbox = function(box) S:HandleEditBox(box) end,
		scrollbar = function(bar) S:HandleTrimScrollBar(bar) end,
		close = function(button) S:HandleCloseButton(button) end,
		arrow = function(button, text)
			S:HandleNextPrevButton(button, text == "<" and "left" or "right")
		end,
		icon = function(texture) S:HandleIcon(texture, true) end,
	}, E.media.normFont)
	return true
end

-- GW2 UI adds its methods to every frame. It only exposes some of its skinning that way.
function hosts.gw2(ready)
	if not C_AddOns.IsAddOnLoaded("GW2_UI") then return false end

	ready({
		button = function(button) button:GwSkinButton(false, true) end,
		close = function(button) button:GwSkinButton(true) end,
	}, DAMAGE_TEXT_FONT)
	return true
end

function hosts.ndui(ready)
	if not NDui then return false end

	local B = NDui[1]
	ready({
		window = function(frame) B.ReskinPortraitFrame(frame) end,
		button = function(button) B.Reskin(button) end,
		editbox = function(box) B.ReskinEditBox(box) end,
		scrollbar = function(bar) B.ReskinTrimScroll(bar) end,
		close = function(button) B.ReskinClose(button) end,
		arrow = function(button, text)
			B.ReskinArrow(button, text == "<" and "left" or "right")
		end,
		icon = function(texture) B.ReskinIcon(texture) end,
	})
	return true
end

function hosts.aurora(ready)
	if not (Aurora and Aurora.Skin) then return false end

	ready({
		button = function(button) Aurora.Skin.FrameTypeButton(button) end,
		editbox = function(box) Aurora.Skin.FrameTypeEditBox(box) end,
	})
	return true
end


--[[ Putting it together ]]

local painter -- nil until the style is ready
local waiting = {} -- everything to paint, for styles that are ready late
local fontPath
local fonts = {}

local function Paint(request)
	local kind, first, second = unpack(request)
	local own = painter[kind]
	if own == nil then return end

	-- If the other interface has changed its functions, draw it ourselves instead
	if not pcall(own, first, second) and own ~= flat[kind] and flat[kind] then
		pcall(flat[kind], first, second)
	end
end

-- Paints a widget in the chosen style. Does nothing with the default style.
function GVS.Skin(kind, first, second)
	if not palette then return end

	local request = {kind, first, second}
	waiting[#waiting + 1] = request
	if painter then Paint(request) end
end

-- The name of the font object to use where the game would use `name`
function GVS.Font(name)
	if not fontPath then return name end

	local own = fonts[name]
	if not own then
		own = "GoblinVendorShrinker" .. name
		local font = CreateFont(own)
		font:CopyFontObject(_G[name])
		local _, size, flags = font:GetFont()
		font:SetFont(fontPath, size, flags)
		fonts[name] = own
	end
	return own
end

-- Call before creating anything. `onReady` is called when fonts and colors are known.
function GVS.LoadStyle(onReady)
	local style = GVS.db.style
	palette = PALETTES[style]
	if not palette then return end
	palette.accent = palette.accent or ClassColor()

	local function Ready(functions, font, isOwn)
		painter = {}
		for kind, paint in pairs(flat) do painter[kind] = paint end
		for kind, paint in pairs(functions) do painter[kind] = paint end
		-- The other interface skins the vendor window itself
		if not isOwn then painter.vendor = nil end

		fontPath = font
		for _, request in ipairs(waiting) do Paint(request) end
		onReady()
	end

	local ok, hosted = pcall(hosts[style], Ready)
	if not (ok and hosted) then
		Ready({}, palette.font, true)
		GVS.Skin("vendor")
	end
end
