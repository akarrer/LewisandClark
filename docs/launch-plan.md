# Launch plan: 17 March 2027

Written 31 December 2026: 76 days. One developer, one PC, one Claude Pro plan.

## The eight Regions

| # | Region | Act, dates | Nation | Spine | Errands (five or more) | State |
|---|---|---|---|---|---|---|
| 1 | Council Bluff | I, 1-4 Aug 1804 | Oto and Missouria | The first council | Strayed horses; Goodrich's line; a leaf for Jefferson; the meat rack; the moon's distance | Playable |
| 2 | Spirit Mound | I, 24-31 Aug 1804 | Yankton | The mound; Floyd's place; the Yankton council | The herd on the rise; birds in the lee; the bluff that burned; Shannon; somebody's horses | Playable on drawn ground |
| 3 | Bad River | I, 24-28 Sept 1804 | Teton | The Stand-off over the boat cable | Prairie dogs and the barrel of water; the stolen horse; the barking at night; a pronghorn; the Omaha prisoners; the bank goes in | Playable on drawn ground |
| 4 | Fort Mandan | II, Nov 1804 - Apr 1805 | Mandan and Hidatsa | Build, winter, meet Sacagawea, set out | Shields's axes for corn; the buffalo in the snow; the fiddle in the village; the eclipse; frostbite; the keelboat's cargo home | Playable on drawn ground |
| 5 | The Great Falls | III, 13 June - 15 July 1805 | none met | Which fork; the portage | The white bear; Sacagawea's fever and the sulphur spring; the iron boat; the cloudburst; the cache | Playable on drawn ground |
| 6 | Camp Fortunate | IV, 12-30 Aug 1805 | Lemhi Shoshone | Horses, and Cameahwait | McNeal astride the river; the hungry hunters' deer; the sunk canoes; the map in the sand; a mule's price | Playable on drawn ground |
| 7 | Weippe Prairie | IV, 20 Sept - 7 Oct 1805 | Nez Perce | Starving in; the canoes | Camas and sickness; burnt-out canoes; branding and leaving the horses; Watkuweis; the colt | Playable on drawn ground |
| 8 | Fort Clatsop | V, Nov 1805 - Mar 1806 | Clatsop and Chinook | The vote; the winter; the canoe | The whale; the salt works; elk and rain; the blue-bead robe; moccasins by the hundred | Playable on drawn ground |

Then the Epilogue, told: nine pages in `data/epilogue.json`, each paragraph kept or left by what the Corps did. Errands in Regions 3 to 8 are a list to start from, each to be checked against the journals as it is written.

## Org chart

You direct. One Claude session at a time does the work, wearing one hat. Hats are agents in `.claude/agents/`, so a fresh session starts small instead of re-reading everything.

```
                     Director (you)
        says what is good, plays each build
                           |
                    Lead (main session)
     owns main.gd, rules/, tests/, CONTEXT.md, ADRs; merges; keeps this page
        |                  |                  |                 |
  region-builder     scenario-writer     figure-smith        playtester
  data/regions,      data/scenarios,     scripts/player,     plays builds, files
  data/terrain,      councils, nations,  tools/figures_*     findings, edits nothing
  scripts/world      trail_moments
```

| Hat | Model | Needs the GPU | Done when |
|---|---|---|---|
| Lead | Opus | sometimes | Suite green, this page true |
| region-builder | Sonnet; Opus for shaders | yes | Region passes its tests and a brisk autopilot run |
| scenario-writer | Sonnet; Opus for a council or Stand-off | no | Sources cited, hostile branch written, tests green |
| figure-smith | Opus | yes | Line-up sheet before and after, frame rate unchanged |
| playtester | Haiku | yes | A list of what broke, with screenshots |

### Rules this machine sets

- **One Godot window at a time.** Two at once have crashed the GPU. Headless tests may run beside it.
- **At most two hats working:** one on the GPU and one not. In practice region-builder or figure-smith, with scenario-writer.
- **Nobody edits outside their row.** A scenario-writer who needs a new effect asks the Lead.
- **Look with `--brisk`,** which skips the walks: a Scenario in about a minute.

### Rules the tokens set

- One hat per session, one Region per session. Start fresh; do not carry a long history.
- Regions 3 to 8 copy a finished one. New systems stop on 31 January.
- Check usage before starting a Region. Past 80% of the week, only headless writing.

## Schedule

| Week of | Lead and world | Writing | Figures | You |
|---|---|---|---|---|
| 1 Jan | Merge this; real ground for Spirit Mound | Review Regions 1 and 2 | Necks, ears, head shapes | **Choose the name. Open the Steam account** |
| 8 Jan | Bad River; sound and feel for Skirmishes | The Stand-off, and the Skirmish it can become | Women's figures; the Nations' dress, from published sources | Play Regions 1 and 2 |
| 15 Jan | Fort Mandan, snow | The winter | Winter clothes | |
| 22 Jan | Title, save, settings, Windows export | Acts I and II read through and tightened | Sacagawea, Charbonneau | Record the opening |
| 29 Jan | **Gate, 31 Jan** | | | Two people who have not seen it play Acts I and II |
| 5 Feb | Great Falls | The fork, the portage | | Steam page live |
| 12 Feb | Camp Fortunate | The horses | Horses | |
| 19 Feb | Weippe and Fort Clatsop ground | Nez Perce | | |
| 26 Feb | **Content freeze, 4 Mar** | Clatsop, Epilogue | | Full playthrough |
| 5 Mar | Fixes only; build to Steam for review | Playtest changes | | |
| 12 Mar | Release candidate | | | **17 March** |

**Where it stands, 31 December 2026:** all eight Regions, the Epilogue, saving and a title menu are built, on drawn ground. Since then: sounds, and a Windows build (`tools/build_windows.sh`). What is left is real ground, a name, and people playing it. The dates above still hold for those.

## The gate on 31 January

Going on to all eight needs Regions 1 to 4 playable start to finish, and Region 4 to have taken no more than nine days. If not, 17 March ships Acts I and II: four Regions, ending in the winter at Fort Mandan, sold as the first part with the rest to follow. That is a whole story with a real ending, and a better game than eight thin Regions.

## What can sink the date

1. **Steam's waiting periods.** Steam sets a wait between paying the app fee and release, and a minimum time for a public "coming soon" page, and it reviews the build. Confirm the current figures in Steamworks when the account opens; itch.io has no such wait.
2. **Combat.** Skirmishes (ADR-0019) are a second game to tune. One weapon and one kind of fight until after launch, and no Skirmish work after the 4 March freeze but fixes.
3. **Weekly tokens.** Council Bluff took months of polish. The later Regions get the copied kit and one week each.
