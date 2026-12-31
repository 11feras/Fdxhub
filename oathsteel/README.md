# OATHSTEEL

An original directional sword-fighting game for Roblox: five nations, twenty heroes, a live 3D menu, 1v1 duels,
2v2 brawls, five 4v4 modes (Dominion, Breach, Tribute, Skirmish, Elimination) on two large battlefields, bots with ten strengths, a story in
six chapters, lessons and a training ground. It plays with a
PlayStation or Xbox controller, mouse and keyboard, or touch. All names, armour, lines, arena and score are
original; the Jade Court heroes come from public-domain Chinese classics in our own design.

- `src/ReplicatedStorage/Oathsteel/Shared` — tuning values, heroes and movesets, combat simulation, snapshots
- `src/ReplicatedStorage/Oathsteel/Client` — heroes and weapons, animation, menu, fight screen, input, sound, effects
- `src/ServerScriptService/OathsteelServer` — matches, bots, request checks (the server decides every hit)
- `art` — Python that sculpts the twenty heroes, their weapons, the arena and the buildings of the two other maps
  (`grounds.py`, with the materials of `craft.py`) and writes one small file for each to `dist/art` (the bodies start from the CC0 base mesh of MakeHuman). The game unpacks these files on the player's device
- `tests` — runs without Studio: `tests/run.sh` checks the combat rules, then plays the real server and client
  against each other (menu, whole matches with pad, mouse and touch, pause, training, story, 2v2) with lag and loss

`tools/pack.py` writes `dist/oathsteel.json`, and `tools/install.luau`, run once in Studio's command bar, fetches it
and puts the game in the open place.

A ready place file with everything inside:

    python3 tools/pack.py && rojo build -o build/raw.rbxl && lune run tools/place.luau build/raw.rbxl build/Oathsteel.rbxl

In a published place the models need *Allow Mesh / Image APIs* (Experience Settings, Security). Without it, and with the
setting 3D MODELS: SIMPLE, plainer bodies and a plainer arena are used.

Story (`Shared/Story`), training steps (`Shared/Drills`) and saved progress (`OathsteelServer/Profile`) are plain
data plus one server module each. Progress is written only from the server's own match results, and a player whose
data failed to load is never saved over. Saving needs a published place.

## Controls

| | PlayStation | Xbox | Mouse and keys |
|---|---|---|---|
| Lock on | L2 | LT | Tab |
| Guard side | right stick | right stick | move the mouse |
| Light / heavy (parry) | R1 / R2 | RB / RT | left / right button |
| Guardbreak / dodge / feint | □ / ✕ / ○ | X / A / B | E / Space / Q |
| Revenge / skill | △ / L1 | Y / LB | R / F |
| Feats 1 to 4 (Dominion) | D-pad | D-pad | 1 to 4 |
| Run / next enemy / pause | L3 / R3 / Share | LS / RS / View | Shift / T / P |

A pad is found by itself: a card says which kind was connected and every sign on the screen follows it. SETTINGS has
CONTROLLER SETTINGS with the dead zone and sensitivity of the guard stick, lock-on (hold, toggle, always), vibration
and the kind of button signs.

## Voices

`Client/Voices.luau` holds every line in English. Paste ids of recordings you own into `Voices.Recorded` and they
are used first; otherwise the Roblox speech voices read them.

## Brand

`Shared/Emblems.luau` draws the game mark and the five emblems from strokes, in the world and in the interface.
`brand/icon.png` (512x512) and `brand/thumbnail.png` (1920x1080) are the store images. Their lettering is Cinzel and
Reem Kufi, both under the SIL Open Font License.
