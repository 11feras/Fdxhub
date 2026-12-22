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
