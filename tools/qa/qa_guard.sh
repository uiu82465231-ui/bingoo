#!/usr/bin/env bash
# STARLiT 4W-05E E1 · shared completion guard for standalone Godot QA scripts.
#   tools/qa/qa_guard.sh [--min N] -- <godot> <godot args...>
# Runs the command, keeps its output, and exits 0 only when ALL of these hold:
#   1. the process exited 0;
#   2. no engine script/parse/load error and no "ERROR:" line (e.g. "Error calling from signal") was printed;
#   3. at least one completion marker was printed ("PASSED n FAILED m", "n passed, m failed" or "MEMORY LOOP PASS"),
#      every marker has m == 0 and "MEMORY LOOP FAIL" is absent;
#   4. the markers account for more than --min checks in total (default 1, so a suite that ran zero checks fails).
# No fixed count is required: suites with variable check counts only need a positive total.
set -u
min=1
if [ "${1:-}" = "--min" ]; then min="$2"; shift 2; fi
[ "${1:-}" = "--" ] && shift
[ $# -gt 0 ] || { echo "qa_guard: no command given" >&2; exit 2; }
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
"$@" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}
reasons=()
[ "$code" -eq 0 ] || reasons+=("process exit code $code")
if grep -qE '^(SCRIPT ERROR|ERROR:)|Parse Error|Failed to load script' "$log"; then
  reasons+=("engine error in output: $(grep -m1 -E '^(SCRIPT ERROR|ERROR:)|Parse Error|Failed to load script' "$log" | cut -c1-160)")
fi
total=0; markers=0; bad=0
while IFS= read -r line; do
  if [[ "$line" =~ PASSED[[:space:]]+([0-9]+)[[:space:]]+FAILED[[:space:]]+([0-9]+) ]] || [[ "$line" =~ ([0-9]+)[[:space:]]passed,[[:space:]]([0-9]+)[[:space:]]failed ]]; then
    markers=$((markers+1)); total=$((total+BASH_REMATCH[1])); [ "${BASH_REMATCH[2]}" -eq 0 ] || bad=$((bad+1))
  elif [[ "$line" =~ MEMORY\ LOOP\ PASS ]]; then markers=$((markers+1)); total=$((total+1))
  elif [[ "$line" =~ MEMORY\ LOOP\ FAIL ]]; then markers=$((markers+1)); bad=$((bad+1))
  fi
done < <(grep -E 'PASSED +[0-9]+ +FAILED +[0-9]+|[0-9]+ passed, [0-9]+ failed|MEMORY LOOP (PASS|FAIL)' "$log")
[ "$markers" -gt 0 ] || reasons+=("no completion marker printed (script ended early?)")
[ "$bad" -eq 0 ] || reasons+=("$bad marker(s) report failures")
[ "$total" -ge "$min" ] || reasons+=("only $total checks counted, need at least $min")
if [ ${#reasons[@]} -gt 0 ]; then
  echo "QA_GUARD FAIL: $(IFS='; '; echo "${reasons[*]}")" >&2
  exit 1
fi
echo "QA_GUARD OK: $markers marker(s), $total checks"
