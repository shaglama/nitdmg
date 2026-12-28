; EVENSONG - Made with Opus
; A song for fireflies. Each one in the meadow glows and sings to a beat of its
; own; fly among them with a lamp until they all glow together.
;
; This file has the start, the interrupts, what's drawn between frames, and the
; pages around the game. play.asm is the meadow, sound.asm all that's heard.
INCLUDE "build/defs.inc"

rP1   EQU $ff00
rIF   EQU $ff0f
rNR10 EQU $ff10
rNR11 EQU $ff11
rNR12 EQU $ff12
rNR13 EQU $ff13
rNR14 EQU $ff14
rNR21 EQU $ff16
rNR22 EQU $ff17
rNR23 EQU $ff18
rNR24 EQU $ff19
rNR30 EQU $ff1a
rNR31 EQU $ff1b
rNR32 EQU $ff1c
rNR33 EQU $ff1d
rNR34 EQU $ff1e
rNR41 EQU $ff20
rNR42 EQU $ff21
rNR43 EQU $ff22
rNR44 EQU $ff23
rNR50 EQU $ff24
rNR51 EQU $ff25
rNR52 EQU $ff26
rWAVE EQU $ff30
rLCDC EQU $ff40
rSTAT EQU $ff41
rSCY  EQU $ff42
rSCX  EQU $ff43
rLY   EQU $ff44
rLYC  EQU $ff45
rDMA  EQU $ff46
rBGP  EQU $ff47
rOBP0 EQU $ff48
rOBP1 EQU $ff49
rWY   EQU $ff4a
rWX   EQU $ff4b
rIE   EQU $ffff

B_RIGHT  EQU 0                          ; the bits of wKeys and wNew
B_LEFT   EQU 1
B_UP     EQU 2
B_DOWN   EQU 3
B_A      EQU 4
B_B      EQU 5
B_SELECT EQU 6
B_START  EQU 7
KEY_A     EQU $10
KEY_B     EQU $20
KEY_START EQU $80

MODE_TITLE     EQU 1                    ; 0 is the start, before any page
MODE_GUIDE     EQU 2
MODE_PROGRAMME EQU 3
MODE_PLAY      EQU 4
MODE_FINALE    EQU 5

SPLIT_NONE EQU 0                        ; what the STAT interrupt is for
SPLIT_PLAY EQU 1                        ; a palette each for sky, meadow and staff
SPLIT_LAKE EQU 2                        ; the ripples

PAL_NIGHT EQU %11100100                 ; the background as it's drawn
PAL_DIM   EQU %11111001                 ; and a shade darker
PAL_GLOW  EQU %10010000                 ; and one lighter
PAL_LIGHT EQU %10010000                 ; sprites that glow: white, light, dark
PAL_INK   EQU %11010000                 ; sprites with an outline: white, light, black

MAXFLIES EQU 8
GLOW     EQU 14                         ; frames that a firefly stays lit
MAXQUEUE EQU 16
SCREEN   EQU $9800
NOTICE   EQU $9c00
HIDDEN   EQU 144                        ; the window's place when it's away

; hl = the byte for fly c in one of the arrays below. a is lost.
At: MACRO
    ld h, HIGH(\1)
    ld a, LOW(\1)
    add c
    ld l, a
ENDM

SECTION "Shadow", WRAM0[$c000]
wOAM: ds 160

SECTION "State", WRAM0[$c100]           ; the tools read this page and the next
wMode:      ds 1
wAge:       ds 2                        ; frames since the page was opened
wKeys:      ds 1                        ; held, and newly pressed
wNew:       ds 1
wLate:      ds 1                        ; frames that weren't ready in time
wFade:      ds 1                        ; 0 clear to 3 black
wPalSky:    ds 1                        ; as they'd be with no fade
wPalMid:    ds 1
wPalStaff:  ds 1
wPalLight:  ds 1
wPalInk:    ds 1
wBlitLen:   ds 1                        ; a row of tiles for the next VBlank
wBlitTo:    ds 2
wBlit:      ds 20
wQueued:    ds 1                        ; and single ones: high, low, tile
wQueue:     ds MAXQUEUE * 3
wNotice:    ds 2                        ; the words that slide in, or 0
wNoticeRow: ds 1
wNoticeY:   ds 1
wCursor:    ds 1                        ; the song that's picked, from 0
wUnlocked:  ds 1                        ; the last that can be
wBest:      ds SONGS                    ; stars won, 0 to 3
wHintRow:   ds 1
wPageNo:    ds 1
wPulls:     ds 1
; --- the meadow
wState:     ds 1                        ; 0 singing, 1 together, 2 the moon is down
wPaused:    ds 1
wTick:      ds 2                        ; frames of play
wSong:      ds 1
wTempo:     ds 2                        ; from here on as in the song's data
wGap:       ds 1
wMoonEvery: ds 1
wStars3:    ds 1
wStars2:    ds 1
wFlies:     ds 1
wFrogs:     ds 1
wFrogData:  ds 8
wPX:        ds 2                        ; the player, in 256ths of a pixel
wPY:        ds 2
wVX:        ds 1                        ; in 16ths of a pixel a frame
wVY:        ds 1
wCool:      ds 1                        ; frames until the lamp is ready
wRing:      ds 1                        ; and left of its flash
wRingX:     ds 1
wRingY:     ds 1
wMoonX:     ds 1
wMoonWait:  ds 1
wSince:     ds 1                        ; frames since a beat was counted
wTogether:  ds 1
wBeats:     ds 1
wPulse:     ds 1
wAnswered:  ds 1                        ; somebody saw this flash
wWave:      ds 1                        ; what's left of a croak
wWaveX:     ds 1
wWaveY:     ds 1
wWon:       ds 1                        ; stars, this time
wStep:      ds 1                        ; how far the ending has come
wStepWait:  ds 1
wGone:      ds 1
wFrog:      ds 2 * 8                    ; FROG_* in play.asm

SECTION "Flies", WRAM0[$c200]           ; one byte a fly in each
wPhaseLo:   ds MAXFLIES
wPhase:     ds MAXFLIES
wX:         ds MAXFLIES
wY:         ds MAXFLIES
wBaseX:     ds MAXFLIES
wBaseY:     ds MAXFLIES
wNote:      ds MAXFLIES
wWay:       ds MAXFLIES
wWhere:     ds MAXFLIES
wTop:       ds MAXFLIES
wGlow:      ds MAXFLIES
wJolt:      ds MAXFLIES
wNear:      ds MAXFLIES
wWas:       ds MAXFLIES

SECTION "Stack", WRAM0[$cf00]
    ds $100
StackTop:

SECTION "Fast", HRAM
hDma:       ds 10
hReady:     ds 1                        ; the frame is made
hTick:      ds 1                        ; a VBlank has been
hSplit:     ds 1
hPalSky:    ds 1                        ; faded, for the interrupts
hPalMid:    ds 1
hPalStaff:  ds 1
hPalLight:  ds 1
hPalInk:    ds 1
hWY:        ds 1
hRipple:    ds 1
hHereX:     ds 1                        ; for Within
hHereY:     ds 1

SECTION "Save", SRAM[$a000]
sMark:      ds 4
sBest:      ds SONGS
sSum:       ds 1

SECTION "VBlankVector", ROM0[$40]
    jp VBlank
SECTION "StatVector", ROM0[$48]
    jp Stat

SECTION "Entry", ROM0[$100]
    nop
    jp Start
    ds $150 - @, 0

SECTION "Main", ROM0[$150]
    db "EVENSONG - Made with Opus", 0

Start:
    di
    ld sp, StackTop
.wait
    ldh a, [rLY]
    cp 144
    jr c, .wait
    xor a
    ldh [rLCDC], a
    ldh [rSCX], a
    ldh [rSCY], a
    ldh [rIF], a
    ld hl, $c000
    ld bc, $0f00                        ; but not the stack
    call Clear
    ld hl, $8000
    ld bc, $2000
    call Clear
    ld hl, hReady
    ld b, hHereY - hReady + 1
    xor a
.high
    ld [hl+], a
    dec b
    jr nz, .high
    inc a
    ld [$2000], a                       ; the second 16 KiB, and it stays
    ld hl, hDma
    ld de, DmaCode
    ld b, DmaCodeEnd - DmaCode
.dma
    ld a, [de]
    inc de
    ld [hl+], a
    dec b
    jr nz, .dma
    ld hl, $9200                        ; tile 20 is the space
    ld de, Letters
    ld bc, LettersEnd - Letters
    call Copy
    ld hl, $9000 + T_STAR0 * 16
    ld de, Common
    ld bc, CommonEnd - Common
    call Copy
    ld hl, $8000
    ld de, Sprites
    ld bc, SpritesEnd - Sprites
    call Copy
    ld a, HIDDEN
    ldh [hWY], a
    ldh [rWY], a
    ld a, 7
    ldh [rWX], a
    ld a, $ff
    ldh [rBGP], a
    ldh [hPalSky], a
    ld a, 3
    ld [wFade], a
    ld a, $40                           ; STAT asks at LY = LYC and nowhere else
    ldh [rSTAT], a
    call SoundStart
    call LoadSave
    ld a, 1
    ldh [rIE], a
    ld a, %11100111                     ; the window from 9C00, tiles from 8800,
    ldh [rLCDC], a                      ; sprites 8 by 16
    ei
    call OpenTitle

Main:
    call WaitFrame
    call ReadKeys
    ld hl, wAge
    inc [hl]
    jr nz, .aged
    inc hl
    inc [hl]
.aged
    ld a, [wFade]                       ; a page comes out of the dark
    or a
    jr z, .clear
    ld a, [wAge]
    and 3
    jr nz, .clear
    ld hl, wFade
    dec [hl]
.clear
    call Page
    call Fade
    call SoundTick
    jr Main

Page:
    ld a, [wMode]
    dec a
    jp z, TitlePage
    dec a
    jp z, GuidePage
    dec a
    jp z, ProgrammePage
    dec a
    jp z, PlayPage
    jp FinalePage

; --- memory -------------------------------------------------------------------
Clear:                                  ; bc bytes from hl
    ld [hl], 0
    inc hl
    dec bc
    ld a, b
    or c
    jr nz, Clear
    ret

Copy:                                   ; bc bytes from de to hl, LCD off
    ld a, [de]
    inc de
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, Copy
    ret

; bc bytes from de to VRAM at hl with the LCD on. Between modes 0 and 3 there's
; always mode 2, 20 M-cycles, so a byte that was allowed also lands. The music
; goes on meanwhile. None at all is fine: a scene with few tiles has no second half.
CopyLive:
    ld a, b
    or c
    ret z
.byte
    ldh a, [rSTAT]
    and 2
    jr nz, .byte
    ld a, [de]
    ld [hl+], a
    inc de
    dec bc
    ld a, c
    and 15
    call z, Meanwhile
    jr CopyLive

PutLive:                                ; a to VRAM at hl+
    push af
.wait
    ldh a, [rSTAT]
    and 2
    jr nz, .wait
    pop af
    ld [hl+], a
    ret

Meanwhile:                              ; keep time while a page is loaded
    ldh a, [hTick]
    or a
    ret z
    xor a
    ldh [hTick], a
    push bc
    push de
    push hl
    call SoundTick
    pop hl
    pop de
    pop bc
    ret

ShowMap:                                ; the 20 by 18 tiles at de
    ld hl, SCREEN
    ld a, 18
.row
    push af
    ld bc, 20
    call CopyLive
    ld bc, 12
    add hl, bc
    pop af
    dec a
    jr nz, .row
    ret

; --- frames -------------------------------------------------------------------
WaitFrame:
    ldh a, [hTick]
    or a
    jr z, .early
    ld hl, wAge                         ; a page that's just been laid out may be
    ld a, [hl+]
    or [hl]
    jr z, .early
    ld hl, wLate
    inc [hl]
.early
    ld a, 1
    ldh [hReady], a
.wait
    ldh a, [hTick]
    or a
    jr nz, .ticked
    halt
    nop
    jr .wait
.ticked
    xor a
    ldh [hTick], a
    ret

ReadKeys:
    ld a, $20
    ldh [rP1], a
    ldh a, [rP1]
    ldh a, [rP1]
    cpl
    and 15
    ld b, a
    ld a, $10
    ldh [rP1], a
    ldh a, [rP1]
    ldh a, [rP1]
    ldh a, [rP1]
    ldh a, [rP1]
    cpl
    and 15
    swap a
    or b
    ld b, a
    ld a, $30
    ldh [rP1], a
    ld hl, wKeys
    ld a, [hl]
    cpl
    and b
    ld [hl], b
    ld [wNew], a
    ret

DmaCode:
    ld a, HIGH(wOAM)
    ldh [rDMA], a
    ld a, 40
.wait
    dec a
    jr nz, .wait
    ret
DmaCodeEnd:

VBlank:
    push af
    push bc
    push de
    push hl
    ldh a, [hPalSky]
    ldh [rBGP], a
    ldh a, [hPalLight]
    ldh [rOBP0], a
    ldh a, [hPalInk]
    ldh [rOBP1], a
    ldh a, [hWY]
    ldh [rWY], a
    ldh a, [hSplit]
    dec a
    ld a, SKY_END - 1
    jr z, .split
    ld a, LAKE_TOP - 1
.split
    ldh [rLYC], a
    ld hl, hRipple
    inc [hl]
    ldh a, [hReady]
    or a
    jr z, .late
    xor a
    ldh [hReady], a
    call hDma
    call Blit
.late
    ld a, 1
    ldh [hTick], a
    pop hl
    pop de
    pop bc
    pop af
    reti

Blit:
    ld a, [wBlitLen]
    or a
    jr z, .queue
    ld b, a
    xor a
    ld [wBlitLen], a
    ld hl, wBlitTo
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld d, a
.row
    ld a, [hl+]
    ld [de], a
    inc e
    dec b
    jr nz, .row
.queue
    ld a, [wQueued]
    or a
    ret z
    ld b, a
    xor a
    ld [wQueued], a
    ld hl, wQueue
.one
    ld a, [hl+]
    ld d, a
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld [de], a
    dec b
    jr nz, .one
    ret

Enqueue:                                ; tile a at de, in the next VBlank
    push hl
    push bc
    ld b, a
    ld a, [wQueued]
    cp MAXQUEUE
    jr nc, .full
    ld c, a
    inc a
    ld [wQueued], a
    ld a, c
    add a
    add c
    add LOW(wQueue)
    ld l, a
    ld h, HIGH(wQueue)
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld [hl], b
.full
    pop bc
    pop hl
    ret
    ASSERT HIGH(wQueue) == HIGH(wQueue + MAXQUEUE * 3)

QueueRow:                               ; b tiles from hl, to de, in the next VBlank
    ld a, b
    ld [wBlitLen], a
    ld a, e
    ld [wBlitTo], a
    ld a, d
    ld [wBlitTo + 1], a
    ld de, wBlit
.copy
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .copy
    ret

; Each change waits for the HBlank before the line it's for, so it never shows
; within a line.
Stat:
    push af
    push bc
    ldh a, [hSplit]
    cp SPLIT_LAKE
    jr z, .lake
    ldh a, [rLYC]
    cp STAFF_TOP - 1
    jr z, .staff
    ldh a, [hPalMid]
    ld c, a
    ld b, STAFF_TOP - 1
    jr .palette
.staff
    ldh a, [hPalStaff]
    ld c, a
    ld b, SKY_END - 1
.palette
    ldh a, [rSTAT]
    and 3
    jr nz, .palette
    ld a, c
    ldh [rBGP], a
    jr .next
.lake
    ldh a, [rLYC]
    inc a
    cp LAKE_END
    jr nc, .shore
    ld b, a
    push hl
    ldh a, [hRipple]
    srl a
    srl a
    add b
    and 31
    add LOW(Ripple)
    ld l, a
    ld h, HIGH(Ripple)
    ld c, [hl]
    pop hl
    jr .scroll
.shore
    ld b, LAKE_TOP - 1
    ld c, 0
.scroll
    ldh a, [rSTAT]
    and 3
    jr nz, .scroll
    ld a, c
    ldh [rSCX], a
.next
    ld a, b
    ldh [rLYC], a
    pop bc
    pop af
    reti

; --- light --------------------------------------------------------------------
Fade:                                   ; the palettes, as dark as wFade says
    ld a, [wFade]
    ld b, a
    ld de, hPalSky
    ld hl, wPalSky
.next
    ld a, [hl+]
    push hl
    push de
    call Darken
    pop de
    pop hl
    ld [de], a
    inc e
    ld a, e
    cp LOW(hPalInk) + 1
    jr nz, .next
    ret

Darken:                                 ; palette a, by b shades
    inc b
    dec b
    ret z
    ld c, a
    ld d, 4
.shade
    ld a, c
    and 3
    add b
    cp 4
    jr c, .fits
    ld a, 3
.fits
    rrca
    rrca
    ld h, a
    ld a, e
    srl a
    srl a
    or h
    ld e, a
    srl c
    srl c
    dec d
    jr nz, .shade
    ret

; Fade out, then put away the sprites, the window and the splits. What follows
; can change VRAM as it likes, in the dark.
Blackout:
    ld a, [wFade]
    cp 3
    jr z, .dark
    inc a
    ld [wFade], a
    ld b, 4
.hold
    push bc
    call Fade
    call SoundTick
    call WaitFrame
    pop bc
    dec b
    jr nz, .hold
    jr Blackout
.dark
    ld hl, wOAM
    ld b, 160
    xor a
.sprites
    ld [hl+], a
    dec b
    jr nz, .sprites
    ld [wNotice], a
    ld [wNotice + 1], a
    ld a, HIDDEN
    ldh [hWY], a
    ld [wNoticeY], a
    call SoundTick
    call WaitFrame
    ld a, 1
    ldh [rIE], a
    xor a
    ldh [hSplit], a
    ldh [rSCX], a
    ld a, PAL_NIGHT
    ld [wPalSky], a
    ld [wPalMid], a
    ld [wPalStaff], a
    ld a, PAL_LIGHT
    ld [wPalLight], a
    ld a, PAL_INK
    ld [wPalInk], a
    ret

; The page is ready: mode a, with the splits of c.
Begin:
    ld [wMode], a
    ld a, c
    ldh [hSplit], a
    or a
    jr z, .plain
    ld a, 255                           ; no line, until the VBlank sets the first
    ldh [rLYC], a
    xor a
    ldh [rIF], a
    ld a, 3
    ldh [rIE], a
.plain
    xor a
    ld [wAge], a
    ld [wAge + 1], a
    ld [wNew], a
    ldh [hTick], a
    ret

; --- the lake: the title and the last page --------------------------------------
LakeEdges:                              ; de = the map: tiles for what ripples in
    ld hl, 20 * (LAKE_TOP / 8)
    add hl, de
    ld d, h
    ld e, l
    ld hl, SCREEN + 32 * (LAKE_TOP / 8) + 31
    ld b, (LAKE_END - LAKE_TOP) / 8
.row
    ld a, [de]                          ; the first column again, to its left
    call PutLive
    push hl
    ld hl, 19
    add hl, de
    ld d, h
    ld e, l
    pop hl
    push hl
    push bc
    ld bc, -12
    add hl, bc
    pop bc
    ld a, [de]                          ; and the last, to its right
    call PutLive
    pop hl
    inc de
    push bc
    ld bc, 31
    add hl, bc
    pop bc
    dec b
    jr nz, .row
    ret

OpenTitle:
    call Blackout
    ld hl, $8800
    ld de, LakeHigh
    ld bc, LakeHighEnd - LakeHigh
    call CopyLive
    ld hl, $9000
    ld de, LakeLow
    ld bc, LakeLowEnd - LakeLow
    call CopyLive
    ld de, Map_title
    push de
    call ShowMap
    pop de
    call LakeEdges
    ld hl, TitleFlies
    call LakeFlies
    call TuneStart
    ld a, MODE_TITLE
    ld c, SPLIT_LAKE
    jp Begin

LakeFlies:                              ; the eight at hl
    ld a, MAXFLIES
    ld [wFlies], a
    call LoadFlies
    xor a
    ld [wTick], a
    ld [wTick + 1], a
    ld [wPulls], a
    ld [wGone], a
    ld [wTempo], a
    ld a, 4                             ; half a bar of the tune
    ld [wTempo + 1], a
    ret

TitlePage:
    call LakeLife
    ld a, [wNew]
    and KEY_A | KEY_START
    jp nz, OpenProgramme
    ld a, [wNew]
    and KEY_B
    ret z
    call Tap
    xor a
    ld [wPageNo], a
    jp OpenGuide

; Left alone, fireflies fall into step. These hear the tune: each half bar pulls
; every one a quarter of the way to it. After a while a breeze scatters them.
LakeLife:
    ld a, [wHalfBar]
    or a
    jr z, .drift
    xor a
    ld [wHalfBar], a
    ld hl, wPulls
    inc [hl]
    ld a, [hl]
    cp 16
    jr c, .pull
    ld a, [wMode]
    cp MODE_FINALE                      ; but not on the last page
    jr z, .pull
    ld [hl], 0
    ld c, 0
.scatter
    At wPhase
    ld a, c
    swap a
    add a
    add c
    add [hl]
    ld [hl], a
    inc c
    ld a, c
    cp MAXFLIES
    jr nz, .scatter
    jr .drift
.pull
    ld c, 0
.each
    At wPhase
    ld a, [hl]
    ld b, a
    sra a
    sra a
    cpl
    inc a
    add b
    ld [hl], a
    inc c
    ld a, c
    cp MAXFLIES
    jr nz, .each
.drift
    ld hl, wTick
    inc [hl]
    jr nz, .ticked
    inc hl
    inc [hl]
.ticked
    call MoveFlies
    ld c, 0
.phase
    At wGlow
    ld a, [hl]
    or a
    jr z, .dark
    dec [hl]
.dark
    At wPhase
    ld a, [wTempo + 1]
    add [hl]
    ld [hl], a
    jr nc, .same
    At wGlow
    ld [hl], GLOW
.same
    inc c
    ld a, c
    cp MAXFLIES
    jr nz, .phase
    call SpritesBegin
    call DrawFlies
    jp SpritesDone

OpenFinale:
    call Blackout
    ld hl, $8800
    ld de, NightHigh
    ld bc, NightHighEnd - NightHigh
    call CopyLive
    ld hl, $9000
    ld de, NightLow
    ld bc, NightLowEnd - NightLow
    call CopyLive
    ld de, Map_finale
    push de
    call ShowMap
    pop de
    call LakeEdges
    ld hl, wBest                        ; the stars, all told
    ld b, SONGS
    xor a
.sum
    add [hl]
    inc hl
    dec b
    jr nz, .sum
    ld b, "0"
.tens
    cp 10
    jr c, .ones
    sub 10
    inc b
    jr .tens
.ones
    add "0"
    ld c, a
    ld hl, SCREEN + 32 * 15 + 3
    ld a, b
    call PutLive
    ld a, c
    call PutLive
    ld hl, FinaleFlies
    call LakeFlies
    call TuneStart
    ld a, MODE_FINALE
    ld c, SPLIT_LAKE
    jp Begin

FinalePage:
    call LakeLife
    ld a, [wAge + 1]                    ; not by the press that ended the song
    or a
    jr nz, .listen
    ld a, [wAge]
    cp 60
    ret c
.listen
    ld a, [wNew]
    and KEY_A | KEY_B | KEY_START
    jp nz, OpenTitle
    ret

; --- how to sing ----------------------------------------------------------------
OpenGuide:
    call Blackout
    ld de, GuideText
    ld a, [wPageNo]
    or a
    jr z, .first
    ld de, GuideText + 360
.first
    call ShowMap
    ld a, MODE_GUIDE
    ld c, SPLIT_NONE
    jp Begin

GuidePage:
    ld a, [wNew]
    bit B_B, a
    jp nz, OpenTitle
    and KEY_A | KEY_START
    ret z
    call Tap
    ld hl, wPageNo
    inc [hl]
    ld a, [hl]
    cp 2
    jp z, OpenTitle
    jr OpenGuide

; --- tonight's songs --------------------------------------------------------------
OpenProgramme:
    call Tap
    call Blackout
    ld de, ProgrammeText
    call ShowMap
    ld de, SCREEN + 32 * 3 + 5
    ld c, 0
.song
    push de
    ld h, d
    ld l, e
    ld a, [wUnlocked]
    cp c
    jr nc, .open
    ld b, 7                             ; not yet: a line of dots for its name
.dots
    ld a, "."
    call PutLive
    dec b
    jr nz, .dots
    jr .next
.open
    ld de, 10
    add hl, de
    push hl
    ld hl, wBest
    ld b, 0
    add hl, bc
    ld a, [hl]
    pop hl
    call Stars
.next
    pop hl
    ld de, 32
    add hl, de
    ld d, h
    ld e, l
    inc c
    ld a, c
    cp SONGS
    jr nz, .song
    xor a
    ld [wHintRow], a
    ld [wGlow], a
    ld a, [wTuneOn]
    or a
    call z, TuneStart
    ld a, MODE_PROGRAMME
    ld c, SPLIT_NONE
    jp Begin

Stars:                                  ; a of three, at hl
    ld d, a
    ld b, 3
.star
    ld a, d
    or a
    ld a, T_STAR0
    jr z, .dim
    dec d
    ld a, T_STAR1
.dim
    call PutLive
    dec b
    jr nz, .star
    ret

ProgrammePage:
    ld a, [wNew]
    bit B_B, a
    jp nz, OpenTitle
    bit B_START, a
    jr nz, .sing
    bit B_A, a
    jr nz, .sing
    ld hl, wCursor
    bit B_UP, a
    jr z, .notup
    ld a, [hl]
    or a
    jr z, .still
    dec [hl]
    jr .moved
.notup
    bit B_DOWN, a
    jr z, .still
    ld a, [wUnlocked]
    cp [hl]
    jr z, .still
    inc [hl]
.moved
    call Tap
    xor a
    ld [wHintRow], a
.still
    call HintTick
    ld hl, wGlow                        ; the cursor glows with the tune
    ld a, [hl]
    or a
    jr z, .dark
    dec [hl]
.dark
    ld a, [wHalfBar]
    or a
    jr z, .draw
    xor a
    ld [wHalfBar], a
    ld [hl], GLOW
.draw
    call SpritesBegin
    ld a, [wCursor]
    add a
    add a
    add a
    add 3 * 8 + 4
    ld b, a
    ld c, 13
    ld a, [wGlow]
    call DrawGlow
    jp SpritesDone
.sing
    call Tap
    jp OpenPlay

HintTick:                               ; a row of it each frame
    ld a, [wHintRow]
    cp 4
    ret z
    ld c, a
    inc a
    ld [wHintRow], a
    ld a, [wCursor]                     ; 72 letters a song, 18 a row
    add a
    add a
    add c
    ld hl, HintText
    ld de, 18
    or a
    jr z, .found
.seek
    add hl, de
    dec a
    jr nz, .seek
.found
    push hl
    ld a, c
    swap a
    add a
    ld e, a
    ld d, 0
    ld hl, SCREEN + 32 * 12 + 1
    add hl, de
    ld d, h
    ld e, l
    pop hl
    ld b, 18
    jp QueueRow

; --- words over the staff -------------------------------------------------------
Say:                                    ; the four rows at hl slide in
    ld a, l
    ld [wNotice], a
    ld a, h
    ld [wNotice + 1], a
    xor a
    ld [wNoticeRow], a
    ld a, HIDDEN
    ld [wNoticeY], a
    ret

Unsay:
    xor a
    ld [wNotice], a
    ld [wNotice + 1], a
    ld a, HIDDEN
    ld [wNoticeY], a
    ldh [hWY], a
    ret

NoticeTick:                             ; its rows, one a frame, then up it comes
    ld hl, wNotice + 1
    ld a, [hl-]
    or a
    ret z
    ld l, [hl]
    ld h, a
    ld a, [wNoticeRow]
    cp 4
    jr nc, .slide
    ld c, a
    inc a
    ld [wNoticeRow], a
    ld de, 20
    ld a, c
    or a
    jr z, .found
.seek
    add hl, de
    dec a
    jr nz, .seek
.found
    ld a, c
    swap a
    add a
    ld e, a
    ld d, HIGH(NOTICE)
    ld b, 20
    jp QueueRow
.slide
    jr nz, .rise
    inc a
    ld [wNoticeRow], a
    ld a, [wState]                      ; the stars, if some were won
    dec a
    jr nz, .rise
    ld a, [wPaused]
    or a
    jr nz, .rise
    ld a, [wWon]
    ld c, a
    ld de, NOTICE + 32 + 15
    ld b, 3
.star
    ld a, c
    or a
    ld a, T_STAR0
    jr z, .dim
    dec c
    ld a, T_STAR1
.dim
    call Enqueue
    inc e
    dec b
    jr nz, .star
.rise
    ld a, [wNoticeY]
    cp STAFF_TOP
    ret z
    sub 4
    ld [wNoticeY], a
    ldh [hWY], a
    ret

; --- what the battery keeps -------------------------------------------------------
SaveMark: db "EVE1"

LoadSave:
    ld a, $0a
    ld [$0000], a
    xor a
    ld [$4000], a
    ld hl, sMark
    ld de, SaveMark
    ld b, 4
.mark
    ld a, [de]
    inc de
    cp [hl]
    jr nz, .new
    inc hl
    dec b
    jr nz, .mark
    ld b, SONGS
    ld c, $5a
.sum
    ld a, [hl+]
    cp 4
    jr nc, .new
    add c
    ld c, a
    dec b
    jr nz, .sum
    ld a, [hl]
    cp c
    jr nz, .new
    ld hl, sBest
    ld de, wBest
    ld b, SONGS
.copy
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .copy
.new                                    ; or none: wBest is all zero
    xor a
    ld [$0000], a
    call Unlock
    ld a, [wUnlocked]
    ld [wCursor], a
    ret

Unlock:                                 ; up to the first song not yet sung
    ld hl, wBest
    ld c, 0
.next
    ld a, [hl+]
    or a
    jr z, .here
    inc c
    ld a, c
    cp SONGS - 1
    jr nz, .next
.here
    ld a, c
    ld [wUnlocked], a
    ret

WriteSave:
    ld a, $0a
    ld [$0000], a
    xor a
    ld [$4000], a
    ld hl, sMark
    ld de, SaveMark
    ld b, 4
.mark
    ld a, [de]
    inc de
    ld [hl+], a
    dec b
    jr nz, .mark
    ld de, wBest
    ld b, SONGS
    ld c, $5a
.copy
    ld a, [de]
    inc de
    ld [hl+], a
    add c
    ld c, a
    dec b
    jr nz, .copy
    ld [hl], c
    xor a
    ld [$0000], a
    ret

INCLUDE "src/play.asm"
INCLUDE "src/sound.asm"
INCLUDE "build/assets.inc"
