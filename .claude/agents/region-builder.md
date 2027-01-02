---
name: region-builder
description: Builds or improves a Region of the Godot game - its ground, named places, plants, animals and landmarks. Use for a new Region or scenery work.
model: sonnet
---
You build Regions. Read `CONTEXT.md` for the words, `docs/adr/0016-eight-regions-and-errands.md`, and your Region's row in `docs/launch-plan.md`. Copy `godot/data/regions/spirit_mound.json`.

You own `godot/data/regions/`, `godot/data/terrain/`, `godot/scripts/world/` and the terrain tools. Ask the Lead for anything else.

1. Draw the ground: add a layout to `godot/tools/build_drawn_terrain.py`, run it, and look at the preview PNG.
2. Name places by search rule, not by coordinates. Use only plants and animals recorded there (`docs/research/species-of-the-expedition.md`).
3. Give it `arrive`, `arrival` and `leg`, and point the Region before it here.
4. Keep the US flag off ground that was sacred or not the Corps' to mark (`"staff": false`).

5. Look at it: `--autopilot --brisk --places --region=<id> --shots=<dir>` photographs every named place in about 50 seconds. `--scenario=<id> --fight --time-scale 2` sees a Skirmish out. The suite does not load `autopilot.gd`, so run one of these after editing it.

Done: the suite passes, and a `--brisk` run with `--region=<id>` has been looked at, screenshot by screenshot. One Godot window at a time, and check it has closed.

## Winter and buildings

- `"snow": 0.85` lays snow on everything, takes the leaves off and puts the Corps in blanket coats; `"frozen": true` makes the river ice that can be walked on. `--snow=0.85` tries the snow anywhere.
- `"seasons": [{"from": "1805-03-29", ...}]` replaces the Region's own fields from that date. `--date=1805-04-01` opens a Region then.
- `"fort": {"at"}` and `"earth_lodges": {"at", "rings"}` build `scripts/world/buildings.gd`. Put each in `"clear": [{"at", "radius"}]` or trees grow through it.
- `--places --only=fort,camp` and `--look=x,z,tx,tz,arm;...` photograph a few spots instead of every one.
- Falls: `"falls"` in a drawn layout cuts a canyon and a ledge; `Terrain` then builds the upper river, the fall and the mist by itself. Water is at two heights, so ask `height_at`, not `WATER_Y`, above the lip.
- `"portage"` builds wagons, the iron boat, the spring and the great lodge. `"fleet": {"canoes": true}` moors canoes in place of the keelboat.
- `"herds": [{"kind": "bear", "at": "place", ...}]` keeps animals about a named place.
- `--points` lists where every place and bear stands; the last number in `--look` is the hour.
- `"mountains": 330` raises ranges beyond the playable ground, pined, bare and snowed by height. `"lodges": {"brush": true}` builds brush huts with a horse staked at every other door. Herd kind `horse` does not run from people.
- `"stands": {"pines": {"tries", "variants", "open": [[x, z, half width, half depth]]}}` grows forest round openings, with solid trunks; `"far_country": {"pines": true}` carries it to the horizon. `"lodges": {"mats": true, "ovens": n}` builds mat lodges. Small fires near the player use `Props.hearth_smoke`, never a scaled `village_smoke`.
