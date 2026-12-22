# OATHSTEEL — قَسَم الفولاذ

An original directional sword-fighting game for Roblox: five factions, twenty heroes, a live 3D
menu, 1v1 duels, 2v2 brawls, three bot levels, an eleven-fight story and a ten-step training mode. All names, armour, lines, arena and score are
original; the Jade Court heroes come from public-domain Chinese classics in our own design.

- `src/ReplicatedStorage/Oathsteel/Shared` — tuning values, heroes and movesets, combat simulation, snapshots
- `src/ReplicatedStorage/Oathsteel/Client` — procedural heroes and weapons, animation, menu, HUD, input, audio, effects
- `src/ServerScriptService/OathsteelServer` — matches, bots, request checks (the server decides every hit)
- `src/ServerStorage/OathsteelTests` — unit tests and bot-against-bot fights: `require(game.ServerStorage.OathsteelTests:Clone())(8)`
- `src/ServerStorage/OathsteelStage` — runs a real match and the real client in edit mode
- `src/ServerStorage/OathsteelLive` — runs the real server script and LocalScript in edit mode against stand-in remotes with lag, jitter and packet loss

Story (`Shared/Story`), training steps (`Shared/Drills`) and saved progress (`OathsteelServer/Profile`) are
plain data plus one server module each. Progress is written only from the server's own match results, and a
player whose data failed to load is never saved over. Saving needs a published place.

Build with Rojo: `rojo build oathsteel/default.project.json -o Oathsteel.rbxl`.
Procedural armour needs "Enable Mesh / Image APIs" in the experience settings; without it the game
falls back to simpler parts. The 4v4 mode is not built yet.

## Voices

`Client/Voices.luau` holds every line in the language of its people: Latin, Old Norse, Japanese, Chinese,
Arabic and English, each with an Arabic subtitle. Paste ids of recordings you own into `Voices.Recorded`
and they are used first. Otherwise Latin, Norse and English lines go to the Roblox speech voices
(an Italian voice reads Latin, a German one reads Norse), and the other languages are shouted and shown as
subtitles until you add a voice id for them in `Voices.Speech`.

## Brand

`Shared/Emblems.luau` draws the game mark and the five faction emblems from strokes, in the world and in the
UI. `brand/icon.png` (512x512) and `brand/thumbnail.png` (1920x1080) are the store images. Their lettering is
Cinzel and Reem Kufi, both under the SIL Open Font License.
