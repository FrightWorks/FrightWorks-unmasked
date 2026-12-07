"""Builds the per-controller button prompt icons (Play/button_icons, beside the game).

The game's prompts ("A Select", "B Back") are GameCube button pictures packed into its font sheets, between the
letters. The game redraws them at run time (aurora texture_replacement.cpp, "original" atlases): each sheet as it
loads, enlarged 4x, with every GameCube button's own pixels cleared and the icon of the pad button it is mapped to drawn
in its box, so the prompts follow the controller and the player's button mapping (hle/input/pad.cpp). Nothing of the
game's is shipped: only these files.
    button_icons/layout.txt                 per font sheet: its file name, the enlarged size and "original", then a
                                            pixel inside each GameCube button (font sheet coordinates): A, B, X, Y,
                                            and where the sheet has them the R trigger (a pixel in each of its two
                                            halves, left first) and the D-pad (D)
    button_icons/<family>/<button>.png      one icon per pad button, named like the [controller] mapping
                                            (south, east, west, north, right_trigger, dpad), for xbox, playstation
                                            and nintendo; also the shoulders and the horizontal D-pad, which only the
                                            F10 menu's prompts show (settings_overlay.cpp, not in the atlases)
    button_icons/keyboard/<key>.png         the keys the F10 menu's prompts show
Icons come from Kenney's Input Prompts (CC0, tools/button-art: only the ones used). GameCube buttons map by position:
A south, B east, X west, Y north; R is the right trigger (RT, R2, ZR).

    python tools/make-button-icons.py [--out Play/button_icons]
Needs ImageMagick (magick) to render the SVGs.

The buttons' seed pixels: SHEETS. To measure a sheet, dump it ([video] texture_dumps = true, UserData/Cache/
texture_dumps) and pick a pixel inside each button that is opaque and not white (the game clears what is connected to
it; the log names a seed that misses).
"""
import argparse
import os
import shutil
import subprocess
import tempfile

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "tools", "button-art")
MAGICK = "convert" if os.name != "nt" and not shutil.which("magick") and shutil.which("convert") else "magick"
SCALE = 4
# Font sheets with GameCube buttons: name, size, and a pixel inside each button. The game packs one sheet per language
# (the glyphs it needs, buttons in between), so each language has its own layout and name. Its R trigger is one glyph
# cut into two halves in two cells (R: a pixel in the left half, then the right); D is the D-pad. The plain triangles
# next to them are the menus' arrows, not buttons.
SHEETS = [
    # English, measured from a dump (2026-12-07): the title, the menus, the game and its pause menu all use it.
    ("tex1_512x128_38d312692a9dc6e3_6.png", (512, 128), {"A": (214, 57), "B": (471, 64), "X": (498, 62), "Y": (418, 65),
                                                          "R": ((53, 54), (270, 52)), "D": (380, 48)}),
    # French (Language > Français), measured from a dump (2026-12-07).
    ("tex1_512x128_fc14bedfd8841a46_6.png", (512, 128), {"A": (256, 47), "B": (223, 52), "X": (416, 48), "Y": (181, 54),
                                                          "R": ((40, 48), (308, 48)), "D": (444, 45)}),
    # JosiahG's (tools/make-button-icons.py before 2026-12-07, which checked these seeds against his dump). Not seen
    # with the USA disc in English or French; kept in case another disc or setting packs it.
    ("tex1_512x128_1eb582c7b05a3277_6.png", (512, 128), {"A": (32, 57), "B": (105, 62), "X": (325, 58), "Y": (395, 65)}),
]
ICON = 32 * SCALE  # the biggest button (A) enlarged; the game scales the icons to each button's box
# Pad buttons by position (SDL / controller_button_names.h names) -> art.
FAMILIES = {
    "xbox": {"south": "xbox_button_color_a", "east": "xbox_button_color_b", "west": "xbox_button_color_x",
             "north": "xbox_button_color_y"},
    "playstation": {"south": "playstation_button_color_cross", "east": "playstation_button_color_circle",
                    "west": "playstation_button_color_square", "north": "playstation_button_color_triangle"},
    "nintendo": {"south": "switch_button_b", "east": "switch_button_a", "west": "switch_button_y", "north": "switch_button_x"},
}
# The other buttons (white art, drawn with a dark symbol like Nintendo's buttons): the font sheets' R trigger and D-pad,
# and the shoulders and horizontal D-pad, which only the F10 menu's prompts show.
EXTRAS = {
    "xbox": {"left_shoulder": "xbox_lb", "right_shoulder": "xbox_rb", "dpad_horizontal": "xbox_dpad_horizontal",
             "right_trigger": "xbox_rt", "dpad": "xbox_dpad"},
    "playstation": {"left_shoulder": "playstation_trigger_l1", "right_shoulder": "playstation_trigger_r1",
                    "dpad_horizontal": "playstation_dpad_horizontal", "right_trigger": "playstation_trigger_r2",
                    "dpad": "playstation_dpad"},
    "nintendo": {"left_shoulder": "switch_button_l", "right_shoulder": "switch_button_r",
                 "dpad_horizontal": "switch_dpad_horizontal", "right_trigger": "switch_button_zr", "dpad": "switch_dpad"},
}
# Keys the F10 menu's prompts show (white keycaps, dark lettering).
KEYBOARD = ["q", "e", "enter", "escape", "arrows_horizontal", "arrows_vertical"]


def render_svg(svg, size, tmp, dark_symbol):
    png = os.path.join(tmp, os.path.basename(svg) + f".{size}.png")
    subprocess.run([MAGICK, "-background", "none", "-density", "600", svg, "-resize", f"{size}x{size}", png], check=True)
    icon = Image.open(png).convert("RGBA")
    # The symbol is cut out of the button: fill what the outside can't reach (white, dark on Nintendo's white buttons).
    outside = Image.new("L", (icon.width + 2, icon.height + 2), 0)
    outside.paste(icon.getchannel("A").point(lambda v: 255 if v > 32 else 0), (1, 1))
    ImageDraw.floodfill(outside, (0, 0), 128)
    holes = outside.crop((1, 1, icon.width + 1, icon.height + 1)).point(lambda v: 255 if v == 0 else 0)
    fill = Image.new("RGBA", icon.size, (40, 40, 40, 255) if dark_symbol else (255, 255, 255, 255))
    return Image.alpha_composite(Image.composite(fill, Image.new("RGBA", icon.size), holes), icon)


def save(icon, path):
    # Square: the game centres the icon in each button's box at the box's shorter side.
    square = Image.new("RGBA", (ICON, ICON))
    square.alpha_composite(icon, ((ICON - icon.width) // 2, (ICON - icon.height) // 2))
    square.save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "Play", "button_icons"))
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    # The old format (one enlarged copy of the font sheet per family) is replaced whole.
    for family in FAMILIES:
        for name, _, _ in SHEETS:
            stale = os.path.join(a.out, family, name)
            if os.path.exists(stale):
                os.remove(stale)
    lines = []
    for name, (w, h), seeds in SHEETS:
        lines.append(f"atlas {name} {w * SCALE} {h * SCALE} original")
        lines.append(f"icon {ICON}")
        for button, seed in seeds.items():
            points = seed if isinstance(seed[0], tuple) else (seed,)  # R: both halves
            lines.append(" ".join([button, *(f"{x} {y}" for x, y in points)]))
    with tempfile.TemporaryDirectory() as tmp:
        for family, buttons in FAMILIES.items():
            os.makedirs(os.path.join(a.out, family), exist_ok=True)
            for button, art in buttons.items():
                save(render_svg(os.path.join(ART, family, art + ".svg"), ICON, tmp, family == "nintendo"),
                     os.path.join(a.out, family, button + ".png"))
            for button, art in EXTRAS[family].items():
                save(render_svg(os.path.join(ART, family, art + ".svg"), ICON, tmp, True),
                     os.path.join(a.out, family, button + ".png"))
            print("wrote", os.path.join(a.out, family), ", ".join([*buttons, *EXTRAS[family]]))
        os.makedirs(os.path.join(a.out, "keyboard"), exist_ok=True)
        for key in KEYBOARD:
            save(render_svg(os.path.join(ART, "keyboard", f"keyboard_{key}.svg"), ICON, tmp, True),
                 os.path.join(a.out, "keyboard", key + ".png"))
        print("wrote", os.path.join(a.out, "keyboard"), ", ".join(KEYBOARD))
    # Last: packaging takes layout.txt as "the icons are complete", so a run that failed above must not leave one.
    with open(os.path.join(a.out, "layout.txt"), "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", os.path.join(a.out, "layout.txt"))


if __name__ == "__main__":
    main()
