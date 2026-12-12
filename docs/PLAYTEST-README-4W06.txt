STARLiT - owner playtest build (Phase 4W-06 candidate)
=====================================================
This folder holds ONE file to run: STARLiT.exe (Windows 10/11, 64-bit, OpenGL 3.3 / Compatibility renderer).
build-info.json names the exact source commit it was built from.

Launch
  1. Unzip anywhere. Double-click STARLiT.exe. No installer, no admin rights.
  2. First start may show Windows SmartScreen ("unknown publisher": the exe is not code-signed): More info -> Run anyway.
  3. Saves live in %APPDATA%\Godot\app_userdata\STARLiT\ . Back up the folder before testing. For a fresh start, move starlit_1b_save.json to the backup location while the game is closed.
  4. Esc opens the menu (Diagnostics page: reviewed copy for feedback, contains no names / paths / save data).

What was and was NOT verified before you got this
  Candidate: 0599791188b1f34dbef4c4f7829de3e0638f31c3
  CI: https://github.com/uiu82465231-ui/bingoo/actions/runs/48958082875
  Headless and Windows export passed. Web QA finished 10/10 after three failed groups were rerun on the same SHA. Deploy was skipped.
  CI verified the package, its executable header and build-info SHA. A separate Linux headless export-pack smoke test booted successfully.
  NOT verified: that this exe starts and renders on a real Windows PC / GPU. That is the first thing your run tells us.
  If it does not start, note the Windows version, GPU and any message, then use the same-commit Web artifact from the CI run if available.

Playtest: follow OWNER-PLAYTEST-CHECKLIST-4X.md (tag every note [PASS/FAIL] [BALANCE] [UX] [FUN] [DEFERRED-TRIPO]).

The README in the original CI package was generated before the final CI status was recorded. See docs/HANDOFF-4W-06.md on the candidate branch for the final record.
