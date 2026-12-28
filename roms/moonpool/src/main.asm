; Moonpool - Made with Copilot
; A one-minute fishing game for nitdmg.
INCLUDE "build/defs.inc"

P1   EQU $ff00
LCDC EQU $ff40
LY   EQU $ff44
BGP  EQU $ff47

MODE_TITLE EQU 0
MODE_PLAY  EQU 1
MODE_OVER  EQU 2

KEY_RIGHT EQU $01
KEY_LEFT  EQU $02
KEY_A     EQU $10
KEY_B     EQU $20
KEY_START EQU $80

SECTION "Vars", WRAM0[$c000]
wMode::      ds 1
wFrame::     ds 2
wHeld:       ds 1
wKeys:       ds 1
wSeconds::   ds 1
wClockTick:  ds 1
wFishTick:   ds 1
wBiteTick::  ds 1
wBite::      ds 1
wFishSpot::  ds 1
wPlayerSpot:: ds 1
wScore::     ds 1
wBest::      ds 1
wRng:        ds 1

SECTION "Entry", ROM0[$100]
    nop
    jp Boot
    ds $150 - @, 0

SECTION "Main", ROM0[$150]
Attribution:
    db "MOONPOOL - Made with Copilot", 0

Boot:
    di
    ld sp, $dfff
    xor a
    ldh [LCDC], a
    ld hl, $c000
    ld bc, $2000
.clear
    xor a
    ld [hli], a
    dec bc
    ld a, b
    or c
    jr nz, .clear
    ld hl, Tiles
    ld de, $8000
    ld bc, TILES_LEN
    call Copy
    ld a, $e4
    ldh [BGP], a
    ld a, MODE_TITLE
    ld [wMode], a
    call SetupTitle

MainLoop:
    call WaitFrame
    ld hl, wFrame
    inc [hl]
    jr nz, .frame
    inc hl
    inc [hl]
.frame
    call ReadPad
    ld a, [wMode]
    cp MODE_TITLE
    jr z, .title
    cp MODE_PLAY
    jr z, .play
    call UpdateOver
    jr MainLoop
.title
    call UpdateTitle
    jr MainLoop
.play
    call UpdatePlay
    jp MainLoop

WaitFrame:
    ldh a, [LY]
    cp 144
    jr nc, WaitFrame
.vblank
    ldh a, [LY]
    cp 144
    jr c, .vblank
    ret

Copy:
    ld a, [hli]
    ld [de], a
    inc de
    dec bc
    ld a, b
    or c
    jr nz, Copy
    ret

ClearMap:
    ld hl, $9800
    ld bc, $0400
.loop
    xor a
    ld [hli], a
    dec bc
    ld a, b
    or c
    jr nz, .loop
    ret

; B = tile column, C = tile row; DE = corresponding map address.
MapAddr:
    ld de, $9800
.row
    ld a, c
    and a
    jr z, .column
    ld a, e
    add 32
    ld e, a
    jr nc, .no_carry
    inc d
.no_carry
    dec c
    jr .row
.column
    ld a, e
    add b
    ld e, a
    ret nc
    inc d
    ret

; HL = zero-terminated text, B = column, C = row.
PrintAt:
    push hl
    call MapAddr
    pop hl
.next
    ld a, [hli]
    and a
    ret z
    ld [de], a
    inc de
    jr .next

; A = tile, B = column, C = row.
PutTile:
    push af
    call MapAddr
    pop af
    ld [de], a
    ret

; A = value 0..99, B = column, C = row.
Print2At:
    push af
    call MapAddr
    pop af
    ld b, 0
.tens
    cp 10
    jr c, .digits
    sub 10
    inc b
    jr .tens
.digits
    ld c, a
    ld a, b
    add "0"
    ld [de], a
    inc de
    ld a, c
    add "0"
    ld [de], a
    ret

; ---- controls ---------------------------------------------------------

ReadPad:
    ld a, $20
    ldh [P1], a
    call .sample
    ld b, a
    ld a, $10
    ldh [P1], a
    call .sample
    swap a
    or b
    ld b, a
    ld a, $30
    ldh [P1], a
    ld a, [wHeld]
    cpl
    and b
    ld [wKeys], a
    ld a, b
    ld [wHeld], a
    ret
.sample
    ldh a, [P1]
    ldh a, [P1]
    ldh a, [P1]
    ldh a, [P1]
    cpl
    and $0f
    ret

UpdateTitle:
    ld a, [wKeys]
    and KEY_A | KEY_START
    ret z
    jp StartGame

UpdateOver:
    ld a, [wKeys]
    and KEY_A | KEY_START
    jp nz, StartGame
    ld a, [wKeys]
    and KEY_B
    ret z
    jp SetupTitle

StartGame:
    ld a, MODE_PLAY
    ld [wMode], a
    ld a, 60
    ld [wSeconds], a
    ld [wClockTick], a
    ld a, 90
    ld [wFishTick], a
    xor a
    ld [wBiteTick], a
    ld [wBite], a
    ld [wScore], a
    ld a, 2
    ld [wPlayerSpot], a
    xor a
    ld [wFishSpot], a
    ld a, $5d
    ld [wRng], a
    call SetupPlay
    ret

UpdatePlay:
    call UpdateClock
    ld a, [wMode]
    cp MODE_PLAY
    ret nz
    call UpdateBite
    call UpdateFishTimer
    ld a, [wKeys]
    and KEY_RIGHT
    jr z, .left
    ld a, [wPlayerSpot]
    cp 4
    jr nc, .left
    call EraseCursor
    ld hl, wPlayerSpot
    inc [hl]
    call DrawCursor
.left
    ld a, [wKeys]
    and KEY_LEFT
    jr z, .reel
    ld a, [wPlayerSpot]
    and a
    jr z, .reel
    call EraseCursor
    ld hl, wPlayerSpot
    dec [hl]
    call DrawCursor
.reel
    ld a, [wKeys]
    and KEY_A
    ret z
    ld a, [wBite]
    and a
    jr z, .no_bite
    ld a, [wPlayerSpot]
    ld b, a
    ld a, [wFishSpot]
    cp b
    jr nz, .wrong_pool
    ld a, [wScore]
    cp 99
    jr nc, .caught
    inc a
    ld [wScore], a
.caught
    xor a
    ld [wBite], a
    ld [wBiteTick], a
    call DrawScore
    call DrawCaughtFish
    jp DrawBiteStatus
.wrong_pool
    ret
.no_bite
    ret

UpdateClock:
    ld hl, wClockTick
    dec [hl]
    ret nz
    ld [hl], 60
    ld hl, wSeconds
    dec [hl]
    call DrawTime
    ld a, [wSeconds]
    and a
    ret nz
    jp FinishGame

UpdateBite:
    ld a, [wBite]
    and a
    ret z
    ld hl, wBiteTick
    dec [hl]
    ret nz
    xor a
    ld [wBite], a
    jp DrawBiteStatus

UpdateFishTimer:
    ld hl, wFishTick
    dec [hl]
    ret nz
    ld [hl], 90
    call MoveFish
    ld a, 1
    ld [wBite], a
    ld a, 28
    ld [wBiteTick], a
    jp DrawBiteStatus

; Each pool is four tiles apart. Select a new pool with a small LFSR.
MoveFish:
    ld a, T_WAVE
    call PutFishTile
    ld a, [wRng]
    srl a
    jr nc, .store_rng
    xor $b8
.store_rng
    ld [wRng], a
    ld b, 5
.modulo
    cp b
    jr c, .new_spot
    sub b
    jr .modulo
.new_spot
    ld [wFishSpot], a
    ld a, T_FISH
    jp PutFishTile

FishAddress:
    add a
    add a
    add $42
    ld e, a
    ld d, $99
    ret

CursorAddress:
    add a
    add a
    add $82
    ld e, a
    ld d, $99
    ret

PutFishTile:
    ld b, a
    ld a, [wFishSpot]
    call FishAddress
    ld a, b
    ld [de], a
    ret

PutCursorTile:
    ld b, a
    ld a, [wPlayerSpot]
    call CursorAddress
    ld a, b
    ld [de], a
    ret

EraseCursor:
    xor a
    jp PutCursorTile

DrawCursor:
    ld a, T_ARROW
    jp PutCursorTile

DrawCaughtFish:
    ld a, T_CATCH
    jp PutFishTile

DrawBiteStatus:
    ld a, [wBite]
    and a
    ld a, "."
    jr z, .status
    ld a, "!"
.status
    ld [$99c7], a
    ret

DrawTime:
    ld a, [wSeconds]
    ld b, 8
    ld c, 2
    jp Print2At

DrawScore:
    ld a, [wScore]
    ld b, 9
    ld c, 3
    jp Print2At

FinishGame:
    ld a, [wBest]
    ld b, a
    ld a, [wScore]
    cp b
    jr c, .over
    jr z, .over
    ld [wBest], a
.over
    ld a, MODE_OVER
    ld [wMode], a
    jp SetupOver

; ---- screens ----------------------------------------------------------

SetupTitle:
    xor a
    ldh [LCDC], a
    call ClearMap
    ld hl, TextTitle
    ld b, 6
    ld c, 3
    call PrintAt
    ld hl, TextSubtitle
    ld b, 0
    ld c, 6
    call PrintAt
    ld hl, TextWatch
    ld b, 2
    ld c, 8
    call PrintAt
    ld hl, TextMoveFish
    ld b, 2
    ld c, 9
    call PrintAt
    ld hl, TextReel
    ld b, 2
    ld c, 10
    call PrintAt
    ld hl, TextStart
    ld b, 1
    ld c, 13
    call PrintAt
    ld hl, TextBest
    ld b, 3
    ld c, 15
    call PrintAt
    ld a, [wBest]
    ld b, 15
    ld c, 15
    call Print2At
    ld hl, TextCredit
    ld b, 2
    ld c, 17
    call PrintAt
    ld a, $91
    ldh [LCDC], a
    ret

SetupPlay:
    xor a
    ldh [LCDC], a
    call ClearMap
    ld hl, TextTitle
    ld b, 6
    ld c, 0
    call PrintAt
    ld hl, TextTime
    ld b, 2
    ld c, 2
    call PrintAt
    call DrawTime
    ld hl, TextScore
    ld b, 2
    ld c, 3
    call PrintAt
    call DrawScore
    ld hl, TextSky
    ld b, 6
    ld c, 5
    call PrintAt
    ld hl, TextLabels
    ld b, 2
    ld c, 7
    call PrintAt
    call DrawPonds
    call DrawFish
    call DrawCursor
    ld hl, TextStatus
    ld b, 1
    ld c, 14
    call PrintAt
    call DrawBiteStatus
    ld hl, TextMove
    ld b, 1
    ld c, 16
    call PrintAt
    ld hl, TextReelKey
    ld b, 1
    ld c, 17
    call PrintAt
    ld a, $91
    ldh [LCDC], a
    ret

SetupOver:
    xor a
    ldh [LCDC], a
    call ClearMap
    ld hl, TextTideOut
    ld b, 5
    ld c, 3
    call PrintAt
    ld hl, TextScore
    ld b, 3
    ld c, 7
    call PrintAt
    ld a, [wScore]
    ld b, 10
    ld c, 7
    call Print2At
    ld hl, TextBest
    ld b, 3
    ld c, 9
    call PrintAt
    ld a, [wBest]
    ld b, 15
    ld c, 9
    call Print2At
    ld hl, TextAgain
    ld b, 1
    ld c, 13
    call PrintAt
    ld hl, TextTitleKey
    ld b, 2
    ld c, 15
    call PrintAt
    ld hl, TextCredit
    ld b, 2
    ld c, 17
    call PrintAt
    ld a, $91
    ldh [LCDC], a
    ret

DrawPonds:
    ld b, 2
    ld a, 5
    ld [wPondCount], a
.next
    ld c, 10
    ld a, T_WAVE
    call PutTile
    ld a, b
    add 4
    ld b, a
    ld hl, wPondCount
    dec [hl]
    jr nz, .next
    ret

DrawFish:
    ld a, T_FISH
    jp PutFishTile

SECTION "Text", ROM0
TextTitle:    db "MOONPOOL", 0
TextSubtitle: db "A QUIET FISHING GAME", 0
TextWatch:    db "WATCH THE FISH", 0
TextMoveFish: db "MOVE TO ITS POOL", 0
TextReel:     db "REEL ON THE BITE", 0
TextStart:    db "A / START TO CAST", 0
TextBest:     db "BEST TODAY:", 0
TextCredit:   db "MADE WITH COPILOT", 0
TextTime:     db "TIME:", 0
TextScore:    db "CATCH:", 0
TextSky:      db "UNDER THE MOON", 0
TextLabels:   db "A   B   C   D   E", 0
TextStatus:   db "BITE:", 0
TextMove:     db "LEFT/RIGHT: MOVE", 0
TextReelKey:  db "A: REEL DURING BITE", 0
TextTideOut:  db "TIDE'S OUT", 0
TextAgain:    db "A/START: FISH AGAIN", 0
TextTitleKey: db "B: TITLE", 0

SECTION "PondCount", WRAM0
wPondCount: ds 1

INCLUDE "build/assets.inc"
