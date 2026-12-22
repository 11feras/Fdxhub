# OATHSTEEL — قَسَم الفولاذ

An original directional sword-fighting game for Roblox: five factions, twenty heroes, a live 3D
menu, 1v1 duels, 2v2 brawls and three bot levels. All names, armour, lines, arena and score are
original; the Jade Court heroes come from public-domain Chinese classics in our own design.

- `src/ReplicatedStorage/Oathsteel/Shared` — tuning values, heroes and movesets, combat simulation, snapshots
- `src/ReplicatedStorage/Oathsteel/Client` — procedural heroes and weapons, animation, menu, HUD, input, audio, effects
- `src/ServerScriptService/OathsteelServer` — matches, bots, request checks (the server decides every hit)
- `src/ServerStorage/OathsteelTests` — unit tests and bot-against-bot fights: `require(game.ServerStorage.OathsteelTests:Clone())(8)`
- `src/ServerStorage/OathsteelStage` — runs a real match and the real client in edit mode

Build with Rojo: `rojo build oathsteel/default.project.json -o Oathsteel.rbxl`.
Procedural armour needs "Enable Mesh / Image APIs" in the experience settings; without it the game
falls back to simpler parts. Story mode and the 4v4 mode are not built yet.
