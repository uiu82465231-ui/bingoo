#!/usr/bin/env bash
# 4W-05E E1: controlled failures of tests/run_tests.gd must exit nonzero; a complete passing suite must exit 0.
#   GODOT=godot tools/qa/runner_controls_selftest.sh
set -u
GODOT="${GODOT:-godot}"
fails=0
run() {  # control [env assignment]
  local c="$1"; shift
  env STARLIT_TEST_SUITE="res://tests/support/runner_controls/$c.gd" "$@" "$GODOT" --headless --path . --script res://tests/run_tests.gd >/tmp/rc_$c.log 2>&1
  echo $?
}
check() { # name want(0|nonzero) code
  if [ "$2" = 0 ] && [ "$3" -eq 0 ] && grep -q "^RUNNER COMPLETE" /tmp/rc_$1.log; then echo "ok   $1 -> exit 0"
  elif [ "$2" = nonzero ] && [ "$3" -ne 0 ]; then echo "ok   $1 -> exit $3"
  else echo "FAIL $1 -> exit $3 (wanted $2)"; fails=$((fails+1)); fi
}
code=$(run ctl_pass);           check ctl_pass 0 "$code"
for c in ctl_fail_assert ctl_missing_method ctl_null_call ctl_zero_checks ctl_late_error; do code=$(run $c); check $c nonzero "$code"; done
code=$(run ctl_pass STARLIT_RUNNER_CONTROL=preloop_error); check ctl_pass+preloop_error nonzero "$code"
# An error before the runner installs its logger (_init) is only visible in the engine output: CI runs run_tests.gd through
# qa_guard.sh, which must turn it into a nonzero exit even if the runner itself prints a clean summary.
here="$(cd "$(dirname "$0")" && pwd)"
STARLIT_TEST_SUITE=res://tests/support/runner_controls/ctl_pass.gd STARLIT_RUNNER_CONTROL=preinstall_error \
  "$here/qa_guard.sh" -- "$GODOT" --headless --path . --script res://tests/run_tests.gd >/tmp/rc_preinstall.log 2>&1
code=$?
if [ "$code" -ne 0 ] && grep -q "QA_GUARD FAIL" /tmp/rc_preinstall.log; then echo "ok   preinstall_error via qa_guard -> exit $code ($(grep -m1 'QA_GUARD FAIL' /tmp/rc_preinstall.log | cut -c1-110))"
else echo "FAIL preinstall_error via qa_guard -> exit $code"; fails=$((fails+1)); fi
[ "$fails" -eq 0 ] && echo "RUNNER CONTROLS OK" || { echo "RUNNER CONTROLS FAILED ($fails)"; exit 1; }
