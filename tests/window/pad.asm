; A small cartridge of our own that writes down what the buttons do, for scripts/window.sh.
; It has 32 KiB of RAM, a clock and a battery, and what it leaves in the RAM is in the
; player's save file, where the test reads it:
;
;   A000        how many times the buttons have changed, up to 255
;   A001-A0FF   what was held after each change: the joypad's bits, RIGHT in bit 0 to START in bit 7
;   A100        how many times it was started
;   A110-A114   what the clock said when it was started: seconds, minutes, hours and the days' two bytes
;
; The first time, it sets the clock to 12:58:50 on day 511, so the day count is about to run
; over. The screen has a bar for each button, which is dark while it's held.
;
; Built with BUSY, its screen moves in every frame. It also counts frames in the first bytes
; of the RAM's second bank and in the last two of its fourth, so that its RAM never rests and
; a mixed-up save would show.

SECTION "vblank", ROM0[$0040]
    reti

SECTION "entry", ROM0[$0100]
    nop
    jp Start
    ds $0150 - $0104                ; rgbfix fills in the header, all but the logo

SECTION "program", ROM0[$0150]
Start:
    di
    ld sp, $E000
.wait
    ldh a, [$44]                    ; the LCD may only go off in a VBlank
    cp 144
    jr nz, .wait
    xor a
    ldh [$40], a

    ld hl, $8000                    ; tile 0 is light, tile 1 dark and tile 2 a border
    ld b, 16
    call Fill
    ld b, 16
    ld a, $FF
    call Fill
    ld b, 16
    ld a, $81
    call Fill
    ld hl, $9800
    ld de, 1024
.map
    ld a, 2
    ld [hl+], a
    dec de
    ld a, d
    or e
    jr nz, .map

    ld a, $0A                       ; open the RAM
    ld [$0000], a
    xor a
    ld [$4000], a

    ld hl, $A1F0                    ; is it ours already?
    ld a, [hl+]
    cp $4E
    jr nz, .first
    ld a, [hl]
    cp $44
    jr z, .again
.first
    ld a, $44
    ld [hl-], a
    ld [hl], $4E
    xor a
    ld [$A000], a
    ld [$A100], a
    ld de, ClockStart
    ld c, $08
.set
    ld a, c
    ld [$4000], a
    ld a, [de]
    inc de
    ld [$A000], a
    inc c
    ld a, c
    cp $0D
    jr nz, .set
.again
    xor a
    ld [$6000], a                   ; latch the clock and copy it
    inc a
    ld [$6000], a
    ld c, $08
    ld hl, $A110
.copy
    ld a, c
    ld [$4000], a
    ld b, [hl]                      ; HL is in the clock's registers now, whatever the address
    xor a
    ld [$4000], a
    ld a, b
    ld [hl+], a
    inc c
    ld a, c
    cp $0D
    jr nz, .copy
    ld hl, $A100
    inc [hl]

    xor a
    ldh [$42], a
    ldh [$43], a
    ldh [$0F], a
    ld d, a                         ; D: what's held
    ld a, $E4
    ldh [$47], a
    ld a, $91
    ldh [$40], a
    ld a, 1
    ldh [$FF], a
    ei

Loop:
    halt
    nop
    ld a, $20                       ; the cross
    ldh [$00], a
    ldh a, [$00]
    ldh a, [$00]
    cpl
    and $0F
    ld b, a
    ld a, $10                       ; the others
    ldh [$00], a
    ldh a, [$00]
    ldh a, [$00]
    ldh a, [$00]
    cpl
    and $0F
    swap a
    or b
    ld b, a
    ld a, $30
    ldh [$00], a

    ld a, b
    cp d
    jr z, .same
    ld d, a
    ld hl, $A000
    inc [hl]
    jr nz, .room
    dec [hl]
.room
    ld l, [hl]
    ld [hl], a
.same
    ld hl, $9841                    ; a bar of two tiles for each button
    ld c, 8
    ld b, d
.bar
    xor a
    srl b
    adc 0
    ld [hl+], a
    ld [hl+], a
    dec c
    jr nz, .bar
IF DEF(BUSY)
    ld hl, $FF43
    inc [hl]
    ld a, 1
    ld [$4000], a
    ld hl, $A000
    inc [hl]
    ld a, [hl+]
    jr nz, .low
    inc [hl]
.low
    ld b, [hl]
    ld c, a
    ld a, 3
    ld [$4000], a
    ld hl, $BFFE
    ld a, c
    ld [hl+], a
    ld [hl], b
    xor a
    ld [$4000], a
ENDC
    jr Loop

Fill:                               ; B bytes of A from HL on
    ld [hl+], a
    dec b
    jr nz, Fill
    ret

ClockStart:
    db 50, 58, 12, $FF, $01
