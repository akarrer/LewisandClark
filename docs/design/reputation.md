# Reputation, Deeds and word

Rules in `godot/scripts/rules/reputation.gd`, numbers in `godot/data/nations.json`, decided in ADR-0017.

- **Standing** runs -100 to 100 per Nation, in `state.standing`. Every change goes through `Reputation.change`, or nobody upriver hears of it.
- **Deeds** (`{"deed": [kind, nation]}`): `gift`, `kept_word`, `theft`, `insult`, `threat`, `hostage`, `blood`, `pursuit`. Each has its standing, its effect on the men, how far it carries, and for the worst a ceiling.
- **Word** goes to the Nations listed under `word`, after so many days, at a share, and on from there until it is faint. It never comes back round. The Journal says when it has arrived.
- **Bands**, shown in the Morning Report under "Captain Clark, on the Nations": Friends (40+), Well disposed (15+), Watchful, Offended (below -14), Closed to us (below -39).

Ask after it with `standing_at_least`, `standing_below`, `deed`, `no_deed`, as conditions or as odds on a Skill Check. `--standing=yankton:-60` opens a Region with a Nation already thinking so.

## Where it bites so far

| Conduct | What follows |
|---|---|
| Oto standing below -24 on 3 August | No council; "The empty awning" plays, and can end in a Skirmish ([skirmishes.md](skirmishes.md)) |
| Threats or killing at Council Bluff | The Yankton hear in 14 days; worse odds at their council |
| Yankton below -39 | They do not come in at all |
| Dorion left or kept; Yankton hostages | Better or worse odds over the cable at Bad River |
| Teton below -39 | No council; "The river is closed": pay, slip by at night, or fight |
| A Skirmish with the Teton | The rest of their days at Bad River do not happen |
| Mandan and Hidatsa below -39 | Nobody comes over the ice: no hunt together, no New Year's dance, no Black Cat, and a hungrier winter |
| Mandan and Hidatsa below -14 | Shoshone riders watch the portage from across the river; what is done then is the first thing the Shoshone know of us |
| Shoshone below -39 | The huts are empty. No trade, no guide, no council; horses only by theft or by one old man |
| Nez Perce below -39 | The prairie is empty and the ovens hot. An old woman may still come out |
| Clatsop and Chinook below -39 | No canoe comes to the gate, and the winter is lived on elk |
| Clatsop and Chinook below -9 | The canoe is not for sale at nearly any price, and the chief does not come for the fort |
| Nez Perce below -9 on 5 October | The great chief is home from war, and may refuse to keep the horses |
| A rifle sold to the Shoshone | Four horses, and a Nation with a fourth gun |
| Corn taken by threat at the forge | The Mandan bring it, and do not look at us |

## On the road, and in the men

A Leg names the Nations whose land it crosses (`"country"` in the Region's `leg`). Friends sell corn at the water's edge. Offended, they sell little, the hunters stay in sight of the boats and the watch is doubled every third night; closed to us, every second night, and most of the table bought along the Columbia is gone. The numbers are `road` in `nations.json`.

Each hard Deed lowers what the men's morale settles at, to a floor; being well thought of raises it a little (`spirits`). Before this, every Corps reached Fort Mandan at a morale of about 62 whatever it had done. Check the balance with `tools/whole_journey.gd`.

## Writing a hostile choice

Say what it gains and what it risks in the `note`. Let someone in the Corps object, in a few words. Show what is left afterwards. Put it last in the list, so it is never the default.

## What is remembered

Standing and Word carry how a Nation feels. Particular things are remembered by the people who were there:

- A line in a Scenario may have a `when`, like a choice. "Black Cat says that you have promised us traders" is only said if they were promised.
- A Skill Check's `mods` can name the flag, and the reason is shown with the odds: a chief who has found out what a false note said is harder to ask again.
- The pages of the Epilogue do the same.

Keep to speakers who are already in the scene, and leave every node something to say when nothing is remembered. `tests/test_scenarios.gd` checks that each flag asked for is one that some choice sets.
