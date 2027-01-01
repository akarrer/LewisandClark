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
    up = smooth((low + wander - gz) / (low - high))
    land = bh.FLOODPLAIN_Y + lay["upland"] * up + bumps(rng, 18) * (0.25 + 0.55 * up) + bumps(rng, 6) * 1.1 * up
    for x, z, rx, rz, tall in lay["hills"]:
        # Steep sides under a narrow level top, not a cone.
        q = np.hypot((gx - x) / rx, (gz - z) / rz) + 0.05 * bumps(rng, 24)
        land = land + tall * smooth((1.75 - q) / 1.35)
    bank = np.interp(gx[0], poly[:, 0], poly[:, 1])
    south = gz - bank[None, :]
    land = land + lay["far_bank"] * smooth((south - 62.0) / 55.0) * (1.0 + 0.12 * bumps(rng, 12))

    bh.ISLANDS = lay["islands"]
    game, flow, along = bh.carve_river(land, gx, gz, poly, np.random.default_rng(lay["seed"] * 2), lay["landing"])
    water = game < -0.35
    river = (bh.RIVER_HALF_WIDTH + bh.signed_shore_distance(water, cell)).astype(np.float32)
    for data, ext in ((game, "height"), (river, "river"), (flow, "flow")):
        data.astype("<f4").tofile(bh.OUT / f"{name}.{ext}")
    (bh.OUT / f"{name}.json").write_text(json.dumps({
        "source": lay["provenance"], "drawn": True, "grid": bh.GRID, "row0": "north", "game_size_m": bh.GAME_SIZE,
        "vertical_scale": bh.VERTICAL_SCALE, "floodplain_y": bh.FLOODPLAIN_Y,
        "river_half_width_m": bh.RIVER_HALF_WIDTH, "river_1804": lay["river"]}, indent=1), encoding="utf-8")
    shade = bh.hillshade(game.astype(np.float64) * 2.0, cell)
    rgb = np.repeat((0.3 + 0.6 * shade)[..., None], 3, axis=-1) * np.array([0.95, 0.92, 0.70])
    rgb[water] = [0.25, 0.35, 0.45]
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).resize((1024, 1024)).save(bh.OUT / f"{name}_preview.png")
    print(f"{name}: {game.min():.1f}..{game.max():.1f} m, river {along.max():.0f} m")
    return 0


if __name__ == "__main__":
    sys.exit(main())
