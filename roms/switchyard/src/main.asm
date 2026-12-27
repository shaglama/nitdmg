; SUNFALL SWITCHYARD - Made with Muse Wonder Full
; An original DMG arcade game for nitdmg: flip three track
; junctions so every cargo cart reaches its matching depot.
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
NR50 EQU $ff24
NR51 EQU $ff25
NR52 EQU $ff26

MODE_TITLE  EQU 0
MODE_HELP   EQU 1
MODE_PLAY   EQU 2
MODE_DAYEND EQU 3
MODE_OVER   EQU 4
MODE_WIN    EQU 5

KEY_RIGHT  EQU $01
KEY_LEFT   EQU $02
KEY_UP     EQU $04
KEY_DOWN   EQU $08
KEY_A      EQU $10
KEY_B      EQU $20
KEY_SELECT EQU $40
KEY_START  EQU $80

MAXCARTS EQU 4
CARTSIZE EQU 8
C_ON    EQU 0
C_X     EQU 1
C_Y     EQU 2
C_CARGO EQU 3
C_NODE  EQU 4
C_ACC   EQU 5

FXSIZE EQU 5
F_ON   EQU 0
F_X    EQU 1
F_Y    EQU 2
F_TIME EQU 3
F_TILE EQU 4

SECTION "ShadowOAM", WRAM0[$c000]
wOAM: ds 160

SECTION "Vars", WRAM0[$c100]
wMode::      ds 1
wPage:       ds 1
wSceneDirty: ds 1
wFrame::     ds 2
wHeld:       ds 1
wKeys:       ds 1
wDay::       ds 1
wScore::     ds 2
wDayScore:   ds 2
wHiScore::    ds 2
wBestDay::    ds 1
wDelivered::  ds 1
wQuota::     ds 1
wStrikes::    ds 1
wStreak:     ds 1
wBrake::     ds 1
wBrakeTick:  ds 1
wPaused::     ds 1
wHints:      ds 1
wDaySpeed:   ds 1
wSpawnInt:   ds 1
wSpawnTimer: ds 1
wSwA::       ds 1
wSwB::       ds 1
wSwC::       ds 1
wFlashTimer: ds 1
wSignFlash:  ds 4
wStatusBuf::  ds 20
wStatusTimer: ds 1
wBonus:      ds 2
wClean:      ds 1
wRng::       ds 2
wTitleX:     ds 1
wTitleCargo: ds 1
wSeqPtr:     ds 2
wSeqStart:   ds 2
wSeqWait:    ds 1
wSeqLoop:    ds 1
wSeqActive::  ds 1
wEffSpeed:   ds 1
wNeedA:      ds 1
wNeedB:      ds 1
wNeedC:      ds 1
wCarts::     ds MAXCARTS * CARTSIZE
wFx:         ds 4 * FXSIZE
wTmp:        ds 4

SECTION "Save", SRAM[$a000]
sStamp:  ds 4
sHi:     ds 2
sHiInv:  ds 2
sDay:    ds 1
sDayInv: ds 1

SECTION "Entry", ROM0[$100]
    nop
    jp Boot
    ds $150 - @, 0

SECTION "Main", ROM0[$150]
Attribution:
    db "SUNFALL SWITCHYARD - Made with Muse Wonder Full", 0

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
    ld a, $e1
    ld [wRng], a
    ld a, $ac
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
    call FlushVRAM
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
    cp MODE_DAYEND
    jr z, .dayend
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
.dayend
    call UpdateDayEnd
    jr .done
.over
    call UpdateOver
    jr .done
.win
    call UpdateWin
.done
    call BuildOAM
    jp MainLoop

; ---- small helpers ----------------------------------------------------

WaitFrame:
    ldh a, [LY]
    cp 144
    jr nc, WaitFrame
.wait
    ldh a, [LY]
    cp 144
    jr c, .wait
    ret

; copy BC bytes from HL to DE
Copy:
    ld a, [hli]
    ld [de], a
    inc de
    dec bc
    ld a, b
    or c
    jr nz, Copy
    ret

; copy a 20x18 map at HL to the $9800 tilemap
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

; fill the $9800 tilemap with tile A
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

; print zero-terminated string at HL to tilemap DE
PrintStr:
    ld a, [hli]
    and a
    ret z
    ld [de], a
    inc de
    jr PrintStr

; print string at HL at column B, row C
PrintAt:
    push hl
    call MapAddr
    pop hl
    jr PrintStr

; print A as two digits at tilemap HL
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

; print 16-bit value at wTmp (2 bytes, low first) as 5 digits at DE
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

; 16-bit Galois LFSR (taps $b400); returns a mixed byte in A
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
; One tiny sequencer on channel 1. Entries: dw freq (0 = rest), db
; frames. A freq of $ffff ends the tune (or loops it).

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
    ld a, $40
    ldh [NR11], a
    ld a, $f3
    ldh [NR12], a
    ld a, e
    ldh [NR13], a
    ld a, d
    or $80
    ldh [NR14], a
    ret

SfxClick:
    ld a, $80
    ldh [NR21], a
    ld a, $c1
    ldh [NR22], a
    ld a, $83
    ldh [NR23], a
    ld a, $87
    ldh [NR24], a
    ret

SfxBad:
    xor a
    ld [wSeqActive], a
    ldh [NR10], a
    ld a, $00
    ldh [NR11], a
    ld a, $f6
    ldh [NR12], a
    ld a, $16
    ldh [NR13], a
    ld a, $84
    ldh [NR14], a
    ret

; notes as SM83 frequency registers
NOTE_A3 EQU 1452
NOTE_C4 EQU 1547
NOTE_D4 EQU 1602
NOTE_E4 EQU 1650
NOTE_F4 EQU 1673
NOTE_G4 EQU 1714
NOTE_A4 EQU 1750
NOTE_C5 EQU 1798
NOTE_D5 EQU 1825
NOTE_E5 EQU 1849
NOTE_G5 EQU 1881
NOTE_A5 EQU 1899
NOTE_C6 EQU 1923
NOTE_E6 EQU 1949

MusicTitle:
    dw NOTE_D4
    db 22
    dw NOTE_F4
    db 22
    dw NOTE_A4
    db 22
    dw NOTE_C5
    db 33
    dw NOTE_A4
    db 11
    dw NOTE_G4
    db 22
    dw NOTE_F4
    db 22
    dw NOTE_E4
    db 22
    dw NOTE_D4
    db 44
    dw 0
    db 22
    dw NOTE_D4
    db 22
    dw NOTE_F4
    db 22
    dw NOTE_A4
    db 22
    dw NOTE_D5
    db 33
    dw NOTE_C5
    db 11
    dw NOTE_A4
    db 22
    dw NOTE_G4
    db 22
    dw NOTE_E4
    db 22
    dw NOTE_D4
    db 44
    dw 0
    db 22
    dw $ffff

JingleGood:
    dw NOTE_A4
    db 6
    dw NOTE_C6
    db 14
    dw $ffff

JingleDay:
    dw NOTE_C5
    db 9
    dw NOTE_E5
    db 9
    dw NOTE_G5
    db 9
    dw NOTE_C6
    db 24
    dw $ffff

JingleWin:
    dw NOTE_C5
    db 10
    dw NOTE_E5
    db 10
    dw NOTE_G5
    db 10
    dw NOTE_C6
    db 10
    dw NOTE_E6
    db 10
    dw NOTE_G5
    db 10
    dw NOTE_C6
    db 40
    dw $ffff

JingleOver:
    dw NOTE_G4
    db 13
    dw NOTE_E4
    db 13
    dw NOTE_C4
    db 13
    dw NOTE_A3
    db 30
    dw $ffff

; ---- battery save -------------------------------------------------------

LoadSave:
    ld a, $0a
    ld [$0000], a
    ld hl, sStamp
    ld a, [hli]
    cp "S"
    jr nz, .none
    ld a, [hli]
    cp "W"
    jr nz, .none
    ld a, [hli]
    cp "Y"
    jr nz, .none
    ld a, [hli]
    cp "D"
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
    ld a, [sDay]
    ld b, a
    ld a, [sDayInv]
    xor b
    cp $ff
    jr nz, .off
    ld a, b
    ld [wBestDay], a
.off
    xor a
    ld [$0000], a
    ret
.none
    xor a
    ld [wHiScore], a
    ld [wHiScore + 1], a
    ld [wBestDay], a
    jr .off

; record score/day if beaten; writes SRAM only on a new record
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
    jr c, .day
    jr nz, .newhi
    ld a, l
    cp e
    jr z, .day
    jr c, .day
.newhi
    ld a, l
    ld [wHiScore], a
    ld a, h
    ld [wHiScore + 1], a
    ld a, 1
    ld [wTmp + 3], a
.day
    ld a, [wDay]
    ld b, a
    ld a, [wBestDay]
    cp b
    jr nc, .maybe
    ld a, b
    ld [wBestDay], a
    ld a, 1
    ld [wTmp + 3], a
.maybe
    ld a, [wTmp + 3]
    and a
    ret z
.write
    ld a, $0a
    ld [$0000], a
    ld a, "S"
    ld [sStamp], a
    ld a, "W"
    ld [sStamp + 1], a
    ld a, "Y"
    ld [sStamp + 2], a
    ld a, "D"
    ld [sStamp + 3], a
    ld a, [wHiScore]
    ld [sHi], a
    cpl
    ld [sHiInv], a
    ld a, [wHiScore + 1]
    ld [sHi + 1], a
    cpl
    ld [sHiInv + 1], a
    ld a, [wBestDay]
    ld [sDay], a
    cpl
    ld [sDayInv], a
    xor a
    ld [$0000], a
    ret

; add DE to the score
AddScore:
    ld a, [wScore]
    add e
    ld [wScore], a
    ld a, [wScore + 1]
    adc d
    ld [wScore + 1], a
    ret

; ---- scenes -------------------------------------------------------------

SetupScene:
    xor a
    ld [wSceneDirty], a
    ldh [LCDC], a
    ld a, [wMode]
    cp MODE_TITLE
    jr z, .title
    cp MODE_HELP
    jr z, .help
    cp MODE_PLAY
    jp z, .play
    cp MODE_DAYEND
    jp z, .dayend
    cp MODE_OVER
    jp z, .over
    jp .win
.title
    call LoadBaseTiles
    ld hl, TitleTiles
    ld de, $8800
    ld bc, TITLE_LEN
    call Copy
    ld hl, TitleMap
    call CopyMap
    ld hl, TextRoute
    ld b, 0
    ld c, 8
    call PrintAt
    ld hl, TextStart
    ld b, 4
    ld c, 10
    call PrintAt
    ld hl, TextHow
    ld b, 3
    ld c, 11
    call PrintAt
    call PrintHiLine
    ld hl, TextMade1
    ld b, 3
    ld c, 13
    call PrintAt
    ld hl, TextMade2
    ld b, 5
    ld c, 14
    call PrintAt
    xor a
    ld [wTitleX], a
    ld [wTitleCargo], a
    ld a, 1
    ld [wSeqLoop], a
    ld hl, MusicTitle
    call SeqStart
    jp .lcdon
.help
    call LoadBaseTiles
    ld a, T_BLACK
    call FillMap
    ld a, [wPage]
    and a
    jr nz, .page2
    ld hl, Help1
    jr .helptext
.page2
    ld hl, Help2
.helptext
    ld c, 1
.helplines
    ld a, [hl]
    and a
    jp z, .lcdon
    ld b, 1
    push hl
    push bc
    call PrintAt
    pop bc
    pop hl
.skip
    ld a, [hli]
    and a
    jr nz, .skip
    inc c
    jr .helplines
.play
    call LoadBaseTiles
    ld hl, PlayMap
    call CopyMap
    ld hl, TextScore
    ld b, 0
    ld c, 0
    call PrintAt
    ld hl, TextDay
    ld b, 13
    ld c, 0
    call PrintAt
    ld hl, TextCarts
    ld b, 0
    ld c, 1
    call PrintAt
    xor a
    ld [wSeqLoop], a
    ld [wSeqActive], a
    jp .lcdon
.dayend
    call LoadBaseTiles
    ld a, T_BLACK
    call FillMap
    ld hl, TextDayDone
    ld b, 4
    ld c, 3
    call PrintAt
    ld hl, TextBonus
    ld b, 3
    ld c, 6
    call PrintAt
    ld a, [wBonus]
    ld [wTmp], a
    ld a, [wBonus + 1]
    ld [wTmp + 1], a
    ld b, 12
    ld c, 6
    call MapAddr
    call PrintNum5
    ld a, [wClean]
    and a
    jr z, .noclean
    ld hl, TextClean
    ld b, 3
    ld c, 7
    call PrintAt
.noclean
    ld hl, TextScoreIs
    ld b, 3
    ld c, 9
    call PrintAt
    ld a, [wScore]
    ld [wTmp], a
    ld a, [wScore + 1]
    ld [wTmp + 1], a
    ld b, 12
    ld c, 9
    call MapAddr
    call PrintNum5
    ld hl, TextNextDay
    ld b, 2
    ld c, 13
    call PrintAt
    xor a
    ld [wSeqLoop], a
    ld hl, JingleDay
    call SeqStart
    jp .lcdon
.over
    call LoadBaseTiles
    ld a, T_BLACK
    call FillMap
    ld hl, TextDayLost
    ld b, 5
    ld c, 3
    call PrintAt
    ld hl, TextScoreIs
    ld b, 3
    ld c, 6
    call PrintAt
    ld a, [wScore]
    ld [wTmp], a
    ld a, [wScore + 1]
    ld [wTmp + 1], a
    ld b, 12
    ld c, 6
    call MapAddr
    call PrintNum5
    call SaveScores
    ld hl, TextRetry
    ld b, 2
    ld c, 10
    call PrintAt
    ld hl, TextToTitle
    ld b, 2
    ld c, 11
    call PrintAt
    xor a
    ld [wSeqLoop], a
    ld hl, JingleOver
    call SeqStart
    jr .lcdon
.win
    call LoadBaseTiles
    ld hl, TitleTiles
    ld de, $8800
    ld bc, TITLE_LEN
    call Copy
    ld hl, TitleMap
    call CopyMap
    ld hl, TextWeekDone
    ld b, 3
    ld c, 8
    call PrintAt
    ld hl, TextScoreIs
    ld b, 2
    ld c, 10
    call PrintAt
    ld a, [wScore]
    ld [wTmp], a
    ld a, [wScore + 1]
    ld [wTmp + 1], a
    ld b, 11
    ld c, 10
    call MapAddr
    call PrintNum5
    call SaveScores
    call PrintHiLineAt11
    ld hl, TextMade1
    ld b, 3
    ld c, 13
    call PrintAt
    ld hl, TextMade2
    ld b, 5
    ld c, 14
    call PrintAt
    ld hl, TextWinStart
    ld b, 3
    ld c, 16
    call PrintAt
    xor a
    ld [wTitleX], a
    ld [wSeqLoop], a
    ld hl, JingleWin
    call SeqStart
.lcdon
    ld a, $97
    ldh [LCDC], a
    ret

LoadBaseTiles:
    ld hl, Tiles
    ld de, $8000
    ld bc, TILES_LEN
    jp Copy

PrintHiLine:
    ld c, 12
    jr PrintHiAt
PrintHiLineAt11:
    ld c, 11
PrintHiAt:
    ld a, c
    ld [wTmp + 2], a
    ld hl, TextHi
    ld b, 2
    call PrintAt
    ld a, [wHiScore]
    ld [wTmp], a
    ld a, [wHiScore + 1]
    ld [wTmp + 1], a
    ld a, [wTmp + 2]
    ld c, a
    ld b, 6
    call MapAddr
    call PrintNum5
    ld hl, TextBestDay
    ld a, [wTmp + 2]
    ld c, a
    ld b, 13
    call PrintAt
    ld a, [wTmp + 2]
    ld c, a
    ld b, 17
    call MapAddr
    ld a, [wBestDay]
    add "0"
    ld [de], a
    ret

TextRoute:
    db "ROUTE THE CARTS HOME", 0
TextStart:
    db "START: BEGIN", 0
TextHow:
    db "B: HOW TO PLAY", 0
TextHi:
    db "HI:", 0
TextBestDay:
    db "DAY", 0
TextMade1:
    db "MADE WITH MUSE", 0
TextMade2:
    db "WONDER FULL", 0
TextScore:
    db "SCORE", 0
TextDay:
    db "DAY", 0
TextCarts:
    db "CARTS", 0
TextDayDone:
    db "DAY COMPLETE!", 0
TextBonus:
    db "BONUS:", 0
TextClean:
    db "CLEAN DAY! +250", 0
TextScoreIs:
    db "SCORE:", 0
TextNextDay:
    db "START: NEXT DAY", 0
TextDayLost:
    db "DAY LOST!", 0
TextRetry:
    db "START: RETRY DAY", 0
TextToTitle:
    db "B: TITLE", 0
TextWeekDone:
    db "WEEK COMPLETE!", 0
TextWinStart:
    db "START: TITLE", 0

Help1:
    db "HOW TO PLAY", 0
    db " ", 0
    db "CARTS ROLL IN FROM", 0
    db "THE TUNNEL. STEER", 0
    db "EACH TO THE DEPOT", 0
    db "WITH ITS OWN SIGN.", 0
    db " ", 0
    db "LEFT: YARD SWITCH", 0
    db "UP:   TOP SWITCH", 0
    db "DOWN: LOW SWITCH", 0
    db "HOLD B: BRAKE", 0
    db "START: PAUSE", 0
    db " ", 0
    db "A: NEXT   B: BACK", 0
    db 0

Help2:
    db "THE WEEK", 0
    db " ", 0
    db "5 DAYS MAKE A WEEK.", 0
    db "MEET THE CART QUOTA", 0
    db "TO END EACH DAY.", 0
    db " ", 0
    db "3 WRONG DEPOTS AND", 0
    db "THE DAY IS LOST.", 0
    db " ", 0
    db "THE BRAKE METER", 0
    db "FILLS AS CARTS", 0
    db "GET HOME. FLASHING", 0
    db "ARROWS HELP AT", 0
    db "FIRST. GOOD LUCK!", 0
    db " ", 0
    db "MADE WITH MUSE", 0
    db "WONDER FULL", 0
    db 0

; ---- per-frame VRAM work (called at VBlank) -----------------------------

FlushVRAM:
    ld a, [wMode]
    cp MODE_PLAY
    ret nz
    ld a, [wFlashTimer]
    and a
    ld a, $e4
    jr z, .pal
    ld a, $1b
.pal
    ldh [BGP], a
    ; status line first: VBlank is short, and VRAM writes that fall
    ; into the next frame's drawing time are dropped by the hardware
    ld hl, wStatusBuf
    ld de, $9a20
    ld c, 20
.status
    ld a, [hli]
    ld [de], a
    inc de
    dec c
    jr nz, .status
    ; score
    ld a, [wScore]
    ld [wTmp], a
    ld a, [wScore + 1]
    ld [wTmp + 1], a
    ld de, $9806
    call PrintNum5
    ; day digit
    ld a, [wDay]
    add "0"
    ld [$9810], a
    ; delivered / quota
    ld hl, $9826
    ld a, [wDelivered]
    call PrintNum2
    ld a, "/"
    ld [$9828], a
    ld hl, $9829
    ld a, [wQuota]
    call PrintNum2
    ; strike lamps: lit while chances remain
    ld a, [wStrikes]
    ld b, a
    ld a, 3
    sub b
    ld b, a
    ld hl, $982c
    ld c, 0
.lamps
    ld a, c
    cp b
    ld a, T_LAMP_OFF
    jr nc, .lampoff
    ld a, T_LAMP_ON
.lampoff
    ld [hli], a
    inc c
    ld a, c
    cp 3
    jr nz, .lamps
    ; brake meter, four segments
    ld hl, $9830
    ld c, 0
.meter
    ld a, c
    ld b, a
    add a
    add a
    add a
    add a
    ld e, a
    ld a, b
    add a
    add a
    add a
    add e
    add b
    ld b, a
    ld a, [wBrake]
    cp b
    ld a, T_METER_E
    jr z, .seg
    jr c, .seg
    ld a, T_METER_F
.seg
    ld [hli], a
    inc c
    ld a, c
    cp 4
    jr nz, .meter
    ; depot signs (lit while their flash timer runs)
    ld hl, SignAddrs
    ld c, 0
.signs
    ld a, [hli]
    ld e, a
    ld a, [hli]
    ld d, a
    push hl
    ld hl, wSignFlash
    ld a, c
    add l
    ld l, a
    ld a, [hl]
    and a
    ld a, c
    jr z, .dark
    add T_SIGN + 4
    jr .signput
.dark
    add T_SIGN
.signput
    ld [de], a
    pop hl
    inc c
    ld a, c
    cp 4
    jr nz, .signs
    ; junction arrows
    ld a, [wSwA]
    ld b, a
    ld a, [wNeedA]
    call ArrowTile
    ld [MAP_JA_ARROW], a
    ld a, [wSwB]
    ld b, a
    ld a, [wNeedB]
    call ArrowTile
    ld [MAP_JB_ARROW], a
    ld a, [wSwC]
    ld b, a
    ld a, [wNeedC]
    call ArrowTile
    ld [MAP_JC_ARROW], a
    ret

; arrow tile for switch state B (0 = up), flashing if A (need) is set
ArrowTile:
    and a
    jr z, .plain
    ld a, [wHints]
    and a
    jr z, .plain
    ld a, [wFrame]
    bit 4, a
    jr z, .plain
    ld a, b
    and a
    ld a, T_ARR_UF
    ret z
    ld a, T_ARR_DF
    ret
.plain
    ld a, b
    and a
    ld a, T_ARR_U
    ret z
    ld a, T_ARR_D
    ret

SignAddrs:
    dw MAP_SIGN0
    dw MAP_SIGN1
    dw MAP_SIGN2
    dw MAP_SIGN3

; ---- sprites ------------------------------------------------------------

BuildOAM:
    ld hl, wOAM
    ld b, 160
    xor a
.clear
    ld [hli], a
    dec b
    jr nz, .clear
    ld hl, wOAM
    ld a, [wMode]
    cp MODE_TITLE
    jr z, .titlecart
    cp MODE_WIN
    jr z, .titlecart
    cp MODE_PLAY
    ret nz
    ld de, wCarts
    ld b, MAXCARTS
.carts
    push bc
    ld a, [de]
    and a
    jr z, .nextcart
    push de
    inc de
    ld a, [de]
    ld c, a
    inc de
    ld a, [de]
    add 16
    ld [hli], a
    ld a, c
    add 8
    ld [hli], a
    inc de
    ld a, [de]
    add a
    add a
    ld c, a
    ld a, [wFrame]
    and $08
    jr z, .frame0
    ld a, c
    add 2
    ld c, a
.frame0
    ld a, c
    add T_CART
    ld [hli], a
    pop de
    push de
    inc de
    ld a, [de]
    cp 8
    ld a, 0
    jr nc, .attr
    ld a, $80
.attr
    ld [hli], a
    pop de
.nextcart
    ld a, e
    add CARTSIZE
    ld e, a
    jr nc, .nc
    inc d
.nc
    pop bc
    dec b
    jr nz, .carts
    ld de, wFx
    ld b, 4
.fx
    push bc
    ld a, [de]
    and a
    jr z, .nextfx
    push de
    inc de
    ld a, [de]
    ld c, a
    inc de
    ld a, [de]
    add 16
    ld [hli], a
    ld a, c
    add 8
    ld [hli], a
    inc de
    inc de
    ld a, [de]
    ld [hli], a
    xor a
    ld [hli], a
    pop de
.nextfx
    ld a, e
    add FXSIZE
    ld e, a
    jr nc, .ncf
    inc d
.ncf
    pop bc
    dec b
    jr nz, .fx
    ret
.titlecart
    ld a, 128
    ld [hli], a
    ld a, [wTitleX]
    add 8
    ld [hli], a
    ld a, [wTitleCargo]
    add a
    add a
    ld c, a
    ld a, [wFrame]
    and $08
    jr z, .tframe0
    ld a, c
    add 2
    ld c, a
.tframe0
    ld a, c
    add T_CART
    ld [hli], a
    xor a
    ld [hli], a
    ret

; ---- mode updates ---------------------------------------------------------

ChangeMode:
    ld [wMode], a
    ld a, 1
    ld [wSceneDirty], a
    ret

UpdateTitle:
    ld hl, wRng
    inc [hl]
    ld a, [wTitleX]
    inc a
    cp 168
    jr nz, .roll
    xor a
    ld [wTitleX], a
    ld a, [wTitleCargo]
    inc a
    and 3
    ld [wTitleCargo], a
    jr .keys
.roll
    ld [wTitleX], a
.keys
    ld a, [wKeys]
    bit 7, a
    jr nz, .start
    bit 5, a
    ret z
    xor a
    ld [wPage], a
    ld a, MODE_HELP
    jr ChangeMode
.start
    call SfxClick
    xor a
    ld [wScore], a
    ld [wScore + 1], a
    ld a, 1
    ld [wDay], a
    call InitDay
    ld a, MODE_PLAY
    jr ChangeMode

UpdateHelp:
    ld a, [wKeys]
    bit 4, a
    jr nz, .next
    bit 0, a
    jr nz, .next
    and KEY_B | KEY_START
    ret z
    ld a, MODE_TITLE
    jr ChangeMode
.next
    ld a, [wPage]
    xor 1
    ld [wPage], a
    ld a, 1
    ld [wSceneDirty], a
    ret

UpdateDayEnd:
    ld a, [wKeys]
    and KEY_START | KEY_A
    ret z
    call SfxClick
    ld a, [wDay]
    inc a
    ld [wDay], a
    call InitDay
    ld a, MODE_PLAY
    jp ChangeMode

UpdateOver:
    ld a, [wKeys]
    bit 7, a
    jr nz, .retry
    and KEY_B
    ret z
    ld a, MODE_TITLE
    jp ChangeMode
.retry
    call SfxClick
    ld a, [wDayScore]
    ld [wScore], a
    ld a, [wDayScore + 1]
    ld [wScore + 1], a
    call InitDay
    ld a, MODE_PLAY
    jp ChangeMode

UpdateWin:
    ld hl, wRng
    inc [hl]
    ld a, [wTitleX]
    inc a
    cp 168
    jr nz, .roll
    xor a
    ld [wTitleX], a
    ld a, [wTitleCargo]
    inc a
    and 3
    ld [wTitleCargo], a
    jr .keys
.roll
    ld [wTitleX], a
.keys
    ld a, [wKeys]
    and KEY_START | KEY_A | KEY_B
    ret z
    ld a, MODE_TITLE
    jp ChangeMode

; ---- day setup ------------------------------------------------------------

DayParams:
    db 10, 42, 170
    db 12, 50, 150
    db 14, 58, 135
    db 16, 68, 120
    db 20, 80, 105

DayTexts:
    dw TextDay1
    dw TextDay2
    dw TextDay3
    dw TextDay4
    dw TextDay5
TextDay1:
    db "DAY 1 - EASY DOES IT", 0
TextDay2:
    db "DAY 2 - KEEP ROLLING", 0
TextDay3:
    db "DAY 3 - BUSY YARD", 0
TextDay4:
    db "DAY 4 - THE RUSH", 0
TextDay5:
    db "DAY 5 - LAST DAY!", 0
TextPaused:
    db "PAUSED  SELECT=QUIT", 0
TextWrong:
    db "WRONG DEPOT!", 0
TextHome:
    db "DELIVERED!", 0

InitDay:
    ld a, [wScore]
    ld [wDayScore], a
    ld a, [wScore + 1]
    ld [wDayScore + 1], a
    ld a, [wDay]
    dec a
    ld c, a
    add a
    add c
    ld hl, DayParams
    add l
    ld l, a
    jr nc, .params
    inc h
.params
    ld a, [hli]
    ld [wQuota], a
    ld a, [hli]
    ld [wDaySpeed], a
    ld a, [hl]
    ld [wSpawnInt], a
    xor a
    ld [wDelivered], a
    ld [wStrikes], a
    ld [wStreak], a
    ld [wSwA], a
    ld [wSwB], a
    ld [wSwC], a
    ld [wPaused], a
    ld [wFlashTimer], a
    ld [wNeedA], a
    ld [wNeedB], a
    ld [wNeedC], a
    ld [wBrakeTick], a
    ld a, 50
    ld [wBrake], a
    ld a, 60
    ld [wSpawnTimer], a
    ld a, [wDay]
    cp 3
    ld a, 1
    jr c, .hints
    xor a
.hints
    ld [wHints], a
    ld hl, wCarts
    ld b, MAXCARTS * CARTSIZE + 4 * FXSIZE
    xor a
.clear
    ld [hli], a
    dec b
    jr nz, .clear
    ld hl, wSignFlash
    ld b, 4
    xor a
.signs
    ld [hli], a
    dec b
    jr nz, .signs
    call DefaultStatus
    ret

; copy string at HL into the status buffer, padded with spaces
SetStatus:
    ld de, wStatusBuf
    ld c, 20
.copy
    ld a, [hli]
    and a
    jr z, .pad
    ld [de], a
    inc de
    dec c
    jr nz, .copy
    jr .done
.pad
    ld a, " "
.fill
    ld [de], a
    inc de
    dec c
    jr nz, .fill
.done
    ld a, 150
    ld [wStatusTimer], a
    ret

DefaultStatus:
    ld a, [wDay]
    dec a
    add a
    ld hl, DayTexts
    add l
    ld l, a
    jr nc, .ptr
    inc h
.ptr
    ld a, [hli]
    ld h, [hl]
    ld l, a
    call SetStatus
    xor a
    ld [wStatusTimer], a
    ret

; ---- play -------------------------------------------------------------------

UpdatePlay:
    ld a, [wFlashTimer]
    and a
    jr z, .noflash
    dec a
    ld [wFlashTimer], a
.noflash
    ld hl, wSignFlash
    ld b, 4
.signs
    ld a, [hl]
    and a
    jr z, .signnext
    dec a
    ld [hl], a
.signnext
    inc hl
    dec b
    jr nz, .signs
    ld hl, wFx
    ld b, 4
.fx
    ld a, [hl]
    and a
    jr z, .fxnext
    push hl
    push bc
    ld bc, F_TIME
    add hl, bc
    ld a, [hl]
    dec a
    ld [hl], a
    pop bc
    pop hl
    jr nz, .fxnext
    xor a
    ld [hl], a
.fxnext
    ld a, l
    add FXSIZE
    ld l, a
    jr nc, .fxnc
    inc h
.fxnc
    dec b
    jr nz, .fx
    ld a, [wStatusTimer]
    and a
    jr z, .nostat
    dec a
    ld [wStatusTimer], a
    jr nz, .nostat
    ld a, [wPaused]
    and a
    call z, DefaultStatus
.nostat
    ld a, [wKeys]
    and KEY_START
    jr z, .nopause
    call SfxClick
    ld a, [wPaused]
    xor 1
    ld [wPaused], a
    and a
    jr z, .unpaused
    ld hl, TextPaused
    call SetStatus
    xor a
    ld [wStatusTimer], a
    ret
.unpaused
    call DefaultStatus
    jr .nopause
.nopause
    ld a, [wPaused]
    and a
    jr z, .live
    ld a, [wKeys]
    and KEY_SELECT
    ret z
    ld a, MODE_TITLE
    jp ChangeMode
.live
    ld a, [wKeys]
    bit 1, a
    jr z, .noswa
    call SfxClick
    ld a, [wSwA]
    xor 1
    ld [wSwA], a
.noswa
    ld a, [wKeys]
    bit 2, a
    jr z, .noswb
    call SfxClick
    ld a, [wSwB]
    xor 1
    ld [wSwB], a
.noswb
    ld a, [wKeys]
    bit 3, a
    jr z, .noswc
    call SfxClick
    ld a, [wSwC]
    xor 1
    ld [wSwC], a
.noswc
    ; brake
    ld a, [wDaySpeed]
    ld [wEffSpeed], a
    ld a, [wHeld]
    and KEY_B
    jr z, .nobrake
    ld a, [wBrake]
    and a
    jr z, .nobrake
    ld a, [wBrakeTick]
    inc a
    cp 6
    jr nz, .tick
    ld a, [wBrake]
    dec a
    ld [wBrake], a
    xor a
.tick
    ld [wBrakeTick], a
    ld a, [wEffSpeed]
    srl a
    cp 10
    jr nc, .speedok
    ld a, 10
.speedok
    ld [wEffSpeed], a
.nobrake
    call SpawnLogic
    ld de, wCarts
    ld b, MAXCARTS
.move
    push bc
    push de
    call MoveCart
    pop de
    ld a, e
    add CARTSIZE
    ld e, a
    jr nc, .movnc
    inc d
.movnc
    pop bc
    ld a, [wMode]
    cp MODE_PLAY
    ret nz
    dec b
    jr nz, .move
    jp ComputeNeeds

SpawnLogic:
    ld a, [wSpawnTimer]
    and a
    jr z, .try
    dec a
    ld [wSpawnTimer], a
    ret
.try
    ld a, [wDelivered]
    ld b, a
    ld a, [wQuota]
    cp b
    ret z
    ret c
    ; entry clear while a cart still heads for node 0?
    ld hl, wCarts
    ld b, MAXCARTS
.check
    ld a, [hl]
    and a
    jr z, .checknext
    push hl
    push bc
    ld bc, C_NODE
    add hl, bc
    ld a, [hl]
    pop bc
    pop hl
    and a
    jr nz, .checknext
    ld a, 20
    ld [wSpawnTimer], a
    ret
.checknext
    ld a, l
    add CARTSIZE
    ld l, a
    jr nc, .checknc
    inc h
.checknc
    dec b
    jr nz, .check
    ld hl, wCarts
    ld b, MAXCARTS
.find
    ld a, [hl]
    and a
    jr z, .spawn
    ld a, l
    add CARTSIZE
    ld l, a
    jr nc, .findnc
    inc h
.findnc
    dec b
    jr nz, .find
    ld a, 30
    ld [wSpawnTimer], a
    ret
.spawn
    ld a, 1
    ld [hli], a
    xor a
    ld [hli], a
    ld a, 64
    ld [hli], a
    push hl
    call RngNext
    and 3
    pop hl
    ld [hli], a
    xor a
    ld [hli], a
    ld [hl], a
    ld a, [wSpawnInt]
    ld [wSpawnTimer], a
    ret

; DE = cart; uses HL as the cart pointer
MoveCart:
    ld h, d
    ld l, e
    ld a, [hl]
    and a
    ret z
    push hl
    ld bc, C_ACC
    add hl, bc
    ld a, [wEffSpeed]
    add [hl]
    ld [hl], a
    pop hl
    and $80
    ret z
    push hl
    ld bc, C_ACC
    add hl, bc
    ld a, [hl]
    and $7f
    ld [hl], a
    pop hl
    ; target coordinates into wTmp+1 (x) and wTmp+2 (y)
    push hl
    ld bc, C_NODE
    add hl, bc
    ld a, [hl]
    pop hl
    call NodeRec
    ld a, [de]
    ld [wTmp + 1], a
    inc de
    ld a, [de]
    ld [wTmp + 2], a
    ; step in x first, then y
    push hl
    inc hl
    ld a, [wTmp + 1]
    cp [hl]
    jr z, .yaxis
    jr c, .xdec
    inc [hl]
    jr .moved
.xdec
    dec [hl]
    jr .moved
.yaxis
    inc hl
    ld a, [wTmp + 2]
    cp [hl]
    jr z, .moved
    jr c, .ydec
    inc [hl]
    jr .moved
.ydec
    dec [hl]
.moved
    pop hl
    push hl
    inc hl
    ld a, [wTmp + 1]
    cp [hl]
    jr nz, .notyet
    inc hl
    ld a, [wTmp + 2]
    cp [hl]
    jr nz, .notyet
    pop hl
    jp AdvanceNode
.notyet
    pop hl
    ret

; DE = Nodes + 5*A (HL preserved)
NodeRec:
    ld e, a
    add a
    add a
    add e
    ld e, a
    ld d, 0
    push hl
    ld hl, Nodes
    add hl, de
    ld d, h
    ld e, l
    pop hl
    ret

; HL = cart, standing on its target node
AdvanceNode:
    push hl
    ld bc, C_NODE
    add hl, bc
    ld a, [hl]
    pop hl
    call NodeRec
    inc de
    inc de
    ld a, [de]
    cp 4
    jr z, .depot
    and a
    jr z, .plain
    cp 1
    jr z, .ja
    cp 2
    jr z, .jb
    ld a, [wSwC]
    jr .pick
.ja
    ld a, [wSwA]
    jr .pick
.jb
    ld a, [wSwB]
.pick
    inc de
    and a
    jr z, .setnode
    inc de
    jr .setnode
.plain
    inc de
.setnode
    ld a, [de]
    push hl
    ld bc, C_NODE
    add hl, bc
    ld [hl], a
    pop hl
    ret
.depot
    inc de
    ld a, [de]
    jp ArriveDepot

; B = x, C = y, A = tile
SpawnFx:
    push bc
    push af
    ld hl, wFx
    ld b, 4
.find
    ld a, [hl]
    and a
    jr z, .found
    ld a, l
    add FXSIZE
    ld l, a
    jr nc, .nc
    inc h
.nc
    dec b
    jr nz, .find
    pop af
    pop bc
    ret
.found
    pop af
    pop bc
    push af
    ld a, 1
    ld [hli], a
    ld a, b
    ld [hli], a
    ld a, c
    ld [hli], a
    ld a, 18
    ld [hli], a
    pop af
    ld [hl], a
    ret

; HL = cart, A = depot reached
ArriveDepot:
    ld [wTmp + 1], a
    push hl
    inc hl
    ld a, [hli]
    ld b, a
    ld a, [hli]
    ld c, a
    ld a, [hl]
    ld [wTmp + 2], a
    pop hl
    xor a
    ld [hl], a
    ld a, [wTmp + 2]
    ld e, a
    ld a, [wTmp + 1]
    cp e
    jr z, .good
    ; wrong depot
    push bc
    ld a, T_PUFF
    call SpawnFx
    pop bc
    ld a, [wStrikes]
    inc a
    ld [wStrikes], a
    xor a
    ld [wStreak], a
    ld a, 12
    ld [wFlashTimer], a
    ld a, [wTmp + 2]
    call FlashSign
    call SfxBad
    ld hl, TextWrong
    call SetStatus
    ld a, [wStrikes]
    cp 3
    ret nz
    ld a, MODE_OVER
    jp ChangeMode
.good
    push bc
    ld a, T_SPARK
    call SpawnFx
    pop bc
    ld a, [wDelivered]
    inc a
    ld [wDelivered], a
    ld a, [wStreak]
    inc a
    ld [wStreak], a
    ld de, 100
    call AddScore
    ld a, [wStreak]
    cp 11
    jr c, .streakok
    ld a, 10
.streakok
    ld e, a
    add a
    add a
    add e
    ld e, a
    ld d, 0
    call AddScore
    ld a, [wBrake]
    add 18
    cp 101
    jr c, .brakeok
    ld a, 100
.brakeok
    ld [wBrake], a
    ld a, [wTmp + 2]
    call FlashSign
    xor a
    ld [wSeqLoop], a
    ld hl, JingleGood
    call SeqStart
    ld hl, TextHome
    call SetStatus
    ld a, [wDelivered]
    ld b, a
    ld a, [wQuota]
    cp b
    ret nz
    jp DayComplete

; light a depot sign for a while; A = depot
FlashSign:
    ld hl, wSignFlash
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc
    ld a, 45
    ld [hl], a
    ret

DayComplete:
    ld a, [wBrake]
    ld e, a
    ld d, 0
    ld h, d
    ld l, e
    add hl, hl
    ld a, [wStrikes]
    and a
    jr nz, .noclean
    ld a, 1
    ld [wClean], a
    ld de, 250
    add hl, de
    jr .bonusdone
.noclean
    xor a
    ld [wClean], a
.bonusdone
    ld a, l
    ld [wBonus], a
    ld e, a
    ld a, h
    ld [wBonus + 1], a
    ld d, a
    call AddScore
    call SaveScores
    ld a, [wDay]
    cp 5
    ld a, MODE_DAYEND
    jr nz, .go
    ld a, MODE_WIN
.go
    jp ChangeMode

; work out which junctions an incoming cart needs flipped
ComputeNeeds:
    xor a
    ld [wNeedA], a
    ld [wNeedB], a
    ld [wNeedC], a
    ld a, [wHints]
    and a
    ret z
    ld de, wCarts
    ld b, MAXCARTS
.loop
    push bc
    push de
    ld a, [de]
    and a
    jr z, .next
    ld h, d
    ld l, e
    ld bc, C_CARGO
    add hl, bc
    ld a, [hli]
    ld c, a
    ld a, [hl]
    ; A = target node, C = cargo
    cp 2
    jr c, .needA
    cp 4
    jr c, .needB
    cp 6
    jr c, .next
    cp 8
    jr c, .needC
    jr .next
.needA
    ld a, c
    cp 2
    ld a, 0
    jr c, .chkA
    ld a, 1
.chkA
    ld b, a
    ld a, [wSwA]
    xor b
    jr z, .next
    ld a, 1
    ld [wNeedA], a
    jr .next
.needB
    ld a, c
    cp 2
    jr nc, .next
    and 1
    ld b, a
    ld a, [wSwB]
    xor b
    jr z, .next
    ld a, 1
    ld [wNeedB], a
    jr .next
.needC
    ld a, c
    cp 2
    jr c, .next
    and 1
    ld b, a
    ld a, [wSwC]
    xor b
    jr z, .next
    ld a, 1
    ld [wNeedC], a
.next
    pop de
    ld a, e
    add CARTSIZE
    ld e, a
    jr nc, .nc
    inc d
.nc
    pop bc
    dec b
    jr nz, .loop
    ret

INCLUDE "build/assets.inc"









