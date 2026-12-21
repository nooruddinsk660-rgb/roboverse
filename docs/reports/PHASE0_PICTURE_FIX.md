# Picture fix: the blank 3D view on the Moto g45

Date: 2026-12-19.

## What the owner's recording showed

The first playable build installed and ran on the Moto g45. The controls, mission buttons, block palette, program list, feedback and hint boxes all worked, and the recording's audio track has a sound at each tap, so sound works. But the whole picture area, where the 3D yard and Pip should be, was an empty dark box on every mission.

## Why it was missed

The sandbox renders with software graphics (a different graphics driver than the phone's Adreno chip), where the same scene drew correctly. The earlier report said "not verified on device", which was true but not enough: nothing in the game could notice, or recover from, an empty picture.

## What changed

| Change | Why |
|---|---|
| 3D drawn straight into the main window; the sub-window and its container are gone | A separate render target is the most likely culprit on this kind of phone |
| No anti-aliasing setting, no sky, no reflections; flat ambient light | The other two likely culprits; lighting can come back later behind the self-check |
| Frustum camera, fitted to the picture area beside the controls | Lets the 3D sit in part of the screen without a sub-window |
| Self-check (`RenderProbe`): sample the picture area; two blank looks switch to a flat 2D picture (`FlatYardView`) | The game can no longer sit on an empty box |
| Info button ("i"): renderer, graphics chip, screen, picture checks, camera | A screenshot of it tells me the cause if anything is still wrong |

## Tested

1,071 tests pass (from 1,020), 155 mutants all killed (from 142). New tests cover the probe (11), the flat view (12), the device info (4), the camera fitting inside any part of the screen on every mission (8), and the switch-over logic and info panel in the game screen (16).

## Looked at (sandbox, not the phone)

Screens for all five missions in the new direct 3D mode, and a flat-fallback screen, rendered and inspected (`docs/screenshots/`).

## Not yet verified on the phone

Everything above. The next recording will show one of three things:
1. **The 3D picture** (the fix worked).
2. **The flat 2D picture** (the 3D still fails on this phone; the info panel will say why, and the next step is to find the real cause).
3. **Still empty** (the self-check did not trigger; the info panel will tell me what it saw).

## Known limitations

- The flat picture is simpler than the 3D one: top-down, no depth.
- Steel looks greyer without reflections.
- No speed measurements yet.
