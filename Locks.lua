-- Lock + randomize: a lock on each option; the dice then leaves locked options alone.
-- The dice still rolls everything (Blizzard's own call); right after, locked
-- options are set back to what they were, without adding an undo step.

local _, ns = ...

local LOCK_ATLAS = "charactercreate-customize-dropdown-icon-lock"
local LOCKED_TEXT = "Locked: the dice leaves this alone. Click to unlock."
local UNLOCKED_TEXT = "Lock this so the dice leaves it alone."

function ns.IsLocked(optionID)
	return ns.db and optionID and ns.db.locks[optionID] or false
end

function ns.SetLocked(optionID, locked)
	if ns.db and optionID then
		ns.db.locks[optionID] = locked or nil
	end
end

local function Tooltip(button)
	if GetAppropriateTooltip then
		return GetAppropriateTooltip()
	end
	return GameTooltip
end

-- Locked = full size and bright, unlocked = smaller and very faint, so the two
-- differ in size and brightness, not color. The tooltip says which in words.
local function Refresh(button)
	local locked = ns.IsLocked(button.optionID)
	button.icon:ClearAllPoints()
	button.icon:SetPoint("CENTER")
	if locked then
		button.icon:SetSize(20, 20)
		button.icon:SetAlpha(1)
	else
		button.icon:SetSize(14, 14)
		button.icon:SetAlpha(0.2)
	end
	button.icon:SetDesaturated(not locked)
end

local function ShowTip(button)
	local tip = Tooltip(button)
	tip:SetOwner(button, "ANCHOR_RIGHT")
	tip:SetText(ns.IsLocked(button.optionID) and LOCKED_TEXT or UNLOCKED_TEXT, 1, 1, 1, 1, true)
	tip:Show()
end

local function OnClick(button)
	ns.SetLocked(button.optionID, not ns.IsLocked(button.optionID))
	Refresh(button)
	ShowTip(button)
end

local function OnSetupOption(self, optionData)
	local button = self.bbLock
	if not optionData or not self.IncrementButton then
		if button then button:Hide() end
		return
	end
	if not button then
		button = CreateFrame("Button", nil, self)
		button:SetSize(20, 20)
		button:SetPoint("BOTTOMRIGHT", self.IncrementButton, "TOPRIGHT", -2, 4)
		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetAtlas(LOCK_ATLAS)
		button:SetScript("OnClick", OnClick)
		button:SetScript("OnEnter", ShowTip)
		button:SetScript("OnLeave", function(b) Tooltip(b):Hide() end)
		self.bbLock = button
	end
	button.optionID = optionData.id
	Refresh(button)
	button:Show()
end

-- After the dice: put locked options back to their look from before the roll.
function ns.RestoreLocked()
	-- Nothing to do if the roll changed nothing (then ns.prev is an older look).
	local before = ns.prev
	if not before or not ns.lastChanged then return end
	local target = { choices = {} }
	local any = false
	for optionID, choiceID in pairs(before.choices) do
		if ns.IsLocked(optionID) and ns.current and ns.current.choices[optionID] ~= choiceID then
			target.choices[optionID] = choiceID
			any = true
		end
	end
	if any then
		ns.Apply(target, true)
	end
end

ns.OnCustomizeUI(function()
	if CustomizationDropdownWithSteppersAndLabelMixin then
		hooksecurefunc(CustomizationDropdownWithSteppersAndLabelMixin, "SetupOption", OnSetupOption)
	end
end)

ns.OnBarberUI(function()
	hooksecurefunc(BarberShopFrame, "RandomizeAppearance", ns.RestoreLocked)
end)
