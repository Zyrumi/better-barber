-- Better Barber core: saved settings, loading the Blizzard parts we hook,
-- reading and applying looks, and the undo history.

local addonName, ns = ...

ns.customizeHooks = {}
ns.barberHooks = {}

-- fn runs once Blizzard_CustomizationUI (the option lists) is loaded.
function ns.OnCustomizeUI(fn)
	table.insert(ns.customizeHooks, fn)
end

-- fn runs once the barber shop frame exists.
function ns.OnBarberUI(fn)
	table.insert(ns.barberHooks, fn)
end

---------------------------------------------------------------------------
-- Reading the current look

-- Everything the barber shop shows right now, including changes not paid for yet.
-- choices: optionID -> choiceID, options: optionID -> option data, order: option IDs as listed.
function ns.Read()
	local categories = C_BarberShop.GetAvailableCustomizations()
	if not categories then return nil end
	local data = C_BarberShop.GetCurrentCharacterData()
	local snap = {
		choices = {}, options = {}, order = {},
		sex = data and data.sex, race = data and data.fileName, raceName = data and data.name,
	}
	for _, category in ipairs(categories) do
		for _, option in ipairs(category.options or {}) do
			if not snap.options[option.id] then
				snap.options[option.id] = option
				snap.order[#snap.order + 1] = option.id
				local choice = option.currentChoiceIndex and option.choices[option.currentChoiceIndex]
				if choice then
					snap.choices[option.id] = choice.id
				end
			end
		end
	end
	return snap
end

function ns.Same(a, b)
	if not a or not b or a.sex ~= b.sex then return false end
	for id, choice in pairs(a.choices) do
		if b.choices[id] ~= choice then return false end
	end
	for id in pairs(b.choices) do
		if a.choices[id] == nil then return false end
	end
	return true
end

local function Usable(option, choiceID)
	for _, choice in ipairs(option.choices) do
		if choice.id == choiceID then
			return not choice.isLocked
		end
	end
	return false
end

---------------------------------------------------------------------------
-- Applying a look and the undo history

ns.history = {}
ns.current = nil -- look after the last screen refresh
ns.prev = nil -- look before the last change (the dice restores locked options from it)
ns.busy = false -- true while undoing, so the undo itself isn't recorded
local MAX_HISTORY = 50
local listeners = {}

-- fn() runs whenever the look or the undo history changes.
function ns.OnChange(fn)
	table.insert(listeners, fn)
end

local function Changed()
	for _, fn in ipairs(listeners) do fn() end
end

-- Called after every barber screen refresh. reset = the barber shop just opened.
function ns.Track(reset)
	local snap = ns.Read()
	if not snap then return end
	ns.lastChanged = false
	if reset or not ns.current then
		ns.history = {}
		ns.current, ns.prev = snap, snap
	elseif not ns.Same(snap, ns.current) then
		ns.lastChanged = true
		if not ns.busy then
			table.insert(ns.history, ns.current)
			if #ns.history > MAX_HISTORY then
				table.remove(ns.history, 1)
			end
		end
		ns.prev, ns.current = ns.current, snap
	end
	Changed()
end

function ns.Clear()
	ns.history = {}
	ns.current, ns.prev = nil, nil
	Changed()
end

-- Sets every option in target (choices + optional sex) and refreshes the screen once.
-- quiet = don't record this as a step in the undo history.
function ns.Apply(target, quiet)
	if not BarberShopFrame or not target then return end
	ns.busy = quiet and true or false
	if target.sex and ns.current and target.sex ~= ns.current.sex and BarberShopFrame.SetCharacterSex then
		BarberShopFrame:SetCharacterSex(target.sex)
	end
	-- Two passes: one choice can change which choices another option allows.
	for _ = 1, 2 do
		local snap = ns.Read()
		if not snap then break end
		for optionID, choiceID in pairs(target.choices) do
			local option = snap.options[optionID]
			if option and snap.choices[optionID] ~= choiceID and Usable(option, choiceID) then
				C_BarberShop.SetCustomizationChoice(optionID, choiceID)
			end
		end
	end
	BarberShopFrame:UpdateCharCustomizationFrame(false, true)
	ns.busy = false
end

function ns.Undo()
	local snap = table.remove(ns.history)
	if snap then
		ns.Apply(snap, true)
		Changed()
	end
end

---------------------------------------------------------------------------
-- Loading

local customizeDone, barberDone = false, false

local function RunCustomize()
	if customizeDone or not CustomizationElementDetailsMixin then return end
	customizeDone = true
	for _, fn in ipairs(ns.customizeHooks) do fn() end
end

local function RunBarber()
	if barberDone or not BarberShopFrame then return end
	barberDone = true
	hooksecurefunc(BarberShopFrame, "UpdateCharCustomizationFrame", function(_, alsoReset)
		ns.Track(alsoReset)
	end)
	BarberShopFrame:HookScript("OnHide", ns.Clear)
	for _, fn in ipairs(ns.barberHooks) do fn() end
end

local CUSTOMIZE, BARBER = "Blizzard_CustomizationUI", "Blizzard_BarbershopUI"
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, addon)
	if event == "PLAYER_LOGIN" then
		-- The option lists load on demand; load them now so every frame the
		-- barber shop builds later already carries our hooks.
		if not C_AddOns.IsAddOnLoaded(CUSTOMIZE) then
			C_AddOns.LoadAddOn(CUSTOMIZE)
		end
		RunCustomize()
		RunBarber()
	elseif addon == addonName then
		BetterBarberDB = BetterBarberDB or {}
		BetterBarberDB.looks = BetterBarberDB.looks or {}
		BetterBarberDB.locks = BetterBarberDB.locks or {}
		ns.db = BetterBarberDB
	elseif addon == CUSTOMIZE then
		RunCustomize()
	elseif addon == BARBER then
		RunBarber()
	end
	if customizeDone and barberDone then
		self:UnregisterAllEvents()
	end
end)
