"""Lay out a Region's ground by hand, before its survey is baked.

Writes the same four files build_heightmap.py does, from a drawn upland and a
drawn river course, so a Region's content can be built and walked while the real
elevation (USGS 3DEP) is still to be fetched. The river is carved by the very
same code. Each entry in LAYOUTS says what was drawn and from what.

A layout with a "survey" has its land from USGS 3DEP instead (public domain), and
only the river, the beaches and the ways up are drawn. The 1 arc-second tiles go
in assets/third_party/elevation, from
https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1/TIFF/current/<tile>/

Run:  python godot/tools/build_drawn_terrain.py spirit_mound
"""

from __future__ import annotations

import json
import sys

import numpy as np
from PIL import Image

import build_heightmap as bh

LAYOUTS = {
    # Fort Clatsop on the west bank of the Netul, which runs north to the bay and
    # so round to the sea. The wooded hills and the old dune ridges between the fort
    # and the beach are the real ones; a headland (Tillamook Head, really twenty
    # miles south) is drawn to close the beach.
    "fort_clatsop": {
        "seed": 1206,
        "river": [(1060, 1070), (1050, 850), (968, 654), (902, 515), (925, 335), (945, 210), (890, 112), (760, 70), (560, 62), (300, 70), (110, 70), (-40, 70)],
        "landing": (850.0, 340.0),
        "south": True,
        "islands": [(1420.0, -6.0, 90.0, 15.0, 0.3)],
        "upland": 0.0,
        "rise_at": (600.0, 430.0),
        "hills": [(230.0, 960.0, 120.0, 75.0, 46.0), (430.0, 990.0, 110.0, 50.0, 34.0)],
        "far_bank": 0.0,
        "ocean": {"shore": 250.0, "wander": 24.0, "head": (845.0, 110.0, 190.0), "beach": 58.0},
        "survey": {"tiles": ["USGS_1_n47w124.tif"], "lat": 46.1590, "lon": -123.9756, "at": (0.0, 0.0),
                   "metres": 8620.0, "water": 3.0, "scale": 0.23, "floor": 26.0, "wall": 45.0, "terrace": 1.6,
                   "benches": [(818.0, 332.0, 38.0)],
                   # Clark's road from the fort to the sea.
                   "roads": [[(790, 325), (720, 338), (655, 330), (600, 345), (545, 385), (490, 440), (420, 520)]]},
        "provenance": "USGS 3DEP 1 arc-second: USGS_1_n47w124 (public domain). The river, the beach and the headland are drawn from the journals of the winter of 1805 to 1806.",
    },
    # Two pieces of country thirty kilometres apart, laid one above the other:
    # the Clearwater's canyon at Canoe Camp, with the camp on its south bank, and
    # up behind it Weippe Prairie, high and level and ringed with pines. The
    # Clearwater runs west.
    "weippe": {
        "seed": 2009,
        "river": [(1080, 262), (1000, 262), (853, 226), (740, 190), (640, 160), (512, 212), (284, 268), (120, 276), (-40, 276)],
        "landing": (512.0, 288.0),
        "south": True,
        "islands": [(330.0, -4.0, 80.0, 13.0, 0.3)],
        "upland": 0.0,
        "rise_at": (640.0, 480.0),
        "hills": [],
        "far_bank": 0.0,
        "creek": [(905, 245), (892, 320), (912, 385), (900, 430)],
        "creek_half": 2.6,
        "survey": {"tiles": ["USGS_1_n47w117.tif"], "lat": 46.5144, "lon": -116.3953, "at": (0.0, 0.0),
                   "metres": 6000.0, "scale": 0.10, "floor": 16.0, "wall": 40.0, "terrace": 2.0,
                   "benches": [(505.0, 295.0, 42.0)],
                   "ways": [[(505, 300), (520, 360), (555, 420), (560, 480), (540, 560), (500, 620)]],
                   "above": {"tiles": ["USGS_1_n47w116.tif"], "lat": 46.3593, "lon": -115.9187, "at": (512.0, 760.0),
                             "metres": 9000.0, "scale": 0.3, "floor": 922.0, "level": 32.0, "from": (350.0, 560.0)}},
        "provenance": "USGS 3DEP 1 arc-second: USGS_1_n47w117 (Canoe Camp) and USGS_1_n47w116 (Weippe Prairie) (public domain), thirty kilometres apart and joined here. The river is drawn in its real valley.",
    },
    # The forks of the Jefferson (now under Clark Canyon reservoir) in a wide
    # level valley with hardly a tree, a small stream coming down from the west,
    # and the dividing ridge closed in from thirty miles to a walk.
    "camp_fortunate": {
        "seed": 1708,
        "river": [(620, 1070), (606, 900), (598, 780), (580, 640), (566, 520), (612, 400), (700, 285), (695, 160), (685, 60), (740, -40)],
        "landing": (515.0, 660.0),
        "islands": [(500.0, 3.0, 70.0, 12.0, 0.4)],
        "upland": 0.0,
        "rise_at": (430.0, 330.0),
        "hills": [],
        "far_bank": 0.0,
        "creek": [(600, 800), (490, 800), (370, 776), (255, 780), (150, 748), (60, 712)],
        "creek_half": 3.2,
        "survey": {"tiles": ["USGS_1_n45w113.tif", "USGS_1_n46w113.tif"], "lat": 45.0356, "lon": -112.9176, "at": (0.0, 0.0),
                   "metres": 9000.0, "scale": 0.17, "floor": 10.0, "wall": 40.0, "terrace": 2.6},
        "provenance": "USGS 3DEP 1 arc-second: USGS_1_n45w113, USGS_1_n46w113 (public domain). The forks are under Clark Canyon reservoir now; the valley floor and the two rivers are drawn from the journals of August 1805.",
    },
    # The Great Fall and the canyon below it, from the south bank, where the
    # portage went. The river runs east, comes over the fall at x = 250, and is
    # shut in by walls with one long ravine down to the boats. Eighteen miles of
    # portage are pressed into the plain between the ravine and the upper camp.
    "great_falls": {
        "seed": 1306,
        "river": [(-40, 560), (40, 500), (110, 425), (180, 352), (258, 320), (370, 358), (490, 398), (610, 364),
                  (700, 358), (752, 310), (772, 240), (812, 180), (885, 152), (970, 152), (1080, 140)],
        "landing": (690.0, 425.0),
        "south": True,
        "islands": [(120.0, 2.0, 70.0, 13.0, 0.2)],
        "upland": 0.0,
        "rise_at": (420.0, 300.0),
        "hills": [],
        "far_bank": 0.0,
        "falls": {"x": 250.0, "drop": 23.0},
        # The canyon is the real one, five and a half kilometres of it, laid so that
        # the Great Fall comes where the game's does. Ryan Dam stands on the lip today
        # and holds a pool above it; the river is drawn as it was.
        "survey": {"tiles": ["USGS_1_n48w112.tif"], "lat": 47.5692, "lon": -111.1232, "at": (250.0, 318.0),
                   "metres": 5500.0, "water": 875.0, "scale": 0.33, "floor": 16.0, "wall": 30.0,
                   "level_west": (145.0, 235.0, 0.12),
                   # A survey every thirty metres has no beach in it and no wagon way.
                   "benches": [(668.0, 440.0, 44.0), (182.0, 482.0, 52.0)],
                   "ways": [[(662, 446), (640, 486), (606, 512), (575, 562), (535, 612), (512, 640), (455, 660)]]},
        "provenance": "USGS 3DEP 1 arc-second: USGS_1_n48w112 (public domain). The river's course follows the survey; its bed, the fall's height and the level ground above it are drawn from the journals of June and July 1805.",
    },
    # Fort Mandan stood in the cottonwoods on the north bank. The lower Mandan
    # town was three miles up on the other side, on a bench over the river; here
    # it is a walk over the ice. Hills close the north.
    "fort_mandan": {
        "seed": 1805,
        "river": [(-40, 720), (120, 655), (280, 585), (430, 525), (570, 497), (720, 500), (880, 525), (1080, 610)],
        "landing": (620.0, 420.0),
        "islands": [(430.0, -4.0, 100.0, 17.0, 0.5)],
        "upland": 0.0,
        "rise_at": (350.0, 230.0),
        "hills": [],
        "far_bank": 0.0,
        "survey": {"tiles": ["USGS_1_n48w102.tif"], "lat": 47.3257, "lon": -101.1589, "at": (0.0, 0.0),
                   "metres": 8000.0, "scale": 0.38, "floor": 14.0, "wall": 40.0, "terrace": 3.6,
                   "benches": [(595.0, 395.0, 45.0)]},
        "provenance": "USGS 3DEP 1 arc-second: USGS_1_n48w102 (public domain). The Missouri has moved across its bottom since; it is drawn far enough from the north bluffs to leave the fort its timber.",
    },
    # The mouth of the Bad (Teton) River, on the south-west shore across from
    # where Pierre is now. The Missouri runs east here, so this bank is south of
    # the water. The Bad comes in from the south between broken clay hills, and
    # the camp is just above its mouth, with the Teton's lodges further up.
    "bad_river": {
        "seed": 1804,
        "river": [(425, -40), (445, 60), (490, 220), (565, 400), (650, 520), (780, 620), (920, 690), (1080, 735)],
        "landing": (482.0, 440.0),
        "south": True,
        "islands": [(330.0, 4.0, 95.0, 17.0, 0.5), (860.0, -10.0, 90.0, 16.0, -0.5)],
        "upland": 0.0,
        "rise_at": (440.0, 320.0),
        "hills": [],
        "far_bank": 0.0,
        "creek": [(640, 560), (560, 592), (470, 610), (392, 655), (410, 740), (430, 820), (375, 880), (325, 955), (390, 1070)],
        "creek_half": 11.0,
        "survey": {"tiles": ["USGS_1_n45w101.tif"], "lat": 44.3941, "lon": -100.4227, "at": (0.0, 0.0),
                   "metres": 8000.0, "scale": 0.27, "floor": 14.0, "wall": 40.0, "terrace": 2.6,
                   "benches": [(470.0, 445.0, 40.0)]},
        "provenance": "USGS 3DEP 1 arc-second: USGS_1_n45w101 (public domain). Both rivers are drawn: the Missouri is a reservoir below here now, and the Bad's mouth has moved.",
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
        "hills": [],
        "far_bank": 20.0,  # the chalk bluffs standing over the south shore
        # The mound and three kilometres of its prairie are real; the river, which is
        # out of sight to the south, is drawn up to it, bottom, bluffs and all.
        "survey": {"tiles": ["USGS_1_n43w097.tif"], "lat": 42.8743, "lon": -96.9590, "at": (540.0, 210.0),
                   "metres": 3000.0, "water": 365.0, "scale": 0.7, "floor": 16.0, "wall": 40.0, "north_of": (440.0, 600.0)},
        "provenance": "USGS 3DEP 1 arc-second: USGS_1_n43w097 (public domain) for Spirit Mound and its prairie. The Missouri and its bluffs are drawn from the captains' descriptions, 25 to 31 August 1804.",
    },
}


def smooth(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def bumps(rng, cells):
    small = rng.normal(0.0, 1.0, (cells, cells)).astype(np.float32)
    return np.array(Image.fromarray(small).resize((bh.GRID, bh.GRID), Image.BICUBIC))


def surveyed(sv):
    """Real heights in metres above sea level on the game's grid."""
    gz, gx = np.mgrid[0:bh.GRID, 0:bh.GRID] * (bh.GAME_SIZE / (bh.GRID - 1))
    per = sv["metres"] / bh.GAME_SIZE
    lon = sv["lon"] + (gx - sv["at"][0]) * per / (111320.0 * np.cos(np.radians(sv["lat"])))
    lat = sv["lat"] - (gz - sv["at"][1]) * per / 111200.0
    out = np.full(gx.shape, np.nan)
    for tile in sv["tiles"]:
        im, west, north, dx, dy = bh.read_tile(tile)
        fx, fy = (lon - west) / dx, (north - lat) / dy
        here = (fx >= 0) & (fy >= 0) & (fx < im.size[0] - 1) & (fy < im.size[1] - 1) & np.isnan(out)
        if not here.any():
            continue
        fx, fy = fx[here], fy[here]
        c0, r0 = int(fx.min()), int(fy.min())
        block = np.array(im.crop((c0, r0, int(fx.max()) + 2, int(fy.max()) + 2)), dtype=np.float64)
        fx, fy = fx - c0, fy - r0
        x0, y0 = fx.astype(int), fy.astype(int)
        tx, ty = fx - x0, fy - y0
        out[here] = ((block[y0, x0] * (1 - tx) + block[y0, x0 + 1] * tx) * (1 - ty)
                     + (block[y0 + 1, x0] * (1 - tx) + block[y0 + 1, x0 + 1] * tx) * ty)
    assert not np.isnan(out).any(), "the tiles do not cover the map"
    return out


def over_water(sv, courses, gx, gz, cell):
    """The survey as height over the water nearest by, so a valley's fall along
    its length does not tilt the game's level rivers."""
    real = surveyed(sv)
    if "water" in sv:
        rise = np.maximum(real - sv["water"], 0.0) * sv["scale"]
        if "north_of" in sv:
            rise = rise * (1 - smooth((gz - sv["north_of"][0]) / (sv["north_of"][1] - sv["north_of"][0])))
        return rise
    pts = []
    for course in courses:
        for x, z in bh.catmull_rom(course, 4):
            near = np.hypot(gx - x, gz - z) < 40.0
            if near.any():
                pts.append((x, z, np.percentile(real[near], 20)))
    level, weight = np.zeros_like(real), np.zeros_like(real)
    for x, z, y in pts:
        w = 1.0 / (np.hypot(gx - x, gz - z) + 30.0) ** 3
        level, weight = level + w * y, weight + w
    rise = real - level / weight
    # Roads, levees and a reservoir's edge are not worth keeping.
    rise = np.maximum(rise - sv.get("ignore", 3.0), 0.0) * sv["scale"]
    if "above" in sv:
        # A second piece of country, standing over the first: a day's ride closed up.
        up = sv["above"]
        high = up["level"] + np.maximum(surveyed(up) - up["floor"], 0.0) * up["scale"]
        gone = smooth((gz - up["from"][0]) / (up["from"][1] - up["from"][0]))
        rise = rise * (1 - gone) + high * gone
    return rise


def graded(sv, rise, shore, gx, gz):
    """What a survey every thirty metres has not got: a shelf to stand on by the
    water, somewhere to land, and the ways up."""
    rise = rise * smooth((shore - sv["floor"]) / sv["wall"])
    rise = rise + sv.get("terrace", 0.0) * smooth((shore - 62.0) / 70.0)
    for x, z, r in sv.get("benches", []):
        level = sv.get("terrace", 0.0) * smooth((shore - 62.0) / 70.0)
        rise = level + (rise - level) * smooth((np.hypot(gx - x, gz - z) - r) / 30.0)
    for way, over in [(w, False) for w in sv.get("ways", [])] + [(w, True) for w in sv.get("roads", [])]:
        # Up the floor of the real ravine, its steps worn smooth, never going down
        # again; or a road cut over the hills, which does.
        run = bh.catmull_rom(way, 24)
        gone = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(run, axis=0).T))])
        far = np.hypot(gx[..., None] - run[:, 0], gz[..., None] - run[:, 1])
        near = far.argmin(axis=-1)
        floor = np.array([rise[np.hypot(gx - x, gz - z) < 15.0].min() for x, z in run])
        grade = floor if over else np.maximum.accumulate(floor)
        even = np.linspace(0.0, gone[-1], 120)
        worn = np.pad(np.interp(even, gone, grade), 14, mode="edge")
        grade = np.interp(gone, even, np.convolve(worn, np.ones(29) / 29, mode="valid"))
        ease = smooth((far.min(axis=-1) - 5.0) / 17.0)
        rise = grade[near] * (1 - ease) + rise * ease
    return rise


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

    if "survey" in lay and not lay["upland"]:
        land = np.maximum(land, bh.FLOODPLAIN_Y - 0.2)   # the survey has the hollows; none of ours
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
        edge = f["x"] + 7.0 * np.sin(gz * 0.055) + 3.0 * np.sin(gz * 0.19)   # the lip, not ruled straight
        above = smooth((edge - gx) / 5.0 + 0.5)
        sv = lay["survey"]
        rise = over_water(sv, [lay["river"]], gx, gz, cell)
        # Up by the White Bear Islands the river runs level with the plain.
        x0, x1, keep = sv["level_west"]
        level = (1 - smooth((gx - x0) / (x1 - x0))) * (1 - smooth((shore - 60.0) / 240.0))
        over = (rise - f["drop"]) * (1 - (1 - keep) * level)
        rise = np.where(rise > f["drop"], f["drop"] + over, rise)
        rise = graded(sv, rise, shore, gx, gz)
        lie = np.maximum(rise, f["drop"] * above)
        game = game + lie
    elif "survey" in lay:
        sv = lay["survey"]
        shore = bh.signed_shore_distance(game < -0.35, cell)
        rise = over_water(sv, [lay["river"]] + ([lay["creek"]] if "creek" in lay else []), gx, gz, cell)
        lie = graded(sv, rise, shore, gx, gz)
        game = game + lie
    water = game - lie < -0.35
    river = (bh.RIVER_HALF_WIDTH + bh.signed_shore_distance(water, cell)).astype(np.float32)
    for data, ext in ((game, "height"), (river, "river"), (flow, "flow")):
        data.astype("<f4").tofile(bh.OUT / f"{name}.{ext}")
    (bh.OUT / f"{name}.json").write_text(json.dumps({
        "source": lay["provenance"], "drawn": "survey" not in lay, "grid": bh.GRID, "row0": "north", "game_size_m": bh.GAME_SIZE,
        "vertical_scale": lay["survey"]["scale"] if "survey" in lay else bh.VERTICAL_SCALE, "floodplain_y": bh.FLOODPLAIN_Y,
        "river_half_width_m": bh.RIVER_HALF_WIDTH, "river_1804": lay["river"], **({"falls": {k: lay["falls"][k] for k in ("x", "drop")}} if "falls" in lay else {})}, indent=1), encoding="utf-8")
    shade = bh.hillshade(game.astype(np.float64) * (1.2 if "falls" in lay else 2.0), cell)
    rgb = np.repeat((0.3 + 0.6 * shade)[..., None], 3, axis=-1) * np.array([0.95, 0.92, 0.70])
    rgb[water] = [0.25, 0.35, 0.45]
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).resize((1024, 1024)).save(bh.OUT / f"{name}_preview.png")
    print(f"{name}: {game.min():.1f}..{game.max():.1f} m, river {along.max():.0f} m")
    return 0


if __name__ == "__main__":
    sys.exit(main())
