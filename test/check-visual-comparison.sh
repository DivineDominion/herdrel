#!/usr/bin/env bash
# Controls for the screen comparator. No desktop or Core required.
set -euo pipefail
work=$(mktemp -d /tmp/herdrel-controls.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
mkdir "$work"/{before,after}
check() {
  local mode=$1 expected=$2 result=0 report="$work/$1-$2"
  test/compare-visual.sh "$mode" "$work/before" "$work/after" "$report" \
    >"$report.log" 2>&1 || result=$?
  cat "$report.log"
  [[ $result == "$expected" ]]
}
for name in wide folded narrow; do
  echo "Waiting for your answer" >"$work/before/$name.txt"
  magick -size 12x12 xc:white "$work/before/$name.png"
done
magick -size 1100x400 xc:white "$work/before/wide.png"
cp "$work"/before/* "$work/after/"
check tty 0
check gui 0
for name in wide folded narrow; do
  echo "Extra row" >>"$work/after/$name.txt"
  magick -size 12x12 xc:white -fill black -draw 'point 4,4' "$work/after/$name.png"
done
# One step in just the blue channel, against a grayscale reference.
magick "$work/before/wide.png" -fill '#fffffe' -draw 'point 4,4' "$work/after/wide.png"
check tty 1
check gui 1
for name in wide folded narrow; do
  grep -Fxq '+Extra row' "$work/tty-1/$name.diff"
    grep -Fxq "CHANGED $name" "$work/gui-1.log"
  test -s "$work/gui-1/$name-pair.png"
done
rm "$work"/after/folded.{png,txt}
check tty 2
check gui 2
grep -q 'Missing or empty: .*folded.txt' "$work/tty-2.log"
grep -q 'Missing or empty: .*folded.png' "$work/gui-2.log"
