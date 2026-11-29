-- Adds color names to the barber shop:
--   * after every color blob in an open color list
--   * next to the option title ("Hair Color  Red") for the color you have picked
-- Hooks Blizzard_CustomizationUI, which draws both. That addon loads on demand,
-- so it is loaded at login and hooked before the barber shop builds any frames.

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

-- Right edge of the number + blob, from the sizes Blizzard gives them.
local function SwatchRight(details)
	local number = details.SelectionNumber:GetWidth()
	local right = number + details.ColorSwatch1:GetWidth()
	if details.ColorSwatch2:IsShown() then
		right = math.max(right, number + 18 + details.ColorSwatch2:GetWidth())
	end
	return right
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
	local name = index and ns.ChoiceColorName(choiceData)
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

-- Title tag for the color currently picked.
local function OnSetupOption(self, optionData)
	local choice = optionData and optionData.currentChoiceIndex and optionData.choices
		and optionData.choices[optionData.currentChoiceIndex]
	local name = ns.ChoiceColorName(choice)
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

local function Hook()
	if ns.hooked or not CustomizationElementDetailsMixin then return end
	ns.hooked = true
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
end

local CUSTOMIZE = "Blizzard_CustomizationUI"
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, addon)
	if event == "PLAYER_LOGIN" then
		if not C_AddOns.IsAddOnLoaded(CUSTOMIZE) then
			C_AddOns.LoadAddOn(CUSTOMIZE)
		end
		Hook()
	elseif addon == CUSTOMIZE then
		Hook()
	end
	if ns.hooked then
		self:UnregisterAllEvents()
	end
end)
