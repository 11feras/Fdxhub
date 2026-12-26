# Where the work stopped

Everything below is in this branch. Nothing here has been played in Roblox itself yet; it was checked with the test rig in `tests/`.

## Done
- Fight rules compared with the reference and corrected (parry, guardbreak, stun, feint, stamina, revenge, executions).
- ULTRA picture on every device.
- Modes: Duel, Brawl, Elimination, Skirmish, Dominion, Tribute, Breach. Rules in `Shared/War.luau` and one file per mode.
- Breach: rules, castle ground on two maps, bots, ram, gates, cauldrons, crossbows, archers, guardian, commander, screen texts.

## Breach: still to check
- Look at pictures of its screen and its ground (`tests/front.luau <device> <map> <n> Breach`, `tests/scene.luau <map> Breach out.json`).
- Write rule tests for it in `tests/war.luau`, and spots in `tests/spots.luau`.
- Run the whole suite: `sh tests/run.sh`.

## Reported by the owner, to fix first
- Execution camera: when a teammate or an enemy finishes somebody else, everybody gets the execution screen in the middle of
  their own fight. Only the two in the execution (the one who strikes and the one who falls) may see it. For all others the
  fight goes on: own camera, own controls, no black bars; the execution is just seen in the world. Check every mode with
  more than two fighters, and add a test for it.

## Next
1. Table: reference numbers, ours, what changed. README still has old numbers.
2. Picture quality: the detailed heroes and 4K materials were baked on the work machine only (about 330 MB, not in this repository, so they have to be baked again with `art/` if that machine is gone) and are not uploaded; `tools/cloud.py` needs a "resolve" step that fills `use`. Ask the owner before uploading.
3. Hero levels and reputation, gear and perks, executions to choose, emotes, dyes.
4. Match search across servers and groups with friends.
5. Better voices. Live test in Studio.
