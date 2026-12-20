#!/usr/bin/env bash
# 4W-05E E2: decides whether a Web QA suite really passed. Usage: web_suite_check.sh <suite-name> <log-file> <node-exit-code>
# Any nonzero code (1 = failed checks, 2 = crash, 124/137 = wall-clock timeout) fails; exit 0 additionally needs at least one
# "ok" line and no FAIL / NOT RUN line. Prints the ::error:: annotation GitHub shows. Returns 1 on failure.
suite="$1"; log="$2"; code="$3"
reason=""
if [ "$code" -ne 0 ]; then
  reason="exit code ${code}"; [ "$code" -eq 124 ] || [ "$code" -eq 137 ] && reason="${reason} (wall-clock timeout)"
elif ! grep -qE '^[[:space:]]*ok ' "$log"; then reason="no passing check was printed (script ended early?)"
elif grep -qE '^[[:space:]]*(FAIL|NOT RUN) ' "$log"; then reason="a FAIL / NOT RUN line is present"
elif [ "$suite" = "web_space_survival_release.mjs" ] && ! grep -qE '^STANDARD EXPEDITION COMPLETE checks=[1-9][0-9]*$' "$log"; then
  reason="the Standard expedition never confirmed its completed SaveV3 reload"
fi
[ -z "$reason" ] && exit 0
slow=""
grep -qE '"fps":[0-4][,}]' "$log" && slow=" [slow-runner suspected: page fps < 5 in the diagnostic]"
echo "::warning::runner health at failure: nproc=$(nproc) load=$(cut -d' ' -f1-3 /proc/loadavg) mem_free_mb=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)"
echo "::error::${suite} failed (${reason})${slow}: $(grep -m1 -E '^[[:space:]]*(FAIL|NOT RUN|WALKPATH-FAIL)' "$log" | cut -c1-300) | tail: $(tail -n 8 "$log" | tr '\n' ' ' | cut -c1-900)"
exit 1
