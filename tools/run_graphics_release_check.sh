#!/bin/bash
# Run one real window at a time on the target Apple Silicon Mac.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
G="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
R="${1:-/tmp/tevy-graphics-release}"
mkdir -p "$R"
preview=(--final-visuals --graphics-windows-qa --graphics-wall-qa --graphics-materials-qa --graphics-detail-qa --graphics-waves-qa --graphics-coast-detail-qa --graphics-skyline-qa --graphics-tree-wind-qa --graphics-tree-atlas-qa --graphics-crowds-qa --graphics-cloud-volume-qa --graphics-cab-qa --graphics-human-qa --graphics-human-motion-qa)
case_run () {
 local target="$1"; shift
 printf "%s START %s\n" "$(date +%T)" "$target"
 /usr/bin/caffeinate -id "$G" --path "$ROOT" --quit-after 6200 --script res://tests/civic_pilot_performance.gd -- --qa-first-job --qa-north --qa-graphics --pilot-exact --pace-diagnostics "$@" > "$R/$target.log" 2>&1
 local rc=$?
 if grep -Eq 'SHADER ERROR|SCRIPT ERROR|ERROR:' "$R/$target.log"; then rc=4; fi
 if [ "$(grep -c 'PILOT PACE' "$R/$target.log")" != 2 ]; then rc=5; fi
 printf "%s EXIT %s %s\n" "$(date +%T)" "$target" "$rc"
 grep -E 'PILOT RENDER|PILOT PACE|ERROR:' "$R/$target.log" | tail -12 || true
 return "$rc"
}
fail=0
case_run performance --pilot-profile=0 || fail=1
case_run high --pilot-profile=1 || fail=1
case_run ultra --pilot-profile=2 || fail=1
case_run cinematic --pilot-profile=3 || fail=1
case_run full-visual-native --pilot-profile=3 "${preview[@]}" || fail=1
case_run full-visual-fsr2 --pilot-profile=3 --pilot-resolve=3 --graphics-cine-budget-qa "${preview[@]}" || fail=1
exit "$fail"
