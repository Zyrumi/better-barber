-- Saved looks, the look card and the Undo button, in a column above the barber's Reset button.
-- Looks are saved account-wide and offered to every character of the same race and body type.

local _, ns = ...

local function Trim(s)
	return (s or ""):match("^%s*(.-)%s*$")
end

local function BodyType(sex)
	return (Enum and Enum.UnitSex and sex == Enum.UnitSex.Female) and 2 or 1
end

---------------------------------------------------------------------------
-- Saved looks

function ns.LooksFor(snap)
	local list = {}
	if snap and ns.db then
		for _, look in ipairs(ns.db.looks) do
			if look.race == snap.race and look.sex == snap.sex then
				list[#list + 1] = look
			end
		end
	end
	table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
	return list
end

local function FindLook(snap, name)
	for _, look in ipairs(ns.LooksFor(snap)) do
		if look.name == name then return look end
	end
end

-- Saves the look on screen. Same name for the same race and body type = replace it.
function ns.SaveLook(name)
	local snap = ns.current or ns.Read()
	if not snap or not ns.db then return nil end
	name = Trim(name)
	if name == "" then
		local n = #ns.LooksFor(snap) + 1
		while FindLook(snap, "Look " .. n) do n = n + 1 end
		name = "Look " .. n
	end
	local look = FindLook(snap, name)
	if not look then
		look = { name = name }
		table.insert(ns.db.looks, look)
	end
	look.race, look.raceName, look.sex = snap.race, snap.raceName, snap.sex
	look.choices = {}
	for id, choice in pairs(snap.choices) do
		look.choices[id] = choice
	end
	return look
end

function ns.DeleteLook(look)
	if not ns.db then return end
	for i, l in ipairs(ns.db.looks) do
		if l == look then
			table.remove(ns.db.looks, i)
			return
		end
	end
end

function ns.LoadLook(look)
	if look then
		ns.Apply({ choices = look.choices })
	end
end

---------------------------------------------------------------------------
-- Look card: the look as plain text with the same numbers the game shows

function ns.CardText(snap)
	if not snap then return "" end
	local lines = { string.format("%s, body type %d", snap.raceName or "", BodyType(snap.sex)) }
	for _, id in ipairs(snap.order) do
		local option = snap.options[id]
		local index = option.currentChoiceIndex
		local choice = index and option.choices[index]
		if choice then
			local extra = ns.NameList(option.choices, option.name)[choice.id] or (choice.name ~= "" and choice.name) or nil
			if extra then
				lines[#lines + 1] = string.format("%s: %d %s", option.name, index, extra)
			else
				lines[#lines + 1] = string.format("%s: %d", option.name, index)
			end
		end
	end
	return table.concat(lines, "\n")
end

local card

local function ShowCard()
	if not card then
		card = CreateFrame("Frame", nil, BarberShopFrame, "BackdropTemplate")
		card:SetFrameStrata("DIALOG")
		card:SetPoint("CENTER")
		card:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		card:SetBackdropColor(0, 0, 0, 0.92)
		card:EnableMouse(true)

		local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		title:SetPoint("TOPLEFT", 16, -14)
		title:SetText("Look card")

		local hint = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
		hint:SetPoint("RIGHT", -16, 0)
		hint:SetJustifyH("LEFT")
		hint:SetText("Select the text and copy it. The numbers match the lists here and on the character creation screen.")

		local close = CreateFrame("Button", nil, card, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -2, -2)

		local box = CreateFrame("EditBox", nil, card)
		box:SetMultiLine(true)
		box:SetAutoFocus(false)
		box:SetFontObject(ChatFontNormal)
		box:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -12)
		box:SetPoint("RIGHT", -16, 0)
		box:SetScript("OnEscapePressed", function() card:Hide() end)
		-- Read-only: any typing puts the text back.
		box:SetScript("OnTextChanged", function(self, userInput)
			if userInput then
				self:SetText(card.text)
				self:HighlightText()
			end
		end)
		card.box = box
		card:SetWidth(380)
	end
	card.text = ns.CardText(ns.current or ns.Read())
	card.box:SetText(card.text)
	local lines = select(2, card.text:gsub("\n", "")) + 1
	local lineHeight = select(2, card.box:GetFont()) or 14
	card.box:SetHeight(lines * (lineHeight + 2))
	card:SetHeight(lines * (lineHeight + 2) + 90)
	card:Show()
	card.box:SetFocus()
	card.box:HighlightText()
end

---------------------------------------------------------------------------
-- Barber shop controls

-- Hooked, not set: Blizzard's large button uses OnEnter/OnLeave for its own hover art.
local function SetTip(frame, text)
	frame:HookScript("OnEnter", function(self)
		local tip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
		tip:SetOwner(self, "ANCHOR_RIGHT")
		tip:SetText(text, 1, 1, 1, 1, true)
		tip:Show()
	end)
	frame:HookScript("OnLeave", function()
		local tip = GetAppropriateTooltip and GetAppropriateTooltip() or GameTooltip
		tip:Hide()
	end)
end

local function Button(parent, text, width)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 24)
	b:SetText(text)
	return b
end

ns.OnBarberUI(function()
	local f = BarberShopFrame
	local reset = f.ResetButton
	local ui = {}
	ns.ui = ui

	-- Undo: same kind of button as Reset, right above it.
	local undo = CreateFrame("Button", nil, f, "SharedButtonLargeTemplate")
	undo:SetSize(reset:GetSize())
	undo:SetPoint("BOTTOMLEFT", reset, "TOPLEFT", 0, 15)
	undo:SetText("Undo")
	undo:SetScript("OnClick", ns.Undo)
	SetTip(undo, "Step back one change. Reset undoes everything at once.")
	ui.undo = undo

	local panel = CreateFrame("Frame", nil, f)
	panel:SetSize(232, 120)
	panel:SetPoint("BOTTOMLEFT", undo, "TOPLEFT", 0, 20)

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT")
	title:SetText("Saved looks")

	local dropdown = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(232)
	dropdown:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	dropdown:SetDefaultText("Pick a saved look")
	ui.dropdown = dropdown

	local nameBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
	nameBox:SetSize(140, 22)
	nameBox:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 6, -10)
	nameBox:SetAutoFocus(false)
	nameBox:SetMaxLetters(40)
	local placeholder = nameBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	placeholder:SetPoint("LEFT", 2, 0)
	placeholder:SetText("Name for this look")
	local function UpdatePlaceholder()
		placeholder:SetShown(nameBox:GetText() == "" and not nameBox:HasFocus())
	end
	nameBox:HookScript("OnTextChanged", UpdatePlaceholder)
	nameBox:HookScript("OnEditFocusGained", UpdatePlaceholder)
	nameBox:HookScript("OnEditFocusLost", UpdatePlaceholder)
	nameBox:SetScript("OnEscapePressed", nameBox.ClearFocus)
	ui.nameBox = nameBox

	local save = Button(panel, "Save", 80)
	save:SetPoint("LEFT", nameBox, "RIGHT", 6, 0)
	SetTip(save, "Save the look on screen. Your other characters of the same race and body type can load it too. Using a name that already exists replaces that look.")

	local delete = Button(panel, "Delete", 112)
	delete:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", -6, -8)
	SetTip(delete, "Delete the look picked above. Click twice to confirm.")
	ui.delete = delete

	local cardButton = Button(panel, "Look card", 112)
	cardButton:SetPoint("LEFT", delete, "RIGHT", 8, 0)
	SetTip(cardButton, "Your look as text, with the numbers from each list, to copy or rebuild on the character creation screen.")
	cardButton:SetScript("OnClick", ShowCard)

	local function Refresh()
		local looks = ns.LooksFor(ns.current)
		local stillThere = false
		for _, look in ipairs(looks) do
			if look == ui.selected then stillThere = true end
		end
		if not stillThere then ui.selected = nil end
		delete:SetEnabled(ui.selected ~= nil)
		if not ui.selected then
			delete.confirm = nil
			delete:SetText("Delete")
		end
		undo:SetEnabled(#ns.history > 0)
		dropdown:GenerateMenu()
	end
	ui.Refresh = Refresh

	dropdown:SetupMenu(function(_, root)
		local looks = ns.LooksFor(ns.current)
		if #looks == 0 then
			root:CreateTitle("No saved looks yet")
			return
		end
		for _, look in ipairs(looks) do
			root:CreateRadio(look.name,
				function() return ui.selected == look end,
				function()
					ui.selected = look
					ns.LoadLook(look)
					Refresh()
				end)
		end
	end)

	local function DoSave()
		local look = ns.SaveLook(nameBox:GetText())
		if look then
			ui.selected = look
			nameBox:SetText("")
			nameBox:ClearFocus()
			Refresh()
		end
	end
	save:SetScript("OnClick", DoSave)
	nameBox:SetScript("OnEnterPressed", DoSave)

	delete:SetScript("OnClick", function(self)
		if not ui.selected then return end
		if not self.confirm then
			-- Each "Click again" gets its own token, so an older timer can't
			-- cancel a newer confirmation.
			local token = {}
			self.confirm = token
			self:SetText("Click again")
			C_Timer.After(3, function()
				if self.confirm == token then
					self.confirm = nil
					self:SetText("Delete")
				end
			end)
			return
		end
		ns.DeleteLook(ui.selected)
		ui.selected = nil
		Refresh()
	end)

	f:HookScript("OnHide", function()
		ui.selected = nil
		nameBox:SetText("")
		if card then card:Hide() end
	end)

	ns.OnChange(Refresh)
	Refresh()
end)
