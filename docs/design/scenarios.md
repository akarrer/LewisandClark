# Scenarios, staged in the world

A Scenario is a branching, choice-driven story moment (CONTEXT.md), authored as a JSON node graph (ADR-0005) in `godot/data/scenarios/<id>.json` and staged in the world rather than in a panel: the people involved walk in and stand where it happened, lines play as subtitles, and choices come up low on the screen while the world keeps running.

## The pieces

- `scripts/rules/scenario.gd` — the logic only: whether a Scenario is due, which choices stand open, a Skill Check's odds and the reasons for them, and what each outcome does to the Corps, the Stores and the Expedition.
- `scripts/world/scenario_stage.gd` — the cast walking in from one named place to another, and cues (guns fired, a salute returned).
- `scripts/ui/scenario_prompt.gd` — subtitles and the choice list, with odds shown as a percentage and each reason beside it.
- `main.gd` — starts whatever is due, holds a node that waits on the world (`"wait": "arrival"`: the cast is in and the Leader has walked out to them), and slows the Day Clock to a tenth while a Scenario plays out around the Leader, so a few minutes of talk are half an hour of evening, not five hours.

## A Scenario file

- `when`: `region`, `date`, `after_hour`, and optionally `requires` (conditions on the Corps, such as Floyd still being sick). Plays once (`state.flags["scenario:<id>"]`). A Scenario still waiting when its day is over lapses, so an evening nobody came down to never blocks the next day.
- `cast` and `stage` (`from`, `to` as the Region's named places). A test holds that the cast can walk in and the Leader walk out without going round a bluff.
- `nodes`: each has `lines`, `effects` on entry, `choices`, and optionally `end`, or a `wait` with a `hint` toast: `arrival` (the cast is in and the Leader has walked out to them), `hour:<h>`, or `at:<place>`. Only an arrival slows the clock; the day goes on as usual while a Scenario waits on the evening, and Trail Moments keep playing.
- A choice has `label`, `note`, `when` (it is hidden unless met), `cost` (it is shown closed, with why, unless the Stores can pay), `effects`, `reply` lines (plus `reply_pass` / `reply_fail`, so what is said after follows the roll), and either `next` or a `check` with `pass` / `fail`.
- A Scenario may hold a council (`"council": "<id>"`): a choice with `"council": {"step", "offer": "asked" | "refuse": true}` plays that step through the Council rules, which keep the odds, the presents and standing; the `council_close` effect writes standing back to the Nation and puts the verdict in the Journal.
- `stage.reuse` walks a staged cast that is still in the world on to the new place instead of bringing on new people.
- A check is `base` plus `mods`, each `{"when", "add", "why"}`; the player sees the chance and the reasons before choosing.

Conditions: `present`, `absent`, `status`, `sick_with`, `flag`, `not_flag`, `all_flags`, `no_flags`, `item`, `fit_at_least`, `standing_at_least`. Effects: `journal`, `standing`, `hearten`, `flag`, `status`, `take`, `give`, `hides`, `fatigue`, `cue`, `physic` (Lewis's physic from the medicine chest), `excuse`, `health`. Tests reject anything else.

## Errands

An Errand has an `"errand": {"at", "label", "offset"}`: a pale ring at that place, where the Leader takes it up. It is open whenever its `when` holds. It may wait on `at:` or `hour:` but not on `arrival` or `skirmish:`, and while it waits the HUD says where to go and the day's own Scenarios carry on. Effect `again` leaves it open to be taken up another time. `rest.json` (Rest by the fire, in every camp) and the `set_out_*` Errands (the way out of a Region) are made the same way.

`when` may also give `day` (counted from the day the Corps came into the Region), or `from` / `from_day` with an hour: open from then on. Later conditions: `standing_below`, `deed`, `no_deed`, `before_hour`. Later effects: `deed`, `appoint`, `discovery`, `horses`, `rest`, `set_out`, `again`. See [reputation.md](reputation.md) for Deeds.

Verify an Errand in about a minute with `-- --region=<id> --autopilot --brisk --scenario=<id> --shots=<dir>`.

## Standing carries between meetings

`state.standing[nation]` is each Nation's regard for the Corps. The Oto arrival sets it the evening before the council; the council opens at it and writes back what it ends at. This is the first half of the councils doc's "standing should persist per Nation".

## Built so far

- **Bad River**: `five_on_the_bank`, `teton_council`, `black_buffalos_lodge`, `anchor_alarm`, `the_last_cable`, and `river_closed` if the Teton want no council; six Errands.
- **Fort Mandan**: `herds_come_in`, `christmas_1804`, `new_year_dance`, `sacagaweas_son`, `the_sled_horses`, and `no_one_on_the_ice` if the Mandan want nothing to do with the Corps; nine Errands. These keep history's dates. `winter_passes` (effect `pass_to`) lives the weeks between them, and `seasons` in the Region file takes the ice off the river on 29 March. Conditions `before_date` and `from_date` go with it. So does `day_clear`: the days are not let go by while something dated is still to come today. `tools/whole_journey.gd` plays whole expeditions by the rules alone and says what was never reached.
- **The Great Falls**: `her_illness`, `the_cloudburst`, `fourth_of_july_1805`, `the_experiment`, and `riders_on_the_rim` (invented) if the Mandan and Hidatsa think badly of the Corps; ten Errands, `a_month_of_pulling` to pass the days, and `set_out_great_falls`, which depends on whether there are canoes, an iron boat or neither. Cue `storm` brings a storm on. Nobody was met here, so no Nation is.
- **Camp Fortunate**: `the_lone_rider`, `three_women`, `the_embrace`, `the_ambush_feared`, `brother_and_sister`, `to_the_buffalo`, and `empty_huts` (invented) if the Shoshone have heard badly of the Corps; eleven Errands, `days_of_trading` and `set_out_camp_fortunate`, whose way over depends on how many horses were got (conditions `horses_at_least`, `horses_below`).
- **Weippe Prairie**: `three_boys`, `one_who_came_back` (Watkuweis, told as Nez Perce tradition tells it), `too_much_supper`, `twisted_hair`, `the_missing_pouch`, and, invented, `empty_prairie` and `the_warriors_come_home`, for a Corps the Nez Perce have cause to fear; eleven Errands, `days_at_canoe_camp` and `set_out_weippe`. New effect `sicken`: [condition, how many]. A Region's `road` is what the way there cost; `alone` is what history would have brought when a Region is opened by itself.
- **Fort Clatsop**: `the_vote`, `coboway_comes`, `christmas_at_clatsop`, `gates_at_sunset`, `she_had_come_so_far`, `mcneals_blanket`, `stolen_elk`, `the_canoe`, `the_fort_given`, and `nobody_comes` (invented) if the Clatsop have heard badly of the Corps; thirteen Errands, `days_at_fort_clatsop`, and `set_out_fort_clatsop`, whose Leg is `home` and opens the Epilogue. Region keys `ocean` (sea to the west, with surf), `damp` (green grass all winter), `climate` (its own weather) and the feature `shore`.
- **Spirit Mound**: `the_mound`, `new_sergeant`, `yankton_arrival`, `yankton_council`, `yankton_stay_away`, and five Errands. **`empty_awning`** is 3 August at Council Bluff when the Oto stay away.
- **`la_liberte`** — 3 August, after the council, while the engagé sent to the Oto towns is still not come up. Send Drouillard and Reubin Field (they leave camp, and Drouillard off the hunt), or ask the Oto to look as they go home (open only if they think well enough of the Corps), or let him go. The party is out until dark: the node waits, and its effects hold until it does. He may be brought in or not — only deaths are fixed (ADR-0003).
- **`clark_birthday`** — 1 August 1804, the morning the game opens: Clark's thirty-fourth birthday. Send the hunters (a Skill Check that reads who is in camp: Drouillard's traps, Joseph Field, Gibson, Shields), send Pryor's mess for fruit, or neither. At the fire that evening the table is what the day brought, up to Clark's own: a saddle of venison, an elk fleece, a beaver tail, and a dessert of cherries, plums, raspberries, currants and grapes. An extra gill for his health costs a gallon and a half of whiskey.
- **`floyd_sick_call`** — 2 August, morning, only while Floyd is still sick with his colic ("I am verry Sick and has been for Somtime", 31 July). Rush's pills, the lancet, rest in the boat, or his word that he is mending. None of it changes 20 August (ADR-0012).
- **`council_bluff_1804`** — 3 August, morning: parade the Corps or not; the chiefs walk up from last night's fire to the mainsail awning at the camp; the speech, the medals (six, in three grades), the air gun, their ask for powder and "a drop of milk", Little Thief's medal sent after him. Odds and presents are the Council rules; the Corps sets out at three.
- **`oto_arrival`** — 2 August 1804, toward sunset: the Oto and Missouria come in up the bottom firing guns, with Fairfong. Answer with the swivel gun or stand to arms; ask after La Liberté (he becomes missing); send pork, flour and meal, or tobacco, or nothing, as a Skill Check that watermelons come back; set the guard. Oto and Missouria presence, speech and dress are placeholders, to be finished from published sources (ADR-0018).

Verify any of them with `-- --autopilot --scenario=<id> --shots=<dir>`: it jumps to the date and hour, chooses for itself, winds the clock to any hour a node waits for, walks to any place one waits at (or out to meet a cast), and photographs each step.

## Discoveries

A Region's `features.discoveries` list puts a specimen in the world — a skin on a willow frame by the fire — which goes into the Journal and the Discovery count when the Leader looks it over. Council Bluff has the badger Joseph Field killed on 30 July, the first zoological specimen Lewis preserved.

## The Region end to end

`-- --autopilot --slice --shots=<dir>` plays 1 to 3 August with the prompt choosing for itself: the hunters and the birthday dinner, Floyd's sick call, the Oto coming in at dusk, the council under the sail, the search for La Liberté, and the badger written up. Seven screenshots, and the Day Clock is wound through two midnights so the Corps lives the days.

## Who is there when an Errand is taken up

Everybody who speaks in an Errand stands by its ring, unless he already walks with the Leader (`scripts/world/callers.gd`). In its `errand`: `people` are others who are there and say nothing, `beasts` are `horses` and a `mule` brought up to look at, `things` are what the words point at (`scripts/world/things.gd`), and `behind` names the place they stand before. `--ring-check` proves that every ring can be walked to past everything solid; `tools/build_windows.sh` runs it in every Region.
