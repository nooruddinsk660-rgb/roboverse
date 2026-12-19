# Phase 0: Android debug build pipeline and on-device build check

Date: 2026-12-16. Goal: put a real build on the Moto g45 so every later step can be judged on the phone.

## Implemented

- `.github/workflows/android-debug.yml`: on GitHub, installs Godot 4.7.2 and its export templates, runs the full test suite, installs the Android SDK packages Godot needs, creates a throwaway debug key, exports `roboverse-debug.apk` (arm64 only) and uploads it as a downloadable artifact.
- `tools/android/export_presets.cfg.template`: the Android debug export preset (no secrets). `export_presets.cfg` itself stays git-ignored (D13); the workflow copies the template into place.
- `scenes/devcheck/device_check.tscn` (main scene): a build check screen. On the phone it proves that the game data was packed into the APK and that the real logic runs there. It shows Godot's version, the campaign (5 missions loaded), each mission's reference solution scored (3 of 3 stars), the text table, and a sample failed run with its kind feedback and both hint levels. A large button opens the earlier Pip demo (the M0 spike).

## Tested

Headless suite: **877 tests, 877 passed**. Five of them cover the build check screen (the report text, the scene, the touch button).

Partly checked here: Godot 4.7.2 reads the preset and recognises "Android Debug". Exporting in the sandbox stops only on the things the workflow installs (export templates, Android SDK `platform-tools` and `build-tools`), and the template folder name the workflow uses (`4.7.2.stable`) is the one Godot expects.

## Update (2026-12-16, after the owner's screen recording)

The workflow ran on GitHub, the APK installed on the Moto g45 and started. The recording shows the Godot splash, then the build check screen (5 missions loaded, every reference solution 3 of 3 stars, 127 text entries, the sample feedback and both hints), then the Pip demo driving Mission 4 to the flag with the bolt collected. So the pipeline, the data packing and the logic are verified on the phone.

## Not yet verified

- The package name `com.academicstars.roboverse` is a placeholder. Store package names are permanent, so confirm or change it before any release.

## How to use it (Noor)

1. Put this project in a GitHub repository (push it to the `main` branch of a new repository in your account).
2. On GitHub: **Actions** tab, then **android-debug-apk**, then **Run workflow**. It takes roughly 10 to 15 minutes.
3. When it turns green, open the run, scroll to **Artifacts**, download **roboverse-debug-apk** (a zip) and unzip it to get `roboverse-debug.apk`.
4. Copy the APK to the phone and open it. Android will ask you to allow installing from that source once. If an older build is installed, uninstall it first (every build uses a new debug key).
5. Open RoboVerse. You should see "RoboVerse build check" and, at the bottom, "All checks passed".
6. Send me a screenshot of that screen, and tap **Open the Pip demo** and tell me whether Pip moves.

If a workflow step turns red, send the log of that step.

## Known limitations

- Debug build only: it is not signed for the Play Store and is not optimised. Release signing and the AAB come in Phase 8.
- Only arm64 is built (the Moto g45 is arm64). Older 32-bit phones are not supported yet.
- The screen is a diagnostic. It is not the game's real start screen.
