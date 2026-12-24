; ==============================================================================
; diag.asm — Built-in NITDMG Hardware Verification & APU Sound Test Suite
; Accessible by pressing SELECT on the Title Screen.
; Tests:
;   1. SM83 CPU ALU / DAA BCD / POP AF low-nibble hardwire ($F0) / ADD SP,e8
;   2. HRAM ($FF80) OAM DMA transfer & $FE00-$FE9F readback integrity
;   3. Hardware Timer (rDIV reset, rTAC 4096 Hz, rTIMA overflow & IF.2 latch)
;   4. Dual-stage STAT LYC=LY Interrupt chain (LYC=31 and LYC=127 hit mask)
;   5. Live Joypad Matrix Visualizer + Isolated 4-Channel APU Test Triggers
; Made with Gemini 4 Carbon
; ==============================================================================

SECTION "DiagRAM", WRAM0
wDiagCpuPass:   db
wDiagDmaPass:   db
wDiagTimPass:   db
wDiagLycPass:   db
wDiagApuSel:    db

SECTION "DiagCode", ROM0

RunDiagSuite:
    ; Ensure we have observed at least 2 full gameplay/title frames so wStatHitHistory
    ; recorded the dual-stage LYC=31 & LYC=127 STAT ISR hits before turning LCD off!
    ld a, [wStatHitHistory]
    and $03
    cp $03
    ld a, 1
    jr z, .lycOk
    xor a
.lycOk:
    ld [wDiagLycPass], a

    di
    call SafeDisableLCD
    call ClearShadowOAM

    ; --- TEST 1: SM83 CPU ALU / POP AF / DAA / SWAP / ADD SP,e8 ---
    ld a, 1
    ld [wDiagCpuPass], a

    ; 1a) POP AF must force lower 4 bits of F to 0 (classic DMG emulator bug trap!)
    ld bc, $12FF
    push bc
    pop af
    push af
    pop de
    ld a, e
    and $0F
    jr nz, .cpuFail

    ; 1b) BCD DAA addition: $19 + $28 -> $47 (C=0)
    ld a, $19
    add a, $28
    daa
    jr c, .cpuFail
    cp $47
    jr nz, .cpuFail

    ; 1c) BCD DAA subtraction: $47 - $19 -> $28
    ld a, $47
    sub $19
    daa
    cp $28
    jr nz, .cpuFail

    ; 1d) SWAP nibble test: SWAP($A5) == $5A
    ld a, $A5
    swap a
    cp $5A
    jr nz, .cpuFail

    ; 1e) Signed ADD SP, -2
    ld hl, sp+0
    add sp, -2
    ld d, h
    ld e, l
    ld hl, sp+0
    add sp, 2
    ; DE - 2 should equal HL
    dec de
    dec de
    ld a, d
    cp h
    jr nz, .cpuFail
    ld a, e
    cp l
    jr z, .cpuDone
.cpuFail:
    xor a
    ld [wDiagCpuPass], a
.cpuDone:

    ; --- TEST 2: HRAM OAM DMA ($FF80 -> $FE00..$FE9F) while LCD is safely off ---
    ld hl, wShadowOAM
    ld b, 160
    ld c, $37
.fillDma:
    ld a, c
    ld [hl+], a
    add a, 5
    ld c, a
    dec b
    jr nz, .fillDma

    call _HRAM          ; Execute OAM DMA from HRAM $FF80

    ld hl, _OAMRAM
    ld b, 160
    ld c, $37
    ld a, 1
    ld [wDiagDmaPass], a
.chkDma:
    ld a, [hl+]
    cp c
    jr z, .dmaNext
    xor a
    ld [wDiagDmaPass], a
.dmaNext:
    ld a, c
    add a, 5
    ld c, a
    dec b
    jr nz, .chkDma

    call ClearShadowOAM
    call _HRAM

    ; --- TEST 3: Hardware Timer (rDIV / rTIMA / rTAC / rIF bit 2) ---
    xor a
    ldh [rTAC], a
    ldh [rDIV], a
    ld a, $FE           ; 2 ticks until overflow!
    ldh [rTIMA], a
    ld a, $F0
    ldh [rTMA], a
    ldh a, [rIF]
    and ~IEF_TIMER
    ldh [rIF], a
    ld a, TACF_START | TACF_262KHZ ; 16 T-cycles per tick -> overflows within ~32-48 T-cycles
    ldh [rTAC], a
    ld b, 40
.waitTim:
    dec b
    jr nz, .waitTim
    ldh a, [rIF]
    and IEF_TIMER
    ld a, 1
    jr nz, .timOk
    xor a
.timOk:
    ld [wDiagTimPass], a
    ; Restore standard 4096 Hz gameplay timer
    ld a, 256 - 68
    ldh [rTMA], a
    ldh [rTIMA], a
    ld a, TACF_START | TACF_4KHZ
    ldh [rTAC], a

    ; --- Draw Diagnostic Screen on BG ($9800) ---
    call ClearBGMap
    xor a
    ld [wDiagApuSel], a
    ld [wCameraX], a
    ld [wParallaxSCX], a
    ldh [rSCX], a
    ldh [rSCY], a

    ; Top Frame Box (20x18)
    ld hl, _SCRN0
    ld de, StrDiagHdr1
    call PrintAtHL
    ld hl, _SCRN0 + 32 * 1
    ld de, StrDiagHdr2
    call PrintAtHL

    ld hl, _SCRN0 + 32 * 3 + 1
    ld de, StrDiagCpu
    call PrintAtHL
    ld a, [wDiagCpuPass]
    ld hl, _SCRN0 + 32 * 3 + 15
    call PrintPassFail

    ld hl, _SCRN0 + 32 * 5 + 1
    ld de, StrDiagDma
    call PrintAtHL
    ld a, [wDiagDmaPass]
    ld hl, _SCRN0 + 32 * 5 + 15
    call PrintPassFail

    ld hl, _SCRN0 + 32 * 7 + 1
    ld de, StrDiagTim
    call PrintAtHL
    ld a, [wDiagTimPass]
    ld hl, _SCRN0 + 32 * 7 + 15
    call PrintPassFail

    ld hl, _SCRN0 + 32 * 9 + 1
    ld de, StrDiagLyc
    call PrintAtHL
    ld a, [wDiagLycPass]
    ld hl, _SCRN0 + 32 * 9 + 15
    call PrintPassFail

    ld hl, _SCRN0 + 32 * 11 + 1
    ld de, StrDiagApuLbl
    call PrintAtHL

    ld hl, _SCRN0 + 32 * 13 + 1
    ld de, StrDiagPadLbl
    call PrintAtHL

    ld hl, _SCRN0 + 32 * 15 + 1
    ld de, StrDiagHelp
    call PrintAtHL

    ld hl, _SCRN0 + 32 * 17
    ld de, StrDiagCred
    call PrintAtHL

    ; Silence music (including CH3 wave DAC) during isolated APU test
    xor a
    call AudioPlayTrack

    ; Re-enable LCD in clean Menu mode (no Window overlay), preserving $E0/$C0 sprite palettes
    xor a
    ld [wUseSplitHUD], a
    ld a, %11100100
    ld [wTargetBGP], a
    ldh [rBGP], a
    ld a, %11100000     ; Keep rOBP0 at high-contrast $E0
    ldh [rOBP0], a
    ld a, %11000000
    ldh [rOBP1], a
    ld a, IEF_VBLANK | IEF_TIMER
    ldh [rIE], a
    xor a
    ldh [rIF], a
    ld a, LCDC_MENU
    ldh [rLCDC], a
    ei

.diagLoop:
    call WaitVBlank
    ; Update live APU selector & Joypad state safely right at top of VBlank/frame
    ; (WaitVBlank just returned at LY=144..145, plenty of VBlank cycles left!)
    call UpdateDiagLiveRow
    call ReadJoypad

    ld a, [wJoyPressed]
    bit PADB_B, a
    jr nz, .exitDiag
    bit PADB_START, a
    jr nz, .exitDiag

    bit PADB_RIGHT, a
    jr z, .notRight
    ld a, [wDiagApuSel]
    inc a
    and 3
    ld [wDiagApuSel], a
.notRight:
    ld a, [wJoyPressed]
    bit PADB_LEFT, a
    jr z, .notLeft
    ld a, [wDiagApuSel]
    dec a
    and 3
    ld [wDiagApuSel], a
.notLeft:
    ld a, [wJoyPressed]
    bit PADB_A, a
    jr z, .diagLoop
    call TriggerDiagApuTone
    jr .diagLoop

.exitDiag:
    xor a
    call AudioPlayTrack
    ret

PrintPassFail:
    or a
    ld de, StrPass
    jr nz, .go
    ld de, StrFail
.go:
    jp PrintAtHL

UpdateDiagLiveRow:
    ; Print selected APU channel name at row 11 col 10
    ld a, [wDiagApuSel]
    and 3
    ld hl, DiagApuNames
    ld e, a
    ld d, 0
    ; multiply by 10
    sla e
    ld c, e
    sla e
    sla e
    ld a, e
    add a, c
    ld e, a
    add hl, de
    ld d, h
    ld e, l
    ld hl, _SCRN0 + 32 * 11 + 10
    call PrintAtHL

    ; Print live Joypad flags at row 13 cols 5..19 (all 8 flags visible on 20-col screen):
    ; cols 1..4 = "PAD:", cols 5,7,9,11,13,15,17,19 = R L U D A B S T
    ld hl, _SCRN0 + 32 * 13 + 5
    ld a, [wJoyHeld]
    ld b, a
    ld c, 'R'
    bit PADB_RIGHT, b
    call PutPadBit
    ld c, 'L'
    bit PADB_LEFT, b
    call PutPadBit
    ld c, 'U'
    bit PADB_UP, b
    call PutPadBit
    ld c, 'D'
    bit PADB_DOWN, b
    call PutPadBit
    ld c, 'A'
    bit PADB_A, b
    call PutPadBit
    ld c, 'B'
    bit PADB_B, b
    call PutPadBit
    ld c, 'S'
    bit PADB_SELECT, b
    call PutPadBit
    ld c, 'T'
    bit PADB_START, b
    jr nz, .lastOn
    ld a, '-'
    jr .lastWr
.lastOn:
    ld a, c
.lastWr:
    ld [hl], a
    ret

PutPadBit:
    jr nz, .on
    ld a, '-'
    jr .wr
.on:
    ld a, c
.wr:
    ld [hl+], a
    ld a, ' '
    ld [hl+], a
    ret

TriggerDiagApuTone:
    ld a, [wDiagApuSel]
    or a
    jr z, .ch1
    cp 1
    jr z, .ch2
    cp 2
    jr z, .ch3
    ; CH4 LFSR Noise burst
    jp PlaySfxExplode
.ch1:
    jp PlaySfxUnlock
.ch2:
    ld a, $80
    ldh [rNR21], a
    ld a, $F3
    ldh [rNR22], a
    ld a, $06
    ldh [rNR23], a
    ld a, $87
    ldh [rNR24], a
    ret
.ch3:
    ld a, $80
    ldh [rNR30], a
    ld a, $40           ; 192/256s hardware length counter so CH3 test tone auto-stops
    ldh [rNR31], a
    ld a, $20
    ldh [rNR32], a
    ld a, $14
    ldh [rNR33], a
    ld a, $C6           ; Trigger + Length Enable
    ldh [rNR34], a
    ret

StrDiagHdr1:   db "== NITDMG HW TEST ==", 0
StrDiagHdr2:   db " CARBON CORE  v1.1  ", 0
StrDiagCpu:    db "1.SM83 ALU/AF:", 0
StrDiagDma:    db "2.HRAM OAMDMA:", 0
StrDiagTim:    db "3.TIMA/DIV IR:", 0
StrDiagLyc:    db "4.STAT LYC IR:", 0
StrDiagApuLbl: db "5.APU A:", 0
StrDiagPadLbl: db "PAD:", 0
StrDiagHelp:   db "L/R+A:APU B:RETURN", 0
StrDiagCred:   db "Gemini 4 Carbon ROM ", 0
StrPass:       db "PASS", 0
StrFail:       db "FAIL", 0

DiagApuNames:
    db "<CH1 SWP>", 0
    db "<CH2 PLS>", 0
    db "<CH3 WAV>", 0
    db "<CH4 NSE>", 0
