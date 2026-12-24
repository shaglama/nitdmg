; ==============================================================================
; audio.asm — 4-Channel DMG APU Chiptune Tracker & Priority SFX Engine
; Exercises CH1 (Sweep+Pulse), CH2 (Pulse), CH3 (Custom Wave RAM), CH4 (Noise)
; Made with Gemini 4 Carbon
; ==============================================================================

DEF TRACK_NONE    EQU 0
DEF TRACK_TITLE   EQU 1
DEF TRACK_STAGE   EQU 2
DEF TRACK_BOSS    EQU 3
DEF TRACK_VICTORY EQU 4

; Note indices into PeriodTable (1-based; 0 = rest)
DEF N_REST EQU 0
DEF N_C3   EQU 1
DEF N_Eb3  EQU 2
DEF N_F3   EQU 3
DEF N_G3   EQU 4
DEF N_Ab3  EQU 5
DEF N_Bb3  EQU 6
DEF N_C4   EQU 7
DEF N_D4   EQU 8
DEF N_Eb4  EQU 9
DEF N_F4   EQU 10
DEF N_G4   EQU 11
DEF N_Ab4  EQU 12
DEF N_Bb4  EQU 13
DEF N_C5   EQU 14
DEF N_D5   EQU 15
DEF N_Eb5  EQU 16
DEF N_F5   EQU 17
DEF N_G5   EQU 18

; Drum codes for CH4
DEF D_NONE EQU 0
DEF D_KICK EQU 1
DEF D_HAT  EQU 2
DEF D_SNAR EQU 3

SECTION "AudioRAM", WRAM0
wMusicTrack:   db
wMusicStep:    db
wMusicTick:    db
wMusicTempo:   db
wSfxCh1Hold:   db
wSfxCh4Hold:   db

SECTION "AudioCode", ROM0

AudioInit:
    ; Reset APU cleanly, then power on
    xor a
    ldh [rNR52], a
    nop
    ld a, $80
    ldh [rNR52], a
    ld a, $77
    ldh [rNR50], a      ; Max master L/R volume
    ld a, $FF
    ldh [rNR51], a      ; Route CH1..CH4 to both L and R stereo terminals

    ; Hardware-accurate Wave RAM load: disable CH3 DAC ($FF1A=0) before writing $FF30-$FF3F
    xor a
    ldh [rNR30], a
    ld hl, CustomWaveData
    ld c, LOW(rWAVE)
    ld b, 16
.loadWave:
    ld a, [hl+]
    ldh [c], a
    inc c
    dec b
    jr nz, .loadWave
    ld a, $80
    ldh [rNR30], a      ; Enable CH3 DAC

    xor a
    ld [wMusicTrack], a
    ld [wMusicStep], a
    ld [wMusicTick], a
    ld [wSfxCh1Hold], a
    ld [wSfxCh4Hold], a
    ld a, 8
    ld [wMusicTempo], a
    ret

; Resonant saw-triangle hybrid bass wave (32 4-bit samples = 16 bytes)
CustomWaveData:
    db $13, $57, $9B, $DF, $FD, $B9, $75, $31
    db $02, $46, $8A, $CE, $CA, $86, $42, $10

; A = Track ID (TRACK_*)
AudioPlayTrack:
    ld [wMusicTrack], a
    ld b, a
    xor a
    ld [wMusicStep], a
    ld [wMusicTick], a
    ld a, b
    or a
    jr nz, .notNone
    ; TRACK_NONE (0): disable CH3 Wave DAC (rNR30=0) and silence CH1/CH2/CH4 DACs
    xor a
    ldh [rNR30], a
    ldh [rNR32], a
    ldh [rNR12], a
    ldh [rNR22], a
    ldh [rNR42], a
    ret
.notNone:
    cp TRACK_BOSS
    jr z, .fast
    cp TRACK_STAGE
    jr z, .med
    ld a, 9
    ld [wMusicTempo], a
    ret
.med:
    ld a, 8
    ld [wMusicTempo], a
    ret
.fast:
    ld a, 6
    ld [wMusicTempo], a
    ret

AudioUpdate:
    ; Decrement SFX priority locks
    ld a, [wSfxCh1Hold]
    or a
    jr z, .noCh1Dec
    dec a
    ld [wSfxCh1Hold], a
.noCh1Dec:
    ld a, [wSfxCh4Hold]
    or a
    jr z, .noCh4Dec
    dec a
    ld [wSfxCh4Hold], a
.noCh4Dec:

    ld a, [wMusicTrack]
    or a
    ret z

    ; Tick divider
    ld a, [wMusicTick]
    or a
    jr z, .playStep
    dec a
    ld [wMusicTick], a
    ret

.playStep:
    ld a, [wMusicTempo]
    dec a
    ld [wMusicTick], a

    ; Resolve track pattern pointer (each step = 4 bytes: CH1, CH2, CH3, CH4)
    ld a, [wMusicTrack]
    cp TRACK_TITLE
    ld hl, PatternTitle
    jr z, .gotPat
    cp TRACK_STAGE
    ld hl, PatternStage
    jr z, .gotPat
    cp TRACK_BOSS
    ld hl, PatternBoss
    jr z, .gotPat
    ld hl, PatternVictory
.gotPat:
    ld a, [wMusicStep]
    and 31
    ld e, a
    ld d, 0
    sla e
    rl d
    sla e
    rl d
    add hl, de          ; HL = &Pattern[step * 4]

    ; --- CH1 Lead (skip if SFX active on CH1) ---
    ld a, [hl+]
    ld b, a
    ld a, [wSfxCh1Hold]
    or a
    jr nz, .skipCh1
    ld a, b
    or a
    jr z, .skipCh1
    push hl
    call LookupPeriod   ; DE = 11-bit period
    xor a
    ldh [rNR10], a      ; No sweep on music notes
    ld a, $84           ; 50% duty
    ldh [rNR11], a
    ld a, $A2           ; Vol 10, decay 2
    ldh [rNR12], a
    ld a, e
    ldh [rNR13], a
    ld a, d
    or $80              ; Trigger CH1
    ldh [rNR14], a
    pop hl
.skipCh1:

    ; --- CH2 Harmony ---
    ld a, [hl+]
    or a
    jr z, .skipCh2
    push hl
    call LookupPeriod
    ld a, $44           ; 25% duty
    ldh [rNR21], a
    ld a, $73           ; Vol 7, decay 3
    ldh [rNR22], a
    ld a, e
    ldh [rNR23], a
    ld a, d
    or $80
    ldh [rNR24], a
    pop hl
.skipCh2:

    ; --- CH3 Wave Bass ---
    ld a, [hl+]
    or a
    jr z, .skipCh3
    push hl
    call LookupPeriod
    ld a, $80
    ldh [rNR30], a
    ld a, $20
    ldh [rNR31], a
    ld a, $20           ; 100% Wave volume
    ldh [rNR32], a
    ld a, e
    ldh [rNR33], a
    ld a, d
    or $80
    ldh [rNR34], a
    pop hl
.skipCh3:

    ; --- CH4 Percussion (skip if SFX active on CH4) ---
    ld a, [hl+]
    ld b, a
    ld a, [wSfxCh4Hold]
    or a
    jr nz, .skipCh4
    ld a, b
    cp D_KICK
    jr z, .drumKick
    cp D_HAT
    jr z, .drumHat
    cp D_SNAR
    jr z, .drumSnare
    jr .skipCh4
.drumKick:
    ld a, $38
    ldh [rNR41], a
    ld a, $A1
    ldh [rNR42], a
    ld a, $55
    ldh [rNR43], a
    ld a, $C0
    ldh [rNR44], a
    jr .skipCh4
.drumHat:
    ld a, $3C
    ldh [rNR41], a
    ld a, $61
    ldh [rNR42], a
    ld a, $11
    ldh [rNR43], a
    ld a, $C0
    ldh [rNR44], a
    jr .skipCh4
.drumSnare:
    ld a, $28
    ldh [rNR41], a
    ld a, $B1
    ldh [rNR42], a
    ld a, $32
    ldh [rNR43], a
    ld a, $C0
    ldh [rNR44], a
.skipCh4:

    ld a, [wMusicStep]
    inc a
    and 31
    ld [wMusicStep], a
    ret

; Input: A = 1-based note index. Output: DE = 11-bit DMG frequency register value
LookupPeriod:
    dec a
    add a, a
    ld e, a
    ld d, 0
    ld hl, PeriodTable
    add hl, de
    ld a, [hl+]
    ld e, a
    ld d, [hl]
    ret

PeriodTable:
    dw 1046 ; 1: C3
    dw 1205 ; 2: Eb3
    dw 1297 ; 3: F3
    dw 1379 ; 4: G3
    dw 1416 ; 5: Ab3
    dw 1486 ; 6: Bb3
    dw 1546 ; 7: C4
    dw 1602 ; 8: D4
    dw 1627 ; 9: Eb4
    dw 1673 ; 10: F4
    dw 1714 ; 11: G4
    dw 1732 ; 12: Ab4
    dw 1767 ; 13: Bb4
    dw 1798 ; 14: C5
    dw 1825 ; 15: D5
    dw 1837 ; 16: Eb5
    dw 1860 ; 17: F5
    dw 1881 ; 18: G5

; ==============================================================================
; Priority Sound Effects (Hardware Sweep & LFSR Noise)
; ==============================================================================

PlaySfxShoot:
    ld a, 10
    ld [wSfxCh1Hold], a
    ld a, $2B           ; Downward pitch sweep (time=2, dir=down, shift=3)
    ldh [rNR10], a
    ld a, $80
    ldh [rNR11], a
    ld a, $F1           ; Max volume, crisp fast decay
    ldh [rNR12], a
    ld a, $B0
    ldh [rNR13], a
    ld a, $86
    ldh [rNR14], a
    ret

PlaySfxJump:
    ld a, 8
    ld [wSfxCh1Hold], a
    ld a, $23           ; Upward pitch sweep!
    ldh [rNR10], a
    ld a, $40
    ldh [rNR11], a
    ld a, $C2
    ldh [rNR12], a
    ld a, $20
    ldh [rNR13], a
    ld a, $85
    ldh [rNR14], a
    ret

PlaySfxCore:
    ld a, 14
    ld [wSfxCh1Hold], a
    ld a, $12           ; Fast bright upward shimmer
    ldh [rNR10], a
    ld a, $80
    ldh [rNR11], a
    ld a, $F2
    ldh [rNR12], a
    ld a, $3C
    ldh [rNR13], a
    ld a, $87
    ldh [rNR14], a
    ret

PlaySfxUnlock:
    ld a, 24
    ld [wSfxCh1Hold], a
    ld a, $31           ; Grand rising portal sweep
    ldh [rNR10], a
    ld a, $C0
    ldh [rNR11], a
    ld a, $F4
    ldh [rNR12], a
    ld a, $06
    ldh [rNR13], a
    ld a, $86
    ldh [rNR14], a
    ret

PlaySfxJetpack:
    ld a, [wSfxCh4Hold]
    cp 3
    ret nc
    ld a, 4
    ld [wSfxCh4Hold], a
    ld a, $3A
    ldh [rNR41], a
    ld a, $71
    ldh [rNR42], a
    ld a, $43           ; Warm mid-frequency rocket hiss
    ldh [rNR43], a
    ld a, $C0
    ldh [rNR44], a
    ret

PlaySfxHit:
    ld a, 18
    ld [wSfxCh1Hold], a
    ld [wSfxCh4Hold], a
    ld a, $4D           ; Harsh descending alarm sweep
    ldh [rNR10], a
    ld a, $00
    ldh [rNR11], a
    ld a, $F2
    ldh [rNR12], a
    ld a, $40
    ldh [rNR13], a
    ld a, $85
    ldh [rNR14], a
    ; Plus crunch noise
    ld a, $10
    ldh [rNR41], a
    ld a, $F2
    ldh [rNR42], a
    ld a, $5D
    ldh [rNR43], a
    ld a, $80
    ldh [rNR44], a
    ret

PlaySfxExplode:
    ld a, 24
    ld [wSfxCh4Hold], a
    ld a, $00
    ldh [rNR41], a
    ld a, $F4           ; Heavy long explosion rumble
    ldh [rNR42], a
    ld a, $67
    ldh [rNR43], a
    ld a, $80
    ldh [rNR44], a
    ret

; ==============================================================================
; 32-Step 4-Channel Chiptune Patterns (CH1, CH2, CH3, CH4 per step)
; ==============================================================================

PatternTitle:
    db N_C5,  N_G4,  N_C3,  D_KICK
    db N_G4,  N_REST,N_REST,D_HAT
    db N_Eb5, N_C4,  N_C4,  D_HAT
    db N_C5,  N_REST,N_REST,D_HAT
    db N_G5,  N_Eb4, N_C3,  D_SNAR
    db N_Eb5, N_REST,N_REST,D_HAT
    db N_D5,  N_G4,  N_G3,  D_HAT
    db N_Bb4, N_REST,N_REST,D_HAT

    db N_Ab4, N_C4,  N_Ab3, D_KICK
    db N_C5,  N_REST,N_REST,D_HAT
    db N_Eb5, N_Ab4, N_Ab3, D_HAT
    db N_C5,  N_REST,N_REST,D_HAT
    db N_Bb4, N_F4,  N_Bb3, D_SNAR
    db N_D5,  N_REST,N_REST,D_HAT
    db N_F5,  N_Bb4, N_G3,  D_KICK
    db N_D5,  N_G4,  N_REST,D_SNAR

    db N_C5,  N_Eb4, N_C3,  D_KICK
    db N_Eb5, N_REST,N_C4,  D_HAT
    db N_G5,  N_C5,  N_C3,  D_HAT
    db N_Eb5, N_REST,N_C4,  D_HAT
    db N_F5,  N_Ab4, N_F3,  D_SNAR
    db N_C5,  N_REST,N_F3,  D_HAT
    db N_Eb5, N_Ab4, N_Ab3, D_HAT
    db N_C5,  N_REST,N_REST,D_HAT

    db N_D5,  N_Bb4, N_G3,  D_KICK
    db N_Bb4, N_G4,  N_REST,D_HAT
    db N_G4,  N_D4,  N_G3,  D_KICK
    db N_Bb4, N_REST, N_G3, D_SNAR
    db N_C5,  N_Eb4, N_C3,  D_KICK
    db N_G4,  N_C4,  N_G3,  D_HAT
    db N_C5,  N_G4,  N_C4,  D_SNAR
    db N_REST,N_REST,N_C3,  D_HAT


PatternStage:
    db N_C4,  N_Eb4, N_C3,  D_KICK
    db N_G4,  N_REST,N_C3,  D_HAT
    db N_C5,  N_G4,  N_Eb3, D_HAT
    db N_Bb4, N_REST,N_G3,  D_HAT
    db N_G4,  N_C4,  N_C3,  D_SNAR
    db N_Eb4, N_REST,N_C3,  D_HAT
    db N_F4,  N_C4,  N_F3,  D_KICK
    db N_G4,  N_Eb4, N_G3,  D_HAT

    db N_Ab4, N_C4,  N_Ab3, D_KICK
    db N_C5,  N_Eb4, N_Ab3, D_HAT
    db N_Bb4, N_F4,  N_Bb3, D_HAT
    db N_Ab4, N_REST,N_Bb3, D_HAT
    db N_G4,  N_D4,  N_G3,  D_SNAR
    db N_Bb4, N_G4,  N_G3,  D_HAT
    db N_D5,  N_Bb4, N_G3,  D_KICK
    db N_Bb4, N_G4,  N_G3,  D_SNAR

    db N_C5,  N_G4,  N_C3,  D_KICK
    db N_REST,N_Eb4, N_C4,  D_HAT
    db N_Eb5, N_G4,  N_C3,  D_HAT
    db N_D5,  N_REST,N_Bb3, D_HAT
    db N_C5,  N_Ab4, N_Ab3, D_SNAR
    db N_Bb4, N_REST,N_Ab3, D_HAT
    db N_Ab4, N_Eb4, N_F3,  D_KICK
    db N_G4,  N_C4,  N_F3,  D_HAT

    db N_F4,  N_Ab4, N_F3,  D_KICK
    db N_Ab4, N_C5,  N_F3,  D_HAT
    db N_G4,  N_Bb4, N_G3,  D_HAT
    db N_C5,  N_Eb4, N_G3,  D_SNAR
    db N_D5,  N_G4,  N_G3,  D_KICK
    db N_Bb4, N_D4,  N_G3,  D_HAT
    db N_C5,  N_Eb4, N_C3,  D_SNAR
    db N_G4,  N_C4,  N_G3,  D_HAT

PatternBoss:
    db N_C4,  N_C5,  N_C3,  D_KICK
    db N_Eb4, N_REST,N_C3,  D_HAT
    db N_G4,  N_Eb5, N_C3,  D_SNAR
    db N_Ab4, N_REST,N_C3,  D_HAT
    db N_G4,  N_D5,  N_G3,  D_KICK
    db N_Eb4, N_REST,N_G3,  D_HAT
    db N_F4,  N_C5,  N_Ab3, D_SNAR
    db N_D4,  N_Bb4, N_G3,  D_HAT

    db N_C4,  N_Eb5, N_C3,  D_KICK
    db N_Eb4, N_C5,  N_C3,  D_HAT
    db N_G4,  N_G5,  N_Eb3, D_SNAR
    db N_C5,  N_Eb5, N_Eb3, D_HAT
    db N_Ab4, N_F5,  N_F3,  D_KICK
    db N_F4,  N_C5,  N_F3,  D_HAT
    db N_G4,  N_D5,  N_G3,  D_SNAR
    db N_Bb4, N_G4,  N_G3,  D_SNAR

    db N_C5,  N_Eb4, N_C3,  D_KICK
    db N_G4,  N_C4,  N_C3,  D_HAT
    db N_Eb5, N_G4,  N_Eb3, D_SNAR
    db N_C5,  N_Eb4, N_Eb3, D_HAT
    db N_F5,  N_Ab4, N_F3,  D_KICK
    db N_Eb5, N_G4,  N_F3,  D_HAT
    db N_D5,  N_F4,  N_G3,  D_SNAR
    db N_Bb4, N_D4,  N_G3,  D_HAT

    db N_Ab4, N_C5,  N_Ab3, D_KICK
    db N_G4,  N_Bb4, N_G3,  D_HAT
    db N_F4,  N_Ab4, N_F3,  D_SNAR
    db N_Eb4, N_G4,  N_Eb3, D_HAT
    db N_D4,  N_F4,  N_G3,  D_KICK
    db N_G4,  N_Bb4, N_G3,  D_KICK
    db N_C5,  N_Eb5, N_C3,  D_SNAR
    db N_G4,  N_D5,  N_G3,  D_SNAR

PatternVictory:
    db N_C4,  N_G4,  N_C3,  D_KICK
    db N_Eb4, N_REST,N_REST,D_HAT
    db N_G4,  N_C5,  N_C4,  D_HAT
    db N_C5,  N_Eb5, N_REST,D_SNAR
    db N_Eb5, N_G4,  N_Eb3, D_KICK
    db N_D5,  N_F4,  N_Bb3, D_HAT
    db N_C5,  N_Eb4, N_Ab3, D_HAT
    db N_Bb4, N_D4,  N_Bb3, D_SNAR

    db N_Ab4, N_C4,  N_Ab3, D_KICK
    db N_C5,  N_Eb4, N_REST,D_HAT
    db N_F5,  N_Ab4, N_F3,  D_HAT
    db N_Eb5, N_G4,  N_Eb3, D_SNAR
    db N_D5,  N_Bb4, N_Bb3, D_KICK
    db N_Bb4, N_F4,  N_REST,D_HAT
    db N_G4,  N_D4,  N_G3,  D_KICK
    db N_D5,  N_Bb4, N_G3,  D_SNAR

    db N_C5,  N_G4,  N_C3,  D_KICK
    db N_Eb5, N_C5,  N_C4,  D_HAT
    db N_G5,  N_Eb5, N_C3,  D_SNAR
    db N_Eb5, N_C5,  N_G3,  D_HAT
    db N_F5,  N_Ab4, N_F3,  D_KICK
    db N_Eb5, N_G4,  N_Eb3, D_HAT
    db N_D5,  N_Bb4, N_Bb3, D_SNAR
    db N_F5,  N_D5,  N_G3,  D_HAT

    db N_Eb5, N_C5,  N_Ab3, D_KICK
    db N_C5,  N_Ab4, N_F3,  D_HAT
    db N_D5,  N_Bb4, N_G3,  D_KICK
    db N_Bb4, N_G4,  N_G3,  D_SNAR
    db N_C5,  N_G4,  N_C3,  D_KICK
    db N_C5,  N_Eb4, N_G3,  D_HAT
    db N_C5,  N_G4,  N_C4,  D_SNAR
    db N_REST,N_REST,N_C3,  D_HAT
