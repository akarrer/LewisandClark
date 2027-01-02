# Skirmishes

Rules `godot/scripts/rules/skirmish.gd`, staging `godot/scripts/world/skirmish_field.gd`, figures `godot/scripts/player/fighter.gd`, numbers `godot/data/skirmishes.json`. Decided in ADR-0019.

## Playing one

The rifle comes into the Leader's hands. Fire with the left mouse button or RT; it takes seven seconds to load, and he cannot load at a run. Moving spoils his aim and makes him harder to hit. C or B calls cease fire, which takes five seconds to be believed. Going 75 metres from the place falls back.

The sights open as he moves and a ring closes round them as he loads (`scripts/ui/fight_marks.gd`). When he is struck his sight jumps and reddens at the edges; the third time he is carried off. The named party is on the ground to either side of him: each man kneels to load, rises to fire, and goes down if he is hit. Whoever was speaking when it began goes to the rear.

It ends one of four ways, each a flag: `fight_drove_off`, `fight_ceased`, `fight_fell_back`, `fight_beaten`. `fight_blood` is set if any of theirs died.

When they break, they run for fourteen seconds and the HUD says to hold fire. The Corps does. The Leader may not, and that is the Deed `pursuit`.

## Putting one in a Scenario

1. Add it to `skirmishes.json`: the Nation, the place, how many, and when each side breaks.
2. Give a node `"wait": "skirmish:<id>"` and a `hint`. Its effects, lines and choices come after the fight.
3. Lead to it by a choice or a failed check, from a node that also offers a way out. Tests hold both.

A staged cast dressed as `messenger` is used where it stands; otherwise people are placed.

Watch one: `-- --autopilot --brisk --scenario=empty_awning --standing=oto_missouria:-40 "--choose=March,Give the order" --shots=<dir>`, with `--cease` to call it off.

## So far

- `oto_fire`, 3 August at Council Bluff, if the Oto stayed away and the Corps marches on their fire.
- `yankton_council`, 30 August, if the captains try to take hostages and it goes wrong.
- `teton_cable`, 25 or 28 September at Bad River, over the boat cable, or if the Teton have closed the river. The hardest: fifteen of them, and they stand longer.
- `sled_horses`, from 14 February 1805 at Fort Mandan, if the Corps goes after the stolen horses and fires. Fourteen of them in the edge of the timber. In history Lewis never came up with them.
- `lemhi_forks`, 16 August 1805, if the captain lays hands on Cameahwait and then gives the order. Invented, and the worst thing that can be done in the game: no horses follow, and the Corps goes over on foot.
- `clatsop_beach`, 17 March 1806, if the captains try to take a canoe with rifles in front of its owner. Invented; what they did was take one in the dark.
- `camas_ground`, 24 September 1805, if the captains search the lodges for a stolen knife and go on to rob them. Invented. Their warriors are away: it is old men and boys, and the game says so before the choice.

## Not yet

The swivel gun; the same rifle for hunting.
