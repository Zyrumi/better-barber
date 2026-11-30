-- Color names in the barber shop:
--   * after every color blob in an open color list
--   * next to the option title ("Hair Color  Red") for the color you have picked
-- Hooks Blizzard_CustomizationUI, which draws both (Core loads it at login).

local _, ns = ...

local GAP = 4
local LOCK_WIDTH = 24 -- CUSTOMIZATION_LOCK_WIDTH in Blizzard_CustomizationOptionTemplates.lua
local DIM = 0.78 -- grey for names of colors you haven't picked; the game's grey is too dark to read

local function LabelColor(details)
	local r, g, b = details.SelectionNumber:GetTextColor()
	if math.max(r, g, b) < 0.7 then
		return DIM, DIM, DIM
	end
	return r, g, b
end

local function SyncColor(details)
	if details and details.bcnLabel then
		details.bcnLabel:SetTextColor(LabelColor(details))
	end
end

-- Where names start: after the number and the widest blob a list can have
-- (a two-tone blob reaches furthest), so every name in a list lines up.
local function SwatchRight(details)
	local number = details.SelectionNumber:GetWidth()
	return number + math.max(details.ColorSwatch1:GetWidth(), 18 + details.ColorSwatch2:GetWidth())
end

-- choiceID -> name, filled per option so names are unique within each list.
ns.listNames = {}

local function NameFor(choiceData)
	return choiceData and (ns.listNames[choiceData.id] or ns.ChoiceColorName(choiceData))
end

local function StringWidth(fs)
	if fs.GetUnboundedStringWidth then
		return fs:GetUnboundedStringWidth()
	end
	return fs:GetStringWidth()
end

-- One entry in an open color list (selectable = true). The box showing the
-- current pick (selectable = false) is too narrow, so it gets the title tag instead.
local function OnDetailsInit(self, choiceData, index, _, _, hasALockedChoice)
	if not self.selectable then return end
	local name = index and NameFor(choiceData)
	if not name then
		if self.bcnLabel then self.bcnLabel:Hide() end
		self.bcnWidth = nil
		return
	end

	local label = self.bcnLabel
	if not label then
		label = self:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		label:SetJustifyH("LEFT")
		label:SetWordWrap(false)
		self.bcnLabel = label
	end
	label:SetText(name)
	local left = SwatchRight(self) + GAP
	label:ClearAllPoints()
	label:SetPoint("LEFT", self, "LEFT", left, 0)
	label:Show()
	SyncColor(self)

	-- Widen the entry so the menu sizes its columns around the names.
	local width = left + StringWidth(label) + GAP
	if hasALockedChoice then
		width = width + LOCK_WIDTH
	end
	self.bcnWidth = math.ceil(width)
	if self:GetWidth() < self.bcnWidth then
		self:SetWidth(self.bcnWidth)
	end
end

-- Blizzard shrinks entries again once it knows the column count; keep room for the name.
local function OnAdjustWidth(self)
	if self.selectable and self.bcnWidth and self.bcnLabel and self.bcnLabel:IsShown()
		and self:GetWidth() < self.bcnWidth then
		self:SetWidth(self.bcnWidth)
	end
end

local function OnElementHover(button)
	SyncColor(button and button.SelectionDetails)
end

-- Names for the whole list (runs before the list can be opened), then the
-- title tag for the color currently picked.
local function OnSetupOption(self, optionData)
	if optionData and optionData.choices then
		for id, name in pairs(ns.NameList(optionData.choices, optionData.name)) do
			ns.listNames[id] = name
		end
	end
	local choice = optionData and optionData.currentChoiceIndex and optionData.choices
		and optionData.choices[optionData.currentChoiceIndex]
	local name = NameFor(choice)
	local tag = self.bcnTag
	if not name or not self.Label then
		if tag then tag:Hide() end
		return
	end
	if not tag then
		tag = self:CreateFontString(nil, "ARTWORK", "SystemFont_Shadow_Large")
		tag:SetPoint("LEFT", self.Label, "RIGHT", 10, 0)
		tag:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
		self.bcnTag = tag
	end
	tag:SetText(name)
	tag:Show()
end

ns.OnCustomizeUI(function()
	hooksecurefunc(CustomizationElementDetailsMixin, "Init", OnDetailsInit)
	hooksecurefunc(CustomizationElementDetailsMixin, "AdjustWidth", OnAdjustWidth)
	hooksecurefunc(CustomizationElementDetailsMixin, "UpdateFontColors", SyncColor)
	if CustomizationDropdownElementMixin then
		hooksecurefunc(CustomizationDropdownElementMixin, "OnEnter", OnElementHover)
		hooksecurefunc(CustomizationDropdownElementMixin, "OnLeave", OnElementHover)
	end
	if CustomizationDropdownWithSteppersAndLabelMixin then
		hooksecurefunc(CustomizationDropdownWithSteppersAndLabelMixin, "SetupOption", OnSetupOption)
	end
end)
