; ECHO HOLLOW - Made with Grok
; An original DMG cave survey: sound a horn to see, gather the
; crystals that answer it, and find the mouth of each hollow.
INCLUDE "build/defs.inc"

P1   EQU $ff00
DIVR EQU $ff04
LCDC EQU $ff40
SCY  EQU $ff42
SCX  EQU $ff43
LY   EQU $ff44
DMA  EQU $ff46
BGP  EQU $ff47
OBP0 EQU $ff48
NR10 EQU $ff10
NR11 EQU $ff11
NR12 EQU $ff12
NR13 EQU $ff13
NR14 EQU $ff14
NR21 EQU $ff16
NR22 EQU $ff17
NR23 EQU $ff18
NR24 EQU $ff19
NR41 EQU $ff20
NR42 EQU $ff21
NR43 EQU $ff22
NR44 EQU $ff23
NR50 EQU $ff24
NR51 EQU $ff25
NR52 EQU $ff26

MODE_TITLE EQU 0
MODE_HELP  EQU 1
MODE_PLAY  EQU 2
MODE_CLEAR EQU 3
MODE_OVER  EQU 4
MODE_WIN   EQU 5

KEY_RIGHT  EQU $01
KEY_LEFT   EQU $02
KEY_UP     EQU $04
KEY_DOWN   EQU $08
KEY_A      EQU $10
KEY_B      EQU $20
KEY_SELECT EQU $40
KEY_START  EQU $80

MAXBAT  EQU 3
BATSIZE EQU 6
B_ON    EQU 0
B_X     EQU 1
B_Y     EQU 2
B_DIR   EQU 3
B_CHASE EQU 4
B_STEP  EQU 5

MAXCRYS  EQU 6
CRYSSIZE EQU 3
K_ON EQU 0
K_X  EQU 1
K_Y  EQU 2

OIL_MAX   EQU 160
OIL_PING  EQU 18
DARK_LOSE EQU 200

SECTION "ShadowOAM", WRAM0[$c000]
wOAM: ds 160

SECTION "Vars", WRAM0[$c100]
wMode::       ds 1
wPage:        ds 1
wSceneDirty:  ds 1
wFrame::      ds 2
wHeld:        ds 1
wKeys:        ds 1
wCave::       ds 1
wScore::      ds 2
wHiScore::    ds 2
wBestCave::   ds 1
wHearts::     ds 1
wOil::        ds 1
wGot::        ds 1
wNeed::       ds 1
wPaused::     ds 1
wPx::         ds 1
wPy::         ds 1
wDir:         ds 1
wWalk:        ds 1
wStep:        ds 1
wStepDX:      ds 1
wStepDY:      ds 1
wInvuln:      ds 1
wPingR:       ds 1
wPingX:       ds 1
wPingY:       ds 1
wFadeTick:    ds 1
wScan:        ds 2
wExitOpen::   ds 1
wExitX::      ds 1
wExitY::      ds 1
wDark::       ds 1
wOilTick:     ds 1
wWon::        ds 1
wRng:         ds 2
wSeqPtr:      ds 2
wSeqStart:    ds 2
wSeqWait:     ds 1
wSeqLoop:     ds 1
wSeqActive:   ds 1
wTmp:         ds 4
wBats::       ds MAXBAT * BATSIZE
wCrys::       ds MAXCRYS * CRYSSIZE
wLight::      ds CAVE_TILES
wWalls::      ds CAVE_TILES
wView::       ds CAVE_TILES
wViewRow:     ds 1
wFadeAt:      ds 2
wHudHearts:   ds 1
wHudOil:      ds 1
wHudGot:      ds 1
wHudCave:     ds 1
wCrMap:       ds CAVE_TILES

SECTION "Save", SRAM[$a000]
sStamp:  ds 4
sHi:     ds 2
sHiInv:  ds 2
sCave:   ds 1
sCaveInv: ds 1

SECTION "Entry", ROM0[$100]
    nop
    jp Boot
    ds $150 - @, 0

SECTION "Main", ROM0[$150]
Attribution:
    db "ECHO HOLLOW - Made with Grok", 0

Boot:
    di
    ld sp, $e000
    call WaitFrame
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
    ld hl, DMACode
    ld de, $ff80
    ld bc, DMAEnd - DMACode
    call Copy
    xor a
    ldh [SCX], a
    ldh [SCY], a
    ld a, $e4
    ldh [BGP], a
    ldh [OBP0], a
    ld a, $80
    ldh [NR52], a
    ld a, $77
    ldh [NR50], a
    ld a, $ff
    ldh [NR51], a
    ld a, $71
    ld [wRng], a
    ld a, $c3
    ld [wRng + 1], a
    call LoadSave
    ld a, MODE_TITLE
    ld [wMode], a
    ld a, 1
    ld [wSceneDirty], a
    call SetupScene

MainLoop:
    call WaitFrame
    ld hl, wFrame
    inc [hl]
    jr nz, .framed
    inc hl
    inc [hl]
.framed
    ld a, [wSceneDirty]
    and a
    call nz, SetupScene
    ld a, [wMode]
    cp MODE_PLAY
    jr nz, .noplay
    call BlitView
    call DrawHudMaybe
.noplay
    call $ff80
    call ReadPad
    call SeqTick
    ld a, [wMode]
    cp MODE_TITLE
    jr z, .title
    cp MODE_HELP
    jr z, .help
    cp MODE_PLAY
    jr z, .play
    cp MODE_CLEAR
    jr z, .clear
    cp MODE_OVER
    jr z, .over
    jr .win
.title
    call UpdateTitle
    jr .done
.help
    call UpdateHelp
    jr .done
.play
    call UpdatePlay
    jr .done
.clear
    call UpdateClear
    jr .done
.over
    call UpdateOver
    jr .done
.win
    call UpdateWin
.done
    call BuildOAM
    jp MainLoop

WaitFrame:
    ldh a, [LY]
    cp 144
    jr nc, WaitFrame
.wait
    ldh a, [LY]
    cp 144
    jr c, .wait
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

CopyMap:
    ld de, $9800
    ld b, 18
.rows
    ld c, 20
.cols
    ld a, [hli]
    ld [de], a
    inc de
    dec c
    jr nz, .cols
    ld a, e
    add 12
    ld e, a
    jr nc, .next
    inc d
.next
    dec b
    jr nz, .rows
    ret

FillMap:
    ld d, a
    ld hl, $9800
    ld b, 18
.rows
    ld c, 20
.cols
    ld a, d
    ld [hli], a
    dec c
    jr nz, .cols
    ld a, l
    add 12
    ld l, a
    jr nc, .next
    inc h
.next
    dec b
    jr nz, .rows
    ret

; DE = tilemap address of column B, row C
MapAddr:
    ld de, $9800
    ld a, c
    and a
    jr z, .col
.rows
    ld a, e
    add 32
    ld e, a
    jr nc, .nc
    inc d
.nc
    dec c
    jr nz, .rows
.col
    ld a, e
    add b
    ld e, a
    ret nc
    inc d
    ret

PrintStr:
    ld a, [hli]
    and a
    ret z
    ld [de], a
    inc de
    jr PrintStr

PrintAt:
    push hl
    call MapAddr
    pop hl
    jr PrintStr

PrintNum2:
    ld c, "0" - 1
.tens
    inc c
    sub 10
    jr nc, .tens
    add 10
    ld b, a
    ld a, c
    ld [hli], a
    ld a, b
    add "0"
    ld [hl], a
    ret

PrintNum5:
    ld a, [wTmp]
    ld l, a
    ld a, [wTmp + 1]
    ld h, a
    ld bc, -10000
    call .digit
    ld bc, -1000
    call .digit
    ld bc, -100
    call .digit
    ld bc, -10
    call .digit
    ld a, l
    add "0"
    ld [de], a
    ret
.digit
    ld a, "0" - 1
.loop
    inc a
    add hl, bc
    jr c, .loop
    push af
    ld a, b
    cpl
    ld b, a
    ld a, c
    cpl
    ld c, a
    inc bc
    add hl, bc
    pop af
    ld [de], a
    inc de
    ret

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

RngNext:
    ld a, [wRng]
    ld l, a
    ld a, [wRng + 1]
    ld h, a
    srl h
    rr l
    jr nc, .done
    ld a, h
    xor $b4
    ld h, a
.done
    ld a, l
    ld [wRng], a
    ld a, h
    ld [wRng + 1], a
    xor l
    ret

DMACode:
    ld a, $c0
    ldh [DMA], a
    ld a, 40
.wait
    dec a
    jr nz, .wait
    ret
DMAEnd:

; ---- sound ------------------------------------------------------------

SeqStart:
    ld a, l
    ld [wSeqPtr], a
    ld [wSeqStart], a
    ld a, h
    ld [wSeqPtr + 1], a
    ld [wSeqStart + 1], a
    xor a
    ld [wSeqWait], a
    ld a, 1
    ld [wSeqActive], a
    ret

SeqTick:
    ld a, [wSeqActive]
    and a
    ret z
    ld a, [wSeqWait]
    and a
    jr z, .next
    dec a
    ld [wSeqWait], a
    ret
.next
    ld a, [wSeqPtr]
    ld l, a
    ld a, [wSeqPtr + 1]
    ld h, a
    ld a, [hli]
    ld e, a
    ld a, [hli]
    ld d, a
    cp $ff
    jr nz, .play
    ld a, e
    cp $ff
    jr nz, .play
    ld a, [wSeqLoop]
    and a
    jr nz, .loop
    xor a
    ld [wSeqActive], a
    ret
.loop
    ld a, [wSeqStart]
    ld [wSeqPtr], a
    ld a, [wSeqStart + 1]
    ld [wSeqPtr + 1], a
    jr SeqTick
.play
    ld a, [hli]
    ld [wSeqWait], a
    ld a, l
    ld [wSeqPtr], a
    ld a, h
    ld [wSeqPtr + 1], a
    ld a, d
    or e
    ret z
    xor a
    ldh [NR10], a
    ld a, $80
    ldh [NR11], a
    ld a, $a3
    ldh [NR12], a
    ld a, e
    ldh [NR13], a
    ld a, d
    or $80
    ldh [NR14], a
    ret

SfxPing:
    ld a, $1d
    ldh [NR10], a
    ld a, $80
    ldh [NR11], a
    ld a, $f2
    ldh [NR12], a
    ld a, $40
    ldh [NR13], a
    ld a, $86
    ldh [NR14], a
    ld a, $00
    ldh [NR41], a
    ld a, $81
    ldh [NR42], a
    ld a, $54
    ldh [NR43], a
    ld a, $80
    ldh [NR44], a
    ret

SfxGet:
    ld a, $80
    ldh [NR21], a
    ld a, $c2
    ldh [NR22], a
    ld a, $06
    ldh [NR23], a
    ld a, $87
    ldh [NR24], a
    ret

SfxHurt:
    xor a
    ldh [NR10], a
    ld a, $00
    ldh [NR11], a
    ld a, $f4
    ldh [NR12], a
    ld a, $20
    ldh [NR13], a
    ld a, $84
    ldh [NR14], a
    ret

SfxOpen:
    ld a, $80
    ldh [NR21], a
    ld a, $a3
    ldh [NR22], a
    ld a, $c0
    ldh [NR23], a
    ld a, $87
    ldh [NR24], a
    ret

NOTE_C4 EQU 1547
NOTE_D4 EQU 1602
NOTE_E4 EQU 1650
NOTE_G4 EQU 1714
NOTE_A4 EQU 1750
NOTE_C5 EQU 1798
NOTE_E5 EQU 1849
NOTE_G5 EQU 1881
NOTE_A5 EQU 1899

MusicTitle:
    dw NOTE_A4
    db 18
    dw NOTE_E4
    db 18
    dw NOTE_G4
    db 18
    dw NOTE_C5
    db 28
    dw 0
    db 10
    dw NOTE_A4
    db 18
    dw NOTE_G4
    db 18
    dw NOTE_E4
    db 18
    dw NOTE_D4
    db 28
    dw $ffff

MusicWin:
    dw NOTE_C5
    db 12
    dw NOTE_E5
    db 12
    dw NOTE_G5
    db 12
    dw NOTE_A5
    db 24
    dw NOTE_G5
    db 12
    dw NOTE_E5
    db 12
    dw NOTE_C5
    db 36
    dw $ffff

; ---- battery ----------------------------------------------------------

LoadSave:
    ld a, $0a
    ld [$0000], a
    ld hl, sStamp
    ld a, [hli]
    cp "E"
    jr nz, .none
    ld a, [hli]
    cp "C"
    jr nz, .none
    ld a, [hli]
    cp "H"
    jr nz, .none
    ld a, [hli]
    cp "O"
    jr nz, .none
    ld a, [sHi]
    ld b, a
    ld a, [sHiInv]
    xor b
    cp $ff
    jr nz, .none
    ld a, [sHi + 1]
    ld b, a
    ld a, [sHiInv + 1]
    xor b
    cp $ff
    jr nz, .none
    ld a, [sHi]
    ld [wHiScore], a
    ld a, [sHi + 1]
    ld [wHiScore + 1], a
    ld a, [sCave]
    ld b, a
    ld a, [sCaveInv]
    xor b
    cp $ff
    jr nz, .off
    ld a, b
    ld [wBestCave], a
.off
    xor a
    ld [$0000], a
    ret
.none
    xor a
    ld [wHiScore], a
    ld [wHiScore + 1], a
    ld [wBestCave], a
    jr .off

SaveScores:
    xor a
    ld [wTmp + 3], a
    ld a, [wScore]
    ld l, a
    ld a, [wScore + 1]
    ld h, a
    ld a, [wHiScore]
    ld e, a
    ld a, [wHiScore + 1]
    ld d, a
    ld a, h
    cp d
    jr c, .cave
    jr nz, .newhi
    ld a, l
    cp e
    jr z, .cave
    jr c, .cave
.newhi
    ld a, l
    ld [wHiScore], a
    ld a, h
    ld [wHiScore + 1], a
    ld a, 1
    ld [wTmp + 3], a
.cave
    ld a, [wCave]
    ld b, a
    ld a, [wBestCave]
    cp b
    jr nc, .maybe
    ld a, b
    ld [wBestCave], a
    ld a, 1
    ld [wTmp + 3], a
.maybe
    ld a, [wTmp + 3]
    and a
    ret z
    ld a, $0a
    ld [$0000], a
    ld a, "E"
    ld [sStamp], a
    ld a, "C"
    ld [sStamp + 1], a
    ld a, "H"
    ld [sStamp + 2], a
    ld a, "O"
    ld [sStamp + 3], a
    ld a, [wHiScore]
    ld [sHi], a
    cpl
    ld [sHiInv], a
    ld a, [wHiScore + 1]
    ld [sHi + 1], a
    cpl
    ld [sHiInv + 1], a
    ld a, [wBestCave]
    ld [sCave], a
    cpl
    ld [sCaveInv], a
    xor a
    ld [$0000], a
    ret

AddScore:
    ld a, [wScore]
    add e
    ld [wScore], a
    ld a, [wScore + 1]
    adc d
    ld [wScore + 1], a
    ret

ChangeMode:
    ld [wMode], a
    ld a, 1
    ld [wSceneDirty], a
    ret

; ---- scenes -----------------------------------------------------------

SetupScene:
    xor a
    ld [wSceneDirty], a
    ldh [LCDC], a
    ld a, [wMode]
    cp MODE_TITLE
    jp z, SetupTitle
    cp MODE_HELP
    jp z, SetupHelp
    cp MODE_PLAY
    jp z, SetupPlay
    cp MODE_CLEAR
    jp z, SetupClear
    cp MODE_OVER
    jp z, SetupOver
    jp SetupWin

LoadBaseTiles:
    ld hl, Tiles
    ld de, $8000
    ld bc, TILES_LEN
    jp Copy

SetupTitle:
    call LoadBaseTiles
    ld hl, TitleTiles
    ld de, $8800
    ld bc, TITLE_LEN
    call Copy
    ld hl, TitleMap
    call CopyMap
    ld hl, TextStart
    ld b, 4
    ld c, 14
    call PrintAt
    ld hl, TextHelp
    ld b, 5
    ld c, 16
    call PrintAt
    ld hl, TextMade
    ld b, 3
    ld c, 17
    call PrintAt
    ld a, [wHiScore]
    ld [wTmp], a
    ld a, [wHiScore + 1]
    ld [wTmp + 1], a
    ld de, $9800 + 32 * 15 + 12
    call PrintNum5
    ld hl, TextBest
    ld b, 2
    ld c, 15
    call PrintAt
    ld hl, MusicTitle
    ld a, 1
    ld [wSeqLoop], a
    call SeqStart
    ld a, $93
    ldh [LCDC], a
    ret

SetupHelp:
    call LoadBaseTiles
    ld a, T_HUD
    call FillMap
    ld hl, TextHelpTitle
    ld b, 4
    ld c, 1
    call PrintAt
    ld hl, TextH1
    ld b, 0
    ld c, 3
    call PrintAt
    ld hl, TextH2
    ld b, 0
    ld c, 5
    call PrintAt
    ld hl, TextH3
    ld b, 0
    ld c, 7
    call PrintAt
    ld hl, TextH4
    ld b, 0
    ld c, 9
    call PrintAt
    ld hl, TextH5
    ld b, 0
    ld c, 11
    call PrintAt
    ld hl, TextH6
    ld b, 0
    ld c, 13
    call PrintAt
    ld hl, TextBack
    ld b, 3
    ld c, 16
    call PrintAt
    ld a, $93
    ldh [LCDC], a
    ret

SetupPlay:
    call LoadBaseTiles
    call LoadCave
    call Lantern
    call PaintCave
    call BuildView
    xor a
    ld [wViewRow], a
    ld a, $ff
    ld [wHudHearts], a
    call DrawHud
    xor a
    ld [wPaused], a
    ld [wPingR], a
    ld [wDark], a
    ld [wInvuln], a
    ld a, 12
    ld [wFadeTick], a
    ld a, OIL_MAX
    ld [wOil], a
    ld hl, MusicTitle
    ld a, 1
    ld [wSeqLoop], a
    call SeqStart
    ld a, $93
    ldh [LCDC], a
    ret

SetupClear:
    call LoadBaseTiles
    ld a, T_HUD
    call FillMap
    ld hl, TextClear
    ld b, 4
    ld c, 5
    call PrintAt
    ld hl, TextNext
    ld b, 3
    ld c, 10
    call PrintAt
    ld a, [wScore]
    ld [wTmp], a
    ld a, [wScore + 1]
    ld [wTmp + 1], a
    ld de, $9800 + 32 * 8 + 7
    call PrintNum5
    call SaveScores
    ld a, $93
    ldh [LCDC], a
    ret

SetupOver:
    call LoadBaseTiles
    ld a, T_HUD
    call FillMap
    ld hl, TextLost
    ld b, 2
    ld c, 5
    call PrintAt
    ld hl, TextRetry
    ld b, 2
    ld c, 10
    call PrintAt
    ld hl, TextTitle
    ld b, 3
    ld c, 12
    call PrintAt
    call SaveScores
    xor a
    ld [wSeqActive], a
    call SfxHurt
    ld a, $93
    ldh [LCDC], a
    ret

SetupWin:
    call LoadBaseTiles
    ld a, T_HUD
    call FillMap
    ld hl, TextWin
    ld b, 3
    ld c, 4
    call PrintAt
    ld hl, TextWin2
    ld b, 2
    ld c, 6
    call PrintAt
    ld a, [wScore]
    ld [wTmp], a
    ld a, [wScore + 1]
    ld [wTmp + 1], a
    ld de, $9800 + 32 * 9 + 7
    call PrintNum5
    ld hl, TextMade
    ld b, 3
    ld c, 14
    call PrintAt
    ld hl, TextTitle
    ld b, 3
    ld c, 16
    call PrintAt
    call SaveScores
    ld hl, MusicWin
    xor a
    ld [wSeqLoop], a
    call SeqStart
    ld a, 1
    ld [wWon], a
    ld a, $93
    ldh [LCDC], a
    ret

; ---- cave load and paint ---------------------------------------------

; HL = CaveWalls + cave * 320
CaveWallPtr:
    ld a, [wCave]
    dec a
    ld h, 0
    ld l, a
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld d, h
    ld e, l
    add hl, hl
    add hl, hl
    add hl, de
    ld de, CaveWalls
    add hl, de
    ret

; HL = CaveMeta + cave * 24
CaveMetaPtr:
    ld a, [wCave]
    dec a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    ld d, h
    ld e, l
    add hl, hl
    add hl, de
    ld de, CaveMeta
    add hl, de
    ret

LoadCave:
    call CaveWallPtr
    ld de, wWalls
    ld bc, CAVE_TILES
    call Copy
    ld hl, wLight
    ld bc, CAVE_TILES
.dark
    xor a
    ld [hli], a
    dec bc
    ld a, b
    or c
    jr nz, .dark
    call CaveMetaPtr
    ld a, [hli]
    ld [wTmp], a
    ld a, [hli]
    ld [wTmp + 1], a
    ld a, [wTmp]
    add a
    add a
    add a
    ld [wPx], a
    ld a, [wTmp + 1]
    add a
    add a
    add a
    add 16
    ld [wPy], a
    ld a, [hli]
    ld [wExitX], a
    ld a, [hli]
    ld [wExitY], a
    ld a, [hli]
    ld [wNeed], a
    ld a, [hli]
    ld [wTmp + 2], a
    xor a
    ld [wGot], a
    ld [wExitOpen], a
    ld [wDir], a
    ld [wStep], a
    push hl
    ld hl, wCrMap
    ld bc, CAVE_TILES
.zmap
    xor a
    ld [hli], a
    dec bc
    ld a, b
    or c
    jr nz, .zmap
    pop hl
    push hl
    ld hl, wCrys
    ld b, MAXCRYS * CRYSSIZE
.zcr
    xor a
    ld [hli], a
    dec b
    jr nz, .zcr
    pop hl
    ld a, [wNeed]
    ld b, a
    ld de, wCrys
.crys
    ld a, b
    and a
    jr z, .bats
    ld a, 1
    ld [de], a
    inc de
    ld a, [hli]
    ld [de], a
    ld [wTmp], a
    inc de
    ld a, [hli]
    ld [de], a
    ld [wTmp + 1], a
    inc de
    push bc
    push de
    push hl
    ld a, [wTmp]
    ld b, a
    ld a, [wTmp + 1]
    ld c, a
    call TileIndex
    ld de, wCrMap
    add hl, de
    ld a, 1
    ld [hl], a
    pop hl
    pop de
    pop bc
    dec b
    jr .crys
.bats
    ; skip unused crystal slots already consumed? meta always has 6 pairs
    ld a, [wNeed]
    ld b, a
    ld a, MAXCRYS
    sub b
    add a
    ld e, a
    ld d, 0
    add hl, de
    push hl
    ld hl, wBats
    ld b, MAXBAT * BATSIZE
.zbat
    xor a
    ld [hli], a
    dec b
    jr nz, .zbat
    pop hl
    ld a, [wTmp + 2]
    ld b, a
    ld de, wBats
.bat
    ld a, b
    and a
    ret z
    ld a, 1
    ld [de], a
    inc de
    ld a, [hli]
    add a
    add a
    add a
    ld [de], a
    inc de
    ld a, [hli]
    add a
    add a
    add a
    add 16
    ld [de], a
    inc de
    xor a
    ld [de], a
    inc de
    ld [de], a
    inc de
    ld [de], a
    inc de
    dec b
    jr .bat

; tile index from cave col B, row C -> HL
TileIndex:
    ld l, c
    ld h, 0
    add hl, hl
    add hl, hl
    ld d, h
    ld e, l
    add hl, hl
    add hl, hl
    add hl, de
    ld e, b
    ld d, 0
    add hl, de
    ret

LightAt:
    call TileIndex
    ld de, wLight
    add hl, de
    ld a, [hl]
    ret

WallAt:
    call TileIndex
    ld de, wWalls
    add hl, de
    ld a, [hl]
    ret

; A = tile id for cave cell B,C
CellTile:
    call LightAt
    and a
    jr nz, .lit
    ld a, T_FOG
    ret
.lit
    ld [wTmp + 3], a
    call WallAt
    and a
    jr z, .floor
    ld a, [wTmp + 3]
    cp 5
    ld a, T_WALL
    jr nc, .wk
    ld a, T_WALL + 3
.wk
    ld d, a
    ld a, b
    add c
.mod3
    cp 3
    jr c, .wok
    sub 3
    jr .mod3
.wok
    add d
    ret
.floor
    ld a, [wExitX]
    cp b
    jr nz, .cr
    ld a, [wExitY]
    cp c
    jr nz, .cr
    ld a, [wExitOpen]
    and a
    jr z, .closed
    ld a, [wTmp + 3]
    cp 5
    ld a, T_EXIT_O
    ret nc
    ld a, T_EXIT_O + 1
    ret
.closed
    ld a, [wTmp + 3]
    cp 5
    ld a, T_EXIT_C
    ret nc
    ld a, T_EXIT_C + 1
    ret
.cr
    push bc
    call TileIndex
    ld de, wCrMap
    add hl, de
    ld a, [hl]
    pop bc
    and a
    jr z, .fl
    ld a, [wTmp + 3]
    cp 5
    ld a, T_CRYS
    ret nc
    ld a, T_CRYS + 1
    ret
.fl
    ld a, b
    add a
    add a
    add c
    and 1
    ld d, a
    ld a, [wTmp + 3]
    cp 5
    ld a, T_FLOOR
    jr nc, .fs
    ld a, T_FLOOR + 2
.fs
    add d
    ret

; Z clear if a live crystal sits on B,C
CrysHere:
    ld hl, wCrys
    ld d, MAXCRYS
.loop
    ld a, [hli]
    and a
    jr z, .skip
    ld a, [hli]
    cp b
    jr nz, .n1
    ld a, [hl]
    cp c
    jr z, .yes
.n1
    inc hl
    dec d
    jr nz, .loop
    xor a
    ret
.skip
    inc hl
    inc hl
    dec d
    jr nz, .loop
    xor a
    ret
.yes
    ld a, 1
    and a
    ret

PaintCave:
    ld c, 0
.rows
    ld b, 0
.cols
    push bc
    call CellTile
    pop bc
    push bc
    push af
    ld a, c
    add 2
    ld c, a
    call MapAddr
    pop af
    ld [de], a
    pop bc
    inc b
    ld a, b
    cp 20
    jr nz, .cols
    inc c
    ld a, c
    cp 16
    jr nz, .rows
    ret

; fill two rows of wView from the current light, walls and crystals
BuildView:
    ld a, [wViewRow]
    ld c, a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    ld d, h
    ld e, l
    add hl, hl
    add hl, hl
    add hl, de
    ld de, wView
    add hl, de
    ld b, 2
.rows
    push bc
    ld b, 0
.cols
    push bc
    push hl
    call CellTile
    pop hl
    ld [hli], a
    pop bc
    inc b
    ld a, b
    cp 20
    jr nz, .cols
    pop bc
    inc c
    dec b
    jr nz, .rows
    ret

; copy four cave rows of wView into the tilemap
BlitView:
    ld a, [wViewRow]
    ld c, a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    ld d, h
    ld e, l
    add hl, hl
    add hl, hl
    add hl, de
    ld de, wView
    add hl, de
    ld a, c
    add 2
    ld c, a
    ld b, 0
    push hl
    call MapAddr
    pop hl
    ld b, 2
.rows
    ld c, 20
.cols
    ld a, [hli]
    ld [de], a
    inc de
    dec c
    jr nz, .cols
    ld a, e
    add 12
    ld e, a
    jr nc, .next
    inc d
.next
    dec b
    jr nz, .rows
    ld a, [wViewRow]
    add 2
    cp 16
    jr c, .keep
    xor a
.keep
    ld [wViewRow], a
    ret

; rewrite up to 32 cave cells whose picture may have changed
FlushLight:
    ld a, [wMode]
    cp MODE_PLAY
    ret nz
    ld a, [wScan]
    ld l, a
    ld a, [wScan + 1]
    ld h, a
    ld b, 32
.loop
    ld a, h
    cp HIGH(CAVE_TILES)
    jr c, .go
    jr nz, .reset
    ld a, l
    cp LOW(CAVE_TILES)
    jr c, .go
.reset
    ld hl, 0
.go
    push bc
    push hl
    ld a, l
    ld c, a
    ld a, h
    ld b, a
    ; div 20 -> row, rem -> col. 320 is small: subtract.
    ld d, 0
.div
    ld a, c
    sub 20
    ld e, a
    ld a, b
    sbc 0
    jr c, .got
    ld b, a
    ld c, e
    inc d
    jr .div
.got
    ld b, c
    ld c, d
    push bc
    call CellTile
    pop bc
    push af
    ld a, c
    add 2
    ld c, a
    call MapAddr
    pop af
    ld [de], a
    pop hl
    inc hl
    pop bc
    dec b
    jr nz, .loop
    ld a, l
    ld [wScan], a
    ld a, h
    ld [wScan + 1], a
    ret

DrawHudMaybe:
    ld a, [wHearts]
    ld b, a
    ld a, [wHudHearts]
    cp b
    jr nz, DrawHud
    ld a, [wOil]
    ld b, a
    ld a, [wHudOil]
    cp b
    jr nz, DrawHud
    ld a, [wGot]
    ld b, a
    ld a, [wHudGot]
    cp b
    jr nz, DrawHud
    ld a, [wCave]
    ld b, a
    ld a, [wHudCave]
    cp b
    ret z

DrawHud:
    ld a, [wHearts]
    ld [wHudHearts], a
    ld a, [wOil]
    ld [wHudOil], a
    ld a, [wGot]
    ld [wHudGot], a
    ld a, [wCave]
    ld [wHudCave], a
    ld hl, $9800
    ld b, 20
    ld a, T_HUD
.h0
    ld [hli], a
    dec b
    jr nz, .h0
    ld hl, $9800 + 32
    ld b, 20
.h1
    ld a, T_HUD
    ld [hli], a
    dec b
    jr nz, .h1
    ld a, [wHearts]
    ld b, a
    ld hl, $9800
    ld c, 3
.ht
    ld a, b
    and a
    ld a, T_HEART
    jr nz, .hf
    ld a, T_HEART_E
    jr .hs
.hf
    dec b
.hs
    ld [hli], a
    dec c
    jr nz, .ht
    ld a, [wOil]
    ld c, a
    ld hl, $9800 + 5
    ld b, 8
.oil
    ld a, c
    cp 20
    ld a, T_OIL_F
    jr nc, .of
    ld a, T_OIL_E
    jr .os
.of
    ld a, c
    sub 20
    ld c, a
    ld a, T_OIL_F
.os
    ld [hli], a
    dec b
    jr nz, .oil
    ld hl, $9800 + 14
    ld a, "C"
    ld [hli], a
    ld a, [wGot]
    add "0"
    ld [hli], a
    ld a, "/"
    ld [hli], a
    ld a, [wNeed]
    add "0"
    ld [hl], a
    ld hl, $9800 + 32 + 1
    ld a, "H"
    ld [hli], a
    ld a, "O"
    ld [hli], a
    ld a, "L"
    ld [hli], a
    ld a, "L"
    ld [hli], a
    ld a, "O"
    ld [hli], a
    ld a, "W"
    ld [hli], a
    inc hl
    ld a, [wCave]
    add "0"
    ld [hl], a
    ret

; ---- play -------------------------------------------------------------

UpdateTitle:
    ld a, [wKeys]
    bit 7, a
    jr z, .b
    ld a, 1
    ld [wCave], a
    xor a
    ld [wScore], a
    ld [wScore + 1], a
    ld [wWon], a
    ld a, 3
    ld [wHearts], a
    ld a, MODE_PLAY
    jp ChangeMode
.b
    ld a, [wKeys]
    bit 5, a
    ret z
    ld a, MODE_HELP
    jp ChangeMode

UpdateHelp:
    ld a, [wKeys]
    and KEY_A | KEY_B | KEY_START
    ret z
    ld a, MODE_TITLE
    jp ChangeMode

UpdateClear:
    ld a, [wKeys]
    and KEY_A | KEY_START
    ret z
    ld a, [wCave]
    inc a
    ld [wCave], a
    cp CAVE_COUNT + 1
    jr c, .next
    ld a, MODE_WIN
    jp ChangeMode
.next
    ld a, MODE_PLAY
    jp ChangeMode

UpdateOver:
    ld a, [wKeys]
    bit 4, a
    jr z, .sel
    ld a, 3
    ld [wHearts], a
    ld a, MODE_PLAY
    jp ChangeMode
.sel
    ld a, [wKeys]
    and KEY_B | KEY_START | KEY_SELECT
    ret z
    ld a, MODE_TITLE
    jp ChangeMode

UpdateWin:
    ld a, [wKeys]
    and KEY_A | KEY_B | KEY_START
    ret z
    ld a, MODE_TITLE
    jp ChangeMode

UpdatePlay:
    ld a, [wKeys]
    bit 7, a
    jr z, .npause
    ld a, [wPaused]
    xor 1
    ld [wPaused], a
    ret
.npause
    ld a, [wPaused]
    and a
    jr z, .run
    ld a, [wKeys]
    bit 6, a
    ret z
    ld a, MODE_TITLE
    jp ChangeMode
.run
    call TickOil
    call TickPing
    call TickFade
    call Lantern
    call MovePlayer
    call BuildView
    call MoveBats
    call Collect
    call Hurt
    ld a, [wHearts]
    and a
    jr z, .dead
    ld a, [wDark]
    cp DARK_LOSE
    jr c, .exit
.dead
    ld a, MODE_OVER
    jp ChangeMode
.exit
    ld a, [wExitOpen]
    and a
    ret z
    ld a, [wPx]
    add 4
    srl a
    srl a
    srl a
    ld b, a
    ld a, [wPy]
    add 4
    sub 16
    srl a
    srl a
    srl a
    ld c, a
    ld a, [wExitX]
    cp b
    ret nz
    ld a, [wExitY]
    cp c
    ret nz
    ld de, 200
    call AddScore
    ld a, [wHearts]
    cp 3
    jr nc, .full
    inc a
    ld [wHearts], a
.full
    ld a, [wHearts]
    ld e, a
    ld d, 0
    ld a, e
    add a
    add a
    add e
    ld e, a
    ld d, 0
    ld a, e
    add a
    add a
    ld e, a
    call AddScore
    ld a, MODE_CLEAR
    jp ChangeMode

TickOil:
    ld a, [wOil]
    and a
    jr nz, .drain
    ld a, [wDark]
    inc a
    ld [wDark], a
    ret
.drain
    xor a
    ld [wDark], a
    ld a, [wOilTick]
    inc a
    ld [wOilTick], a
    cp 18
    ret c
    xor a
    ld [wOilTick], a
    ld a, [wOil]
    dec a
    ld [wOil], a
    ret

TickPing:
    ld a, [wKeys]
    bit 4, a
    jr z, .grow
    ld a, [wPingR]
    and a
    jr nz, .grow
    ld a, [wOil]
    cp OIL_PING
    jr c, .grow
    sub OIL_PING
    ld [wOil], a
    ld a, [wPx]
    add 4
    srl a
    srl a
    srl a
    ld [wPingX], a
    ld a, [wPy]
    add 4
    sub 16
    srl a
    srl a
    srl a
    ld [wPingY], a
    ld a, 1
    ld [wPingR], a
    call SfxPing
    call WakeBats
.grow
    ld a, [wPingR]
    and a
    ret z
    call LightRing
    ld a, [wPingR]
    inc a
    ld [wPingR], a
    cp 8
    ret c
    xor a
    ld [wPingR], a
    ret

; light tiles whose Chebyshev distance from the ping is wPingR-1 or less
; (called with the radius just used). Light value 3.
LightRing:
    ld c, 0
.rows
    ld b, 0
.cols
    ld a, [wPingX]
    sub b
    jr nc, .dx
    cpl
    inc a
.dx
    ld d, a
    ld a, [wPingY]
    sub c
    jr nc, .dy
    cpl
    inc a
.dy
    cp d
    jr nc, .mx
    ld a, d
.mx
    ld d, a
    ld a, [wPingR]
    dec a
    cp d
    jr c, .next
    push bc
    call TileIndex
    ld de, wLight
    add hl, de
    ld a, 12
    ld [hl], a
    pop bc
.next
    inc b
    ld a, b
    cp 20
    jr nz, .cols
    inc c
    ld a, c
    cp 16
    jr nz, .rows
    ret

; keep a small lantern glow on the surveyor's tile and its neighbours
Lantern:
    ld a, [wPx]
    add 4
    srl a
    srl a
    srl a
    ld [wTmp], a
    ld a, [wPy]
    add 4
    sub 16
    srl a
    srl a
    srl a
    ld [wTmp + 1], a
    ld a, [wTmp + 1]
    dec a
    ld c, a
    ld d, 3
.rows
    ld a, [wTmp]
    dec a
    ld b, a
    ld e, 3
.cols
    ld a, b
    cp 20
    jr nc, .next
    ld a, c
    cp 16
    jr nc, .next
    push bc
    push de
    call TileIndex
    ld de, wLight
    add hl, de
    ld a, [hl]
    cp 8
    jr nc, .keep
    ld a, 8
    ld [hl], a
.keep
    pop de
    pop bc
.next
    inc b
    dec e
    jr nz, .cols
    inc c
    dec d
    jr nz, .rows
    ret

TickFade:
    ld a, [wFadeAt]
    ld l, a
    ld a, [wFadeAt + 1]
    ld h, a
    ld b, 28
.loop
    ld a, h
    cp HIGH(CAVE_TILES)
    jr c, .go
    jr nz, .reset
    ld a, l
    cp LOW(CAVE_TILES)
    jr c, .go
.reset
    ld hl, 0
.go
    push hl
    ld de, wLight
    add hl, de
    ld a, [hl]
    and a
    jr z, .n
    dec a
    ld [hl], a
.n
    pop hl
    inc hl
    dec b
    jr nz, .loop
    ld a, l
    ld [wFadeAt], a
    ld a, h
    ld [wFadeAt + 1], a
    ret

; try to step 1 pixel. B = dx (-1,0,1) C = dy
TryMove:
    ld a, b
    ld [wTmp + 2], a
    ld a, c
    ld [wTmp + 3], a
    ld a, [wPx]
    add b
    ld d, a
    ld a, [wPy]
    add c
    ld e, a
    ld a, d
    inc a
    ld b, a
    ld a, e
    inc a
    ld c, a
    call BlockedXY
    ret c
    ld a, d
    add 6
    ld b, a
    ld a, e
    inc a
    ld c, a
    call BlockedXY
    ret c
    ld a, d
    inc a
    ld b, a
    ld a, e
    add 6
    ld c, a
    call BlockedXY
    ret c
    ld a, d
    add 6
    ld b, a
    ld a, e
    add 6
    ld c, a
    call BlockedXY
    ret c
    ld a, d
    ld [wPx], a
    ld a, e
    ld [wPy], a
    xor a
    ret

; B = pixel x, C = pixel y. Carry set if wall or outside the cave.
BlockedXY:
    ld a, b
    srl a
    srl a
    srl a
    cp 20
    jr nc, .hit
    ld b, a
    ld a, c
    cp 16
    jr c, .hit
    sub 16
    srl a
    srl a
    srl a
    cp 16
    jr nc, .hit
    ld c, a
    push de
    call WallAt
    pop de
    and a
    jr nz, .hit
    xor a
    ret
.hit
    scf
    ret

; B = tile dx, C = tile dy. Start an 8-pixel walk if that tile is open.
BeginStep:
    ld a, [wPx]
    srl a
    srl a
    srl a
    add b
    cp 20
    ret nc
    ld [wTmp], a
    ld a, [wPy]
    sub 16
    srl a
    srl a
    srl a
    add c
    cp 16
    ret nc
    ld c, a
    ld a, [wTmp]
    ld b, a
    push bc
    call WallAt
    pop bc
    and a
    ret nz
    ld a, b
    ; recover dx from destination minus current tile
    ld a, [wPx]
    srl a
    srl a
    srl a
    ld d, a
    ld a, b
    sub d
    ld [wStepDX], a
    ld a, [wPy]
    sub 16
    srl a
    srl a
    srl a
    ld d, a
    ld a, c
    sub d
    ld [wStepDY], a
    ld a, 7
    ld [wStep], a
    ld a, [wPx]
    ld d, a
    ld a, [wStepDX]
    add d
    ld [wPx], a
    ld a, [wPy]
    ld d, a
    ld a, [wStepDY]
    add d
    ld [wPy], a
    ret

MovePlayer:
    ld a, [wInvuln]
    and a
    jr z, .go
    dec a
    ld [wInvuln], a
.go
    ld a, [wStep]
    and a
    jr z, .choose
    ld a, [wPx]
    ld b, a
    ld a, [wStepDX]
    add b
    ld [wPx], a
    ld a, [wPy]
    ld b, a
    ld a, [wStepDY]
    add b
    ld [wPy], a
    ld a, [wStep]
    dec a
    ld [wStep], a
    jr .anim
.choose
    ld a, [wHeld]
    bit 1, a
    jr z, .nleft
    ld a, 2
    ld [wDir], a
    ld b, $ff
    ld c, 0
    call BeginStep
    jr .anim
.nleft
    bit 0, a
    jr z, .nright
    ld a, 3
    ld [wDir], a
    ld b, 1
    ld c, 0
    call BeginStep
    jr .anim
.nright
    bit 2, a
    jr z, .nup
    ld a, 1
    ld [wDir], a
    ld b, 0
    ld c, $ff
    call BeginStep
    jr .anim
.nup
    bit 3, a
    jr z, .anim
    xor a
    ld [wDir], a
    ld b, 0
    ld c, 1
    call BeginStep
.anim
    ld a, [wHeld]
    and $0f
    ret z
    ld a, [wWalk]
    inc a
    ld [wWalk], a
    ret

MoveBats:
    ld a, [wFrame]
    and 3
    ret nz
    ld hl, wBats
    ld d, MAXBAT
.loop
    ld a, [hl]
    and a
    jp z, .next
    push de
    push hl
    inc hl
    ld a, [hli]
    ld b, a
    ld a, [hli]
    ld c, a
    ld a, [hli]
    ld [wTmp], a
    ld a, [hl]
    and a
    jr z, .wander
    dec a
    ld [hl], a
    call ChaseDir
    jr .step
.wander
    call RngNext
    and 31
    jr nz, .keep
    call RngNext
    and 3
    ld [wTmp], a
.keep
.step
    ld a, [wTmp]
    ld e, a
    ld a, b
    ld d, 0
    bit 0, e
    jr z, .nl
    bit 1, e
    jr nz, .tryu
    inc a
    jr .tx
.nl
    bit 1, e
    jr nz, .tryd
    dec a
    jr .tx
.tryu
    ld a, c
    dec a
    ld c, a
    ld a, b
    jr .ty
.tryd
    ld a, c
    inc a
    ld c, a
    ld a, b
    jr .ty
.tx
    ld b, a
.ty
    ; collide bat centre
    ld a, b
    add 4
    ld [wTmp + 1], a
    ld a, c
    add 4
    ld [wTmp + 2], a
    push bc
    ld a, [wTmp + 1]
    ld b, a
    ld a, [wTmp + 2]
    ld c, a
    call BlockedXY
    pop bc
    jr c, .bounce
    pop hl
    inc hl
    ld a, b
    ld [hli], a
    ld a, c
    ld [hli], a
    ld a, [wTmp]
    ld [hl], a
    pop de
    jr .next
.bounce
    call RngNext
    and 3
    ld [wTmp], a
    pop hl
    inc hl
    inc hl
    inc hl
    ld a, [wTmp]
    ld [hl], a
    pop de
.next
    ld bc, BATSIZE
    add hl, bc
    dec d
    jp nz, .loop
    ret

; B,C bat pixel; set wTmp to dir toward player
ChaseDir:
    ld a, [wPx]
    sub b
    jr nc, .xp
    cpl
    inc a
    ld e, a
    ld a, [wPy]
    sub c
    jr nc, .yp1
    cpl
    inc a
.yp1
    cp e
    jr nc, .updown
    ld a, 0
    ld [wTmp], a
    ret
.xp
    ld e, a
    ld a, [wPy]
    sub c
    jr nc, .yp2
    cpl
    inc a
.yp2
    cp e
    jr nc, .updown
    ld a, 1
    ld [wTmp], a
    ret
.updown
    ld a, [wPy]
    cp c
    jr c, .up
    ld a, 3
    ld [wTmp], a
    ret
.up
    ld a, 2
    ld [wTmp], a
    ret

WakeBats:
    ld hl, wBats
    ld d, MAXBAT
.loop
    ld a, [hl]
    and a
    jr z, .n
    push hl
    inc hl
    ld a, [wPx]
    sub [hl]
    jr nc, .ax
    cpl
    inc a
.ax
    ld e, a
    inc hl
    ld a, [wPy]
    sub [hl]
    jr nc, .ay
    cpl
    inc a
.ay
    add e
    cp 72
    pop hl
    jr nc, .n
    push hl
    ld bc, B_CHASE
    add hl, bc
    ld a, 90
    ld [hl], a
    pop hl
.n
    ld bc, BATSIZE
    add hl, bc
    dec d
    jr nz, .loop
    ret

Collect:
    ld a, [wPx]
    add 4
    srl a
    srl a
    srl a
    ld b, a
    ld a, [wPy]
    add 4
    sub 16
    srl a
    srl a
    srl a
    ld c, a
    ld hl, wCrys
    ld d, MAXCRYS
.loop
    ld a, [hl]
    and a
    jr z, .n
    push hl
    inc hl
    ld a, [hli]
    cp b
    jr nz, .no
    ld a, [hl]
    cp c
    jr nz, .no
    pop hl
    xor a
    ld [hl], a
    push bc
    push de
    push hl
    call TileIndex
    ld de, wCrMap
    add hl, de
    xor a
    ld [hl], a
    pop hl
    pop de
    pop bc
    ld a, [wGot]
    inc a
    ld [wGot], a
    push de
    ld de, 50
    call AddScore
    call SfxGet
    pop de
    ld a, [wGot]
    ld e, a
    ld a, [wNeed]
    cp e
    jr nz, .n
    ld a, 1
    ld [wExitOpen], a
    call SfxOpen
    jr .n
.no
    pop hl
.n
    push bc
    ld bc, CRYSSIZE
    add hl, bc
    pop bc
    dec d
    jr nz, .loop
    ret

Hurt:
    ld a, [wInvuln]
    and a
    ret nz
    ld hl, wBats
    ld d, MAXBAT
.loop
    ld a, [hl]
    and a
    jr z, .n
    push hl
    inc hl
    ld a, [wPx]
    sub [hl]
    jr nc, .ax
    cpl
    inc a
.ax
    cp 7
    jr nc, .no
    inc hl
    ld a, [wPy]
    sub [hl]
    jr nc, .ay
    cpl
    inc a
.ay
    cp 7
    jr nc, .no
    pop hl
    ld a, [wHearts]
    and a
    ret z
    dec a
    ld [wHearts], a
    ld a, 80
    ld [wInvuln], a
    call SfxHurt
    ret
.no
    pop hl
.n
    ld bc, BATSIZE
    add hl, bc
    dec d
    jr nz, .loop
    ret

; ---- OAM --------------------------------------------------------------

BuildOAM:
    ld hl, wOAM
    ld b, 160
    xor a
.z
    ld [hli], a
    dec b
    jr nz, .z
    ld a, [wMode]
    cp MODE_PLAY
    ret nz
    ld hl, wOAM
    ld a, [wPy]
    add 16
    ld [hli], a
    ld a, [wPx]
    add 8
    ld [hli], a
    ld a, [wDir]
    add a
    ld d, a
    ld a, [wWalk]
    rrca
    rrca
    and 1
    add d
    add T_PLAYER
    ld [hli], a
    ld a, [wInvuln]
    and 2
    ld a, 0
    jr z, .pflag
    ld a, $10
.pflag
    ld [hli], a
    ld a, [wPingR]
    and a
    jr z, .bats
    ld a, [wPingY]
    add a
    add a
    add a
    add 16
    add 16
    ld [hli], a
    ld a, [wPingX]
    add a
    add a
    add a
    add 8
    ld [hli], a
    ld a, T_RING
    ld [hli], a
    xor a
    ld [hli], a
.bats
    ld de, wBats
    ld b, MAXBAT
.bat
    ld a, [de]
    and a
    jr z, .bn
    inc de
    ld a, [de]
    add 16
    ld [hli], a
    inc de
    ld a, [de]
    add 8
    ld [hli], a
    dec de
    dec de
    ld a, [wFrame]
    rrca
    rrca
    and 1
    add T_BAT
    ld [hli], a
    xor a
    ld [hli], a
    inc de
    inc de
    inc de
    jr .bs
.bn
    inc de
    inc de
    inc de
.bs
    inc de
    inc de
    inc de
    dec b
    jr nz, .bat
    ret

; ---- strings ----------------------------------------------------------

TextStart: db "PRESS START", 0
TextHelp:  db "B  HOW TO SURVEY", 0
TextMade:  db "MADE WITH GROK", 0
TextBest:  db "BEST", 0
TextHelpTitle: db "HOW TO SURVEY", 0
TextH1: db "WALK WITH THE CROSS", 0
TextH2: db "A  SOUND THE HORN", 0
TextH3: db "ECHO LIGHTS THE ROCK", 0
TextH4: db "GATHER THE CRYSTALS", 0
TextH5: db "THEN THE MOUTH OPENS", 0
TextH6: db "BATS HUNT THE ECHO", 0
TextBack: db "A OR B  TITLE", 0
TextClear: db "HOLLOW MAPPED", 0
TextNext: db "A  THE NEXT DARK", 0
TextLost: db "THE DARK KEPT YOU", 0
TextRetry: db "A  TRY THIS HOLLOW", 0
TextTitle: db "B  TITLE", 0
TextWin: db "EVERY HOLLOW SINGS", 0
TextWin2: db "THE SURVEY IS DONE", 0

INCLUDE "build/assets.inc"
