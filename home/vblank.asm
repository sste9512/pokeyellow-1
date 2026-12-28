VBlank::

	push af
	push bc
	push de
	push hl

	ldh a, [rVBK] ; vram bank
	push af
	xor a
	ldh [rVBK], a ; reset vram bank to 0

	ldh a, [hLoadedROMBank]
	ld [wVBlankSavedROMBank], a

	ldh a, [hSCX]
	ldh [rSCX], a
	ldh a, [hSCY]
	ldh [rSCY], a

	ld a, [wDisableVBlankWYUpdate]
	and a
	jr nz, .ok
	ldh a, [hWY]
	ldh [rWY], a
.ok

	call AutoBgMapTransfer
	call VBlankCopyBgMap
	call RedrawRowOrColumn
	call VBlankCopy
	call VBlankCopyDouble
	call UpdateMovingBgTiles
	call hDMARoutine
	ld a, BANK(PrepareOAMData)
	ldh [hLoadedROMBank], a
	ld [rROMB], a
	call PrepareOAMData

	; VBlank-sensitive operations end.
	call TrackPlayTime ; keep track of time played

	call Random
	call ReadJoypad

	ldh a, [hVBlankOccurred]
	and a
	jr z, .skipZeroing
	xor a
	ldh [hVBlankOccurred], a

.skipZeroing
	ldh a, [hFrameCounter]
	and a
	jr z, .skipDec
	dec a
	ldh [hFrameCounter], a

.skipDec
	call FadeOutAudio

	ld a, BANK(Music_DoLowHealthAlarm)
	call BankswitchCommon
	call Music_DoLowHealthAlarm
	ld a, BANK(Audio1_UpdateMusic)
	call BankswitchCommon
	call Audio1_UpdateMusic
	; Game Speed feature (added): run extra SFX-only audio updates so sound
	; effects keep pace with the sped-up visuals. Music was already advanced
	; once by Audio1_UpdateMusic above and is left at its normal 60Hz tempo.
	; The audio ROM bank is still loaded here, so Audio1_UpdateSFX can be
	; called directly like Audio1_UpdateMusic.
	call UpdateSFXForGameSpeed

	call SerialFunction

	ld a, [wVBlankSavedROMBank]
	ldh [hLoadedROMBank], a
	ld [rROMB], a

	pop af
	ldh [rVBK], a

	pop hl
	pop de
	pop bc
	pop af
	reti


DelayFrame::
; Wait for the next vblank interrupt.
; As a bonus, this saves battery.
;
; Game Speed feature (added): when a speed multiplier is active, skip the
; real-frame wait on some calls so game logic advances faster than 60fps.
; wGameSpeedAccumulator advances by 2 each call; a real frame is awaited only
; when it reaches wGameSpeedMultiplier (in half-units: 2=1x, 3=1.5x, 4=2x,
; 5=2.5x, 6=3x). This gives exact average logic speeds while vblank (and thus
; music) continues to run at 60fps.

DEF NOT_VBLANKED EQU 1

	push bc
	; Never skip a frame while a VRAM transfer is still queued: the VBlank
	; handler processes only one of each per real frame, so skipping would drop
	; it and cause visual glitches (e.g. undrawn rows/columns while scrolling).
	; Force a real frame until all pending transfers have been consumed.
	ldh a, [hRedrawRowOrColumnMode]
	and a
	jr nz, .waitFrame
	ldh a, [hVBlankCopyBGSource] ; low byte doubles as the enable flag
	and a
	jr nz, .waitFrame
	ldh a, [hVBlankCopySize]
	and a
	jr nz, .waitFrame
	ldh a, [hVBlankCopyDoubleSize]
	and a
	jr nz, .waitFrame
	ld a, [wGameSpeedMultiplier]
	cp 3 ; multiplier < 3 (0, 1, 2) means normal 1x speed
	jr c, .waitFrame
	ld b, a ; b = threshold (multiplier)
	ld a, [wGameSpeedAccumulator]
	add 2
	cp b
	jr c, .fastFrame ; accumulator < multiplier: skip the real-frame wait
	sub b ; accumulator -= multiplier
	ld [wGameSpeedAccumulator], a
	jr .waitFrame
.fastFrame
	ld [wGameSpeedAccumulator], a
	pop bc
	ret
.waitFrame
	ld a, NOT_VBLANKED
	ldh [hVBlankOccurred], a
.halt
	halt
	ldh a, [hVBlankOccurred]
	and a
	jr nz, .halt
	pop bc
	ret
