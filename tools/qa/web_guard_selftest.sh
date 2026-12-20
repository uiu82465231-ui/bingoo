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
# CI verdict (tools/qa/web_suite_check.sh): nonzero node exit codes - 1, 2 (crash), 124 (timeout) - and silent / failing
# logs must all fail the job; only exit 0 with passing lines passes.
d="$(mktemp -d)"
printf 'ok   a check\nok   another\n' > "$d/good.log"; printf 'WEB X: 0/0\n' > "$d/empty.log"; printf 'ok   a\nFAIL b\n' > "$d/fail.log"; printf '  ok   indented a\n  ok   indented b\n' > "$d/indent.log"; printf '  ok   a\n  FAIL indented b\n' > "$d/indentfail.log"
v() { # name log code want
  tools/qa/web_suite_check.sh "$1" "$2" "$3" >/dev/null 2>&1; local c=$?
  if { [ "$4" = pass ] && [ "$c" -eq 0 ]; } || { [ "$4" = fail ] && [ "$c" -eq 1 ]; }; then echo "ok   verdict $1 (node exit $3) -> $4"; else echo "FAIL verdict $1 -> $c"; fails=$((fails+1)); fi
}
v good "$d/good.log" 0 pass
v exit1 "$d/good.log" 1 fail
v exit2 "$d/good.log" 2 fail
v timeout "$d/good.log" 124 fail
v killed "$d/good.log" 137 fail
v silent "$d/empty.log" 0 fail
v failline "$d/fail.log" 0 fail
v indented-ok "$d/indent.log" 0 pass   # web_playthrough_4p / 4r print their ok lines indented
v indented-fail "$d/indentfail.log" 0 fail
rm -rf "$d"
[ "$fails" -eq 0 ] && echo "WEB GUARD SELFTEST OK" || { echo "WEB GUARD SELFTEST FAILED ($fails)"; exit 1; }
