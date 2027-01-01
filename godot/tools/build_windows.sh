#!/bin/sh
# The Windows game, as a folder and a zip in ../build. Run from godot/.
# Needs Godot's export templates of the same version as the editor.
out=../build/windows
mkdir -p "$out" || exit 1
godot --headless --path . --import > "$out/../import.log" 2>&1
godot --headless --path . --export-release Windows "$out/LewisAndClark.exe" > "$out/../export.log" 2>&1 || { tail -20 "$out/../export.log"; exit 1; }
grep "ERROR" "$out/../export.log"
godot --headless --path . -s tools/licences.gd -- "$(cygpath -m "$PWD/$out")/LICENCES.txt" > /dev/null 2>&1
[ -s "$out/LICENCES.txt" ] && [ -s "$out/LewisAndClark.exe" ] && [ -s "$out/LewisAndClark.pck" ] || { echo "something is missing"; exit 1; }
# The built game itself must open in every Region, find what it asks for, have
# every Errand where a man can walk to it (scripts/debug/ring_check.gd), and
# close without falling over: it is not as forgiving as the editor's is.
bad=0
for four in "council_bluff spirit_mound bad_river fort_mandan" "great_falls camp_fortunate weippe fort_clatsop"; do
	for r in $four; do
		(
			"$out/LewisAndClark.exe" --headless -- --ring-check --region=$r > "$out/../$r.log" 2>&1
			echo "exit $?" >> "$out/../$r.log"
		) &
	done
	wait
	for r in $four; do
		if ! grep -q "^exit 0$" "$out/../$r.log" || grep "ERROR" "$out/../$r.log" | grep -qv "resources still in use at exit"; then   # the mixer may not have let go of a sound yet
			bad=1
			echo "$r: $(grep "ERROR\|^exit" "$out/../$r.log" | head -5)"
		fi
	done
done
[ $bad = 0 ] || exit 1
echo "opens and closes in all eight Regions, with every Errand in reach"
python - "$(cygpath -m "$PWD/$out")" <<'PY'
import shutil, sys
from pathlib import Path
d = Path(sys.argv[1])
z = Path(shutil.make_archive(str(d.parent / "LewisAndClark-windows"), "zip", d.parent, d.name))
print(f"{z}  {z.stat().st_size / 1e6:.0f} MB")
PY
