# Modifications

Tracking list of files changed from the base pokeyellow disassembly.

## Trade evolutions replaced with level 36

**File:** `data/pokemon/evos_moves.asm`

The Pokémon that used to evolve only by trade now evolve when they reach level 36:

| Species  | Evolves into | Old method          | New method           |
|----------|--------------|---------------------|----------------------|
| Kadabra  | Alakazam     | `EVOLVE_TRADE, 1`   | `EVOLVE_LEVEL, 36`   |
| Graveler | Golem        | `EVOLVE_TRADE, 1`   | `EVOLVE_LEVEL, 36`   |
| Machoke  | Machamp      | `EVOLVE_TRADE, 1`   | `EVOLVE_LEVEL, 36`   |
| Haunter  | Gengar       | `EVOLVE_TRADE, 1`   | `EVOLVE_LEVEL, 36`   |

**Reason:** These evolutions can be reached without a link cable.

**Memory impact:** None. Both entry types take 3 bytes (method, level, species). The trade evolution handler in `engine/pokemon/evos_moves.asm` is left in place but no longer used.

## HM moves forgettable

**Files:**
- `engine/pokemon/learn_move.asm`: removed the `IsMoveHM` check (and its `.hm` / `.loop` retry path) from `TryingToLearn`, and removed the local `HMCantDeleteText`.
- `data/text/text_7.asm`: removed the now-unused `_HMCantDeleteText`.

**Reason:** HM moves can be replaced when learning a new move, just like TM moves. HMs are reusable in Gen 1, so a forgotten HM move can always be taught again.

**Memory impact:** Code and text both shrink. `IsMoveHM` and `HMMoves` in `home/names.asm` are kept but no longer called.
