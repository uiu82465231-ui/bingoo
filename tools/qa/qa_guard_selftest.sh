#!/usr/bin/env bash
# 4W-05E E1: proves tools/qa/qa_guard.sh turns controlled failures into a nonzero exit and a complete run into exit 0.
#   GODOT=godot tools/qa/qa_guard_selftest.sh
set -u
GODOT="${GODOT:-godot}"
here="$(cd "$(dirname "$0")" && pwd)"
fails=0
expect() {  # name expected_exit
  local name="$1" want="$2" out code
  out="$("$here/qa_guard.sh" -- "$GODOT" --headless --path . -s "res://tests/support/qa_controls/qa_ctl_$name.gd" 2>&1)"; code=$?
  local nonzero=$([ "$code" -ne 0 ] && echo 1 || echo 0)
  if [ "$want" = ok ] && [ "$code" -eq 0 ]; then echo "ok   $name -> exit 0"
  elif [ "$want" = fail ] && [ "$nonzero" -eq 1 ]; then echo "ok   $name -> exit $code ($(echo "$out" | grep -m1 'QA_GUARD FAIL' | cut -c1-140))"
  else echo "FAIL $name -> exit $code, wanted $want"; fails=$((fails+1)); fi
}
expect pass ok
for c in script_error early_exit zero_checks fail failed_marker_exit0 parse_error; do expect "$c" fail; done
[ "$fails" -eq 0 ] && echo "QA_GUARD SELFTEST OK" || { echo "QA_GUARD SELFTEST FAILED ($fails)"; exit 1; }
