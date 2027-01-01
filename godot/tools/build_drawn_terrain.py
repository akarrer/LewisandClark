"""Lay out a Region's ground by hand, before its survey is baked.

Writes the same four files build_heightmap.py does, from a drawn upland and a
drawn river course, so a Region's content can be built and walked while the real
elevation (USGS 3DEP) is still to be fetched. The river is carved by the very
same code. Each entry in LAYOUTS says what was drawn and from what.

Run:  python godot/tools/build_drawn_terrain.py spirit_mound
"""

from __future__ import annotations

import json
import sys

import numpy as np
from PIL import Image

import build_heightmap as bh

LAYOUTS = {
    # Fort Clatsop on the west bank of the Netul, with the ocean brought in from
    # seven miles to a walk: the river runs west along the north into the sea, a
    # long beach faces it, and a headland (Tillamook Head) closes the south.
    "fort_clatsop": {
        "seed": 1206,
        "river": [(-40, 190), (110, 180), (280, 200), (440, 232), (600, 215), (760, 240), (920, 222), (1080, 200)],
        "landing": (700.0, 320.0),
        "south": True,
        "islands": [(520.0, -6.0, 90.0, 15.0, 0.3)],
        "upland": 7.0,
        "rise_at": (600.0, 430.0),
        "hills": [(880.0, 640.0, 110.0, 130.0, 24.0), (700.0, 900.0, 150.0, 90.0, 30.0), (960.0, 930.0, 90.0, 90.0, 34.0),
                  (230.0, 960.0, 120.0, 75.0, 46.0), (430.0, 990.0, 110.0, 50.0, 34.0)],
        "far_bank": 12.0,
        "ocean": {"shore": 250.0, "wander": 24.0, "head": (845.0, 110.0, 190.0), "beach": 58.0},
        "provenance": "Drawn by hand from the journals of the winter of 1805 to 1806; to be replaced by USGS 3DEP.",
    },
    # Weippe Prairie, high and level and ringed with pines, with the Clearwater
    # brought up under it: three thousand feet down in fact, a slope here. The
    # creek that drains the camas ground runs down to the canoe camp.
    "weippe": {
        "seed": 2009,
        "river": [(-40, 760), (110, 790), (280, 770), (440, 800), (600, 775), (760, 810), (920, 790), (1080, 830)],
        "landing": (560.0, 705.0),
        "islands": [(330.0, -4.0, 80.0, 13.0, 0.3)],
        "upland": 17.0,
        "rise_at": (640.0, 480.0),
        "hills": [(90.0, 120.0, 110.0, 90.0, 30.0), (330.0, 30.0, 140.0, 60.0, 26.0), (640.0, 20.0, 150.0, 60.0, 34.0),
                  (930.0, 130.0, 110.0, 110.0, 32.0), (970.0, 420.0, 70.0, 100.0, 22.0), (50.0, 430.0, 60.0, 90.0, 18.0)],
        "far_bank": 38.0,
        "creek": [(700, 790), (690, 720), (715, 640), (690, 560), (660, 480), (690, 400), (650, 320), (610, 250)],
        "creek_half": 2.6,
        "provenance": "Drawn by hand from the journals of September and October 1805; to be replaced by USGS 3DEP.",
    },
    # The forks of the Jefferson (now under Clark Canyon reservoir) in a wide
    # level valley with hardly a tree, a small stream coming down from the west,
    # and the dividing ridge closed in from thirty miles to a walk.
    "camp_fortunate": {
        "seed": 1708,
        "river": [(-40, 640), (120, 610), (290, 640), (440, 690), (600, 672), (760, 715), (920, 700), (1080, 740)],
        "landing": (620.0, 590.0),
        "islands": [(520.0, 3.0, 70.0, 12.0, 0.4), (830.0, -5.0, 80.0, 14.0, -0.3)],
        "upland": 6.0,
        "rise_at": (430.0, 330.0),
        "hills": [(120.0, 130.0, 120.0, 90.0, 46.0), (300.0, 60.0, 110.0, 70.0, 40.0), (520.0, 40.0, 120.0, 60.0, 34.0),
                  (760.0, 70.0, 130.0, 70.0, 44.0), (950.0, 180.0, 90.0, 110.0, 36.0), (60.0, 330.0, 60.0, 80.0, 24.0)],
        "far_bank": 30.0,
        "creek": [(470, 660), (450, 590), (420, 520), (400, 450), (372, 380), (395, 310), (410, 240), (415, 170)],
        "creek_half": 3.2,
        "provenance": "Drawn by hand from the journals of August 1805; to be replaced by USGS 3DEP.",
    },
    # The Great Fall and the canyon below it, from the south bank, where the
    # portage went. The river runs east, comes over the fall at x = 250, and is
    # shut in by walls with one long ravine down to the boats. Eighteen miles of
    # portage are pressed into the plain between the ravine and the upper camp.
    "great_falls": {
        "seed": 1306,
        "river": [(-40, 285), (110, 300), (250, 318), (420, 340), (600, 326), (780, 345), (940, 325), (1080, 300)],
        "landing": (720.0, 430.0),
        "south": True,
        "islands": [(120.0, 2.0, 70.0, 13.0, 0.2)],
        "upland": 5.0,
        "rise_at": (420.0, 300.0),
        "hills": [(820.0, 860.0, 90.0, 60.0, 14.0), (600.0, 940.0, 110.0, 50.0, 11.0)],
        "far_bank": 3.0,
        "falls": {"x": 250.0, "drop": 23.0, "floor": 26.0, "wall": 26.0, "ramps": [(745.0, 46.0, 150.0)]},
        "provenance": "Drawn by hand from the journals of June and July 1805; to be replaced by USGS 3DEP.",
    },
    # Fort Mandan stood in the cottonwoods on the north bank. The lower Mandan
    # town was three miles up on the other side, on a bench over the river; here
    # it is a walk over the ice. Hills close the north.
    "fort_mandan": {
        "seed": 1805,
        "river": [(-40, 430), (110, 470), (250, 520), (400, 560), (560, 575), (720, 560), (880, 590), (1080, 650)],
        "landing": (640.0, 480.0),
        "islands": [(430.0, -4.0, 100.0, 17.0, 0.5)],
        "upland": 8.0,
        "rise_at": (350.0, 230.0),
        "hills": [(240.0, 120.0, 80.0, 50.0, 14.0), (520.0, 90.0, 90.0, 46.0, 18.0), (820.0, 130.0, 70.0, 60.0, 13.0)],
        "far_bank": 7.0,
        "provenance": "Drawn by hand from the 1814 edition's account of the fort and the towns; to be replaced by USGS 3DEP.",
    },
    # The mouth of the Bad (Teton) River, on the south-west shore across from
    # where Pierre is now. The Missouri runs east here, so this bank is south of
    # the water. The Bad comes in from the south between broken clay hills, and
    # the camp is just above its mouth, with the Teton's lodges further up.
    "bad_river": {
        "seed": 1804,
        "river": [(-40, 330), (120, 290), (290, 268), (460, 285), (620, 318), (780, 322), (930, 290), (1080, 262)],
        "landing": (600.0, 400.0),
        "south": True,  # his bank is the south one
        "islands": [(560.0, 4.0, 95.0, 17.0, 0.5), (860.0, -10.0, 90.0, 16.0, -0.5)],
        "upland": 9.0,
        "rise_at": (440.0, 320.0),  # as if seen from the north bank, and turned over
        "hills": [(250.0, 840.0, 70.0, 50.0, 15.0), (430.0, 905.0, 85.0, 46.0, 19.0), (600.0, 880.0, 48.0, 54.0, 12.0), (110.0, 700.0, 50.0, 60.0, 10.0)],
        "far_bank": 17.0,
        "creek": [(758, 335), (752, 400), (778, 470), (748, 545), (790, 620), (772, 705), (820, 790), (806, 880), (850, 1060)],
        "creek_half": 11.0,
        "provenance": "Drawn by hand from the journals of 24 to 28 September 1804; to be replaced by USGS 3DEP.",
    },
    # Spirit Mound stands alone on the prairie north of the Missouri, about
    # seventy feet over the plain, longer north to south and steep on the sides.
    # The real nine-mile walk to it is pressed into half a kilometre.
    "spirit_mound": {
        "seed": 1825,
        "river": [(-40, 690), (110, 745), (270, 800), (430, 800), (590, 775), (750, 800), (900, 860), (1080, 900)],
        "landing": (560.0, 715.0),
        "islands": [(300.0, 6.0, 90.0, 18.0, 0.45), (900.0, -8.0, 80.0, 14.0, -0.6)],
        "upland": 7.0,
        "rise_at": (600.0, 470.0),  # z where the bottom starts up, and where it is prairie
        "hills": [(540.0, 210.0, 46.0, 78.0, 21.0)],
        "far_bank": 20.0,  # the chalk bluffs standing over the south shore
        "provenance": "Drawn by hand from the captains' descriptions, 25 August 1804; to be replaced by USGS 3DEP.",
    },
}


def smooth(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def bumps(rng, cells):
    small = rng.normal(0.0, 1.0, (cells, cells)).astype(np.float32)
    return np.array(Image.fromarray(small).resize((bh.GRID, bh.GRID), Image.BICUBIC))


def main() -> int:
    name = sys.argv[1]
    lay = LAYOUTS[name]
    rng = np.random.default_rng(lay["seed"])
    cell = bh.GAME_SIZE / (bh.GRID - 1)
    gz, gx = np.mgrid[0:bh.GRID, 0:bh.GRID] * cell
    poly = bh.catmull_rom(lay["river"], 24)

    wander = 26.0 * bumps(rng, 7)
    low, high = lay["rise_at"]
    south_side = lay.get("south", False)
    if south_side:
        up = smooth((gz - (bh.GAME_SIZE - low) - wander) / (low - high))
    else:
        up = smooth((low + wander - gz) / (low - high))
    land = bh.FLOODPLAIN_Y + lay["upland"] * up + bumps(rng, 18) * (0.25 + 0.55 * up) + bumps(rng, 6) * 1.1 * up
    for x, z, rx, rz, tall in lay["hills"]:
        # Steep sides under a narrow level top, not a cone.
        q = np.hypot((gx - x) / rx, (gz - z) / rz) + 0.05 * bumps(rng, 24)
        land = land + tall * smooth((1.75 - q) / 1.35)
    bank = np.interp(gx[0], poly[:, 0], poly[:, 1])
    south = (bank[None, :] - gz) if south_side else (gz - bank[None, :])
    land = land + lay["far_bank"] * smooth((south - 62.0) / 55.0) * (1.0 + 0.12 * bumps(rng, 12))

    bh.ISLANDS = lay["islands"]
    game, flow, along = bh.carve_river(land, gx, gz, poly, np.random.default_rng(lay["seed"] * 2), lay["landing"])
    if "creek" in lay:
        # A side stream: shallow over mud, in a bed of its own, too deep to wade.
        run = bh.catmull_rom(lay["creek"], 24)
        off = np.min([np.hypot(gx - x, gz - z) for x, z in run], axis=0)
        half = lay["creek_half"] * (1.0 + 0.16 * bumps(rng, 20))
        bed = -1.7 + 1.35 * np.clip(off / half, 0.0, 1.0) ** 2
        side = -0.35 + (game + 0.35) * smooth((off - half) / 15.0)
        game = np.where(off < half, np.minimum(game, bed), np.minimum(game, side))
    lie = np.zeros_like(game)
    if "ocean" in lay:
        # Everything west of a shore line is sea. A flat wet beach, a low dune
        # behind it, and a headland where the land holds on.
        o = lay["ocean"]
        at, wide, out = o["head"]
        line = o["shore"] + o["wander"] * np.sin(gz / 118.0 + 0.7) + 5.0 * np.sin(gz / 31.0) - out * smooth((gz - at) / wide)
        rock = smooth((gz - at) / 70.0)
        off = gx - line
        bed = np.maximum(-0.35 + off * 0.021, -6.5) - 2.2 * smooth((-off - 70.0) / 90.0)
        sand = -0.35 + 0.95 * (np.clip(off, 0, None) / o["beach"]) ** 0.55
        dune = 2.4 * np.exp(-((off - o["beach"] - 30.0) / 17.0) ** 2) * (1.0 + 0.3 * bumps(rng, 26)) * (gz > 300)
        inland = smooth((off - o["beach"] * (1 - 0.86 * rock)) / 34.0)
        river_here = game < -0.35
        game = np.where(off < 0, np.minimum(game, bed), np.where(river_here, game, np.minimum(sand, game) * (1 - inland) + game * inland + dune * (1 - rock)))
    if "falls" in lay:
        # Above the fall the river runs on top of the plain; below it, in a canyon
        # cut down through the plain, with a ravine or two to get down by.
        f = lay["falls"]
        shore = bh.signed_shore_distance(game < -0.35, cell)
        wall = f["wall"] * (1.0 + 0.22 * bumps(rng, 30))
        for x, half, run in f["ramps"]:
            near = np.exp(-0.5 * ((gx - x - 0.18 * (gz - 400.0)) / half) ** 2) * (south < 0)
            wall = wall * (1 - near) + run * near
        edge = f["x"] + 7.0 * np.sin(gz * 0.055) + 3.0 * np.sin(gz * 0.19)   # the lip, not ruled straight
        above = smooth((edge - gx) / 5.0 + 0.5)
        lie = f["drop"] * np.maximum(above, smooth((shore - f["floor"]) / wall))
        game = game + lie
    water = game - lie < -0.35
    river = (bh.RIVER_HALF_WIDTH + bh.signed_shore_distance(water, cell)).astype(np.float32)
    for data, ext in ((game, "height"), (river, "river"), (flow, "flow")):
        data.astype("<f4").tofile(bh.OUT / f"{name}.{ext}")
    (bh.OUT / f"{name}.json").write_text(json.dumps({
        "source": lay["provenance"], "drawn": True, "grid": bh.GRID, "row0": "north", "game_size_m": bh.GAME_SIZE,
        "vertical_scale": bh.VERTICAL_SCALE, "floodplain_y": bh.FLOODPLAIN_Y,
        "river_half_width_m": bh.RIVER_HALF_WIDTH, "river_1804": lay["river"], **({"falls": {k: lay["falls"][k] for k in ("x", "drop")}} if "falls" in lay else {})}, indent=1), encoding="utf-8")
    shade = bh.hillshade(game.astype(np.float64) * (1.2 if "falls" in lay else 2.0), cell)
    rgb = np.repeat((0.3 + 0.6 * shade)[..., None], 3, axis=-1) * np.array([0.95, 0.92, 0.70])
    rgb[water] = [0.25, 0.35, 0.45]
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).resize((1024, 1024)).save(bh.OUT / f"{name}_preview.png")
    print(f"{name}: {game.min():.1f}..{game.max():.1f} m, river {along.max():.0f} m")
    return 0


if __name__ == "__main__":
    sys.exit(main())
