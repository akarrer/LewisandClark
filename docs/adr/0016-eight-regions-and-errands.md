# Eight Regions, each with at least five Errands

The game is eight Regions across the five Acts: Council Bluff, Spirit Mound, Bad River (Act I); Fort Mandan (Act II); the Great Falls (Act III); Camp Fortunate and Weippe Prairie (Act IV); Fort Clatsop (Act V). Eight is the fewest that gives each Act a place to stand in and each of the seven Nations in `nations.json` a meeting. More would cost polish; fewer would skip a Winter Quarters or the Shoshone horses, without which the crossing makes no sense.

Each Region carries at least five **Errands**: optional Scenarios taken up at a place, which never start by themselves and never hold up the day's own. They run on the Scenario engine, so an Errand costs a JSON file and no code.

## Consequences

- `tests/test_errands.gd` fails a Region that has a way out and fewer than five Errands.
- A Region's ground may be drawn first (`tools/build_drawn_terrain.py`) and baked from USGS data afterwards, so content never waits on a survey. Places are search rules, so they move with the ground. All eight were surveyed by 1 January 2027: a layout's `"survey"` gives the land, and the rivers, beaches, roads and any place brought in from a distance are still drawn. Weippe joins two surveys; Spirit Mound's river bottom and Fort Clatsop's headland are drawn.
- Scenarios after Council Bluff are dated by the day since the Corps came into the Region (`day`, `from_day`), so a late expedition still meets its history.
- If time runs short Regions are cut from the upstream end, at an Act boundary, never by thinning all eight. See `docs/launch-plan.md`.
