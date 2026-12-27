; modified: new file. Full-screen list of the TMs and HMs in the player's bag,
; opened from the start menu (StartMenu_TMHM). Rows are in machine order
; (TM01-TM50, then HM01-HM05) and show the machine and its move, e.g. "TM01 MEGA PUNCH".
; Up/Down move the cursor, A picks the machine, B/Start exit.

DEF TMHM_LIST_ROWS EQU SCREEN_HEIGHT - 2

; wBuffer holds the owned machines while the list is open:
; [wBuffer] = count, [wBuffer + 1...] = machine indexes (0-49 = TM01-TM50, 50-54 = HM01-HM05).
; The bag holds at most BAG_ITEM_CAPACITY different items, so the list can't be longer than that.
DEF wTMHMListCount EQUS "wBuffer"
DEF wTMHMListEntries EQUS "(wBuffer + 1)"
ASSERT BAG_ITEM_CAPACITY + 1 <= 30 ; size of wBuffer

; INPUT:
; d = scroll offset, e = cursor row (0, 0 to start at the top; else the values returned last time)
; OUTPUT:
; carry set if a machine was chosen: [wCurItem] = its item ID, d/e = scroll offset/cursor row
; carry clear if the player exited
DisplayTMHMList::
	ld a, [wListScrollOffset]
	push af
	ldh a, [hJoy7]
	push af
	ld a, 1
	ldh [hJoy7], a ; held Up/Down repeat
	ld a, d
	ld [wListScrollOffset], a
	ld a, e
	ld [wCurrentMenuItem], a
	call TMHMList_BuildList
; reset to the top if the saved position is past the end of the list
	ld a, [wListScrollOffset]
	ld b, a
	ld a, [wCurrentMenuItem]
	add b
	ld b, a
	ld a, [wTMHMListCount]
	cp b
	jr z, .resetPosition
	jr nc, .positionOK
.resetPosition
	xor a
	ld [wListScrollOffset], a
	ld [wCurrentMenuItem], a
.positionOK
	call TMHMList_Redraw
	call LoadGBPal ; the palette may still be whited out from the party menu
.loop
	call JoypadLowSensitivity
	ldh a, [hJoy5]
	ld b, a
	and PAD_B | PAD_START
	jr nz, .exit
	bit B_PAD_A, b
	jr nz, .pressedA
	bit B_PAD_DOWN, b
	jr nz, .down
	bit B_PAD_UP, b
	jr nz, .up
	jr .loop
.down
; stop at the last entry
	ld a, [wListScrollOffset]
	ld c, a
	ld a, [wCurrentMenuItem]
	add c
	inc a
	ld c, a
	ld a, [wTMHMListCount]
	cp c
	jr z, .loop
	jr c, .loop
	ld a, [wCurrentMenuItem]
	cp TMHM_LIST_ROWS - 1
	jr nc, .scrollDown
	inc a
	ld [wCurrentMenuItem], a
	jr .moved
.scrollDown
	ld hl, wListScrollOffset
	inc [hl]
	jr .moved
.up
	ld a, [wCurrentMenuItem]
	and a
	jr z, .scrollUp
	dec a
	ld [wCurrentMenuItem], a
	jr .moved
.scrollUp
	ld a, [wListScrollOffset]
	and a
	jr z, .loop
	dec a
	ld [wListScrollOffset], a
.moved
	call TMHMList_Redraw
	jr .loop
.pressedA
	ld a, [wTMHMListCount]
	and a
	jr z, .loop ; nothing to pick
	ld a, [wListScrollOffset]
	ld c, a
	ld a, [wCurrentMenuItem]
	add c
	ld c, a
	ld b, 0
	ld hl, wTMHMListEntries
	add hl, bc
	ld a, [hl]
	call TMHMList_IndexToItemID
	ld [wCurItem], a
	ld a, [wListScrollOffset]
	ld d, a
	ld a, [wCurrentMenuItem]
	ld e, a
	pop af
	ldh [hJoy7], a
	pop af
	ld [wListScrollOffset], a
	scf
	ret
.exit
	pop af
	ldh [hJoy7], a
	pop af
	ld [wListScrollOffset], a
	and a
	ret

; a = machine index (0-54) -> a = item ID
TMHMList_IndexToItemID:
	cp NUM_TMS
	jr nc, .hm
	add TM01
	ret
.hm
	add HM01 - NUM_TMS
	ret

; fills wTMHMListCount/wTMHMListEntries with the machines in the bag, in machine order
TMHMList_BuildList:
	xor a
	ld [wTMHMListCount], a
	ld c, a ; machine index
.loop
	ld a, c
	call TMHMList_IndexToItemID
	ld b, a
	push bc
	predef GetQuantityOfItemInBag
	ld a, b
	pop bc
	and a
	jr z, .next
	ld hl, wTMHMListCount
	ld a, [hl]
	inc [hl]
	ld e, a
	ld d, 0
	ld hl, wTMHMListEntries
	add hl, de
	ld [hl], c
.next
	inc c
	ld a, c
	cp NUM_TM_HM
	jr c, .loop
	ret

TMHMList_Redraw:
	xor a
	ldh [hAutoBGTransferEnabled], a
	call TMHMList_DrawEntries
	ld a, 1
	ldh [hAutoBGTransferEnabled], a
	jp Delay3

; draws up to TMHM_LIST_ROWS entries starting at [wListScrollOffset], plus the cursor
TMHMList_DrawEntries:
	hlcoord 0, 0
	lb bc, SCREEN_HEIGHT - 2, SCREEN_WIDTH - 2
	call TextBoxBorder ; also blanks the interior
	ld a, [wTMHMListCount]
	and a
	jr nz, .haveMachines
	hlcoord 2, 1
	ld de, NoTMHMsText
	jp PlaceString
.haveMachines
; c = number of rows to draw = min(count - scroll offset, TMHM_LIST_ROWS)
	ld hl, wListScrollOffset
	sub [hl]
	cp TMHM_LIST_ROWS
	jr c, .gotRowCount
	ld a, TMHM_LIST_ROWS
.gotRowCount
	ld c, a
	ld a, [wListScrollOffset]
	hlcoord 2, 1
.loop
	push bc
	push hl
	push af
; machine name ("TM01"/"HM01") from the item ID
	ld c, a
	ld b, 0
	ld hl, wTMHMListEntries
	add hl, bc
	ld a, [hl]
	call TMHMList_IndexToItemID
	ld [wNamedObjectIndex], a
	call GetItemName
	pop af
	pop hl
	push hl
	push af
	call PlaceString
; move name; TMToMove takes a 1-based TM/HM number (HMs start at 51)
	pop af
	push af
	ld c, a
	ld b, 0
	ld hl, wTMHMListEntries
	add hl, bc
	ld a, [hl]
	inc a
	ld [wTempTMHM], a
	predef TMToMove
	ld a, [wTempTMHM]
	ld [wNamedObjectIndex], a
	call GetMoveName
	pop af
	pop hl
	push hl
	push af
	ld bc, 5 ; "TM01 "
	add hl, bc
	call PlaceString
	pop af
	pop hl
	ld bc, SCREEN_WIDTH
	add hl, bc
	pop bc
	inc a
	dec c
	jr nz, .loop
; cursor
	hlcoord 1, 1
	ld a, [wCurrentMenuItem]
	ld bc, SCREEN_WIDTH
	call AddNTimes
	ld [hl], '▶'
	ret

NoTMHMsText:
	db "No TMs or HMs.@"

