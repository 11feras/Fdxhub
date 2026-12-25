#!/bin/sh
# every check that needs no Studio, side by side: rules, whole matches on each device, every mode by pad
cd "$(dirname "$0")" || exit 1
mkdir -p shots
run() { n=$1; shift; "$@" > "shots/$n.txt" 2>&1 || echo "FAILED $n"; }
lune run compile.luau
python3 ../tools/pack.py > /dev/null && lune run install.luau
(cd .. && rojo build -o build/raw.rbxl > /dev/null && lune run tools/place.luau build/raw.rbxl build/Oathsteel.rbxl > /dev/null) && lune run place.luau ../build/Oathsteel.rbxl
selene --display-style quiet ../src | grep -v "^Results\|^0 " | grep "error" | head
run art lune run art.luau & run never lune run art.luau never & run unit lune run unit.luau & run unitdom lune run unit.luau dominion & run unitwar lune run unit.luau war & run unitspots lune run unit.luau spots & run pad lune run duel.luau pad & run keys lune run duel.luau keys & run touch lune run duel.luau touch & run loose lune run loose.luau & wait
python3 ../tools/uploads.py test > /dev/null
for m in still broken uploaded; do run "$m" lune run art.luau "$m" & done
for m in pause training lock unplug arena; do run "$m" lune run modes.luau "$m" & done; wait
run controller lune run controller.luau & run controllerx lune run controller.luau xbox &
for k in 0 1 2; do run "story$k" lune run story.luau 5 2 4 $k 3 & done; wait
for d in fold phone pc pad; do run "arena_$d" lune run arena.luau "$d" & run "menus_$d" lune run menus.luau "$d" & done; wait
for m in story brawl rematch queue slow; do run "$m" lune run modes.luau "$m" & done; wait
run dominion lune run modes.luau dominion 5 & run dominion7 lune run modes.luau dominion 7 & run frontfold lune run front.luau fold Moongarden 5 & run frontphone lune run front.luau phone Frosthold 4 & wait
for m in Dominion Elimination Skirmish Tribute Breach; do run "battle_$m" lune run unit.luau battle 1 3 3 "$m" & done; wait
run fronttribute lune run front.luau pad Frosthold 5 Tribute & run frontskirmish lune run front.luau fold Moongarden 3 Skirmish & run frontelim lune run front.luau phone Moongarden 6 Elimination & run frontpc lune run front.luau pc Moongarden 2 Tribute & wait; run frontbreach lune run front.luau pc Frosthold 5 Breach & run frontbreach2 lune run front.luau phone Moongarden 4 Breach & wait
for g in "Frosthold Tribute" "Moongarden Tribute" "Frosthold Dominion" "Frosthold Duel" "Moongarden Dominion" "Moongarden Duel"; do run "scene_$(echo $g | tr -d ' ')" lune run scene.luau $g shots/scene.json & run "real_$(echo $g | tr -d ' ')" lune run scene.luau $g shots/scene_real.json real & done; wait
head -1 -q shots/unit*.txt
grep -h "^ok\|^arena .* ok\|^story ok\|^controller\|^over\|^art ok\|^loose ok" shots/*.txt
