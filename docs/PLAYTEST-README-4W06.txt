STARLiT - owner playtest build (Phase 4W-06 candidate)
=====================================================
This folder holds ONE file to run: STARLiT.exe (Windows 10/11, 64-bit, OpenGL 3.3 / Compatibility renderer).
build-info.json names the exact source commit it was built from.

Launch
  1. Unzip anywhere. Double-click STARLiT.exe. No installer, no admin rights.
  2. First start may show Windows SmartScreen ("unknown publisher": the exe is not code-signed): More info -> Run anyway.
  3. Saves live in %APPDATA%\Godot\app_userdata\STARLiT\ . Delete starlit_1b_save.json there for a fresh start.
  4. Esc opens the menu (Diagnostics page: reviewed copy for feedback, contains no names / paths / save data).

What was and was NOT verified before you got this
  Verified in CI / headless Linux: full test suite, 10 browser groups, the exe is a valid PE32+ x86-64 file,
  the same data pack boots headless without errors.
  NOT verified: that this exe starts and renders on a real Windows PC / GPU. That is the first thing your run tells us.
  If it does not start, note the Windows version, GPU and any message, then use the Web build for the same commit instead.

Playtest: follow OWNER-PLAYTEST-CHECKLIST-4X.md (tag every note [PASS/FAIL] [BALANCE] [UX] [FUN] [DEFERRED-TRIPO]).
