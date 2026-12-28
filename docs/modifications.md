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

**Note:** this only raises the cap. Most shops still sell 10 items each.

## TMs/HMs hidden from the ITEM and battle bag menus

**Files:**
- `engine/menus/tmhm_list.asm`: new `PrepareBagItemMenu`. It moves every TM/HM to the end of the bag (a stable bubble pass, so other items keep their order), sets `wListCount` to the number of non-machine items, and clamps `wListScrollOffset` to that count.
- `home/list_menu.asm`:
  - `DisplayListMenuID` now reads the list count at the very start, then falls into a new entry point, `DisplayListMenuIDKeepCount`, which uses whatever `wListCount` the caller set. The old count read in the middle of the setup was removed.
  - `PrintListMenuEntries` also stops (prints CANCEL) once the entry index reaches `wListCount`, so entries past it aren't drawn. For every other list the count matches the `$ff` terminator, so nothing changes there.
- `engine/menus/start_sub_menus.asm` (`StartMenu_Item`) and `engine/battle/core.asm` (`DisplayPlayerBag`/`DisplayBagMenu`): call `PrepareBagItemMenu`, then `DisplayListMenuIDKeepCount`. The Old Man/Pikachu tutorial battle list sets `wListCount` from its own count byte.
- `engine/menus/swap_items.asm`: SELECT-swapping finds CANCEL by comparing the index to `wListCount` (not by the `$ff` terminator), so a hidden TM/HM can't be swapped into view. Merging two stacks of the same item now decrements `wListCount` instead of copying the bag's real count.

**Behavior:** TMs/HMs only appear in the start menu's TMs/HMs screen. The PC deposit and mart sell lists still use `DisplayListMenuID` and still show them (at the end of the bag). The bag is re-sorted each time the ITEM or battle bag menu opens. Item indexes in the shown part match the real bag indexes, so using, tossing, and swapping work unchanged.

**Tested** in PyBoy on the debug build with a bag of Master Ball, TM01, Potion, HM01, TM33, Full Restore, and EXP.SHARE. The start menu ITEM list and the battle bag both showed only Master Ball, Potion, Full Restore, EXP.SHARE, and CANCEL. The TMs/HMs screen still listed TM01, TM33, and HM01. Afterwards, the bag order was Master Ball, Potion, Full Restore, EXP.SHARE, TM01, HM01, TM33.

**Memory impact:** ROM0 free space went from 103 to 93 bytes. "TM HM List" grew to $1ea bytes. No RAM changes.

## KEY ITEMS start menu entry

**Files:**
- `engine/menus/draw_start_menu.asm`: new `KEY ITEMS` entry between `ITEM` and `TMs/HMs`.
  - With 9 entries, the menu is now single-spaced: `PrintStartMenuItem` steps one row, and `BIT_DOUBLE_SPACED_MENU` in `hUILayoutFlags` (despite the name, it makes the cursor move one row) is set while the menu is open.
  - The box is now at column 8, 10 wide (was column 10, 8 wide), so 9-letter labels fit. It's 11 rows tall with the Pokédex, 10 without. The cursor is at column 9 and text at column 10.
  - `wMaxMenuItem` is 9/8.
- `home/start_menu.asm`: wraparound counts are 9/8. The spacing flag is cleared as soon as A/B/Start is pressed, before any entry runs or the menu closes. The dispatch has `StartMenu_KeyItems` at 3 and `StartMenu_TMHM` at 4, and the rest shifted down by 2.
- `engine/menus/start_sub_menus.asm`:
  - New `StartMenu_KeyItems` runs the same ITEM menu code with `wItemMenuMode = BAG_MENU_KEY_ITEMS`. `StartMenu_Item` sets `BAG_MENU_ITEMS`.
  - Switching between the two resets the shared saved cursor/scroll. Re-entering after using or tossing an item (`ItemMenuLoop`, and the party-menu return) goes to the new `ItemMenu_Show` label, which keeps the mode.
  - After a pick, the list index is converted to a bag index (`GetBagIndexOffset`) before `UseItem`/`TossItem` use `wWhichPokemon`.
- `engine/menus/bag_pockets.asm` (new, in the "TM HM List" section; replaces the earlier `PrepareBagItemMenu` in `tmhm_list.asm`):
  - `PrepareBagItemMenu` (mode in `d`) stable-sorts the bag into regular items, Poké Flute, key items, then TMs/HMs, and sets `wListCount` for the mode.
  - For KEY ITEMS it also moves `wListPointer` to the byte before the first key item, so the list menu shows only that slice.
  - Key items are everything flagged in `KeyItemFlags`, plus EXP.ALL and EXP.SHARE.
- `constants/menu_constants.asm`: `BAG_MENU_*` modes and `BAG_GROUP_*` sort groups.
- `engine/battle/core.asm`: the battle bag uses `BAG_MENU_BATTLE`, which shows regular items plus the Poké Flute (so it can still wake sleeping mons).
- `ram/wram.asm` / `engine/movie/oak_speech/init_player_data.asm`: `wUnusedPlayerDataByte` (only ever written with $ff at new game, never read) is renamed `wItemMenuMode`. Same address, so saves are unaffected.

**Behavior:**

| Menu | Shows |
|------|-------|
| Start menu ITEM | Regular items |
| Start menu KEY ITEMS | Poké Flute, Town Map, Bicycle, rods, Itemfinder, Coin Case, keys, tickets, fossils, EXP.ALL, EXP.SHARE, etc. |
| Start menu TMs/HMs | TMs/HMs |
| Battle bag | Regular items + Poké Flute |
| PC deposit / mart sell | Everything (unchanged) |

**Known quirk:** in the Safari Zone, the steps/balls box (columns 0-8) now shares column 8 with the start menu's left border.

**Tested** in PyBoy on the debug build (bag: the debug items plus Poké Flute, TM01, EXP.SHARE):
- The start menu showed all 9 entries single-spaced, and ITEM showed only the 8 regular items.
- KEY ITEMS showed Poké Flute, Town Map, Bicycle, Secret Key, Card Key, S.S. Ticket, Lift Key, and EXP.SHARE. Choosing Bicycle printed "NINTEN got on the BICYCLE!".
- The battle bag showed the regular items followed by Poké Flute.

**Memory impact:** ROM0 free space went from 93 to 83 bytes. No new RAM (one renamed, previously unused byte).

## MASTER BALL sold at Viridian and Indigo Plateau marts

**Files:**
- `data/items/prices.asm`: `MASTER_BALL` price changed from 0 to `bcd3 150000`.
- `data/items/mart_inventories.asm`: `MASTER_BALL` appended to `ViridianMartInventory` (now 15 items) and `IndigoPlateauLobbyInventory` (now 11 items). Both are under `MAX_MART_ITEMS` (20), which the `mart_inventory` macro asserts.
- `engine/events/pokemart.asm`: new local `.getMaxBuyQuantity`, which replaces the fixed `ld a, 99` before `DisplayChooseQuantityMenu` in the buy path.

**Why the quantity cap:** mart totals are 3-byte BCD, and `AddBCD` saturates at 999,999. With 99 as the maximum, buying 7 to 99 Master Balls would have cost exactly ¥999,999. `.getMaxBuyQuantity` adds `hItemPrice` to the scratch `hMoney` until the BCD carry sets (or 99 is reached), so the maximum is the largest quantity whose total fits: 6 for Master Ball. Items costing ≤ ¥10,101 still allow 99, so existing items are unaffected. `hMoney` is reinitialized by `DisplayChooseQuantityMenu`.

**Side effects:**
- A Master Ball now sells for ¥75,000, including the free one from Silph Co., which was unsellable before.
- The sell path still allows up to the stack size. Selling more than 6 Master Balls at once would show and pay a saturated (lower) total. That is a loss for the player, not an exploit, and is left unchanged.

**Tested** in PyBoy on the debug build: with the parcel events set, ¥999,999, and no Master Balls, the Viridian Mart buy list showed `MASTER BALL ¥150000`. Pressing DOWN from ×01 wrapped to ×06 at ¥900,000. Buying gave MASTER BALL ×6 and left ¥99,999.

**Memory impact:** no RAM changes. About 30 bytes of code were added to the Pokémart bank, and the ROM builds cleanly.

## Viridian old man gives 5 POKé BALLs after the catch tutorial

**Files:**
- `scripts/ViridianCity.asm` (`ViridianCityOldMan2Text`, `.completed_training`): after "I've run out of # BALLs too...", the old man says he saved some for the player and gives `POKE_BALL` ×5 with `GiveItem`. If the bag is full, he says "Oh, your bag is full. Never mind." New local texts: `.TakeTheseBallsText`, `.ReceivedBallsText` (with `sound_get_item_1`), and `.BallsNoRoomText`.
- `text/ViridianCity.asm`: new `_ViridianCityOldManTakeTheseBallsText`, `_ViridianCityOldManReceivedBallsText`, and `_ViridianCityOldManBallsNoRoomText`.

**Behavior:** `.completed_training` only runs from `ViridianCityOldManEndInitialCatchTrainingScript`, right after the one-time mandatory tutorial and just before he walks away and is hidden (`TOGGLE_OLD_MAN_2`). The gift therefore happens exactly once, with no new event flag. The repeatable "want me to show you again?" tutorial (`ViridianCityPrintOldManText`) gives nothing.

**Tested** in PyBoy on the debug build: fly-warped to Viridian City and set `wViridianCityCurScript` to `SCRIPT_VIRIDIANCITY_OLD_MAN_INITIAL_CATCH_TRAINING`. The old man's battle ran, the new lines appeared after "I've run out of # BALLs", the bag gained POKé BALL ×5, and the script continued to the walk-away step.

**Memory impact:** no RAM changes. There is a small amount of new code in the Viridian City script bank and new text in the text bank. The ROM builds cleanly.

## BALLS battle menu entry

**Files:**
- `data/text_boxes.asm`: `BATTLE_MENU_TEMPLATE` is now full width (0,12)-(19,17), like the Safari menu, with text at column 2. `BattleMenuText` is `BALLS   FIGHT <PK><MN>` / `        ITEM  RUN`. FIGHT/ITEM and <PK><MN>/RUN stay at screen columns 10 and 16, so the Old Man/Prof. Oak tutorial battles, which draw their cursor at column 9, are unchanged.
- `constants/menu_constants.asm`:
  - New `BATTLE_MENU_BALLS` (4) battle menu ID and `BAG_MENU_BALLS` bag mode.
  - New `BAG_GROUP_BALL` group, sorted first, ahead of the regular items. All `BAG_GROUP_*` values shifted up by one.
- `engine/battle/core.asm` (`DisplayBattleMenu`):
  - New `.ballsColumn`: cursor at (1,14), one entry. RIGHT goes back to FIGHT/ITEM.
  - The FIGHT/ITEM column now also watches LEFT in normal battles. The Safari menu keeps RIGHT|A only.
  - A saved selection of `BATTLE_MENU_BALLS` reopens on BALLS.
  - BALLS and ITEM share the bag path: link battles still get "Items can't be used here". The chosen list (`BAG_MENU_BALLS` or `BAG_MENU_BATTLE`) is stored in `wItemMenuMode`, so `BagWasSelected` reopens the same list after an item fails. Switching lists resets the saved cursor/scroll.
  - The right column's LEFT jump became `jp` (now out of `jr` range).
- `engine/menus/bag_pockets.asm`: the bag now sorts as balls, regular items, Poké Flute, key items, TMs/HMs. Master/Ultra/Great/Poké Ball (`MASTER_BALL`-`POKE_BALL`) are the ball group. `BAG_MENU_BALLS` shows only the balls, which start at bag index 0, so no index adjustment is needed. ITEM (start menu and battle) still shows balls too.

**Behavior:** the battle menu has a BALLS option to the left of FIGHT. It lists the balls in the bag, and picking one throws it exactly like using it from ITEM (same `UseBagItem` path). The Safari Zone menu is unchanged.

**Tested** in PyBoy on the debug build, against a wild Lv3 Rattata with Master Ball ×99, Poké Ball ×5, and Great Ball ×3 in the bag:
- The menu showed `BALLS ▶FIGHT <PK><MN>` / `ITEM RUN`. ITEM showed the balls, the regular items, and the Poké Flute. LEFT from FIGHT moved to BALLS.
- BALLS listed Master Ball, Poké Ball, Great Ball, and CANCEL. Picking Great Ball printed "NINTEN used GREAT BALL!", used one (3 → 2), and caught the Rattata (party 4 → 5).

**Memory impact:** no RAM changes. ROM0 is unchanged (83 bytes free). The battle core and "TM HM List" sections grew slightly.

## Viridian Mart sells TMs

**File:** `data/items/mart_inventories.asm`: `ViridianMartInventory` now also sells TM_REFLECT (TM33), TM_RAZOR_WIND (TM02), and TM_EGG_BOMB (TM37), for 13 items total.

**Reason:** early access to these TMs. TMs are reusable, so the player only needs to buy one of each.

**Memory impact:** "Mart Inventories" grew 3 bytes (178 to 181).

## Viridian Forest encounters

**File:** `data/wild/maps/ViridianForest.asm`

Each map has exactly 10 grass slots (`NUM_WILDMONS`, with odds set in `data/wild/probabilities.asm` and shared by every map), so new species replace existing slots:

| Slot | Chance | Old           | New           |
|------|--------|---------------|---------------|
| 6    | 5.1%   | Lv 6 Caterpie | Lv 7 Bellsprout |
| 7    | 5.1%   | Lv 6 Metapod  | Lv 7 Eevee    |
| 8    | 4.3%   | Lv 8 Pidgey   | Lv 8 Scyther  |

**Reason:** more variety early on. The new species are a little above the forest's usual levels 3-6. Caterpie, Metapod, and Pidgey still appear in the other slots.

**Memory impact:** none. Each entry is still 2 bytes (level, species).

## EXP.SHARE item

**Files:**
- `constants/item_constants.asm`: unused item `ITEM_2C` ($2C) is now `EXP_SHARE`. `NUM_ITEMS` and every other item ID are unchanged.
- `data/items/names.asm`: name `EXP.SHARE` (was `?????`).
- `data/items/key_items.asm`: not a key item (was `TRUE`), like `EXP_ALL`, so it can be bought and sold.
- `data/items/prices.asm`: ¥3000 (was 0).
- `engine/items/item_effects.asm`: `ItemUsePtrTable` entry is still `UnusableItem`. The item works just by being in the bag.
- `data/items/mart_inventories.asm`: sold at the Viridian Mart (now 14 items).
- `ram/wram.asm`: new `wExpShareMode` (db) and `wExpShareAmount` (dw, big-endian) right after `wBoostExpByExpAll`, taken from the `ds 59` padding in that union (now `ds 56`). No other addresses moved.
- `engine/battle/experience.asm` (`GainExperience`):
  - While giving normal exp, the share for the mon currently in battle (`wPlayerMonNumber`) is saved as 1/4 of its final gain, after the trainer and traded boosts.
  - At `.done`, if EXP.SHARE is in the bag, the share is nonzero, and this isn't the EXP.ALL pass, the party loop runs again with `wExpShareMode` set. In that pass, only non-fainted mons whose gain exp flag is **not** set (mons that didn't fight) get exp. They enter at the new `.expShareMon` label, which skips stat exp and the exp calculation, then go through the normal add / max-exp cap / level-up path.
  - "Gained N EXP. Points!" is skipped in that pass. If a mon levels up, the normal "grew to level", stats box, move learning, and evolution flag still run.

**Behavior:** after a wild or trainer mon faints, each party mon that didn't fight and isn't fainted silently gains 25% of the exp that the mon in battle gained. Mons that fought get their normal exp. Stat exp isn't shared. If EXP.ALL is also in the bag, the share is 25% of the active mon's (halved) EXP.ALL-pass gain and is only given once. If the mon in battle fainted, nothing is shared.

**Tested** in PyBoy on the debug build (Lv80 Snorlax in battle, against wild Rattata):
- Lv40 Rattata: Snorlax +325, and Persian, Jigglypuff, and Pikachu each +81. Without the item, they got +0.
- Lv100 Rattata: Snorlax +814, the others +203 each. Pikachu went from Lv5 to 6, and only "PIKACHU grew to level 6!", the stats box, and "learned TAIL WHIP!" were shown.

**Memory impact:** WRAM: 3 bytes from existing padding. ROM: `GainExperience` grew by about 80 bytes inside "Battle Engine 7" (now $30b bytes). Item tables are unchanged in size. 13 items is still under `MAX_MART_ITEMS` (20), which the `mart_inventory` macro asserts.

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
