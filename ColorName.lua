-- Turns an RGB color (0-1 per channel) into a short plain-English name.
-- Works in OKLab/OKLCH, which follows how bright and how colorful people
-- actually see a color, so "dark red" and "brown" land where they should.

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

-- Returns lightness (0-1), chroma (0 = grey, ~0.3 = very vivid) and hue in degrees.
function ns.OKLCH(r, g, b)
	r, g, b = ToLinear(r), ToLinear(g), ToLinear(b)
	local l = Cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
	local m = Cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
	local s = Cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
	local L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
	local A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
	local B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
	return L, sqrt(A * A + B * B), deg(atan2(B, A)) % 360
end

local function Family(h)
	if h >= 345 or h < 42 then return "red" end
	if h < 75 then return "orange" end
	if h < 120 then return "yellow" end
	if h < 170 then return "green" end
	if h < 212 then return "teal" end
	if h < 280 then return "blue" end
	if h < 315 then return "purple" end
	return "magenta"
end

local function Grey(L)
	if L < 0.22 then return "Black" end
	if L < 0.42 then return "Dark grey" end
	if L < 0.66 then return "Grey" end
	if L < 0.9 then return "Light grey" end
	return "White"
end

local MUTED = {
	red = "grey-pink", magenta = "grey-pink", purple = "grey-purple",
	blue = "grey-blue", teal = "grey-teal", green = "grey-green",
}

local function Muted(L, C, h, fam)
	-- Warm colors with some color left read as brown, not grey, when dark.
	if C >= 0.04 and L < 0.6 and (fam == "orange" or fam == "yellow" or (fam == "red" and h >= 15 and h < 42)) then
		return L < 0.4 and "Dark brown" or "Brown"
	end
	if fam == "orange" or fam == "yellow" then
		if L >= 0.9 then return "Cream" end
		if L >= 0.68 then return "Beige" end
		if L >= 0.42 then return "Grey-brown" end
		return "Dark grey-brown"
	end
	if (fam == "red" or fam == "magenta") and L < 0.5 then
		return L < 0.36 and "Dark grey-brown" or "Grey-brown"
	end
	local word = MUTED[fam]
	if L < 0.42 then return "Dark " .. word end
	if L >= 0.82 then return "Light " .. word end
	return word:sub(1, 1):upper() .. word:sub(2)
end

local function Vivid(L, C, h, fam)
	if fam == "red" then
		if L >= 0.88 then return "Light pink" end
		-- Bluish reds (hot pink, rose) read as pink sooner.
		if L >= 0.74 or (h >= 345 and L >= 0.65) then return "Pink" end
		if L < 0.45 then return "Dark red" end
		return "Red"
	elseif fam == "orange" then
		if L < 0.4 then return "Dark brown" end
		if L < 0.62 then return "Brown" end
		if L >= 0.8 and C < 0.13 then return "Peach" end
		if C < 0.12 then return "Light brown" end
		return "Orange"
	elseif fam == "yellow" then
		if L < 0.5 then return "Dark olive" end
		if L < 0.65 then return h < 95 and "Golden brown" or "Olive" end
		if h < 95 and L >= 0.8 and C < 0.13 then return "Sand" end
		if h < 95 and L < 0.86 then return "Gold" end
		if L >= 0.9 and C < 0.1 then return "Pale yellow" end
		return "Yellow"
	elseif fam == "green" then
		if L < 0.45 then return "Dark green" end
		if L >= 0.82 then return "Light green" end
		return "Green"
	elseif fam == "teal" then
		if L < 0.45 then return "Dark teal" end
		if L >= 0.82 then return "Light teal" end
		return "Teal"
	elseif fam == "blue" then
		if L < 0.42 then return "Dark blue" end
		if L >= 0.72 then return "Light blue" end
		return "Blue"
	elseif fam == "purple" then
		if L < 0.42 then return "Dark purple" end
		if L >= 0.72 then return "Lavender" end
		return "Purple"
	end
	-- magenta
	if L < 0.45 then return "Plum" end
	if L >= 0.85 then return "Light pink" end
	if C >= 0.25 and L < 0.8 then return "Magenta" end
	if L >= 0.62 then return "Pink" end
	return "Magenta"
end

function ns.ColorName(r, g, b)
	local L, C, h = ns.OKLCH(r, g, b)
	if C < 0.025 then
		return Grey(L)
	end
	local fam = Family(h)
	-- Warm colors look washed out sooner, so they count as muted a bit longer.
	local mutedBelow = (fam == "orange" or fam == "yellow") and 0.07 or 0.06
	if C < mutedBelow then
		return Muted(L, C, h, fam)
	end
	return Vivid(L, C, h, fam)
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
