; All that's heard. In the meadow each firefly has a note: the lowest has the wave
; channel, the others take turns on the two squares, and where one sits is the side
; it's heard from. When several glow at once their notes are rolled, low to high.
; The tune of the other pages uses the same three. Noise is for the lamp and frogs.

ROLL EQU 3                              ; frames between the notes of a chord

SECTION "SoundState", WRAM0[$c300]
wPending:   ds 1                        ; a bit for each fly that has yet to sing
wRollWait:  ds 1
wVoice:     ds 1                        ; which square is next
wPan:       ds 1
wBellAge:   ds 1                        ; frames since the wave's note began
wEffect:    ds 2                        ; what the noise does next
wEffectWait: ds 1
wTuneOn:    ds 1
wTuneClock: ds 1                        ; 0 to 63, half a bar
wHalfBar:   ds 1                        ; set as each begins
wPart:      ds 3 * 3                    ; for each part: where it is, and a wait

SECTION "Sound", ROM0
SoundStart:
    ld a, $80
    ldh [rNR52], a
    ld a, $77
    ldh [rNR50], a
    ld a, $ff
    ldh [rNR51], a
    ld [wPan], a
    xor a
    ldh [rNR10], a
    ldh [rNR30], a
    ld hl, BellWave
    ld c, LOW(rWAVE)
.wave
    ld a, [hl+]
    ld [$ff00+c], a
    inc c
    ld a, c
    cp LOW(rWAVE) + 16
    jr nz, .wave
    ret

SoundTick:                              ; once a frame
    call Bell
    call Effect
    ld a, [wTuneOn]
    or a
    jp nz, Tune
; the fireflies
    ld hl, wRollWait
    ld a, [hl]
    or a
    jr z, .next
    dec [hl]
    ret
.next
    ld a, [wPending]
    or a
    ret z
    ld [hl], ROLL - 1
    ld b, a                             ; the lowest bit that's set
    ld c, 0
.find
    srl a
    jr c, .found
    inc c
    jr .find
.found
    ld a, b
    dec a
    and b
    ld [wPending], a
    At wX                               ; from the left, the middle or the right
    ld a, [hl]
    ld b, $11
    cp 56
    jr nc, .notleft
    ld b, $10
.notleft
    cp 105
    jr c, .notright
    ld b, $01
.notright
    At wNote
    ld a, c
    or a
    ld a, [hl]
    jr z, .low
    ld hl, wVoice
    ld c, a
    ld a, [hl]
    xor 1
    ld [hl], a
    ld a, c
    ld de, $80a3                        ; round, and dying away in half a second
    jr z, .first
    sla b
    call Pan
    ld de, $40a3                        ; and one a little thinner
    jp Square2
.first
    call Pan
    jp Square1
.low
    sla b
    sla b
    call Pan
    ; into PlayBell

PlayBell:                               ; note a on the wave channel
    ld l, a
    ld h, 0
    add hl, hl
    ld de, WavePitch
    add hl, de
    xor a
    ldh [rNR30], a                      ; off first: a restart can spoil the wave
    ld a, $80
    ldh [rNR30], a
    ld a, $20
    ldh [rNR32], a
    ld a, [hl+]
    ldh [rNR33], a
    ld a, [hl]
    or $80
    ldh [rNR34], a
    ld a, 1
    ld [wBellAge], a
    ret

Bell:                                   ; it has no envelope of its own
    ld hl, wBellAge
    ld a, [hl]
    or a
    ret z
    inc [hl]
    ld b, $40
    cp 14
    jr z, .set
    ld b, $60
    cp 32
    jr z, .set
    cp 58
    ret nz
    ld [hl], 0
    ld b, 0
.set
    ld a, b
    ldh [rNR32], a
    ret

; Hear the channel whose bits are set in b, $11 shifted by its number, from the
; side or sides that they say. a is kept.
Pan:
    ld c, a
    ld a, b                             ; its bits on either side
    swap a
    or b
    cpl
    ld d, a
    ld a, [wPan]
    and d
    or b
    ld [wPan], a
    ldh [rNR51], a
    ld a, c
    ret

Square1:                                ; note a, duty d, envelope e
    ld l, a
    ld h, 0
    add hl, hl
    ld bc, SquarePitch
    add hl, bc
    ld a, d
    ldh [rNR11], a
    ld a, e
    ldh [rNR12], a
    ld a, [hl+]
    ldh [rNR13], a
    ld a, [hl]
    or $80
    ldh [rNR14], a
    ret

Square2:
    ld l, a
    ld h, 0
    add hl, hl
    ld bc, SquarePitch
    add hl, bc
    ld a, d
    ldh [rNR21], a
    ld a, e
    ldh [rNR22], a
    ld a, [hl+]
    ldh [rNR23], a
    ld a, [hl]
    or $80
    ldh [rNR24], a
    ret

; --- the noise ------------------------------------------------------------------
Tap:                                    ; a choice was made
    ld hl, TapSound
    jr StartEffect
SoundFlash:
    ld hl, FlashSound
    jr StartEffect
SoundCroak:
    ld hl, CroakSound
StartEffect:
    ld a, l
    ld [wEffect], a
    ld a, h
    ld [wEffect + 1], a
    ld a, 1
    ld [wEffectWait], a
    ret

Effect:
    ld hl, wEffectWait
    ld a, [hl]
    or a
    ret z
    dec [hl]
    ret nz
    ld a, [wEffect]
    ld l, a
    ld a, [wEffect + 1]
    ld h, a
    ld a, [hl+]
    ldh [rNR42], a
    ld a, [hl+]
    ldh [rNR43], a
    ld a, $80
    ldh [rNR44], a
    ld a, [hl+]
    ld [wEffectWait], a
    ld a, l
    ld [wEffect], a
    ld a, h
    ld [wEffect + 1], a
    ret

; Envelope, pitch, and frames until the next of them, or 0.
TapSound:   db $41, $24, 0
FlashSound: db $61, $13, 3,  $31, $01, 0
CroakSound: db $90, $4c, 6,  $00, $4c, 3,  $a0, $3d, 5,  $a1, $3c, 0

; --- the tune ---------------------------------------------------------------------
TuneStart:
    ld a, 1
    ld [wTuneOn], a
    ld a, $ff
    ld [wPan], a
    ldh [rNR51], a
    xor a
    ld [wTuneClock], a
    ld [wHalfBar], a
    ld [wPending], a
    ld hl, wPart
    ld de, TuneMelody
    call .part
    ld de, TuneBroken
    call .part
    ld de, TuneBass
.part
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, 1
    ld [hl+], a
    ret

TuneStop:
    xor a
    ld [wTuneOn], a
    ld [wPending], a
    ld [wRollWait], a
    ld [wVoice], a
    ldh [rNR12], a
    ldh [rNR22], a
    ldh [rNR32], a
    ld [wBellAge], a
    ret

Tune:
    ld hl, wTuneClock
    ld a, [hl]
    or a
    jr nz, .within
    ld a, 1
    ld [wHalfBar], a
    ld a, [hl]
.within
    inc a
    and 63
    ld [hl], a
    ld hl, wPart
    ld de, TuneMelody
    call Next
    jr nc, .broken
    ld de, $8085
    call Square1
.broken
    ld hl, wPart + 3
    ld de, TuneBroken
    call Next
    jr nc, .bass
    ld de, $4052
    call Square2
.bass
    ld hl, wPart + 6
    ld de, TuneBass
    call Next
    ret nc
    jp PlayBell

Next:                                   ; carry, and note a, if part hl has one now
    inc hl                              ; de is where the part begins
    inc hl
    dec [hl]
    jr z, .due
    or a
    ret
.due
    dec hl
    ld a, [hl-]
    ld b, a
    ld c, [hl]
    ld a, [bc]
    cp 255
    jr nz, .on
    ld b, d
    ld c, e
    ld a, [bc]
.on
    ld d, a
    inc bc
    ld a, [bc]                          ; eighths
    inc bc
    swap a                              ; of 16 frames
    ld e, a
    ld a, c
    ld [hl+], a
    ld a, b
    ld [hl+], a
    ld [hl], e
    ld a, d
    cp REST
    ret                                 ; carry for any note below it
    ASSERT EIGHTH == 16
