#!/bin/sh
# Every test, in three Godots at once, and whole expeditions in a fourth: about
# half a minute. Run from godot/.
# A file named in neither list is run by the last, so none can be missed.
slow1=errands
slow2=figures,scenarios,skirmish
rest=$(ls tests/test_*.gd | sed 's/.*test_//; s/\.gd$//' | grep -vxE "$(echo "$slow1,$slow2" | tr ',' '|')" | paste -sd, -)
out=$(mktemp -d) || exit 1
failed=0
n=0
for part in "$slow1" "$slow2" "$rest"; do
	n=$((n + 1))
	godot --headless --path . -s tests/run_tests.gd -- --only="$part" > "$out/$n" 2>&1 &
	eval "p$n=$!"
done
godot --headless --path . -s tools/whole_journey.gd -- --runs=2 > "$out/journey" 2>&1 &
journey=$!
# The runner cannot see the autoloads, so a main.gd that will not compile passes
# every test. Open the game itself, without a window, and read what it says.
godot --headless --path . --quit-after 30 -- --region=fort_clatsop > "$out/game" 2>&1
if grep -q "SCRIPT ERROR" "$out/game"; then
	failed=1
	grep -A3 "SCRIPT ERROR" "$out/game" | head -20
else
	echo "the game opens"
fi
for i in 1 2 3; do
	eval "wait \$p$i" || failed=1
	grep -A3 "FAIL\|passed\|SCRIPT ERROR" "$out/$i"
done
if wait "$journey" && ! grep -q "SCRIPT ERROR" "$out/journey" && [ "$(grep -c "    home" "$out/journey")" = 8 ]; then
	echo "8 whole expeditions come home"
else
	failed=1
	grep -A3 "TROUBLE\|STUCK\|SCRIPT ERROR" "$out/journey" | head -20
fi
echo "full output in $out"
exit $failed
