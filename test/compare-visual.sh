#!/usr/bin/env bash
# Compare complete runs from test/visual.sh. Never rewrite a baseline.
set -euo pipefail
export LC_ALL=C
invalid() { echo "$*" >&2; exit 2; }
[[ $# == 4 ]] || invalid "Usage: $0 tty|gui BEFORE AFTER NEW_REPORT"
case $1 in
  tty) ext=txt ;;
  gui) ext=png; command -v magick >/dev/null || invalid "Need ImageMagick 7" ;;
  *) invalid "Expected tty or gui" ;;
esac
before=$2 after=$3 report=$4
[[ ! $before -ef $after ]] || invalid "Use independent runs"
mkdir -m 700 "$report" || invalid "Need a new report directory"
changed=0
for name in wide folded narrow; do
  a="$before/$name.$ext"
  b="$after/$name.$ext"
  for file in "$a" "$b"; do
    [[ -s $file && -f $file ]] || invalid "Missing or empty: $file"
  done
  status=0
  if [[ $ext == txt ]]; then
    diff -u "$a" "$b" >"$report/$name.diff" || status=$?
  else
    dimensions=$(magick identify -format '%wx%h\n' "$a" "$b") || invalid "Unreadable $name"
    # Force RGB even when the baseline is grayscale. ImageMagick can
    # return success for small nonzero differences on large frames.
    magick compare -colorspace sRGB -channel RGBA -metric AE "$a" "$b" "$report/$name-diff.png" \
      2>"$report/$name.metric" || status=$?
    if ((status <= 1)); then
      metric=$(cat "$report/$name.metric")
      [[ $metric =~ ^[0-9] ]] || invalid "No difference metric for $name"
      if [[ ${metric%% *} != 0 ]]; then status=1; fi
    fi
    if [[ ${dimensions%%$'\n'*} != "${dimensions##*$'\n'}" ]]; then
      printf 'Dimensions changed:\n%s\n' "$dimensions" >>"$report/$name.metric"
      if ((status == 0)); then status=1; fi
    fi
  fi
  case $status in
    0) echo "MATCH $name" ;;
    1)
      changed=1
      echo "CHANGED $name"
      if [[ $ext == png ]]; then
        magick "$a" "$b" +append "$report/$name-pair.png" || invalid "Cannot pair $name"
        cat "$report/$name.metric"
        echo
      fi ;;
    *) invalid "Cannot compare $name. Check $report" ;;
  esac
done
exit "$changed"
