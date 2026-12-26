#!/bin/bash
# Rebuild both couriers in parallel and render the bag check sheet: tools/bag_check.sh <version> [extra build args]
# Quick look: WHO=courier_f CHECK=idle,ride_bike tools/bag_check.sh v2 --no-render --anims idle,ride_bike
cd "$(dirname "$0")/../blender/scripts" || exit 1
B="/c/Program Files/Blender Foundation/Blender 5.2/blender.exe"
V=$1; shift
T=$(cygpath "$TEMP"); ROOT=$(cygpath -m "$PWD/../..")
A=idle,run,ride_bike,ride_scooter
rm -f "$T"/bag_*.log
for w in ${WHO:-courier_m courier_f}; do
  ( "$B" -b --factory-startup -P build_tripo_chars.py -- --only $w "$@" > "$T/bag_b_$w.log" 2>&1
    "$B" -b --factory-startup -P check_bag.py -- "$ROOT/renders/bagcheck/$V" $w ${CHECK:-$A} > "$T/bag_c_$w.log" 2>&1 ) &
done; wait
grep -hE "^straps|Error|Traceback|^built|CHECK DONE" "$T"/bag_*.log
cd "$ROOT/renders/bagcheck" && python ../../tools/bag_sheet.py "$V"
