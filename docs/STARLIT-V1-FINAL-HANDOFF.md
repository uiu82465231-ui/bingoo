# STARLiT V1 handoff

Branch `feat/starlit-s15-bosses-ship-repair-release` inherits the locked Sprint 14 SHA `3db0b050f450f9d8ca7892c341bb3a9f8f26c581`. See the architecture and the candidate's GitHub Actions run for the tested revision, attempt history, exact job results, exported builds and logs.

The Windows package contains `STARLiT.exe`, release notes, instructions, build metadata and an internal SHA-256 manifest. Its archive has a separate checksum. The Web export includes build metadata and a SHA-256 manifest for the production files. Production launches Standard Space Survival by default.

## QA evidence

- The fixture suite passed 132 checks on the initial integration. It covers single assembly claims, all six installation orders, full bag and death, invalid saves and Sprint 14 migration.
- Native and Web expedition results must use the exact revision reported by the run. Browser evidence goes in the `web-qa-space-survival-release-<sha>` artifact when the corresponding route reaches the capture steps.
- Windows runtime, controller use on Windows and hardware GPU acceptance are NOT RUN in this Linux environment.
- Native route development found blocked legs at the landing ridge, camp gate and Quarry. The expedition suite follows the established Hollow and Wetlands passages through these areas.
- A Standard dive originally saved the last dry checkpoint with the diving flag. Standard now saves the actual dive position and uses the reachable reef vent for an unsafe underwater checkpoint. The native suite verifies reloading before and after the Thruster Core claim.
- The original local concurrent Legacy run reported 6 timing or occlusion failures. Verification must come from a clean run at the final SHA.
- Cloud browser measurements use ANGLE SwiftShader, a software renderer. The shipped Web Low preset reduces rendering cost and retains existing graphics choices.
- A locked game save remains in the existing SaveV3 storage. An installed assembly is recorded in `habitat_s14.installed`. The completed flag is set once the launch sequence reaches the ending.

## Protected branches

Keep merge and deployment disabled for this handoff. The owner can fetch the feature branch from GitHub and test it in the Windows workspace.
