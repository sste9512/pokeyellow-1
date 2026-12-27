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

## Marts sell 10 items

**Files:**
- `data/items/mart_inventories.asm` (new): item lists for every mart, in a new floating ROMX section `"Mart Inventories"` (included from `main.asm`). Every reachable mart now sells 10 items.
- `data/items/marts.asm`: each mart text is now `script_mart <Inventory>`, a 3-byte pointer instead of an inline list.
- `macros/scripts/text.asm`: `script_mart` now emits `TX_SCRIPT_MART` plus a `dw` pointer and asserts that the target is in `MartInventories`. The new `mart_inventory` macro builds the count/items/`$ff` list and asserts it has at most 14 items.
- `home/text_script.asm`: `DisplayPokemartDialogue` reads the pointer, switches to `BANK(MartInventories)`, calls `LoadItemList`, and switches back. `LoadItemList` itself is unchanged because the elevator scripts and `CeruleanBadgeHouse` still call it with lists in their own banks.
- `ram/wram.asm` / `layout.link`: reverted the earlier `wItemList` change from 64 bytes back to 16 and restored the stack to `$eb` bytes (org `$df15`). 16 bytes already holds 14 items.

**Items added:**

| Mart | Added |
|------|-------|
| Viridian | Escape Rope, Repel, Awakening, Ice Heal, Super Potion |
| Pewter | Repel, Ice Heal, Super Potion |
| Cerulean | Ice Heal, Super Potion |
| Vermilion | Great Ball, Antidote, Burn Heal, Escape Rope |
| Lavender | Awakening |
| Celadon 2F (items) | Escape Rope |
| Celadon 2F (TMs) | TM20 Rage |
| Celadon 4F | Fresh Water, Soda Pop, Lemonade, Escape Rope, Super Repel |
| Celadon 5F (battle items) | Full Heal, Hyper Potion, Max Repel |
| Celadon 5F (vitamins) | Super Potion, Revive, Max Potion, Full Restore, Max Revive |
| Fuchsia | Poké Ball, Super Potion, Escape Rope, Max Repel |
| Cinnabar | Poké Ball, Super Potion, Max Potion |
| Saffron | Ultra Ball, Poké Ball, Super Potion, Super Repel |
| Indigo Plateau | Poké Ball, Hyper Potion, Escape Rope |

Items whose price in `data/items/prices.asm` is 0 (Moon Stone, PP Up, Ether, Max Ether, Elixer, Max Elixer) were left out because they would be free.

**Memory impact:** ROM0 free space went from 17 bytes to 108 bytes. The inventories take 178 bytes in ROMX. WRAM: `wItemList` is back to 16 bytes, and the stack is back to its original size.

## Mart item limit raised to 20

**Files:**
- `constants/list_constants.asm`: new `MAX_MART_ITEMS EQU 20`.
- `ram/wram.asm`: `wItemList` is now `ds MAX_MART_ITEMS + 2` (22 bytes, up from 16). The 6 extra bytes come from the unused `ds 7` pad after `wStatusScreenHPBarColor`, which is now `ds 1`.
- `macros/scripts/text.asm`: `mart_inventory` asserts `_NARG <= MAX_MART_ITEMS`.

**Memory impact:** none outside the "WRAM" section. Its size ($566) and every WRAM0 section boundary are unchanged. Only `wCopyingSGBTileData` through `wGymLeaderName` moved, by -6 bytes. `wListPointer` and everything after it, including party, save, and box data and the stack, keep their addresses, so existing saves are unaffected. WRAM0 still has 0 free bytes.

**Note:** this only raises the cap. Shops still sell 10 items each.

## Infinite-use TMs

**File:** `engine/items/item_effects.asm`: `ItemUseTMHM` now ends with `ret` instead of calling `IsItemHM` and then `RemoveUsedItem` for TMs.

**Reason:** TMs are reusable like HMs. They can still be tossed, sold, and stored in the PC like before.

**Memory impact:** The code is a few bytes smaller. No RAM, list, or save-format changes. `IsItemHM` is kept because the toss, sell, and PC code still use it.

## TMs/HMs start menu entry

**Files:**
- `engine/menus/draw_start_menu.asm`: new `TMs/HMs` entry under `ITEM`. Both menu boxes are 2 rows taller (16 rows with the Pokédex, so the box now spans the full screen height; 14 without), and `wMaxMenuItem` is 1 higher.
- `home/start_menu.asm`: wraparound counts are 1 higher (8 items with the Pokédex, 7 without), and the dispatch has `StartMenu_TMHM` at index 3. Trainer info, Save/Reset, and Option moved to 4-6.
- `engine/menus/start_sub_menus.asm`: new `StartMenu_TMHM`. It blocks use in the Colosseum/Trade Centre like `StartMenu_Item` does, then shows `DisplayTMHMList`. When a machine is picked, it sets `wCurItem` and calls `UseItem`, which runs the normal `ItemUseTMHM` flow ("Booted up a TM!", yes/no, party menu, learn move). Afterwards it restores the screen the same way the bag does for party-menu items and reopens the list at the same position. Exiting restores the overworld/start menu like `StartMenu_Option`.
- `engine/menus/tmhm_list.asm` (new): `DisplayTMHMList`, a full-screen list of the TMs/HMs currently in the bag, in machine order (TM01-TM50, then HM01-HM05), 16 rows at a time, shown as `TM01 MEGA PUNCH` with a `▶` cursor. Up/Down move the cursor and scroll (held repeats), A picks, and B/Start exit. If the bag has no machines, it shows "No TMs or HMs.". The list position is passed in and out in `d`/`e`, and a pick is signaled with carry.
- `main.asm`: includes the new file in a new floating ROMX section `"TM HM List"`.

**Reason:** quick access to teaching TMs/HMs without scrolling through the bag.

**Memory impact:** the new section is 406 bytes of ROMX, and bank 4 grew by 82 bytes. ROM0 free space went from 108 to 103 bytes. No new WRAM: the owned-machine list is built in `wBuffer` (count + at most `BAG_ITEM_CAPACITY` = 20 entries, which an `ASSERT` checks fits in its 30 bytes), and the screen borrows `wListScrollOffset`, `wCurrentMenuItem`, and `hJoy7`, restoring `wListScrollOffset` and `hJoy7` on exit so the bag's remembered scroll position is unaffected.

**Note:** only machines in the bag are listed. Machines stored in the PC are not.
