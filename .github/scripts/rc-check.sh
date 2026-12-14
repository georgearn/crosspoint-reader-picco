#!/usr/bin/env bash
# Decide whether upstream has brought enough changes for a new Picco
# release candidate, and write its release notes.
#
# Counts every upstream (non-merge) commit, text and translation changes
# included, that is not in the commit the last release candidate was
# built from: LAST_RC_SHA (the last Compile Release Candidate build on
# develop), else the last v*-rc.* tag, else START (the branch before
# this sync).
#
# Env: UPSTREAM_REF, START, LAST_RC_SHA, RC_THRESHOLD, FORCE_RC,
#      RC_NOTES, GITHUB_OUTPUT.
set -euo pipefail

: "${UPSTREAM_REF:?}" "${START:?}"
threshold=${RC_THRESHOLD:-5}
notes=${RC_NOTES:-rc-notes.md}
out=${GITHUB_OUTPUT:-/dev/null}

last=""
if [ -n "${LAST_RC_SHA:-}" ] && git cat-file -e "$LAST_RC_SHA^{commit}" 2>/dev/null; then
  last=${LAST_RC_SHA:0:7}
  since=$LAST_RC_SHA
else
  last=$(git tag --list 'v*-rc.*' --sort=-creatordate | head -n 1)
  since=${last:-$START}
fi
log=$(git log --no-merges --format='%h%x09%s' "$UPSTREAM_REF" "^$since")
count=0
[ -z "$log" ] || count=$(printf '%s\n' "$log" | wc -l)
echo "count=$count" >> "$out"
echo "last=$last" >> "$out"
echo "$count upstream commit(s) since ${last:-${START:0:9}} (threshold $threshold)."

if [ "$count" -lt "$threshold" ] && [ "${FORCE_RC:-false}" != true ]; then
  echo "due=false" >> "$out"
  exit 0
fi
echo "due=true" >> "$out"

formats='\b(epub|fb2|txt|xtc|pdf|font|glyph|render|hyphen|css|image|bmp|png|jpe?g|gif|chapter|toc|page|layout|text|book|reader)'
picco='\b(perf|picco|esp32-s3|s3|psram|memory|heap|cache|speed|refresh|touch|gt911|ssd1677|ssd2677|frontlight|battery|sleep|wake|sdmmc)\b'
section() {
  local title=$1 lines=$2
  [ -n "$lines" ] || return 0
  echo "### $title"
  printf '%s\n' "$lines" | awk -F'\t' '{ print "- `" $1 "` " $2 }'
  echo
}
fmt=$(printf '%s\n' "$log" | grep -iE "$formats" || true)
rest=$(printf '%s\n' "$log" | grep -viE "$formats" || true)
dev=$(printf '%s\n' "$rest" | grep -iE "$picco" || true)
other=$(printf '%s\n' "$rest" | grep -viE "$picco" || true)
{
  echo "Release candidate for the Picco, built from \`develop\` by"
  echo "Compile Release Candidate after merging upstream. $count upstream"
  echo "change(s) since"
  if [ -n "$last" ]; then echo "the last candidate, \`$last\`."; else echo "the previous sync."; fi
  echo
  section "Reading and formats" "$fmt"
  section "Picco and performance" "$dev"
  section "Other" "$other"
  echo "The firmware is the run's artifact. Test it on the device before"
  echo "promoting it to a release."
} > "$notes"
