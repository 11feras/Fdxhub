# OATHSTEEL

An original directional sword-fighting game for Roblox: five nations, twenty heroes, a live 3D menu, 1v1 duels,
2v2 brawls, bots with ten strengths, an eleven-fight story and a ten-step training mode. It plays with a
PlayStation or Xbox controller, mouse and keyboard, or touch. All names, armour, lines, arena and score are
original; the Jade Court heroes come from public-domain Chinese classics in our own design.

- `src/ReplicatedStorage/Oathsteel/Shared` — tuning values, heroes and movesets, combat simulation, snapshots
- `src/ReplicatedStorage/Oathsteel/Client` — heroes and weapons, animation, menu, fight screen, input, sound, effects
- `src/ServerScriptService/OathsteelServer` — matches, bots, request checks (the server decides every hit)
- `tests` — runs without Studio: `tests/run.sh` checks the combat rules, then plays the real server and client
  against each other (menu, whole matches with pad, mouse and touch, pause, training, story, 2v2) with lag and loss

`tools/pack.py` writes `dist/oathsteel.json`, and `tools/install.luau`, run once in Studio's command bar, fetches it
and puts the game in the open place.

Build with Rojo: `rojo build oathsteel/default.project.json -o Oathsteel.rbxl`.

Story (`Shared/Story`), training steps (`Shared/Drills`) and saved progress (`OathsteelServer/Profile`) are plain
data plus one server module each. Progress is written only from the server's own match results, and a player whose
data failed to load is never saved over. Saving needs a published place.

## Controls

| | PlayStation | Mouse and keys |
|---|---|---|
| Guard side | right stick | move the mouse |
| Light / heavy (parry) | R1 / R2 | left / right button |
| Grab / dodge / feint / skill | □ / ✕ / ○ / △ | E / Space / Q / F |
| Wrath / lock on / run | L1 / L2 / L3 | R / Tab / Shift |
| Next enemy / pause | R3 / Share | T / P |

## Voices

`Client/Voices.luau` holds every line in English. Paste ids of recordings you own into `Voices.Recorded` and they
are used first; otherwise the Roblox speech voices read them.

## Brand

`Shared/Emblems.luau` draws the game mark and the five emblems from strokes, in the world and in the interface.
`brand/icon.png` (512x512) and `brand/thumbnail.png` (1920x1080) are the store images. Their lettering is Cinzel and
Reem Kufi, both under the SIL Open Font License.
