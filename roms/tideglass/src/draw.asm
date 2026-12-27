; Compose in work RAM, then copy to the hidden background. Only switch maps
; during VBlank. Neither a long reflection nor a screen change blanks the LCD.
Copy:
    ld a, [hli]
    ld [de], a
    inc de
    dec bc
    ld a, b
    or c
    jr nz, Copy
    ret

Background:
    ld de, wMap
    ld bc, 360
    jp Copy

TitleScreen:
    ld hl, Harbor
    xor a
    jr Scene
RollCredits:
    ld a, ENDING
    ld [wMode], a
    ld hl, Ending
    call Background
    ld hl, wBest
    ld de, Pars
    ld b, 20
    ld c, 0
.count
    ld a, [de]
    cp [hl]
    jr nz, .next
    inc c
.next
    inc de
    inc hl
    dec b
    jr nz, .count
    ld a, c
    ld hl, wMap+14*20+3
    call Two
    xor a
    ld [wTick], a
    ld a, $83
    jr Present
Scene:
    ld [wMode], a
    call Background
    ld a, $83
    jr Present

GuideScreen:
    ld a, HELP
    ld [wMode], a
    ld hl, Guide
    call Background
    ld a, [wFrom]
    and a
    jr nz, Show
    ld hl, .titleKeys
    ld de, wMap+17*20
    ld bc, 20
    call Copy
    jr Show
.titleKeys
    db " B TITLE    SEL MAP "

Show:
    ld a, $93
Present:
    ld b, a
    ld a, [wScreen]
    xor 8
    and 8
    or b
    ld [wScreen], a
    ld de, $9800
    bit 3, a
    jr z, .first
    ld d, $9c
.first
    ld hl, wMap
    ld b, 18
.row
    ld c, 20
.byte
    ; A write just after mode 2 is unsafe. Wait through modes 2 and 3.
    ldh a, [STAT]
    and 2
    jr nz, .byte
    ld a, [hli]
    ld [de], a
    inc de
    dec c
    jr nz, .byte
    ld a, e
    add 12
    ld e, a
    jr nc, .same
    inc d
.same
    dec b
    jr nz, .row
    ret

; Decimal fields, including leading zeroes.
Three:
    ld b, ZERO
.hundred
    cp 100
    jr c, .end
    sub 100
    inc b
    jr .hundred
.end
    ld [hl], b
    inc hl
Two:
    ld b, ZERO
.ten
    cp 10
    jr c, .end
    sub 10
    inc b
    jr .ten
.end
    ld [hl], b
    inc hl
    add ZERO
    ld [hl], a
    ret

SeaChart:
    ld a, MAP
    ld [wMode], a
    ld hl, Chart
    call Background
    call LevelPointer
    ld de, wMap+13*20+4
    ld bc, 12
    call Copy
    ld a, [hl]
    add ZERO
    ld [wMap+14*20+6], a
    call BestPointer
    ld a, [hl]
    and a
    jr z, .badges
    ld hl, wMap+14*20+15
    call Three
.badges
    ld de, wMap+3*20+1
    ld bc, 0
    ld a, 5
    ld [wRow], a
.level
    ld a, [wLevel]
    cp c
    jr nz, .mark
    ld a, [wRow]
    ld h, a
    ld a, 5
    sub h
    swap a
    add a
    add 8
    ld [wX], a
    ld a, b
    swap a
    add 40
    ld [wY], a
.mark
    ld a, [wLast]
    cp c
    jr nc, .record
    ld a, CHARVAL("-")
    ld [de], a
    inc de
    ld [de], a
    dec de
    jr .next
.record
    ld hl, wBest
    ld a, l
    add c
    ld l, a
    ld a, [hl]
    and a
    jr z, .next
    push bc
    ld b, 0
    ld hl, Pars
    add hl, bc
    cp [hl]
    pop bc
    ld a, CHARVAL("+")
    jr nz, .done
    ld a, CHARVAL("*")
.done
    inc de
    inc de
    ld [de], a
    dec de
    dec de
.next
    inc c
    ld a, c
    cp 20
    jp z, Show
    ld a, e
    add 4
    ld e, a
    ld hl, wRow
    dec [hl]
    jr nz, .level
    ld [hl], 5
    inc b
    ld a, e
    add 20
    ld e, a
    jr .level

Board:
    ld a, PLAY
    jr DrawBoard
ClearScreen:
    ld a, WON
DrawBoard:
    ld [wMode], a
    ld hl, Puzzle
    call Background
    call LevelPointer
    ld de, wMap+3
    ld bc, 12
    call Copy
    ld a, [wLevel]
    inc a
    ld hl, wMap
    call Two
    ld a, [wLit]
    add ZERO
    ld [wMap+17], a
    ld a, [wGoal]
    add ZERO
    ld [wMap+19], a
    ld a, [wPar]
    add GRAY
    ld [wMap+24], a
    ld a, [wMoves]
    ld hl, wMap+37
    call Three
    REPT 3
        ld a, [hl]
        sub ZERO-GRAY
        ld [hld], a
    ENDR
    call Water
    ld a, [wMode]
    cp WON
    jr z, .congrats
    call Position
    ld a, [wMoves]
    cp 255
    jp nz, Show
    ld hl, .limit
    ld de, wMap+16*20
    ld bc, 20
    call Copy
    jp Show
.limit
    db "LIMIT - UNDO WITH B "
.congrats
    ld a, [wMoves]
    ld b, a
    ld a, [wPar]
    cp b
    ld hl, .lit
    jr nz, .message
    ld hl, .perfect
.message
    ld de, wMap+16*20
    ld bc, 20
    call Copy
    ld hl, .next
    ld de, wMap+17*20
    ld bc, 20
    call Copy
    jp Show
.lit
    db "    HARBOR LIT!     "
.perfect
    db "    * PERFECT! *    "
.next
    db "A NEXT       B RETRY"

Water:
    ld de, wMap+3*20+1
    ld c, $11
    ld a, 6
    ld [wRow], a
.rows
    ld b, 9
.cells
    push bc
    ld l, c
    ld h, HIGH(wGrid)
    ld a, [hl]
    swap a
    inc h
    or [hl]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    ld bc, Cells
    add hl, bc
    ld a, [hli]
    ld [de], a
    inc de
    ld a, [hli]
    ld [de], a
    push de
    ld a, e
    add 19
    ld e, a
    jr nc, .bottom
    inc d
.bottom
    ld a, [hli]
    ld [de], a
    inc de
    ld a, [hl]
    ld [de], a
    pop de
    inc de
    pop bc
    inc c
    dec b
    jr nz, .cells
    ld a, e
    add 22
    ld e, a
    jr nc, .same
    inc d
.same
    ld a, c
    add 7
    ld c, a
    ld hl, wRow
    dec [hl]
    jr nz, .rows
    ret

Position:
    call MirrorRecord
    ld a, [hl]
    and 15
    swap a
    ld [wX], a
    ld a, [hl]
    and $f0
    add 24
    ld [wY], a
    ret

; Four corner brackets, a chart pointer, stars or fireworks. All writes to object memory happen at the start of VBlank.
Sprites:
    ld a, $e0
    ldh [OBP0], a
    ld hl, $fe00
    xor a
    ld [$fe00], a
    ld [$fe04], a
    ld [$fe08], a
    ld [$fe0c], a
    ld [$fe10], a
    ld [$fe14], a
    ld [$fe18], a
    ld [$fe1c], a
    ld a, [wMode]
    cp TITLE
    jr z, .stars
    cp ENDING
    jp z, Firework
    cp PLAY
    jr z, .corners
    cp MAP
    ret nz
    ld a, [wY]
    ld [hli], a
    ld a, [wX]
    ld [hli], a
    ld a, POINTER
    ld [hli], a
    xor a
    ld [hl], a
    ret
.corners
    ld a, [wTick]
    rrca
    rrca
    rrca
    rrca
    and 1
    inc a
    ld c, a
    ld a, [wX]
    sub c
    ld d, a
    ld a, [wY]
    sub c
    ld e, a
    ld a, c
    add a
    add 8
    ld c, a
    xor a
    call .corner
    ld a, d
    add c
    ld d, a
    ld a, $20
    call .corner
    ld a, e
    add c
    ld e, a
    ld a, $60
    call .corner
    ld a, d
    sub c
    ld d, a
    ld a, $40
.corner
    ld b, a
    ld a, e
    ld [hli], a
    ld a, d
    ld [hli], a
    ld a, CORNER
    ld [hli], a
    ld a, b
    ld [hli], a
    ret
.stars
    ld a, [wTick]
    and $30
    rrca
    rrca
    ld e, a
    ld d, 0
    ld hl, .shimmer
    add hl, de
    ld de, $fe00
    ld bc, 4
    jp Copy
.shimmer
    db 53, 73, SPARK, 0
    db 91, 100, GLIMMER, 0
    db 54, 149, SPARK, 0
    db 99, 126, GLIMMER, 0

Firework:
    ; 32 phases of eight objects. Each phase lasts two frames.
    ld a, [wTick]
    and $3e
    ld l, a
    ld h, 0
    REPT 4
        add hl, hl
    ENDR
    ld de, Fireworks
    add hl, de
    ld de, $fe00
    ld bc, 32
    jp Copy
