-- Turns an RGB color (0-1 per channel) into a short plain-English name, using the
-- words people chose in the XKCD color survey (Survey.lua): the nearest survey colors
-- vote on the color word, and "dark"/"light" comes from where the survey put them.
-- Distances are measured in OKLab, which follows how different two colors look.

local _, ns = ...

local sqrt, deg = math.sqrt, math.deg
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local function ToLinear(c)
	if c <= 0.04045 then
		return c / 12.92
	end
	return ((c + 0.055) / 1.055) ^ 2.4
end

local function Cbrt(x)
	if x <= 0 then return 0 end
	return x ^ (1 / 3)
end

local function OKLab(r, g, b)
	r, g, b = ToLinear(r), ToLinear(g), ToLinear(b)
	local l = Cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
	local m = Cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
	local s = Cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
	return 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
end

-- Returns lightness (0-1), chroma (0 = grey, ~0.3 = very vivid) and hue in degrees.
function ns.OKLCH(r, g, b)
	local L, A, B = OKLab(r, g, b)
	return L, sqrt(A * A + B * B), deg(atan2(B, A)) % 360
end

---------------------------------------------------------------------------
-- Survey vote

local K = 7 -- survey colors that vote
local GREYS = { grey = true, black = true, white = true }
local ACHROMATIC = 0.025 -- chroma below which a color reads as grey, white or black
local CLEARLY_COLORED = 0.06 -- chroma from which a color is never just "Grey"
local points

local function Points()
	if points then return points end
	points = {}
	for _, entry in ipairs(ns.SURVEY or {}) do
		local h, fam, rest = entry:match("^(%x+) (%a+) ?(.*)$")
		if h then
			local mod = rest:match("^[%-dl] (%a+)$")
			local L, A, B = OKLab(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255)
			points[#points + 1] = { L, A, B, fam, mod }
		end
	end
	return points
end

-- Color words ranked by vote: { { word, weight }, ... }, strongest first.
local function Vote(L, A, B)
	local near = {}
	for _, p in ipairs(Points()) do
		local dl, da, db = p[1] - L, p[2] - A, p[3] - B
		local d = dl * dl + da * da + db * db
		if #near < K or d < near[#near].d then
			local i = #near + 1
			if i > K then i = K end
			near[i] = { d = d, fam = p[4], mod = p[5] }
			while i > 1 and near[i].d < near[i - 1].d do
				near[i], near[i - 1] = near[i - 1], near[i]
				i = i - 1
			end
		end
	end
	local weight, order = {}, {}
	local function Add(fam, w)
		if not weight[fam] then
			weight[fam] = 0
			order[#order + 1] = fam
		end
		weight[fam] = weight[fam] + w
	end
	for _, n in ipairs(near) do
		local w = 1 / (sqrt(n.d) + 0.02)
		Add(n.fam, w)
		-- "greeny blue" also counts half for green.
		if n.mod then Add(n.mod, w / 2) end
	end
	local ranked = {}
	for _, fam in ipairs(order) do
		ranked[#ranked + 1] = { fam, weight[fam] }
	end
	table.sort(ranked, function(a, b) return a[2] > b[2] end)
	return ranked
end

local function Capital(s)
	return s:sub(1, 1):upper() .. s:sub(2)
end

-- Full description of a color: name, its color word and the ranked vote.
local cache = {}
local function Describe(r, g, b)
	local key = string.format("%.4f %.4f %.4f", r, g, b)
	if cache[key] then return cache[key] end
	local L, A, B = OKLab(r, g, b)
	local C = sqrt(A * A + B * B)
	local ranked = Vote(L, A, B)
	-- Almost no color left: the survey is thin there and its votes are noise,
	-- so these are named by lightness only, without a hue word. Very light
	-- colors look white sooner, so a faint tint still counts as white there.
	if C < ACHROMATIC or (L >= 0.93 and C < 0.04) then
		local fam, name = "grey", "Grey"
		if L < 0.2 then fam, name = "black", "Black"
		elseif L < 0.505 then name = "Dark grey"
		elseif L >= 0.93 then fam, name = "white", "White"
		elseif L > 0.766 then name = "Light grey" end
		local d = { name = name, fam = fam, base = fam, ranked = {}, L = L, C = C, A = A, B = B }
		cache[key] = d
		return d
	end
	local top = ranked[1] or { "grey", 1 }
	local second = ranked[2]
	-- Too colorful to be a plain grey: the strongest color word leads, and the grey
	-- vote can still make it "Grey-teal" below.
	if top[1] == "grey" and C >= CLEARLY_COLORED then
		for i = 2, #ranked do
			if not GREYS[ranked[i][1]] then
				top, second = ranked[i], ranked[1]
				break
			end
		end
	end
	local base = top[1]
	-- Close to a grey: "Grey-blue", "Grey-brown".
	if second and second[2] >= 0.75 * top[2] then
		if top[1] == "grey" and not GREYS[second[1]] then
			base = "grey-" .. second[1]
		elseif second[1] == "grey" and not GREYS[top[1]] then
			base = "grey-" .. top[1]
		end
	end
	local tone = ""
	local cut = ns.SURVEY_TONES and ns.SURVEY_TONES[top[1]]
	if cut then
		if cut[1] and L < cut[1] then
			tone = "Dark "
		elseif cut[2] and L > cut[2] and C <= cut[3] then
			tone = "Light "
		end
	end
	local d = { name = tone ~= "" and (tone .. base) or Capital(base), fam = top[1], base = base, ranked = ranked, L = L, C = C, A = A, B = B }
	cache[key] = d
	return d
end

function ns.ColorName(r, g, b)
	return Describe(r, g, b).name
end

---------------------------------------------------------------------------
-- Unique names within one list
--
-- Colors that share a name first get the runner-up word from their vote
-- ("Orange-brown", "Yellow-brown"). If that still doesn't tell them apart
-- they are compared with each other: "Brown (lighter)", "Brown (darker)".

local MIN_TINT = 0.25 -- runner-up needs this share of the top vote to tint a name

local TINT = {
	red = "red", pink = "pink", orange = "orange", peach = "orange", yellow = "yellow", gold = "yellow",
	green = "green", olive = "olive", teal = "teal", blue = "blue", purple = "purple", magenta = "pink",
	brown = "brown", grey = "grey",
}

-- name with the runner-up color word in front of its last word, or nil.
local function Tinted(it)
	-- Greys can get one too ("Blue-grey"); black and white can't.
	if it.name:find("/", 1, true) or it.base:find("-", 1, true) or it.fam == "black" or it.fam == "white" or it.fam == "skin" then return nil end
	local own = TINT[it.fam]
	local top = it.ranked[1] and it.ranked[1][2] or 0
	for i = 2, #it.ranked do
		local tint = TINT[it.ranked[i][1]]
		-- Only a word with real support; a lone far-off survey color is noise.
		-- "Grey-" only for colors that really are greyish.
		if tint == "grey" and it.C >= CLEARLY_COLORED then tint = nil end
		if tint and tint ~= own and it.ranked[i][2] >= MIN_TINT * top then
			local prefix = it.name:match("^(Dark )") or it.name:match("^(Light )") or ""
			local word = tint .. "-" .. it.base
			return prefix ~= "" and (prefix .. word) or Capital(word)
		end
	end
end

local LIGHT_WORDS = {
	[2] = { "darker", "lighter" }, [3] = { "darker", nil, "lighter" },
	[4] = { "darkest", "darker", "lighter", "lightest" },
}
local CHROMA_WORDS = {
	[2] = { "muted", "vivid" }, [3] = { "muted", nil, "vivid" },
	[4] = { "most muted", "muted", "vivid", "most vivid" },
}

-- Gives items that share base a "(lighter)"/"(darker)" style suffix, by
-- whichever of lightness or colorfulness differs more between them.
local function Relative(items, base)
	local minL, maxL, minC, maxC = 1, 0, 1, 0
	for _, it in ipairs(items) do
		minL, maxL = math.min(minL, it.L), math.max(maxL, it.L)
		minC, maxC = math.min(minC, it.C), math.max(maxC, it.C)
	end
	local key = (maxC - minC > maxL - minL) and "C" or "L"
	table.sort(items, function(a, b)
		if a[key] ~= b[key] then return a[key] < b[key] end
		return a.index < b.index
	end)
	local words = (key == "C" and CHROMA_WORDS or LIGHT_WORDS)[#items]
	for i, it in ipairs(items) do
		local word = words and words[i]
		if words then
			it.name = word and (base .. " (" .. word .. ")") or base
		else
			it.name = base .. " (" .. i .. ")"
		end
	end
end

local SAME = 0.015 -- OKLab distance below which two swatches look the same

-- Splits a group into sets of swatches that look the same, in list order.
local function SameSets(group)
	local sorted = {}
	for _, it in ipairs(group) do sorted[#sorted + 1] = it end
	table.sort(sorted, function(a, b) return a.index < b.index end)
	local sets = {}
	for _, it in ipairs(sorted) do
		local home
		for _, set in ipairs(sets) do
			local f = set[1]
			if not home and sqrt((f.L - it.L) ^ 2 + (f.A - it.A) ^ 2 + (f.B - it.B) ^ 2) < SAME then
				home = set
			end
		end
		if home then
			home[#home + 1] = it
		else
			sets[#sets + 1] = { it }
		end
	end
	return sets
end

local function Groups(items)
	local byName, order = {}, {}
	for _, it in ipairs(items) do
		local k = it.name:lower()
		if not byName[k] then
			byName[k] = {}
			order[#order + 1] = k
		end
		table.insert(byName[k], it)
	end
	local dups = {}
	for _, k in ipairs(order) do
		if #byName[k] > 1 then dups[#dups + 1] = byName[k] end
	end
	return dups
end

---------------------------------------------------------------------------
-- Skin colors get skin-tone words: the five steps of the emoji skin-tone scale
-- (light to dark), plus "warm" or "cool" when the undertone leans golden or pink.
-- The steps are spread over the range of skins in the game. Only natural tones;
-- blue, green or grey skins keep their color names.

local DEPTH = {
	{ 0.80, "Light" }, { 0.70, "Medium-light" }, { 0.60, "Medium" }, { 0.45, "Medium-dark" }, { 0, "Dark" },
}

local function SkinName(r, g, b)
	local L, C, h = ns.OKLCH(r, g, b)
	-- Natural skin sits between red-brown and yellow-brown. Pinker hues (night elf
	-- lilac, below 5 degrees) and greens, blues and purples keep their color names.
	if C < ACHROMATIC or C > 0.14 or h < 5 or h >= 95 then return nil end
	local depth = "Dark"
	for _, step in ipairs(DEPTH) do
		if L >= step[1] then depth = step[2] break end
	end
	if h < 45 then return depth .. ", cool" end
	-- Warm: a yellower hue, or a richer, more saturated golden tone.
	if h >= 68 or (h >= 50 and C >= 0.085) then return depth .. ", warm" end
	return depth
end

local SKIN_SHARE = 0.6 -- share of natural tones that makes a list a skin list

function ns.IsSkinOption(optionName)
	return type(optionName) == "string" and optionName:lower():find("skin", 1, true) ~= nil
end

-- choices = one option's choice list, optionName = its title ("Skin Color").
-- Returns choiceID -> name for the color choices.
function ns.NameList(choices, optionName)
	local skin = ns.IsSkinOption(optionName)
	local items = {}
	for index, choice in ipairs(choices or {}) do
		local c1 = choice.swatchColor1 or choice.swatchColor2
		if c1 and choice.id then
			local d = Describe(c1:GetRGB())
			local it = { id = choice.id, index = index, L = d.L, C = d.C, A = d.A, B = d.B, fam = d.fam, base = d.base,
				ranked = d.ranked, name = ns.ChoiceColorName(choice) }
			it.tone = skin and not (choice.swatchColor1 and choice.swatchColor2) and SkinName(c1:GetRGB()) or nil
			items[#items + 1] = it
		end
	end
	-- Skin-tone words only when most of the list is natural skin tones (humans,
	-- elves). Fur, scales or bark (tauren, trolls, undead) keep color names
	-- throughout, so one list never mixes the two kinds of words.
	local natural = 0
	for _, it in ipairs(items) do
		if it.tone then natural = natural + 1 end
	end
	if natural > 0 and natural >= SKIN_SHARE * #items then
		for _, it in ipairs(items) do
			if it.tone then
				it.name, it.fam, it.base = it.tone, "skin", it.tone
			end
		end
	end
	-- Step 1: hue words for colors that share a name.
	for _, group in ipairs(Groups(items)) do
		local tinted = {}
		for i, it in ipairs(group) do
			tinted[i] = Tinted(it) or it.name
		end
		local allSame = true
		for i = 2, #tinted do
			if tinted[i] ~= tinted[1] then allSame = false end
		end
		-- Keep the hue words unless they gave every color the same new name.
		if not allSame then
			for i, it in ipairs(group) do it.name = tinted[i] end
		end
	end
	-- Step 2: whatever still matches is compared within its group. Swatches that
	-- look the same (tauren fur comes in sets of three) share their name plus a
	-- number, "Dark grey 1", "Dark grey 2", instead of a difference nobody can see.
	for _ = 1, 3 do
		local dups = Groups(items)
		if #dups == 0 then break end
		for _, group in ipairs(dups) do
			local sets = SameSets(group)
			if #sets > 1 then
				local leads = {}
				for _, set in ipairs(sets) do leads[#leads + 1] = set[1] end
				Relative(leads, group[1].name)
				for _, set in ipairs(sets) do
					for _, it in ipairs(set) do it.name = set[1].name end
				end
			end
			for _, set in ipairs(sets) do
				if #set > 1 then
					for k, it in ipairs(set) do it.name = it.name .. " " .. k end
				end
			end
		end
	end
	local names = {}
	for _, it in ipairs(items) do
		names[it.id] = it.name
	end
	return names
end

-- Name for a customization choice; nil when it has no color swatch.
function ns.ChoiceColorName(choiceData)
	if not choiceData then return nil end
	local c1 = choiceData.swatchColor1 or choiceData.swatchColor2
	local c2 = choiceData.swatchColor1 and choiceData.swatchColor2
	if not c1 then return nil end
	local name = ns.ColorName(c1:GetRGB())
	if c2 then
		local name2 = ns.ColorName(c2:GetRGB())
		if name2 ~= name then
			name = name .. " / " .. name2
		end
	end
	return name
end
