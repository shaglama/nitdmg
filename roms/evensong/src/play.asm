; The meadow. Phases run from 0 to 255: a firefly glows as its own passes 0.
; tools/model.py has the same rules in Python, and check.py holds the two to it.

SETTLE   EQU 24                         ; this near in phase, they pull together
TOGETHER EQU 24                         ; no further apart than this is unison
LEAD     EQU 10                         ; where a flash sets them: nobody presses on
                                        ; the beat, but a little after they hear it
HEARD    EQU $20                        ; a beat is judged this long after it
NEEDED   EQU 4                          ; beats in unison that end a song
COOL     EQU 10                         ; frames between flashes
SPEED    EQU 24                         ; sixteenths of a pixel a frame
SLANT    EQU 17
EASE     EQU 3
WEST     EQU 8                          ; how far the player can go
EAST     EQU 152
NORTH    EQU 32
SOUTH    EQU 104

FROG_COL   EQU 0
FROG_ROW   EQU 1
FROG_TIME  EQU 2                        ; until it croaks, in fours of frames
FROG_EVERY EQU 3
FROG_POSE  EQU 4
FROG_HOLD  EQU 5                        ; how long this pose lasts
FROG_SHOWN EQU 6

POSE_IDLE  EQU 0
POSE_PUFF  EQU 1
POSE_CROAK EQU 2
POSE_HUSH  EQU 3

PUFFING    EQU 28
CROAKING   EQU 10
HUSHED     EQU 24
WAVE       EQU 16                       ; frames that a croak is seen

PIPS EQU SCREEN + 32 * 15 + 18          ; the lights for the beats, two by two

OpenPlay:
    call Blackout
    call TuneStop
    ld hl, $8800
    ld de, FieldHigh
    ld bc, FieldHighEnd - FieldHigh
    call CopyLive
    ld hl, $9000
    ld de, FieldLow
    ld bc, FieldLowEnd - FieldLow
    call CopyLive
    ld a, [wCursor]
    ld [wSong], a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    ld de, SongTable
    add hl, de
    ld a, [hl+]
    ld c, a
    ld a, [hl+]
    ld b, a
    push bc
    ld a, [hl+]
    ld e, a
    ld d, [hl]
    call ShowMap
    ld hl, wState                       ; everything starts at nothing
    ld b, wFrog + 16 - wState
    xor a
.clear
    ld [hl+], a
    dec b
    jr nz, .clear
    ld a, [wCursor]
    ld [wSong], a
    pop hl
    ld de, wTempo
    ld b, wFrogData + 8 - wTempo
.head
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .head
    call LoadFlies
    ld hl, wFrogData
    ld de, wFrog
    ld c, 2
.frog
    ld b, 4
.byte
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .byte
    inc de
    inc de
    inc de
    inc de
    dec c
    jr nz, .frog
    ld a, 80
    ld [wPX + 1], a
    ld a, 76
    ld [wPY + 1], a
    ld a, MOON_FROM
    ld [wMoonX], a
    ld a, [wMoonEvery]
    ld [wMoonWait], a
    ld hl, PIPS                         ; four beats to fill
    call Pips
    ld a, MODE_PLAY
    ld c, SPLIT_PLAY
    jp Begin

; wFlies of them from hl: x, y, phase, note, way, where, top.
LoadFlies:
    ld c, 0
.fly
    push hl
    pop de
    ld a, [de]
    inc de
    ld b, a
    At wX
    ld [hl], b
    At wBaseX
    ld [hl], b
    ld a, [de]
    inc de
    ld b, a
    At wY
    ld [hl], b
    At wBaseY
    ld [hl], b
    ld a, [de]
    inc de
    ld b, a
    At wPhase
    ld [hl], b
    ld a, [de]
    inc de
    ld b, a
    At wNote
    ld [hl], b
    ld a, [de]
    inc de
    ld b, a
    At wWay
    ld [hl], b
    ld a, [de]
    inc de
    ld b, a
    At wWhere
    ld [hl], b
    ld a, [de]
    inc de
    ld b, a
    At wTop
    ld [hl], b
    xor a
    At wPhaseLo
    ld [hl], 0
    At wGlow
    ld [hl], 0
    At wJolt
    ld [hl], 0
    At wNear
    ld [hl], 0
    ld h, d
    ld l, e
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .fly
    ret

PlayPage:
    ld a, [wPaused]
    or a
    jr z, .going
    ld a, [wNew]
    bit B_SELECT, a
    jp nz, OpenProgramme
    bit B_START, a
    jr z, .resting
    xor a
    ld [wPaused], a
    call Unsay
    call Tap
.resting
    call NoticeTick
    jp DrawPlay
.going
    ld a, [wState]
    dec a
    jp z, WonPage
    dec a
    jp z, LostPage
    ld a, [wNew]
    bit B_START, a
    jr z, .play
    ld a, 1
    ld [wPaused], a
    ld hl, Notice_PAUSE
    call Say
    call Tap
    jp DrawPlay
.play
    call NextTick
    call Sway
    call MovePlayer
    call MoveFlies
    call FindNear
    call Lamp
    call BeatOn
    call FrogsOn
    call Judge
    call MoonOn
    jp DrawPlay

NextTick:
    ld hl, wTick
    inc [hl]
    ret nz
    inc hl
    inc [hl]
    ret

Sway:                                   ; the tall grass leans, and stands again
    ld a, [wTick]
    and 31
    ret nz
    ld hl, GrassLeaning
    ld a, [wTick]
    and 32
    jr z, .upright
    ld hl, GrassLeaning + 16
.upright
    ld de, $8000 + T_GRASS * 16
    ld b, 16
    jp QueueRow
    ASSERT T_GRASS >= $80

; --- the player -----------------------------------------------------------------
MovePlayer:
    ld a, [wKeys]
    ld b, a
    ld c, SPEED
    and 1 << B_LEFT | 1 << B_RIGHT
    jr z, .speed
    ld a, b
    and 1 << B_UP | 1 << B_DOWN
    jr z, .speed
    ld c, SLANT                         ; no faster on a slant
.speed
    xor a
    bit B_RIGHT, b
    jr z, .notright
    ld a, c
.notright
    bit B_LEFT, b
    jr z, .notleft
    xor a
    sub c
.notleft
    ld e, a
    ld hl, wVX
    call Ease
    ld hl, wPX
    call Drift
    cp WEST
    jr nc, .notwest
    ld a, WEST
    jr .edgex
.notwest
    cp EAST
    jr c, .down
    ld a, EAST
.edgex
    ld [hl-], a
    ld [hl], 0
    xor a
    ld [wVX], a
.down
    xor a
    bit B_DOWN, b
    jr z, .notdown
    ld a, c
.notdown
    bit B_UP, b
    jr z, .notup
    xor a
    sub c
.notup
    ld e, a
    ld hl, wVY
    call Ease
    ld hl, wPY
    call Drift
    cp NORTH
    jr nc, .notnorth
    ld a, NORTH
    jr .edgey
.notnorth
    cp SOUTH
    ret c
    ld a, SOUTH
.edgey
    ld [hl-], a
    ld [hl], 0
    xor a
    ld [wVY], a
    ret

Ease:                                   ; the speed at hl nears e. a = the result
    ld a, e
    sub [hl]
    jr z, .there
    bit 7, a
    jr nz, .less
    cp EASE
    jr c, .step
    ld a, EASE
    jr .step
.less
    cp 256 - EASE
    jr nc, .step
    ld a, 256 - EASE
.step
    add [hl]
    ld [hl], a
    ret
.there
    ld a, [hl]
    ret

Drift:                                  ; hl, a place, moves a sixteenths. a = pixels
    ld e, a
    add a
    sbc a
    ld d, a
    sla e
    rl d
    sla e
    rl d
    sla e
    rl d
    sla e
    rl d
    ld a, [hl]
    add e
    ld [hl+], a
    ld a, [hl]
    adc d
    ld [hl], a
    ret

; --- the fireflies --------------------------------------------------------------
MoveFlies:                              ; those that don't sit still
    ld a, [wTick + 1]
    ld d, a
    ld a, [wTick]
    srl d
    rra
    srl d
    rra
    ld b, a                             ; a step every four frames
    ld c, 0
.fly
    At wWay
    ld a, [hl]
    or a
    jr z, .next
    add HIGH(Paths)
    ld d, a
    At wWhere
    ld a, [hl]
    add b
    add a                               ; of 128, two bytes each
    ld e, a
    At wBaseX
    ld a, [de]
    inc e
    add [hl]
    push af
    At wX
    pop af
    ld [hl], a
    At wBaseY
    ld a, [de]
    add [hl]
    push af
    At wY
    pop af
    ld [hl], a
.next
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .fly
    ret

; Is the point d, e within reach of hHereX, hHereY? b is the reach and hl the
; table of widths for it. Carry if so. bc and de are kept.
Within:
    ldh a, [hHereY]
    sub e
    jr nc, .below
    cpl
    inc a
.below
    cp b
    jr z, .row
    jr nc, .no
.row
    add l
    ld l, a
    jr nc, .same
    inc h
.same
    ldh a, [hHereX]
    sub d
    jr nc, .right
    cpl
    inc a
.right
    cp [hl]
    ret c
    jr nz, .no
    scf
    ret
.no
    or a
    ret

FindNear:                               ; which can see the lamp from here
    ld a, [wPX + 1]
    ldh [hHereX], a
    ld a, [wPY + 1]
    ldh [hHereY], a
    ld c, 0
.fly
    At wX
    ld d, [hl]
    At wY
    ld e, [hl]
    ld b, REACH
    ld hl, LampWidths
    call Within
    ld b, 0
    rl b
    At wNear
    ld [hl], b
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .fly
    ret

; A flash. All that see it start their count again, and glow at once.
Lamp:
    ld hl, wRing
    ld a, [hl]
    or a
    jr z, .out
    dec [hl]
.out
    ld hl, wCool
    ld a, [hl]
    or a
    jr z, .ready
    dec [hl]
    ret
.ready
    ld a, [wNew]
    bit B_A, a
    ret z
    ld [hl], COOL
    ld a, RING_STEPS
    ld [wRing], a
    ld a, [wPX + 1]
    ld [wRingX], a
    ld a, [wPY + 1]
    ld [wRingY], a
    call SoundFlash
    xor a
    ld [wAnswered], a
    ld c, a
.reset
    At wNear
    ld a, [hl]
    or a
    jr z, .far
    At wPhase
    ld b, [hl]
    ld [hl], LEAD
    At wPhaseLo
    ld [hl], 0
    At wWas
    ld [hl], b
    ld a, 1
    ld [wAnswered], a
.far
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .reset
    ld c, 0
.glow
    At wNear
    ld a, [hl]
    or a
    jr z, .unlit
    At wWas                             ; one that has only just sung stays quiet
    ld a, [hl]
    cp HEARD
    ld b, 1
    jr nc, .sing
    ld b, 0
.sing
    call Glow
.unlit
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .glow
    ld c, 0                             ; the rest see them, and are pulled once
    ld a, [wAnswered]
    or a
    jr z, .frogs
.rest
    At wNear
    ld a, [hl]
    or a
    jr nz, .lit
    At wPhase
    call Pull
.lit
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .rest
.frogs
    ld a, [wFrogs]
    or a
    ret z
    ld c, a
    ld hl, wFrog
.frog
    push hl
    call FrogPlace
    ld b, REACH
    ld hl, LampWidths
    call Within
    pop hl
    jr nc, .croaker
    push hl
    ld de, FROG_TIME
    add hl, de
    ld d, h
    ld e, l
    inc hl
    ld a, [hl+]                         ; FROG_EVERY: all its wait again
    ld [de], a
    ld [hl], POSE_HUSH
    inc hl
    ld [hl], HUSHED
    pop hl
.croaker
    ld de, 8
    add hl, de
    dec c
    jr nz, .frog
    ret

FrogPlace:                              ; d, e = the middle of the frog at hl
    ld a, [hl+]
    inc a
    add a
    add a
    add a
    ld d, a
    ld a, [hl]
    inc a
    add a
    add a
    add a
    ld e, a
    ret

; Fly c glows, and sings if b is 1.
Glow:
    At wGlow
    ld [hl], GLOW
    ld a, b
    or a
    jr z, .quiet
    ld hl, Bits
    ld d, 0
    ld e, c
    add hl, de
    ld a, [wPending]
    or [hl]
    ld [wPending], a
.quiet
    ld a, c
    or a
    ret nz
    ld a, [wTogether]
    or a
    ret z
    ld a, PULSE
    ld [wPulse], a
    ret

; The phase at hl, if it's nearly 0, comes half the way there: that's how fireflies
; hold together, and how a flash a little off the beat will do. Never past 0, so
; that none misses its turn. bc and hl are kept.
Pull:
    ld a, [hl]
    cp SETTLE + 1
    jr nc, .notlate
    srl a                               ; it has just glowed: hold it back
    ld d, a
    ld a, [hl]
    sub d
    ld [hl], a
    ret
.notlate
    cp 256 - SETTLE
    ret c
    cpl                                 ; it's about to: hurry it on
    inc a
    srl a
    add [hl]
    ld [hl], a
    ret

PULSE EQU 10                            ; frames that the meadow answers a beat

Bits: db 1, 2, 4, 8, 16, 32, 64, 128

BeatOn:                                 ; every phase moves on
    ld hl, wPulse
    ld a, [hl]
    or a
    jr z, .calm
    dec [hl]
.calm
    ld c, 0
.fly
    At wGlow
    ld a, [hl]
    or a
    jr z, .dark
    dec [hl]
.dark
    At wJolt
    ld a, [hl]
    or a
    jr z, .settled
    dec [hl]
.settled
    At wPhaseLo
    ld a, [wTempo]
    add [hl]
    ld [hl], a
    ld b, 0
    rl b
    At wPhase
    ld a, [wTempo + 1]
    add b
    add [hl]
    ld [hl], a
    jr nc, .next
    ld b, 1
    call Glow
    ld b, 0                             ; and the others feel it
    ld hl, wPhase
.other
    ld a, b
    cp c
    call nz, Pull
    inc hl
    inc b
    ld a, [wFlies]
    cp b
    jr nz, .other
.next
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .fly
    ret

; --- the frogs --------------------------------------------------------------------
FrogsOn:
    ld a, [wTick]
    and 3
    ret nz
    ld a, [wFrogs]
    or a
    ret z
    ld c, a
    ld hl, wFrog
.frog
    push bc
    push hl
    call FrogOn
    pop hl
    push hl
    call FrogShow
    pop hl
    pop bc
    ld de, 8
    add hl, de
    dec c
    jr nz, .frog
    ret

FrogOn:
    ld d, h
    ld e, l
    ld bc, FROG_HOLD
    add hl, bc
    ld a, [hl]
    or a
    jr z, .loose
    dec [hl]
    jr nz, .loose
    dec hl
    ld [hl], POSE_IDLE
.loose
    ld h, d
    ld l, e
    inc hl
    inc hl
    dec [hl]                            ; FROG_TIME
    jr z, .croak
    ld a, [hl]
    cp PUFFING
    ret nc
    ld b, a
    ld h, d
    ld l, e
    ld de, FROG_HOLD
    add hl, de
    ld a, [hl-]
    or a
    ret nz
    ld a, b                             ; its throat goes in and out
    srl a
    and 1
    ld [hl], a                          ; POSE_IDLE or POSE_PUFF
    ret
.croak
    inc hl
    ld a, [hl-]
    ld [hl+], a
    inc hl
    ld [hl], POSE_CROAK
    inc hl
    ld [hl], CROAKING
    ld h, d
    ld l, e
    call FrogPlace
    ld a, d
    ldh [hHereX], a
    ld [wWaveX], a
    ld a, e
    ldh [hHereY], a
    ld [wWaveY], a
    ld a, WAVE
    ld [wWave], a
    call SoundCroak
    ld c, 0                             ; all that hear it lose their place
.fly
    At wX
    ld d, [hl]
    At wY
    ld e, [hl]
    ld b, CROAK_REACH
    ld hl, CroakWidths
    call Within
    jr nc, .far
    ld a, c
    swap a
    add $48
    ld b, a
    At wPhase
    ld a, b
    add [hl]
    ld [hl], a
    At wJolt
    ld [hl], 16
    At wGlow
    ld [hl], 0
.far
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .fly
    ret

FrogShow:                               ; its four tiles, if its pose has changed
    ld d, h
    ld e, l
    ld bc, FROG_POSE
    add hl, bc
    ld a, [hl+]
    inc hl
    cp [hl]
    ret z
    ld [hl], a
    add a
    add a
    ld l, a
    ld h, HIGH(PoseTiles)
    ld a, LOW(PoseTiles)
    add l
    ld l, a
    push hl
    ld a, [de]                          ; column and row
    ld c, a
    inc de
    ld a, [de]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld b, HIGH(SCREEN)
    add hl, bc
    ld d, h
    ld e, l
    pop hl
    ld a, [hl+]
    call Enqueue
    inc de
    ld a, [hl+]
    call Enqueue
    push hl
    ld hl, 31
    add hl, de
    ld d, h
    ld e, l
    pop hl
    ld a, [hl+]
    call Enqueue
    inc de
    ld a, [hl]
    jp Enqueue

; --- together? --------------------------------------------------------------------
Judge:
    ld hl, wSince
    inc [hl]
    jr nz, .counted
    dec [hl]
.counted
    ld hl, wPhase                       ; how far apart, measured from the first
    ld a, [hl+]
    ld b, a
    ld d, $80                           ; the least and the most, $80 for none
    ld e, $80
    ld a, [wFlies]
    ld c, a
.fly
    dec c
    jr z, .spread
    ld a, [hl+]
    sub b
    xor $80
    cp d
    jr nc, .notleast
    ld d, a
.notleast
    cp e
    jr c, .fly
    ld e, a
    jr .fly
.spread
    ld a, e
    sub d
    ld c, 0
    cp TOGETHER + 1
    jr nc, .apart
    inc c
.apart
    ld a, c
    ld [wTogether], a
    ld a, b                             ; a beat ago?
    cp HEARD
    ret c
    cp HEARD * 2
    ret nc
    ld a, [wSince]
    ld hl, wGap
    cp [hl]
    ret c
    xor a
    ld [wSince], a
    ld hl, wBeats
    or c
    jr nz, .beat
    ld a, [hl]
    or a
    ret z
    ld [hl], 0
    jr ShowBeats
.beat
    inc [hl]
    call ShowBeats
    ld a, [wBeats]
    cp NEEDED
    ret nz
; --- all together
    ld a, 1
    ld [wState], a
    ld a, 24
    ld [wStepWait], a
    ld b, 3
    ld a, [wMoonX]
    ld c, a
    ld a, [wStars3]
    cp c
    jr nc, .stars
    dec b
    ld a, [wStars2]
    cp c
    jr nc, .stars
    dec b
.stars
    ld a, b
    ld [wWon], a
    ld hl, wBest
    ld a, [wSong]
    ld e, a
    ld d, 0
    add hl, de
    ld a, [hl]
    cp b
    ret nc
    ld [hl], b
    call Unlock
    jp WriteSave

ShowBeats:                              ; the four lights by the staff
    ld a, [wBeats]
    ld c, a
    ld de, PIPS
    call .two
    ld de, PIPS + 32
.two
    call .pip
    inc de
.pip
    ld a, c
    or a
    ld a, T_PIP0
    jr z, .dim
    dec c
    ld a, T_PIP1
.dim
    jp Enqueue

Pips:                                   ; the same, all dim, as the page is laid out
    ld a, T_PIP0
    call PutLive
    ld a, T_PIP0
    call PutLive
    ld de, 30
    add hl, de
    ld a, T_PIP0
    call PutLive
    ld a, T_PIP0
    jp PutLive

; --- the moon ---------------------------------------------------------------------
MoonOn:
    ld a, [wState]
    or a
    ret nz                              ; it waits for those who have just won
    ld hl, wMoonWait
    dec [hl]
    ret nz
    ld a, [wMoonEvery]
    ld [hl], a
    ld hl, wMoonX
    inc [hl]
    ld a, [hl]
    cp MOON_TO
    ret c
    ld a, 2
    ld [wState], a
    ld a, 24
    ld [wStepWait], a
    ret

; --- the endings ------------------------------------------------------------------
; Together: they play the song's notes up, down and up again, one by one, then all
; at once on every beat.
WonPage:
    call NextTick
    call MoveFlies
    call Dimmer
    ld hl, wStepWait
    dec [hl]
    jr nz, .ask
    ld a, [wFlies]
    ld b, a
    ld a, [wStep]
    ld c, a
    cp b
    jr c, .one                          ; up
    ld a, b
    add a
    dec a
    ld d, a                             ; 2n - 1
    ld a, c
    cp d
    jr nc, .again
    ld a, d
    dec a
    sub c                               ; down
    ld c, a
    jr .one
.again
    ld a, d
    add b
    dec a                               ; 3n - 2
    cp c
    jr z, .all
    jr c, .all
    ld a, c
    sub d
    inc a                               ; and up
    ld c, a
.one
    ld b, 1
    call Alight
    ld hl, wStep
    inc [hl]
    ld a, 7
    ld [wStepWait], a
    jr .ask
.all
    ld c, 0
.each
    ld b, 1
    call Alight
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .each
    ld a, PULSE + 6
    ld [wPulse], a
    ld a, 64
    ld [wStepWait], a
    ld hl, wStep
    ld a, [hl]
    cp 200                              ; the first time, say so too
    jr z, .ask
    ld [hl], 200
    ld hl, Notice_WON
    call Say
.ask
    call NoticeTick
    ld a, [wNoticeY]
    cp STAFF_TOP
    jp nz, DrawPlay
    ld a, [wNew]
    bit B_B, a
    jp nz, OpenPlay
    and KEY_A | KEY_START
    jp z, DrawPlay
    ld a, [wSong]
    cp SONGS - 1
    jp z, OpenFinale
    inc a
    ld [wCursor], a
    jp OpenProgramme

Alight:                                 ; fly c, with its note
    At wGlow
    ld [hl], GLOW + 4
    ld hl, Bits
    ld d, 0
    ld e, c
    add hl, de
    ld a, [wPending]
    or [hl]
    ld [wPending], a
    ret

Dimmer:                                 ; what glows, fades
    ld hl, wPulse
    ld a, [hl]
    or a
    jr z, .calm
    dec [hl]
.calm
    ld hl, wGlow
    ld b, MAXFLIES
.fly
    ld a, [hl]
    or a
    jr z, .dark
    dec [hl]
.dark
    inc hl
    dec b
    jr nz, .fly
    ret

; The moon is down: from the highest to the lowest, each sings once and goes.
LostPage:
    call NextTick
    call Dimmer
    ld hl, wStepWait
    dec [hl]
    jr nz, .ask
    ld a, 18
    ld [hl], a
    ld hl, wGone
    ld a, [wFlies]
    cp [hl]
    jr z, .words
    sub [hl]
    inc [hl]
    dec a
    ld c, a
    call Alight
    jr .ask
.words
    ld a, [wStep]
    or a
    jr nz, .ask
    inc a
    ld [wStep], a
    ld hl, Notice_LOST
    call Say
.ask
    call NoticeTick
    ld a, [wNoticeY]
    cp STAFF_TOP
    jp nz, DrawPlay
    ld a, [wNew]
    bit B_B, a
    jp nz, OpenProgramme
    and KEY_A | KEY_START
    jp nz, OpenPlay

; --- drawing ----------------------------------------------------------------------
DrawPlay:
    call Shades
    call SpritesBegin
    ld a, [wPX + 1]
    ld c, a
    ld a, [wPY + 1]
    ld b, a
    ld d, O_FLIER0
    ld a, [wAge]
    and 8
    jr z, .wings
    ld d, O_FLIER1
.wings
    ld e, $10
    call DrawPair
    call DrawNotes
    call DrawFlies
    call DrawRing
    call DrawWave
    call DrawMoon

SpritesDone:                            ; the rest of them are nowhere
    ld a, l
    cp 160
    ret nc
    xor a
    ld [hl+], a
    inc l
    inc l
    inc l
    jr SpritesDone

SpritesBegin:                           ; hl goes through the sprites from here on
    ld hl, wOAM
    ret

; The sky darkens as the moon goes down. The meadow brightens on a beat in unison.
Shades:
    ld b, PAL_NIGHT
    ld c, PAL_NIGHT
    ld a, [wMoonX]
    cp MOON_TO - 16
    jr c, .high
    ld b, PAL_DIM
.high
    ld a, [wState]
    cp 2
    jr nz, .up
    ld c, PAL_DIM
.up
    ld a, [wPulse]
    cp 3
    jr c, .calm
    ld b, PAL_GLOW
    ld c, b
.calm
    ld a, b
    ld [wPalSky], a
    ld a, c
    ld [wPalMid], a
    ret

; A sprite 16 wide about the point c, b: tile pair d and its mirror. e has the
; rest of its attributes. hl moves on. bc is kept.
DrawPair:
    ld a, l
    cp 153
    ret nc
    ld a, b
    add 8
    ld [hl+], a
    ld a, c
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, b
    add 8
    ld [hl+], a
    ld a, c
    add 8
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    or $20
    ld [hl+], a
    ret

DrawGlow:                               ; a firefly's light at c, b, a frames of it left
    ld e, 0
    ld d, O_BIG
    cp 9
    jr nc, DrawPair
    ld d, O_MIDDLE
    cp 5
    jr nc, DrawPair
    ld d, O_SMALL
    or a
    jr nz, DrawPair
    ld a, [wAge]
    and 8
    ld d, O_BODY0
    jr z, DrawOne
    ld d, O_BODY1

DrawOne:                                ; 8 wide about c, b: tile d, attributes e
    ld a, l
    cp 157
    ret nc
    ld a, b
    add 8
    ld [hl+], a
    ld a, c
    add 4
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ret

DrawFlies:
    ld c, 0
.fly
    push bc
    push hl
    ld a, [wFlies]                      ; those that have gone, the last first
    ld hl, wGone
    sub [hl]
    ld b, a
    ld a, c
    cp b
    jr c, .here
    At wGlow
    ld a, [hl]
    or a
    jr z, .nowhere
.here
    At wY
    ld b, [hl]
    ld a, [wAge]                        ; they bob a little, not all at once
    swap a
    add c
    and 1
    add b
    ld b, a
    At wJolt
    ld a, [hl]
    or a
    jr z, .calm
    and 2                               ; or shake, after a croak
    dec a
    add b
    ld b, a
.calm
    At wGlow
    ld d, [hl]
    At wX
    ld c, [hl]
    ld a, d
    pop hl
    call DrawGlow
    jr .next
.nowhere
    pop hl
.next
    pop bc
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .fly
    ret

DrawNotes:                              ; where each is in its beat, on the staff
    ld a, [wNoticeY]
    cp HIDDEN
    ret nz
    ld a, [wState]
    or a
    ret nz
    ld c, 0
.note
    push hl
    At wPhase
    ld a, [hl]
    srl a
    ld b, a
    srl a
    srl a
    srl a
    ld d, a
    ld a, b
    sub d                               ; 7/16 of the phase: 112 pixels
    add 20 + 4
    ld e, a
    At wTop
    ld a, [hl]
    add 16
    ld b, a
    At wNear
    ld a, [hl]
    or a
    ld d, O_OPEN
    jr z, .open
    ld d, O_FULL
.open
    pop hl
    ld a, b
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, $10
    ld [hl+], a
    inc c
    ld a, [wFlies]
    cp c
    jr nz, .note
    ret

DrawRing:                               ; the light of a flash, spreading
    ld a, [wRing]
    or a
    ret z
    ld b, a
    ld a, RING_STEPS
    sub b
    ld d, O_SPARK0
    cp RING_STEPS / 2
    jr c, .near
    ld d, O_SPARK1
.near
    push de
    push hl
    swap a
    ld e, a
    ld d, 0
    ld hl, Rings
    add hl, de
    ld d, h
    ld e, l
    pop hl
    pop bc                              ; b = the tile
    ld c, 8
.spark
    ld a, l
    cp 157
    ret nc
    push bc
    ld a, [de]
    inc de
    ld c, a
    ld a, [de]
    inc de
    ld b, a
    ld a, [wRingY]
    add b
    add 8
    ld [hl+], a
    ld a, [wRingX]
    add c
    add 4
    ld [hl+], a
    pop bc
    ld a, b
    ld [hl+], a
    xor a
    ld [hl+], a
    dec c
    jr nz, .spark
    ret

DrawWave:                               ; a croak, going out four ways
    ld a, [wWave]
    or a
    ret z
    ld b, a
    ld a, [wPaused]
    or a
    jr nz, .held
    ld a, b
    dec a
    ld [wWave], a
.held
    ld a, WAVE + 4
    sub b
    add a
    push af                             ; how far
    ld e, a
    ld a, [wWaveY]
    ld b, a
    ld a, [wWaveX]
    add e
    ld c, a
    ld d, O_SIDE
    ld e, 0
    call DrawOne
    pop af
    push af
    ld e, a
    ld a, [wWaveX]
    sub e
    ld c, a
    ld e, $20
    call DrawOne
    pop af
    push af
    ld e, a
    ld a, [wWaveX]
    ld c, a
    ld a, [wWaveY]
    sub e
    ld b, a
    ld d, O_TOP
    ld e, 0
    call DrawOne
    pop af
    ld e, a
    ld a, [wWaveY]
    add e
    ld b, a
    ld e, $40
    jp DrawOne

DrawMoon:
    ld a, l
    cp 153
    ret nc
    ld a, [wMoonX]
    cp MOON_TO
    ret nc
    ld c, a
    push hl
    ld hl, MoonHeights
    ld d, 0
    ld e, a
    add hl, de
    ld a, [hl]
    pop hl
    add 16
    ld b, a
    ld [hl+], a
    ld a, c
    ld [hl+], a
    ld a, O_MOON0
    ld [hl+], a
    xor a
    ld [hl+], a
    ld a, b
    ld [hl+], a
    ld a, c
    add 8
    ld [hl+], a
    ld a, O_MOON1
    ld [hl+], a
    xor a
    ld [hl+], a
    ret

SECTION "Poses", ROM0, ALIGN[4]
PoseTiles:
    db T_IDLE0, T_IDLE1, T_IDLE2, T_IDLE3
    db T_PUFF0, T_PUFF1, T_PUFF2, T_PUFF3
    db T_CROAK0, T_CROAK1, T_CROAK2, T_CROAK3
    db T_HUSH0, T_HUSH1, T_HUSH2, T_HUSH3
