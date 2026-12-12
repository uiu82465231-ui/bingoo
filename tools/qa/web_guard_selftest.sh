#!/usr/bin/env bash
# 4W-05E E2: a stuck / failing Web QA step must exit nonzero fast with a labelled diagnostic; a good run exits 0.
#   NODE_PATH=/tmp/pw/node_modules tools/qa/web_guard_selftest.sh
set -u
fails=0
t() { # mode want pattern
  local out code start=$SECONDS
  out="$(timeout 60 node tests/web/controls/ctl_guard.mjs "$1" 2>&1)"; code=$?
  local dur=$((SECONDS-start))
  if [ "$2" = 0 ]; then
    if [ "$code" -eq 0 ] && echo "$out" | grep -q "^ok   control pass"; then echo "ok   $1 -> exit 0 (${dur}s)"; else echo "FAIL $1 -> exit $code"; fails=$((fails+1)); fi
  else
    if [ "$code" -eq 1 ] && echo "$out" | grep -q "$3" && echo "$out" | grep -q "DIAG\[CONTROL first failure\]" && [ "$dur" -lt 20 ]; then
      echo "ok   $1 -> exit 1 in ${dur}s: $(echo "$out" | grep -m1 '^FAIL' | cut -c1-120)"
    else echo "FAIL $1 -> exit $code in ${dur}s"; echo "$out" | tail -5; fails=$((fails+1)); fi
  fi
}
t pass 0
t stuck-wait 1 'step="ready flag"\|step="a flag that never comes"'
t stuck-script 1 'step="control: unbounded await".*watchdog'
t assert 1 'step="control: assertion"'
[ "$fails" -eq 0 ] && echo "WEB GUARD SELFTEST OK" || { echo "WEB GUARD SELFTEST FAILED ($fails)"; exit 1; }
