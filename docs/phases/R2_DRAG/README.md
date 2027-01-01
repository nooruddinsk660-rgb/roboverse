# R2: build with your fingers

Status: built and tested in the sandbox. **Not yet verified on a phone.**

| Part | File |
|---|---|
| Tap / drag / scroll recogniser | `scripts/drag/drag_gesture.gd` |
| Which slot the finger means | `scripts/drag/drop_resolver.gd` |
| Input, ghost, bin, edge scroll, commit | `scripts/drag/block_drag_controller.gd` |
| Program layout and glide, Repeat frame, cursor | `scripts/ui/program_board.gd` |
| Tile art | `scripts/ui/block_art.gd`, `block_tile.gd` |
| Wood and steel surfaces | `scripts/ui/ui_skin.gd` |

Rules worth knowing:

- Aim point = finger minus half a row. Slot lines come from the layout **without** the gap.
- While a block is held it is left out of the layout. Editor index = visual index + 1 when the
  target is in the same parent after the block's old place.
- The controller only calls `GameSession`, so limits and nesting rules stay in one place.
- Undo covers every drag edit. There is no Redo button yet (roadmap R2 asks for one).

Tests: `test_block_drag.gd` (real mouse events in a phone-sized viewport), `test_program_board.gd`,
`test_block_art.gd`. Screenshots: `tools/shot_drag.gd -- add|move|bin|run out.png`.
