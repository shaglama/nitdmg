; Rays on a 16-byte stride. A border of rocks stops a ray at the edge.
; East, south, west, north = 0,1,2,3. A / reflects by XOR 3, a \ by XOR 1.
; Each cell stores its illuminated edges as a bit mask. A path can cross itself.
Trace:
    ld hl, wLight
    ld b, 0
    xor a
.wipe
    ld [hli], a
    dec b
    jr nz, .wipe
    ld [wLit], a
    ld [wPrism], a
    ld a, [wSource]
    ld l, a
    ld c, 0
    call Ray
    ld a, [wPrism]
    and a
    ret z
    ; From the prism, trace all four spokes. The one pointing towards the
    ; source simply retraces the incoming path. A return to the prism stops.
    ld b, 4
.spoke
    ld a, [wPrism]
    ld l, a
    ld c, b
    dec c
    push bc
    call Ray
    pop bc
    dec b
    jr nz, .spoke
    ret

Ray:
    ld h, HIGH(wLight)
.next
    ld a, c
    and a
    jr z, .east
    dec a
    jr z, .south
    dec a
    jr z, .west
    set 3, [hl]
    ld a, l
    sub 16
    ld l, a
    ld b, 2
    jr .enter
.east
    set 0, [hl]
    inc l
    ld b, 4
    jr .enter
.south
    set 1, [hl]
    ld a, l
    add 16
    ld l, a
    ld b, 8
    jr .enter
.west
    set 2, [hl]
    dec l
    ld b, 1
.enter
    ld h, HIGH(wGrid)
    ld a, [hl]
    ld h, HIGH(wLight)
    cp ROCK
    ret z
    cp SOURCE
    ret z
    cp PRISM
    jr z, .split
    cp BUOY
    jr nz, .turn
    ld a, [hl]
    and a
    jr nz, .mark
    ld a, [wLit]
    inc a
    ld [wLit], a
    jr .mark
.turn
    cp MIRROR
    jr c, .mark
    and 1
    jr nz, .backslash
    ld a, c
    xor 3
    jr .turned
.backslash
    ld a, c
    xor 1
.turned
    ld c, a
.mark
    ld a, [hl]
    and b
    ret nz
    ld a, [hl]
    or b
    ld [hl], a
    jr .next
.split
    ld a, l
    ld [wPrism], a
    ld [hl], 15
    ret

; Look up the selected mirror's position and four neighbours.
MirrorRecord:
    call LevelPointer
    ld a, [wCursor]
    ld b, a
    add a
    add a
    add b
    add 68
    ld e, a
    ld d, 0
    add hl, de
    ret

Turn:
    call MirrorRecord
    ld l, [hl]
    ld h, HIGH(wGrid)
    ld a, [hl]
    cp TWIN
    jr nc, .both
    xor 1
    ld [hl], a
    ret
.both
    ld l, $11
.scan
    ld a, [hl]
    cp TWIN
    jr c, .skip
    xor 1
    ld [hl], a
.skip
    inc l
    ld a, l
    cp $6a
    jr nz, .scan
    ret

; 128-byte level records hold the name, par, buoy count, board and navigation.
LevelPointer:
    ld a, [wLevel]
    ld h, a
    ld l, 0
    srl h
    rr l
    ld de, Levels
    add hl, de
    ret

StartLevel:
    xor a
    ld [wMoves], a
    ld [wCursor], a
    ld hl, wGrid
    ld b, 0
    ld a, ROCK
.border
    ld [hli], a
    dec b
    jr nz, .border
    call LevelPointer
    ld de, 12
    add hl, de
    ld a, [hli]
    ld [wPar], a
    ld a, [hli]
    ld [wGoal], a
    ld de, wGrid+$11
    ld b, 6
.row
    ld c, 9
.cell
    ld a, [hli]
    ld [de], a
    cp SOURCE
    jr nz, .advance
    ld a, e
    ld [wSource], a
.advance
    inc e
    dec c
    jr nz, .cell
    ld a, e
    add 7
    ld e, a
    dec b
    jr nz, .row
    call Trace
    jp Board
