; function that displays the start menu
; modified: the menu is now single-spaced (9 entries with the pokedex) and 2 columns
; wider so "KEY ITEMS" fits. RedisplayStartMenu_DoNotDrawStartMenu clears
; BIT_DOUBLE_SPACED_MENU again before running a menu entry or closing the menu.
DrawStartMenu::
	CheckEvent EVENT_GOT_POKEDEX
; menu with pokedex
	hlcoord 8, 0
	lb bc, 11, 10
	jr nz, .drawTextBoxBorder
; shorter menu if the player doesn't have the pokedex
	hlcoord 8, 0
	lb bc, 10, 10
.drawTextBoxBorder
	call TextBoxBorder
	ld hl, hUILayoutFlags
	set BIT_DOUBLE_SPACED_MENU, [hl] ; this bit makes the menu cursor move by 1 row
	ld a, PAD_DOWN | PAD_UP | PAD_START | PAD_B | PAD_A
	ld [wMenuWatchedKeys], a
	ld a, $02
	ld [wTopMenuItemY], a ; Y position of first menu choice
	ld a, $09
	ld [wTopMenuItemX], a ; X position of first menu choice
	ld a, [wBattleAndStartSavedMenuItem] ; remembered menu selection from last time
	ld [wCurrentMenuItem], a
	ld [wLastMenuItem], a
	xor a
	ld [wMenuWatchMovingOutOfBounds], a
	ld hl, wStatusFlags5
	set BIT_NO_TEXT_DELAY, [hl]
	hlcoord 10, 2
	CheckEvent EVENT_GOT_POKEDEX
; case for not having pokedex
; modified: item counts +2 for the KEY ITEMS and TMs/HMs entries
	ld a, $08
	jr z, .storeMenuItemCount
; case for having pokedex
	ld de, StartMenuPokedexText
	call PrintStartMenuItem
	ld a, $09
.storeMenuItemCount
	ld [wMaxMenuItem], a ; number of menu items
	ld de, StartMenuPokemonText
	call PrintStartMenuItem
	ld de, StartMenuItemText
	call PrintStartMenuItem
	ld de, StartMenuKeyItemsText ; modified: new KEY ITEMS entry
	call PrintStartMenuItem
	ld de, StartMenuTMHMText ; modified: new TMs/HMs entry
	call PrintStartMenuItem
	ld de, wPlayerName ; player's name
	call PrintStartMenuItem
	ld a, [wStatusFlags4]
	bit BIT_LINK_CONNECTED, a
; case for not using link feature
	ld de, StartMenuSaveText
	jr z, .printSaveOrResetText
; case for using link feature
	ld de, StartMenuResetText
.printSaveOrResetText
	call PrintStartMenuItem
	ld de, StartMenuOptionText
	call PrintStartMenuItem
	ld de, StartMenuExitText
	call PlaceString
	ld hl, wStatusFlags5
	res BIT_NO_TEXT_DELAY, [hl]
	ret

StartMenuPokedexText:
	db "POKéDEX@"

StartMenuPokemonText:
	db "#MON@"

StartMenuItemText:
	db "ITEM@"

; modified: new start menu entry
StartMenuKeyItemsText:
	db "KEY ITEMS@"

; modified: new start menu entry
StartMenuTMHMText:
	db "TMs/HMs@"

StartMenuSaveText:
	db "SAVE@"

StartMenuResetText:
	db "RESET@"

StartMenuExitText:
	db "EXIT@"

StartMenuOptionText:
	db "OPTION@"

PrintStartMenuItem:
	push hl
	call PlaceString
	pop hl
	ld de, SCREEN_WIDTH ; modified: was SCREEN_WIDTH * 2 (single-spaced)
	add hl, de
	ret
