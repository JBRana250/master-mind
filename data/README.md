# Game data

All values are placeholders for prototyping, not balanced.

- Tiles and offsets are `[x, y]`. `x` runs 0 to width-1. `y = 0` is the player's back row and enemies start in the upper half.
- Movement offsets and directions are written from the player's side (`+y` is forward). Mirror `y` for enemy units.
- Movement types: `step` (adjacent offsets), `jump` (ignores blockers), `slide` (along `directions`, up to `max_distance`, stops at blockers).
- `attack_offsets` is optional. Without it a unit attacks the same tiles it can move to.
- Synergy `count` means different troop types sharing the tag, not copies.
- Stages play in file order.
