#!/bin/sh
# every check that needs no Studio, side by side: rules, whole matches on each device, every mode by pad
cd "$(dirname "$0")" || exit 1
mkdir -p shots
run() { n=$1; shift; "$@" > "shots/$n.txt" 2>&1 || echo "FAILED $n"; }
lune run compile.luau
python3 ../tools/pack.py > /dev/null && lune run install.luau
(cd .. && rojo build -o build/raw.rbxl > /dev/null && lune run tools/place.luau build/raw.rbxl build/Oathsteel.rbxl > /dev/null) && lune run place.luau ../build/Oathsteel.rbxl
selene --display-style quiet ../src | grep -v "^Results\|^0 " | grep "error" | head
run art lune run art.luau & run never lune run art.luau never & run unit lune run unit.luau & run pad lune run duel.luau pad & run keys lune run duel.luau keys & run touch lune run duel.luau touch & wait
for m in still broken; do run "$m" lune run art.luau "$m" & done
for m in pause training lock unplug; do run "$m" lune run modes.luau "$m" & done; wait
run controller lune run controller.luau & run controllerx lune run controller.luau xbox &
for m in story brawl rematch queue slow; do run "$m" lune run modes.luau "$m" & done; wait
head -1 shots/unit.txt
grep -h "^ok\|^controller\|^over\|^art ok" shots/*.txt
