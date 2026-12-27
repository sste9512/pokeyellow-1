; modified: new file. Splits the bag into pockets for the item list menus.
; The bag is kept sorted as: balls, regular items, POKE_FLUTE, key items, TMs/HMs
; (see BAG_GROUP_* constants), and each menu only shows its own slice:
; - BAG_MENU_ITEMS (start menu ITEM): balls + regular items
; - BAG_MENU_BATTLE (battle ITEM): balls + regular items + POKE_FLUTE
; - BAG_MENU_KEY_ITEMS (start menu KEY ITEMS): POKE_FLUTE + key items
; - BAG_MENU_BALLS (battle BALLS): balls
; TMs/HMs are only shown by the TMs/HMs menu (engine/menus/tmhm_list.asm).

; INPUT:
; d = BAG_MENU_* mode
; [wListPointer] = wNumBagItems
; OUTPUT:
; [wListCount] = number of entries to show, for DisplayListMenuIDKeepCount
; [wListPointer] = for BAG_MENU_KEY_ITEMS, moved so the list's first entry is the first key item.
;   The entry index the menu returns in [wWhichPokemon] is then relative to that;
;   see GetBagIndexOffset.
PrepareBagItemMenu::
	push de
	call SortBagByMenuGroup
; b = balls, c = regular items, d = POKE_FLUTE, e = key items
	ld hl, wBagItems
	ld bc, 0
	ld d, b
	ld e, b
.countLoop
	ld a, [hli]
	inc hl
	cp $ff
	jr z, .counted
	call GetBagItemMenuGroup
	cp BAG_GROUP_BALL
	jr nz, .notBall
	inc b
	jr .countLoop
.notBall
	cp BAG_GROUP_REGULAR
	jr nz, .notRegular
	inc c
	jr .countLoop
.notRegular
	cp BAG_GROUP_FLUTE
	jr nz, .notFlute
	inc d
	jr .countLoop
.notFlute
	cp BAG_GROUP_KEY
	jr nz, .countLoop
	inc e
	jr .countLoop
.counted
	pop af ; a = mode (was d)
	cp BAG_MENU_BALLS
	jr nz, .notBalls
	ld a, b
	jr .setCount
.notBalls
	ld h, a ; h = mode
	ld a, b
	add c
	ld l, a ; l = balls + regular items
	ld a, h
	cp BAG_MENU_KEY_ITEMS
	jr z, .keyItems
	cp BAG_MENU_BATTLE
	ld a, l
	jr nz, .setCount
	add d ; the battle bag also shows POKE_FLUTE
	jr .setCount
.keyItems
; point the list header at the byte before the first key item entry
	ld a, l
	add a
	ld hl, wNumBagItems
	add l
	ld l, a
	jr nc, .noCarry
	inc h
.noCarry
	ld a, l
	ld [wListPointer], a
	ld a, h
	ld [wListPointer + 1], a
	ld a, d
	add e
.setCount
	ld [wListCount], a
; keep the saved scroll offset in range (the menu never scrolls past count - 2)
	sub 2
	jr nc, .gotMaxScroll
	xor a
.gotMaxScroll
	ld hl, wListScrollOffset
	cp [hl]
	ret nc
	ld [hl], a
	ret

; OUTPUT: e = how many bag entries come before the first entry of the current
; list (nonzero only when [wListPointer] was moved for BAG_MENU_KEY_ITEMS).
; Returned in e because callfar overwrites a, b, and c on return.
GetBagIndexOffset::
	ld a, [wListPointer]
	sub LOW(wNumBagItems)
	srl a
	ld e, a
	ret

; stable sort of the bag entries by GetBagItemMenuGroup (repeated adjacent swaps)
SortBagByMenuGroup:
.pass
	ld a, [wNumBagItems]
	cp 2
	ret c
	dec a
	ld c, a ; number of adjacent pairs
	ld b, 0 ; set if anything moved this pass
	ld hl, wBagItems
.pairLoop
	ld a, [hl]
	call GetBagItemMenuGroup
	ld d, a
	inc hl
	inc hl
	ld a, [hld]
	dec hl
	call GetBagItemMenuGroup
	cp d ; does the next entry belong before this one?
	jr nc, .nextPair
; swap the 2-byte entries at hl and hl + 2
	push bc
	ld d, [hl]
	inc hl
	ld e, [hl] ; de = this entry's id, quantity
	inc hl
	ld b, [hl]
	inc hl
	ld c, [hl] ; bc = next entry's id, quantity
	ld [hl], e
	dec hl
	ld [hl], d
	dec hl
	ld [hl], c
	dec hl
	ld [hl], b
	pop bc
	ld b, 1
.nextPair
	inc hl
	inc hl
	dec c
	jr nz, .pairLoop
	ld a, b
	and a
	jr nz, .pass
	ret

; INPUT: a = item id
; OUTPUT: a = BAG_GROUP_*
; preserves bc, de, hl, and [wCurItem]
GetBagItemMenuGroup:
	ASSERT MASTER_BALL == 1 && POKE_BALL == 4
	cp POKE_BALL + 1
	jr nc, .notBall
	ld a, BAG_GROUP_BALL
	ret
.notBall
	cp HM01
	jr c, .notMachine
	ld a, BAG_GROUP_MACHINE
	ret
.notMachine
	cp POKE_FLUTE
	jr nz, .notFlute
	ld a, BAG_GROUP_FLUTE
	ret
.notFlute
	cp EXP_ALL
	jr z, .keyItem
	cp EXP_SHARE
	jr z, .keyItem
	push bc
	push de
	push hl
	ld b, a
	ld a, [wCurItem]
	push af
	ld a, b
	ld [wCurItem], a
	call IsKeyItem
	pop af
	ld [wCurItem], a
	ld a, [wIsKeyItem]
	pop hl
	pop de
	pop bc
	and a
	ld a, BAG_GROUP_REGULAR
	ret z
.keyItem
	ld a, BAG_GROUP_KEY
	ret
