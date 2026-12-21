"""Régénère assets/fonts/ZenTiles-Bold.otf (idéogrammes des tuiles de Mahjong).

Source : Noto Sans CJK TC variable (SIL OFL 1.1), instanciée en graisse 700 et
réduite aux seuls caractères affichés. Renommée « Zen Tiles » : l'OFL réserve
le nom « Noto » aux versions non modifiées.

    uvx --from fonttools python tool/make_tile_font.py [chemin/NotoSansCJK-VF.ttc]
"""

import sys

from fontTools import subset
from fontTools.ttLib import TTCollection
from fontTools.varLib.instancer import instantiateVariableFont

SOURCE = (
    sys.argv[1]
    if len(sys.argv) > 1
    else "/usr/share/fonts/google-noto-sans-cjk-vf-fonts/NotoSansCJK-VF.ttc"
)
TC_INDEX = 3  # JP, KR, SC, TC, HK
CHARS = "一二三四五六七八九萬東南西北中發白"

font = TTCollection(SOURCE).fonts[TC_INDEX]
font = instantiateVariableFont(font, {"wght": 700})

options = subset.Options()
options.layout_features = []
options.name_IDs = ["*"]
options.hinting = False
subsetter = subset.Subsetter(options)
subsetter.populate(text=CHARS)
subsetter.subset(font)

missing = [c for c in CHARS if ord(c) not in font.getBestCmap()]
if missing:
    sys.exit(f"Caractères absents de la police source : {''.join(missing)}")

for record in font["name"].names:
    if record.nameID in (1, 4, 16):
        record.string = "Zen Tiles"
    elif record.nameID == 6:
        record.string = "ZenTiles-Bold"

font.save("assets/fonts/ZenTiles-Bold.otf")
print("assets/fonts/ZenTiles-Bold.otf écrit")
