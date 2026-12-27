; TIDEGLASS  /  Made With Astra
; An original DMG puzzle cartridge for nitdmg.
INCLUDE "build/defs.inc"

DEF P1   EQU $ff00
DEF LCDC EQU $ff40
DEF STAT EQU $ff41
DEF LY   EQU $ff44
DEF BGP  EQU $ff47
DEF OBP0 EQU $ff48

DEF TITLE EQU 0
DEF PLAY  EQU 1
DEF WON   EQU 2
DEF MAP   EQU 3
DEF HELP  EQU 4
DEF ENDING EQU 5

DEF BUOY   EQU 1
DEF ROCK   EQU 2
DEF SOURCE EQU 3
DEF PRISM  EQU 4
DEF MIRROR EQU 6
DEF TWIN   EQU 8

SECTION "Frame", WRAM0[$c000]
wMap: ds 20*18

SECTION "Water", WRAM0[$c200]
wGrid: ds 256
wLight: ds 256
wUndo: ds 256

SECTION "Keeper", WRAM0[$c500]
wMode: ds 1
wFrom: ds 1
wLevel: ds 1
wLast: ds 1
wBest: ds 20
wCursor: ds 1
wPar: ds 1
wGoal: ds 1
wLit: ds 1
wMoves: ds 1
wPrism: ds 1
wSource: ds 1
wTick: ds 1
wHeld: ds 1
wKeys: ds 1
wScreen: ds 1
wX: ds 1
wY: ds 1
wRow: ds 1

; SRAM contains just the records, each backed by its one's complement.
; An interrupted update can only lose the record being replaced.
SECTION "Logbook", SRAM[$a000]
sRecords: ds 40
sStamp: ds 4

SECTION "Entry", ROM0[$100]
    nop
    jp Boot
    ds $150-@, 0

SECTION "Keeper code", ROM0[$150]
Boot:
    di
    ld sp, $e000
    call WaitBlank
    xor a
    ldh [LCDC], a
    ldh [$ff42], a
    ldh [$ff43], a
    ld hl, wMode
    ld b, 0
.clear
    ld [hli], a
    dec b
    jr nz, .clear
    ld hl, $fe00
    ld b, 160
.oam
    ld [hli], a
    dec b
    jr nz, .oam
    ld hl, Tiles
    ld de, $8000
    ld bc, 384*16
    call Copy
    ld a, $e4
    ldh [BGP], a
    ld a, $80
    ldh [$ff26], a
    ld a, $77
    ldh [$ff24], a
    ld a, $aa
    ldh [$ff25], a
    ld a, $0a
    ld [$0000], a
    call ReadRecords
    call TitleScreen
    ld a, [wScreen]
    ldh [LCDC], a

Loop:
    call WaitBlank
    ld a, [wScreen]
    ldh [LCDC], a
    ld hl, wTick
    inc [hl]
    call Sprites
    ; Let contacts settle after VBlank before latching a press. The LCD is
    ; busy with the current picture, and the new one goes to the other map.
.settle
    ldh a, [LY]
    cp 12
    jr nz, .settle
    call ReadPad
    ld a, [wKeys]
    and a
    jr z, Loop
    call Input
    jr Loop

WaitBlank:
    ldh a, [LY]
    cp 144
    jr nc, WaitBlank
.wait
    ldh a, [LY]
    cp 144
    jr c, .wait
    ret

; Edge-triggered input. Holding A through a screen change cannot turn a mirror.
ReadPad:
    ld a, $20
    ldh [P1], a
    call Sample
    ld b, a
    ld a, $10
    ldh [P1], a
    call Sample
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
Sample:
    REPT 5
        ldh a, [P1]
    ENDR
    cpl
    and $0f
    ret

Input:
    ld a, [wKeys]
    ld b, a
    ld a, [wMode]
    cp TITLE
    jr z, .title
    cp ENDING
    jr z, .end
    cp MAP
    jp z, MapInput
    cp HELP
    jr z, .help
    bit 6, b
    jp nz, SeaChart
    cp WON
    jr z, .won
    bit 7, b
    jr nz, .guide
    bit 5, b
    jp nz, Undo
    bit 4, b
    jr nz, Rotate
    jp Navigate
.title
    bit 5, b
    jr nz, .guide
    ld a, [wLast]
    ld [wLevel], a
    bit 6, b
    jp nz, SeaChart
    ld a, b
    and $90
    ret z
    call Chime
    jp StartLevel
.guide
    ld a, [wMode]
    ld [wFrom], a
    jp GuideScreen
.help
    bit 6, b
    jp nz, SeaChart
    ld a, b
    and $b0
    ret z
    ld a, [wFrom]
    and a
    jp z, TitleScreen
    bit 4, b
    jp nz, StartLevel
    jp Board
.won
    bit 5, b
    jp nz, StartLevel
    ld a, b
    and $90
    ret z
    ld hl, wLevel
    ld a, [hl]
    cp 19
    jp z, RollCredits
    inc [hl]
    jp StartLevel
.end
    bit 5, b
    jp nz, TitleScreen
    ld a, b
    and $d0
    ret z
    jp SeaChart

Rotate:
    ld a, [wMoves]
    cp 255
    ret z
    ld l, a
    ld h, HIGH(wUndo)
    ld a, [wCursor]
    ld [hl], a
    ld hl, wMoves
    inc [hl]
    call Click
    call Turn
    call Trace
    ld a, [wGoal]
    ld b, a
    ld a, [wLit]
    cp b
    jp nz, Board
    call Record
    call Chime
    jp ClearScreen

Undo:
    ld a, [wMoves]
    and a
    ret z
    dec a
    ld [wMoves], a
    ld l, a
    ld h, HIGH(wUndo)
    ld a, [hl]
    ld [wCursor], a
    call Drop
    call Turn
    call Trace
    jp Board

Navigate:
    call MirrorRecord
    ld a, [wKeys]
    and 15
    ret z
.find
    inc hl
    rrca
    jr nc, .find
    ld a, [hl]
    ld [wCursor], a
    call Tick
    jp Position

MapInput:
    bit 5, b
    jp nz, TitleScreen
    ld a, b
    and $90
    jp nz, StartLevel
    ld a, [wLevel]
    bit 0, b
    jr nz, .next
    bit 1, b
    jr nz, .previous
    bit 2, b
    jr nz, .up
    bit 3, b
    ret z
    add 5
    jr .try
.up
    sub 5
    ret c
    jr .try
.previous
    sub 1
    ret c
    jr .try
.next
    inc a
.try
    ld b, a
    ld a, [wLast]
    cp b
    ret c
    ld a, b
    ld [wLevel], a
    call Tick
    jp SeaChart

; Do not treat fresh, uninitialised battery RAM as a list of scores.
HasStamp:
    ld hl, sStamp
    ld de, .stamp
    ld b, 4
.byte
    ld a, [de]
    cp [hl]
    ret nz
    inc hl
    inc de
    dec b
    jr nz, .byte
    ret
.stamp
    db $54, $47, $4c, 1 ; TGL, format 1

ReadRecords:
    call HasStamp
    ret nz
    ld hl, sRecords
    ld de, wBest
    ld b, 20
.read
    ld a, [hli]
    ld c, a
    xor [hl]
    inc hl
    cp $ff
    jr nz, .unplayed
    ld a, c
    and a
    jr z, .unplayed
    ld [de], a
    inc e
    ld a, 21
    sub b
    cp 20
    ret z
    ld [wLast], a
    ld [wLevel], a
    dec b
    jr nz, .read
.unplayed
    ret

BestPointer:
    ld a, [wLevel]
    ld hl, wBest
    add l
    ld l, a
    ret

Record:
    call HasStamp
    jr z, .check
    ; Only initialise the logbook once the first harbor has been cleared.
    xor a
    ld hl, sRecords
    ld b, 40
.erase
    ld [hli], a
    dec b
    jr nz, .erase
    ld hl, HasStamp.stamp
    ld de, sStamp
    ld bc, 4
    call Copy
.check
    call BestPointer
    ld a, [wMoves]
    ld c, a
    ld a, [hl]
    and a
    jr z, .new
    cp c
    ret c
    ret z
.new
    ld [hl], c
    ld a, [wLevel]
    add a
    ld l, a
    ld h, HIGH(sRecords)
    ld a, c
    ld [hli], a
    cpl
    ld [hl], a
    ld a, [wLast]
    cp 19
    ret z
    ld hl, wLevel
    cp [hl]
    ret nz
    inc a
    ld [wLast], a
    ret

; Short hardware effects: a wooden clack, two cursor sounds, a bright bell.
Click:
    ld a, $3b
    ldh [$ff20], a
    ld a, $81
    ldh [$ff21], a
    ld a, $36
    ldh [$ff22], a
    ld a, $c0
    ldh [$ff23], a
    ret
Tick:
    ld b, $3b
    ld c, $42
    ld a, $b4
    jr Pulse
Drop:
    ld b, $76
    ld c, $72
    ld a, $32
    jr Pulse
Chime:
    ld b, $80
    ld c, $95
    ld a, $da
Pulse:
    ldh [$ff18], a
    ld a, b
    ldh [$ff16], a
    ld a, c
    ldh [$ff17], a
    ld a, $c6
    ldh [$ff19], a
    ret

INCLUDE "src/light.asm"
INCLUDE "src/draw.asm"

SECTION "Sea atlas", ROMX[$4000], BANK[1]
INCLUDE "build/assets.inc"
