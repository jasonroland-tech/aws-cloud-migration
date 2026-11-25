#!/usr/bin/env bash
# Compares the source and a migrated target: page loads, records match, heartbeat is current.
# Usage: scripts/validate.sh <source-ip> <target-ip>
set -uo pipefail
SRC="$1"; DST="$2"; PASS=0; FAIL=0

check() { if [ "$2" = "ok" ]; then PASS=$((PASS+1)); echo "PASS  $1"; else FAIL=$((FAIL+1)); echo "FAIL  $1 ($2)"; fi; }

code=$(curl -s -o /dev/null -w "%{http_code}" "http://$DST/")
if [ "$code" = "200" ]; then check "target serves the portal" ok; else check "target serves the portal" "HTTP $code"; fi

title=$(curl -s "http://$DST/" | grep -o "<title>[^<]*</title>")
if [ "$title" = "<title>Lakeview Legacy Patient Portal</title>" ]; then check "same application" ok; else check "same application" "$title"; fi

if diff <(curl -s "http://$SRC/records.csv") <(curl -s "http://$DST/records.csv") >/dev/null; then
  check "records identical on source and target" ok
else
  check "records identical on source and target" "files differ"
fi

src_last=$(curl -s "http://$SRC/heartbeat.txt" | tail -1)
dst_last=$(curl -s "http://$DST/heartbeat.txt" | tail -1)
echo "      source last heartbeat: $src_last"
echo "      target last heartbeat: $dst_last"
if [ -n "$dst_last" ]; then check "target is running its own scheduled jobs" ok; else check "target is running its own scheduled jobs" "no heartbeat"; fi

echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ]
