# Builds Survey.lua from the XKCD color survey (tools/xkcd-rgb.txt, https://xkcd.com/color/rgb.txt,
# CC0). Each survey color keeps its hex value, a plain color word taken from the last word of its
# name ("dusty rose" -> pink) and "dark"/"light" when its name says so. The addon names a swatch by
# the words people used for the nearest survey colors.
# Run: python -I tools/make_survey.py
import math, os

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "xkcd-rgb.txt")
OUT = os.path.join(HERE, "..", "Survey.lua")

# Last word of a survey name -> the plain color word the addon shows.
FAMILY = {
    "red": "red", "crimson": "red", "scarlet": "red", "vermillion": "red", "cherry": "red", "blood": "red",
    "brick": "red", "tomato": "red", "strawberry": "red", "maroon": "red", "burgundy": "red", "wine": "red",
    "claret": "red", "reddish": "red",
    "pink": "pink", "rose": "pink", "mauve": "pink", "salmon": "pink", "blush": "pink", "bubblegum": "pink",
    "flamingo": "pink", "watermelon": "pink", "pinkish": "pink", "coral": "pink", "cerise": "pink",
    "orange": "orange", "tangerine": "orange", "pumpkin": "orange", "rust": "orange", "copper": "orange",
    "amber": "orange", "orangish": "orange", "peach": "peach",
    "yellow": "yellow", "lemon": "yellow", "butter": "yellow", "banana": "yellow", "canary": "yellow",
    "sunflower": "yellow", "straw": "yellow", "yellowish": "yellow", "mustard": "yellow", "gold": "gold", "ochre": "gold",
    "green": "green", "lime": "green", "mint": "green", "emerald": "green", "jade": "green", "sage": "green",
    "pea": "green", "grass": "green", "forest": "green", "fern": "green", "kelly": "green", "apple": "green",
    "pine": "green", "chartreuse": "green", "greenish": "green",
    "olive": "olive", "khaki": "olive", "moss": "olive", "avocado": "olive",
    "teal": "teal", "turquoise": "teal", "aqua": "teal", "aquamarine": "teal", "cyan": "teal", "spruce": "teal",
    "blue": "blue", "navy": "blue", "sky": "blue", "azure": "blue", "cerulean": "blue", "cobalt": "blue",
    "sapphire": "blue", "ultramarine": "blue", "denim": "blue", "bluish": "blue", "periwinkle": "blue",
    "purple": "purple", "violet": "purple", "lavender": "purple", "lilac": "purple", "indigo": "purple",
    "plum": "purple", "eggplant": "purple", "aubergine": "purple", "orchid": "purple", "amethyst": "purple",
    "grape": "purple", "mulberry": "purple", "berry": "purple", "heliotrope": "purple", "purplish": "purple",
    "magenta": "magenta", "fuchsia": "magenta",
    "brown": "brown", "sienna": "brown", "umber": "brown", "sepia": "brown", "chocolate": "brown",
    "coffee": "brown", "caramel": "brown", "bronze": "brown", "camel": "brown", "tan": "brown", "puce": "brown",
    "brownish": "brown",
    "beige": "beige", "sand": "beige", "buff": "beige", "cream": "beige", "ivory": "white",
    "grey": "grey", "gray": "grey", "slate": "grey", "charcoal": "grey", "taupe": "grey", "greyish": "grey",
    "black": "black", "white": "white",
}
DARK = {"dark", "deep", "darkish", "dusky", "darker", "navy", "maroon", "burgundy", "forest", "midnight",
        "charcoal", "eggplant", "aubergine", "chocolate"}
LIGHT = {"light", "pale", "pastel", "lightish", "baby", "very", "soft", "powder", "ice", "faded"}
TONE = {"": "", "dark": "d", "light": "l"}
# Color words that only appear as modifiers ("greeny blue", "bluey grey").
MODIFIER = {"greeny": "green", "bluey": "blue", "pinky": "pink", "purpley": "purple", "yellowy": "yellow",
            "browny": "brown", "reddy": "red", "orangey": "orange", "seafoam": "green"}


def oklab(h):
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def main():
    pts = []
    for line in open(SRC, encoding="utf8"):
        if line.startswith("#"):
            continue
        parts = line.rstrip("\n").split("\t")
        if len(parts) < 2:
            continue
        name, h = parts[0].strip(), parts[1].strip().lstrip("#").lower()
        words = name.replace("'", " ").replace("/", " ").split()
        head = next((i for i in range(len(words) - 1, -1, -1) if words[i] in FAMILY), None)
        if head is None:
            continue
        fam = FAMILY[words[head]]
        # A second color word in front ("greeny blue", "green/blue") gets a half vote,
        # so in-between colors count for both words.
        mod = next((FAMILY.get(w) or MODIFIER.get(w) for w in reversed(words[:head])
                    if w in FAMILY or w in MODIFIER), None)
        if mod == fam:
            mod = None
        tone = "dark" if DARK & set(words) else ("light" if LIGHT & set(words) else "")
        pts.append((h, fam, tone, mod))

    # Where "dark X" and "light X" start for each color word: halfway between the average
    # lightness of plain X and of dark X / light X in the survey (needs two of each).
    # "Light" also needs the color to be a bit less vivid than a plain X (light colors in the
    # survey are paler), so a bright orange stays "Orange".
    cut = {}
    for fam in sorted({p[1] for p in pts}):
        groups = {t: [oklab(p[0]) for p in pts if p[1] == fam and p[2] == t] for t in TONE}
        plain = groups[""]
        if not plain:
            continue
        pL = sum(p[0] for p in plain) / len(plain)
        pC = sum(math.hypot(p[1], p[2]) for p in plain) / len(plain)
        dark = (pL + sum(p[0] for p in groups["dark"]) / len(groups["dark"])) / 2 if len(groups["dark"]) >= 2 else None
        light = (pL + sum(p[0] for p in groups["light"]) / len(groups["light"])) / 2 if len(groups["light"]) >= 2 else None
        cut[fam] = (dark, light, pC * 0.9)

    with open(OUT, "w", encoding="utf8", newline="\n") as f:
        f.write("-- Generated by tools/make_survey.py from the XKCD color survey (https://xkcd.com/color/rgb.txt, CC0).\n")
        f.write("-- Each entry: hex color, plain color word, d = named dark / l = named light / - = neither,\n")
        f.write("-- and a second color word when the name has one (\"greeny blue\" -> blue - green).\n\n")
        f.write("local _, ns = ...\n\n")
        f.write("ns.SURVEY = {\n")
        for h, fam, tone, mod in pts:
            extra = f" {TONE[tone] or '-'} {mod}" if mod else (f" {TONE[tone]}" if tone else "")
            f.write(f'\t"{h} {fam}{extra}",\n')
        f.write("}\n\n")
        f.write("-- Per color word: lightness below which it's \"dark\", above which it's \"light\",\n")
        f.write("-- and the most chroma a \"light\" one may have.\n")
        f.write("ns.SURVEY_TONES = {\n")
        for fam, (d, l, c) in sorted(cut.items()):
            fmt = lambda v: "false" if v is None else f"{v:.3f}"
            f.write(f"\t{fam} = {{ {fmt(d)}, {fmt(l)}, {c:.3f} }},\n")
        f.write("}\n")
    print(len(pts), "survey colors ->", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
