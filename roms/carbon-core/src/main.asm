; ==============================================================================
; main.asm — CARBON CORE: 4-Stage Jetpack Action-Platformer + nitdmg Test Suite
; Clean-room Sharp SM83 / DMG Game Boy Cartridge (32 KiB ROM ONLY, $0000-$7FFF)
; Made with Gemini 4 Carbon
; ==============================================================================

INCLUDE "src/hardware.inc"

; Game States
DEF STATE_TITLE     EQU 0
DEF STATE_INTRO     EQU 1
DEF STATE_PLAY      EQU 2
DEF STATE_GAMEOVER  EQU 3
DEF STATE_VICTORY   EQU 4
DEF STATE_DIAG      EQU 5

; Entity Types (must match tools/gen_assets.py)
DEF ENT_NONE        EQU 0
DEF ENT_CORE        EQU 1
DEF ENT_HEART       EQU 2
DEF ENT_DRONE       EQU 3
DEF ENT_MITE        EQU 4
DEF ENT_HOPPER      EQU 5
DEF ENT_TURRET      EQU 6
DEF ENT_BOSS        EQU 7

DEF MAX_ENTITIES    EQU 16
DEF MAX_PBULLETS    EQU 3
DEF MAX_EBULLETS    EQU 4
DEF MAX_FX          EQU 4

DEF MAX_HP          EQU 5
DEF MAX_JET_FUEL    EQU 64

; ==============================================================================
; INTERRUPT & RST VECTORS ($0000 - $00FF)
; ==============================================================================

SECTION "Rst00", ROM0[$0000]
    ret
SECTION "Rst38", ROM0[$0038]
    ret

SECTION "VBlankVec", ROM0[$0040]
    jp VBlankISR

SECTION "StatVec", ROM0[$0048]
    jp StatISR

SECTION "TimerVec", ROM0[$0050]
    jp TimerISR

SECTION "SerialVec", ROM0[$0058]
    reti

SECTION "JoypadVec", ROM0[$0060]
    reti

; ==============================================================================
; DMG CARTRIDGE HEADER ($0100 - $014F)
; Default build (`BOOT_LOGO=0`): `rgbfix -f hg` leaves $0104-$0133 as 48 $00 bytes.
; Hardware build (`BOOT_LOGO=1`): `rgbfix -v` writes boot logo for real DMG boot ROM.
; ==============================================================================

SECTION "Header", ROM0[$0100]
    nop
    jp EntryPoint

    ; $0104-$0133: 48 zero bytes in source (untouched by `rgbfix -f hg`)
    ds $0134 - @, 0
    ; $0134-$0142: Cartridge Title (15 bytes) + $0143 DMG flag ($00)
    db "CARBON CORE", 0, 0, 0, 0
    db $00              ; $0143: DMG compatible
    db "AI"             ; $0144-$0145: New licensee code
    db $00              ; $0146: SGB flag
    db $00              ; $0147: Cartridge type = $00 (ROM ONLY, 32 KiB)
    db $00              ; $0148: ROM size = $00 (32 KiB)
    db $00              ; $0149: RAM size = $00 (None)
    db $01              ; $014A: Destination code
    db $33              ; $014B: Old licensee -> use new
    db $01              ; $014C: Mask ROM version 1.0
    db $00              ; $014D: Header checksum (rgbfix)
    dw $0000            ; $014E-$014F: Global checksum (rgbfix)

; Verbatim embedded attribution string in ROM0 binary (searchable via strings/hex)
SECTION "AttributionSignature", ROM0[$0150]
RomAttributionBanner:
    db "CARBON CORE - Official nitdmg Test ROM - Made with Gemini 4 Carbon", 0

; ==============================================================================
; WRAM LAYOUT ($C000 - $DFFF)
; ==============================================================================

SECTION "ShadowOAM", WRAM0[$C000]
wShadowOAM:        ds 160       ; Page-aligned $C000..$C09F for HRAM OAM DMA

SECTION "EngineRAM", WRAM0[$C100]
wVBlankFlag:       db
wFrameTick:        db
wTimerTicks:       db
wRngState:         db

wJoyHeld:          db
wJoyPressed:       db

wGameState:        db
wPaused:           db
wStageIndex:       db           ; 0..3

; PPU / Raster split shadow registers
wUseSplitHUD:      db           ; 1 = enable LYC=31 & LYC=127 STAT chain
wGameplayHUD:      db           ; 1 = enable Window HUD + LY=128 OBJ mask
wParallaxSCX:      db
wPlayfieldSCX:     db
wShakeSCY:         db
wShakeTimer:       db
wFlashTimer:       db
wTargetBGP:        db
wStatHitMask:      db
wStatHitHistory:   db

; VBlank Streaming Buffers
wVramColPending:   db
wVramColTarget:    db           ; 0..31 column in $9800
wVramColBuf:       ds 12        ; Rows 4..15 tile bytes

wGateVramPending:  db
wGateCol:          db
wGateRow:          db
wGateUnlocked:     db

wHudDirty:         db
wHudRow0:          ds 20
wHudRow1:          ds 20

; Camera & Level State
wCameraX:          dw           ; 0..352
wStreamBaseCol:    db           ; Last CameraX >> 3
wCoresCollected:   db
wCoresRequired:    db
wHasBoss:          db
wBossDefeated:     db
wStageClearTimer:  db

; Score in 3-byte Packed BCD (6 digits: High, Mid, Low; updated via SM83 DAA!)
wScoreBCD:         ds 3

; OAM allocation cursor (byte offset 0..156 in wShadowOAM)
wOamCursor:        db

; Player State
wPlayerX:          dw           ; World X in pixels (0..496)
wPlayerSubX:       db
wPlayerVX:         db           ; Signed 4.4 fixed-point (-24..+24)
wPlayerY:          db           ; Screen/World Y in pixels (32..127)
wPlayerSubY:       db
wPlayerVY:         db           ; Signed 4.4 fixed-point (-40..+40)
wPlayerDir:        db           ; 0 = Right, 1 = Left
wPlayerOnGround:   db
wPlayerJetting:    db
wPlayerHP:         db
wJetFuel:          db           ; 0..64
wPlayerInvuln:     db
wShootCooldown:    db
wJumpHoldTimer:    db
wAirJumpReady:     db           ; Allows clean tap-or-hold jetpack ignition
wJetWaitRelease:   db           ; Blocks jetpack after Down+A catwalk drop until A is released

; Player Bullets (3 slots x 5 bytes: active, wx_lo, wx_hi, y, dir)
wPBullets:         ds MAX_PBULLETS * 5

; Enemy Bullets (4 slots x 6 bytes: active, wx_lo, wx_hi, y, vx, vy)
wEBullets:         ds MAX_EBULLETS * 6

; Particle Explosions (4 slots x 4 bytes: timer, wx_lo, wx_hi, y)
wFxSlots:          ds MAX_FX * 4

; Level Entities (16 slots x 8 bytes):
;   +0: type (0 = inactive)
;   +1: wx_lo
;   +2: wx_hi
;   +3: wy
;   +4: hp
;   +5: dir_or_phase (bit 0 = left/up, or AI state)
;   +6: timer
;   +7: flash_timer
wEntities:         ds MAX_ENTITIES * 8

; Mutable 64x12 active level map in WRAM (768 bytes, column-major: col*12 + row)
SECTION "LevelMapRAM", WRAM0[$C400]
wLevelMap:         ds 64 * 12

; ==============================================================================
; BOOT & HARDWARE INITIALIZATION
; ==============================================================================

SECTION "MainCode", ROM0[$0200]

EntryPoint:
    di
    ld sp, $DFF0

    ; Safely disable LCD (handle both post-boot LCD-on and bare-$0100 LCD-off emulators)
    call SafeDisableLCD

    ; Clear WRAM ($C000 - $DDF0)
    ld hl, $C000
    ld bc, $1DF0
.clearWram:
    xor a
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, .clearWram

    ; Install HRAM OAM DMA routine at $FF80
    ld hl, OAMDMA_Source
    ld de, _HRAM
    ld b, OAMDMA_SourceEnd - OAMDMA_Source
.copyDma:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .copyDma

    ; Clear hardware OAM via fresh DMA
    call _HRAM

    ; Copy all 384 2bpp tiles into VRAM ($8000 - $97FF)
    ld hl, SpriteTiles
    ld de, _VRAM8000
    ld bc, SpriteTilesEnd - SpriteTiles
    call MemCopy

    ld hl, WorldAndLogoTiles
    ld de, _VRAM8800
    ld bc, WorldAndLogoTilesEnd - WorldAndLogoTiles
    call MemCopy

    ld hl, UiAndFontTiles
    ld de, _VRAM9000
    ld bc, UiAndFontTilesEnd - UiAndFontTiles
    call MemCopy

    call ClearBGMap
    call ClearWinMap

    ; Seed PRNG
    ld a, $C6
    ld [wRngState], a

    ; Configure Hardware Timer (~60.2 Hz overflow on 4096 Hz clock)
    ld a, 256 - 68
    ldh [rTMA], a
    ldh [rTIMA], a
    ld a, TACF_START | TACF_4KHZ
    ldh [rTAC], a

    ; Configure Default DMG Grayscale Palettes
    ld a, %11100100     ; BGP: 3=Black, 2=Dark, 1=Light, 0=White
    ld [wTargetBGP], a
    ldh [rBGP], a
    ld a, %11100000     ; OBP0: Crisp high-contrast sprites (1=White shine, 2=Dark, 3=Black)
    ldh [rOBP0], a
    ld a, %11000000     ; OBP1: Bright hit-flash / glow palette!
    ldh [rOBP1], a

    ; Initialize 4-channel DMG APU
    call AudioInit

    ; Start at Title Screen
    call InitTitleScreen

; ==============================================================================
; MASTER STATE DISPATCH LOOP
; ==============================================================================

MasterLoop:
    ld a, [wGameState]
    cp STATE_TITLE
    jr z, .doTitle
    cp STATE_INTRO
    jr z, .doIntro
    cp STATE_PLAY
    jr z, .doPlay
    cp STATE_GAMEOVER
    jr z, .doGameOver
    cp STATE_VICTORY
    jr z, .doVictory
    cp STATE_DIAG
    jr z, .doDiag
    call InitTitleScreen
    jr MasterLoop

.doTitle:
    call UpdateTitleScreen
    jr MasterLoop
.doIntro:
    call RunSectorIntro
    jr MasterLoop
.doPlay:
    call UpdateGameplay
    jr MasterLoop
.doGameOver:
    call UpdateGameOver
    jr MasterLoop
.doVictory:
    call UpdateVictory
    jr MasterLoop
.doDiag:
    call RunDiagSuite
    call InitTitleScreen
    jr MasterLoop

; ==============================================================================
; INTERRUPT SERVICE ROUTINES (VBlank, Dual-Stage STAT LYC, Timer)
; ==============================================================================

OAMDMA_Source:
    ld a, HIGH(wShadowOAM)
    ldh [rDMA], a
    ld a, 40
.wait:
    dec a
    jr nz, .wait
    ret
OAMDMA_SourceEnd:

VBlankISR:
    push af
    push bc
    push de
    push hl

    ; 1. Transfer Shadow OAM -> Hardware OAM via HRAM $FF80
    call _HRAM

    ; 2. Latch upper-band scroll & palette before LY=0
    ld a, [wParallaxSCX]
    ldh [rSCX], a
    ld a, [wShakeSCY]
    ldh [rSCY], a

    ld a, [wFlashTimer]
    or a
    jr z, .normalPal
    dec a
    ld [wFlashTimer], a
    ld a, %10010000     ; Bright flash BGP
    jr .setPal
.normalPal:
    ld a, [wTargetBGP]
.setPal:
    ldh [rBGP], a

    ; 3. Configure LCDC & LYC chain for upcoming frame
    ld a, [wUseSplitHUD]
    or a
    jr z, .noSplit
    ld a, 31
    ldh [rLYC], a
    ld a, [wStatHitMask]
    or a
    jr z, .keepHist
    ld [wStatHitHistory], a
.keepHist:
    xor a
    ld [wStatHitMask], a
    ld a, [wGameplayHUD]
    or a
    jr z, .menuSplit
    ld a, 128
    ldh [rWY], a
    ld a, 7
    ldh [rWX], a
    ld a, LCDC_GAME
    ldh [rLCDC], a
    jr .afterSplit
.menuSplit:
    ld a, LCDC_MENU
    ldh [rLCDC], a
    jr .afterSplit
.noSplit:
    ld a, [wPlayfieldSCX]
    ldh [rSCX], a
.afterSplit:

    ; 4. Stream incoming 12-tile vertical level column if pending (~144 M-cycles)
    ld a, [wVramColPending]
    or a
    jr z, .noCol
    xor a
    ld [wVramColPending], a
    ld a, [wVramColTarget]
    and 31
    ld l, a
    ld h, 0
    ld de, _SCRN0 + 4 * 32
    add hl, de          ; HL = $9880 + (col & 31)
    ld de, wVramColBuf
    ld bc, 32
    ld a, 12
.colLoop:
    push af
    ld a, [de]
    ld [hl], a
    inc de
    add hl, bc
    pop af
    dec a
    jr nz, .colLoop
.noCol:

    ; 5. Immediate 2x2 Exit Gate unlock tile write if on-screen
    ld a, [wGateVramPending]
    or a
    jr z, .noGate
    xor a
    ld [wGateVramPending], a
    ld a, [wGateRow]
    add a, 4            ; BG row = level row + 4
    ld l, a
    ld h, 0
    add hl, hl          ; *2
    add hl, hl          ; *4
    add hl, hl          ; *8
    add hl, hl          ; *16
    add hl, hl          ; *32
    ld de, _SCRN0
    add hl, de
    ld a, [wGateCol]
    and 31
    ld e, a
    ld d, 0
    push hl
    add hl, de
    ld [hl], $8C
    pop hl
    push hl
    ld a, [wGateCol]
    inc a
    and 31
    ld e, a
    add hl, de
    ld [hl], $8D
    pop hl
    ld de, 32
    add hl, de
    push hl
    ld a, [wGateCol]
    and 31
    ld e, a
    ld d, 0
    add hl, de
    ld [hl], $8E
    pop hl
    ld a, [wGateCol]
    inc a
    and 31
    ld e, a
    add hl, de
    ld [hl], $8F
.noGate:

    ; 6. Refresh 2-row Window HUD ($9C00 & $9C20) if marked dirty
    ld a, [wHudDirty]
    or a
    jr z, .noHud
    xor a
    ld [wHudDirty], a
    ld hl, wHudRow0
    ld de, _SCRN1
    ld b, 20
.hud0:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .hud0
    ld hl, wHudRow1
    ld de, _SCRN1 + 32
    ld b, 20
.hud1:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .hud1
.noHud:

    ld a, 1
    ld [wVBlankFlag], a
    ld hl, wFrameTick
    inc [hl]

    pop hl
    pop de
    pop bc
    pop af
    reti

StatISR:
    push af
    ldh a, [rLYC]
    cp 31
    jr nz, .atHudSplit
    ; Wait for Mode 0 (HBlank of line 31) so SCX switch is tear-free
.waitHB1:
    ldh a, [rSTAT]
    and $03
    jr nz, .waitHB1
    ld a, [wPlayfieldSCX]
    ldh [rSCX], a
    ld a, [wStatHitMask]
    or $01
    ld [wStatHitMask], a
    ld a, 127
    ldh [rLYC], a
    pop af
    reti

.atHudSplit:
    ld a, [wGameplayHUD]
    or a
    jr z, .skipObjMask
.waitHB2:
    ldh a, [rSTAT]
    and $03
    jr nz, .waitHB2
    xor a
    ldh [rSCY], a       ; Keep Window HUD rock-steady during screen shake!
    ld a, %11100100
    ldh [rBGP], a       ; Keep HUD legible even during hit flashes!
    ld a, LCDC_GAME_NOOBJ
    ldh [rLCDC], a
.skipObjMask:
    ld a, [wStatHitMask]
    or $02
    ld [wStatHitMask], a
    ld a, 31
    ldh [rLYC], a
    pop af
    reti

TimerISR:
    push af
    push hl
    ld hl, wTimerTicks
    inc [hl]
    pop hl
    pop af
    reti

; ==============================================================================
; CORE HARDWARE & GRAPHICS HELPERS
; ==============================================================================

SafeDisableLCD:
    ldh a, [rLCDC]
    bit 7, a
    ret z
.waitVB:
    ldh a, [rLY]
    cp 144
    jr c, .waitVB
    xor a
    ldh [rLCDC], a
    ret

WaitVBlank:
    xor a
    ld [wVBlankFlag], a
.loop:
    halt
    nop
    ld a, [wVBlankFlag]
    or a
    jr z, .loop
    ret

; Proper two-nibble P1 matrix poll with settling reads + release
ReadJoypad:
    ld a, P1F_GET_BTN
    ldh [rP1], a
    ldh a, [rP1]
    ldh a, [rP1]
    ldh a, [rP1]
    cpl
    and $0F
    swap a
    ld b, a

    ld a, P1F_GET_DPAD
    ldh [rP1], a
    ldh a, [rP1]
    ldh a, [rP1]
    ldh a, [rP1]
    ldh a, [rP1]
    cpl
    and $0F
    or b
    ld b, a

    ld a, P1F_GET_NONE
    ldh [rP1], a

    ld a, [wJoyHeld]
    cpl
    and b
    ld [wJoyPressed], a
    ld a, b
    ld [wJoyHeld], a
    ret

NextRandom:
    ld a, [wRngState]
    ld b, a
    ldh a, [rDIV]
    xor b
    rlca
    add a, $3D
    ld [wRngState], a
    ret

; HL = src, DE = dst, BC = len
MemCopy:
    ld a, [hl+]
    ld [de], a
    inc de
    dec bc
    ld a, b
    or c
    jr nz, MemCopy
    ret

ClearBGMap:
    ld hl, _SCRN0
    ld bc, 1024
.lp:
    ld a, ' '
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, .lp
    ret

ClearWinMap:
    ld hl, _SCRN1
    ld bc, 1024
.lp:
    ld a, ' '
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, .lp
    ret

ClearShadowOAM:
    ld hl, wShadowOAM
    ld b, 160
    xor a
.lp:
    ld [hl+], a
    dec b
    jr nz, .lp
    ld [wOamCursor], a
    ret

; Print NUL-terminated direct-ASCII string from DE to HL (LCD must be off or in VBlank)
PrintAtHL:
    ld a, [de]
    or a
    ret z
    ld [hl+], a
    inc de
    jr PrintAtHL

; Draw the 20-tile proportional "Made with Gemini 4 Carbon" plaque ($EC..$FF) at HL
DrawCreditPlaqueAtHL:
    ld a, $EC
    ld b, 20
.lp:
    ld [hl+], a
    inc a
    dec b
    jr nz, .lp
    ret

; Fill rows 0..3 of $9800 with seamless 32-column industrial parallax ceiling
DrawParallaxCeiling:
    ld hl, _SCRN0
    ld b, 32
.r0:
    ld a, $81
    ld [hl+], a
    dec b
    jr nz, .r0

    ld b, 32
.r1:
    ld a, b
    and 3
    jr nz, .truss
    ld a, $83
    jr .put1
.truss:
    ld a, $82
.put1:
    ld [hl+], a
    dec b
    jr nz, .r1

    ld b, 32
.r2:
    ld a, $83
    ld [hl+], a
    dec b
    jr nz, .r2

    ld b, 32
.r3:
    ld a, $84
    ld [hl+], a
    dec b
    jr nz, .r3
    ret

; Draw a clean UI tech-frame box on $9800: B = top row, C = height (>=2), width = 20 cols
DrawTechBox20:
    ; Compute HL = _SCRN0 + B * 32
    ld l, b
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, _SCRN0
    add hl, de

    ; Top border
    push hl
    ld a, $0A
    ld [hl+], a
    ld d, 18
.topMid:
    ld a, $0B
    ld [hl+], a
    dec d
    jr nz, .topMid
    ld a, $0C
    ld [hl], a
    pop hl

    ld de, 32
    add hl, de
    dec c
    dec c
    jr z, .bot
.midLoop:
    push hl
    ld a, $0D
    ld [hl+], a
    ld d, 18
.midFill:
    ld a, ' '
    ld [hl+], a
    dec d
    jr nz, .midFill
    ld a, $0E
    ld [hl], a
    pop hl
    ld de, 32
    add hl, de
    dec c
    jr nz, .midLoop

.bot:
    ld a, $0F
    ld [hl+], a
    ld d, 18
.botMid:
    ld a, $10
    ld [hl+], a
    dec d
    jr nz, .botMid
    ld a, $11
    ld [hl], a
    ret

; Smooth 4-step DMG BGP fade out & fade in
FadeOutBGP:
    ld hl, FadeTableOut
    jr RunFadeTable
FadeInBGP:
    ld hl, FadeTableIn
RunFadeTable:
    ld b, 4
.lp:
    ld a, [hl+]
    ld [wTargetBGP], a
    push hl
    push bc
    call WaitVBlank
    call AudioUpdate
    call WaitVBlank
    call AudioUpdate
    pop bc
    pop hl
    dec b
    jr nz, .lp
    ret

FadeTableOut: db %11100100, %10010000, %01000000, %00000000
FadeTableIn:  db %00000000, %01000000, %10010000, %11100100

; ==============================================================================
; TITLE SCREEN (Animated Parallax + Sculpted Logo + Hovering Unit C-6 + Plaque)
; ==============================================================================

InitTitleScreen:
    di
    call SafeDisableLCD
    call ClearShadowOAM
    call ClearBGMap
    call DrawParallaxCeiling

    ; Tech Box Frame across rows 4..15 (12 rows tall)
    ld b, 4
    ld c, 12
    call DrawTechBox20

    ; Hexagonal Carbon-6 Atom Emblem (2x2 tiles $14..$17) at col 2, row 5
    ld hl, _SCRN0 + 5 * 32 + 2
    ld [hl], $14
    inc hl
    ld [hl], $15
    ld hl, _SCRN0 + 6 * 32 + 2
    ld [hl], $16
    inc hl
    ld [hl], $17

    ; Sculpted 16px Metallic "CARBON CORE" Logo ($C0..$CA top, $CB..$D5 bottom) at col 6, rows 5..6
    ld hl, _SCRN0 + 5 * 32 + 6
    ld a, $C0
    ld b, 11
.logoTop:
    ld [hl+], a
    inc a
    dec b
    jr nz, .logoTop

    ld hl, _SCRN0 + 6 * 32 + 6
    ld a, $CB
    ld b, 11
.logoBot:
    ld [hl+], a
    inc a
    dec b
    jr nz, .logoBot

    ; Subtitle & Menu Prompts (fit strictly inside cols 1..18 with hover alcove at cols 16..18 rows 8..10)
    ld hl, _SCRN0 + 8 * 32 + 1
    ld de, StrTitleSub
    call PrintAtHL

    ld hl, _SCRN0 + 10 * 32 + 2
    ld de, StrPressStart
    call PrintAtHL

    ld hl, _SCRN0 + 12 * 32 + 1
    ld de, StrSelectDiag
    call PrintAtHL

    ld hl, _SCRN0 + 14 * 32 + 1
    ld de, StrControlsHint
    call PrintAtHL

    ; Row 16: Full-width 160x8 "Made with Gemini 4 Carbon" proportional plaque ($EC..$FF)!
    ld hl, _SCRN0 + 16 * 32
    call DrawCreditPlaqueAtHL

    ; Row 17: Subtitle bar for nitdmg
    ld hl, _SCRN0 + 17 * 32
    ld de, StrNitdmgFoot
    call PrintAtHL

    xor a
    ld [wPlayfieldSCX], a
    ld [wParallaxSCX], a
    ld [wShakeSCY], a
    ld [wGameplayHUD], a
    ld a, 1
    ld [wUseSplitHUD], a

    ld a, %11100100
    ld [wTargetBGP], a
    ldh [rBGP], a
    ld a, %11100000
    ldh [rOBP0], a
    ld a, %11000000
    ldh [rOBP1], a
    ld a, 31
    ldh [rLYC], a
    ld a, STATF_LYC
    ldh [rSTAT], a
    xor a
    ldh [rIF], a
    ld a, IEF_VBLANK | IEF_STAT | IEF_TIMER
    ldh [rIE], a
    ld a, LCDC_MENU
    ldh [rLCDC], a

    ld a, TRACK_TITLE
    call AudioPlayTrack

    ld a, STATE_TITLE
    ld [wGameState], a
    ei
    ret

UpdateTitleScreen:
    call WaitVBlank
    call ReadJoypad
    call AudioUpdate

    ; Smooth parallax scroll on upper girder band (LY=0..31) while title frame stays steady!
    ld a, [wFrameTick]
    srl a
    ld [wParallaxSCX], a

    ; Animate Unit C-6 hovering with jetpack flame on the right side + spinning Carbon Cores!
    call ClearShadowOAM

    ; Sinusoidal hover bob from frame tick
    ld a, [wFrameTick]
    srl a
    srl a
    and 7
    ld hl, HoverBobTable
    ld e, a
    ld d, 0
    add hl, de
    ld a, [hl]
    add a, 64           ; Screen Y ~64..67 (cleanly inside right alcove!)
    ld c, a
    ld b, 128           ; Screen X = 128 (cols 16..17, inside right border!)
    ld d, $1C           ; Jetpack pose ($1C..$1F)
    ld e, 0             ; Facing right
    call PushMetaSprite16

    ; Exhaust flame flickering under backpack
    ld a, [wFrameTick]
    and 2
    srl a
    add a, $20          ; $20 or $21
    ld d, a
    ld a, c
    add a, 14
    ld c, a
    ld b, 128
    ld e, OAMF_PAL1
    call PushSprite8

    ; Two spinning Carbon-6 diamond cores flanking `[ PRESS START ]`
    ld a, [wFrameTick]
    srl a
    srl a
    srl a
    and 3
    add a, $24
    ld d, a
    push de
    ld b, 8
    ld c, 80
    ld e, 0
    call PushSprite8
    pop de
    ld b, 36
    ld c, 44
    ld e, 0
    call PushSprite8

    ; Check inputs
    ld a, [wJoyPressed]
    bit PADB_SELECT, a
    jr z, .chkStart
    call PlaySfxCore
    ld a, STATE_DIAG
    ld [wGameState], a
    ret

.chkStart:
    and (PADF_START | PADF_A)
    ret z

    ; Start New Game!
    call PlaySfxUnlock
    call FadeOutBGP
    xor a
    ld [wStageIndex], a
    ld [wScoreBCD], a
    ld [wScoreBCD + 1], a
    ld [wScoreBCD + 2], a
    ld a, MAX_HP
    ld [wPlayerHP], a
    ld a, STATE_INTRO
    ld [wGameState], a
    ret

HoverBobTable:
    db 0, 1, 2, 3, 3, 2, 1, 0

StrTitleSub:     db "LATTICE RESCUE", 0
StrPressStart:   db ">PRESS START<", 0
StrSelectDiag:   db "SELECT: HW/APU QA", 0
StrControlsHint: db "A:JUMP/JET B:FIRE", 0
StrNitdmgFoot:   db "  nitdmg TEST CART  ", 0

; ==============================================================================
; SECTOR INTRO CARD & LEVEL INITIALIZATION
; ==============================================================================

RunSectorIntro:
    di
    call SafeDisableLCD
    call ClearShadowOAM
    call ClearBGMap
    call DrawParallaxCeiling

    ld b, 5
    ld c, 8
    call DrawTechBox20

    ; Lookup Level Header for current wStageIndex
    call GetCurrentLevelHeader ; HL = &LevelXHeader
    ld de, 12
    add hl, de
    ld a, [hl+]
    ld e, a
    ld d, [hl]          ; DE = LevelXTitle line 1 (16 chars + NUL)
    ld hl, _SCRN0 + 6 * 32 + 2
    call PrintAtHL
    inc de              ; advance past NUL to line 2 (16 chars + NUL)
    ld hl, _SCRN0 + 8 * 32 + 2
    call PrintAtHL

    ld a, [wStageIndex]
    cp 3
    ld de, StrObjCores
    jr nz, .putObj
    ld de, StrObjBoss
.putObj:
    ld hl, _SCRN0 + 10 * 32 + 2
    call PrintAtHL

    ld hl, _SCRN0 + 16 * 32
    call DrawCreditPlaqueAtHL

    xor a
    ld [wParallaxSCX], a
    ld [wPlayfieldSCX], a
    ld [wGameplayHUD], a
    ld a, 1
    ld [wUseSplitHUD], a
    ld a, LCDC_MENU
    ldh [rLCDC], a
    ei

    call FadeInBGP

    ; Hold banner for ~75 frames (or skip early with START/A)
    ld b, 75
.waitIntro:
    push bc
    call WaitVBlank
    call ReadJoypad
    call AudioUpdate
    pop bc
    ld a, [wJoyPressed]
    and (PADF_START | PADF_A)
    jr nz, .goPlay
    dec b
    jr nz, .waitIntro

.goPlay:
    call FadeOutBGP
    call LoadCurrentStage
    ld a, STATE_PLAY
    ld [wGameState], a
    call FadeInBGP
    ret


StrObjCores: db "GET C-6 CORES!  ", 0
StrObjBoss:  db "SMASH REACTOR!  ", 0

; Returns HL = pointer to LevelHeader for wStageIndex (0..3)
GetCurrentLevelHeader:
    ld a, [wStageIndex]
    and 3
    add a, a
    ld e, a
    ld d, 0
    ld hl, LevelHeaderTable
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ret

LoadCurrentStage:
    di
    call SafeDisableLCD
    call ClearShadowOAM
    call ClearBGMap
    call ClearWinMap
    call DrawParallaxCeiling

    call GetCurrentLevelHeader
    ; Parse LevelHeader:
    ; +0..1: dw player_x
    ; +2:    db player_y
    ; +3:    db cores
    ; +4:    db gate_col
    ; +5:    db gate_row
    ; +6:    db has_boss
    ; +7:    db entity_count
    ; +8..9: dw columns_ptr
    ; +10..11: dw entities_ptr
    ld a, [hl+]
    ld [wPlayerX], a
    ld a, [hl+]
    ld [wPlayerX + 1], a
    ld a, [hl+]
    ld [wPlayerY], a
    ld a, [hl+]
    ld [wCoresRequired], a
    ld a, [hl+]
    ld [wGateCol], a
    ld a, [hl+]
    ld [wGateRow], a
    ld a, [hl+]
    ld [wHasBoss], a
    inc hl              ; skip entity_count (NUL-terminated list)

    ; Copy 768-byte column map into wLevelMap
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld d, a             ; DE = LevelXColumns
    push hl             ; save pointer to entities_ptr
    ld h, d
    ld l, e
    ld de, wLevelMap
    ld bc, 64 * 12
    call MemCopy
    pop hl

    ; Spawn entities
    ld a, [hl+]
    ld h, [hl]
    ld l, a             ; HL = LevelXEntities
    call InitEntitiesFromROM

    ; Reset transient gameplay state
    xor a
    ld [wPlayerSubX], a
    ld [wPlayerVX], a
    ld [wPlayerSubY], a
    ld [wPlayerVY], a
    ld [wPlayerDir], a
    ld [wPlayerOnGround], a
    ld [wPlayerJetting], a
    ld [wPlayerInvuln], a
    ld [wShootCooldown], a
    ld [wJumpHoldTimer], a
    ld [wAirJumpReady], a
    ld [wJetWaitRelease], a
    ld [wCoresCollected], a
    ld [wGateUnlocked], a
    ld [wGateVramPending], a
    ld [wVramColPending], a
    ld [wBossDefeated], a
    ld [wStageClearTimer], a
    ld [wPaused], a
    ld [wShakeSCY], a
    ld [wShakeTimer], a
    ld [wFlashTimer], a
    ld a, MAX_JET_FUEL
    ld [wJetFuel], a

    ; Clear bullets & FX
    ld hl, wPBullets
    ld b, (MAX_PBULLETS * 5) + (MAX_EBULLETS * 6) + (MAX_FX * 4)
    xor a
.clrPools:
    ld [hl+], a
    dec b
    jr nz, .clrPools

    ; Initialize camera & pre-populate all 32 BG columns from wLevelMap (cols 0..31)
    xor a
    ld [wCameraX], a
    ld [wCameraX + 1], a
    ld [wStreamBaseCol], a
    ld [wPlayfieldSCX], a
    ld [wParallaxSCX], a

    ld c, 0
.initCols:
    push bc
    ld a, c
    call WriteColumnImmediate
    pop bc
    inc c
    ld a, c
    cp 32
    jr c, .initCols

    ; Format & write initial Window HUD directly into $9C00
    call BuildHudBuffers
    xor a
    ld [wHudDirty], a
    ld hl, wHudRow0
    ld de, _SCRN1
    ld bc, 20
    call MemCopy
    ld hl, wHudRow1
    ld de, _SCRN1 + 32
    ld bc, 20
    call MemCopy

    ; Enable dual-stage LYC + Window HUD!
    ld a, 1
    ld [wUseSplitHUD], a
    ld [wGameplayHUD], a
    ld a, %11100000
    ldh [rOBP0], a
    ld a, %11000000
    ldh [rOBP1], a
    ld a, 128
    ldh [rWY], a
    ld a, 7
    ldh [rWX], a
    ld a, 31
    ldh [rLYC], a
    ld a, STATF_LYC
    ldh [rSTAT], a
    xor a
    ldh [rIF], a
    ld a, IEF_VBLANK | IEF_STAT | IEF_TIMER
    ldh [rIE], a
    ld a, LCDC_GAME
    ldh [rLCDC], a

    ; Start stage or boss music
    ld a, [wHasBoss]
    or a
    ld a, TRACK_STAGE
    jr z, .playTrk
    ld a, TRACK_BOSS
.playTrk:
    call AudioPlayTrack
    ei
    ret

; A = world column (0..63), writes directly to $9880 + (col & 31) while LCD is off
WriteColumnImmediate:
    ld b, a
    ; Compute source = wLevelMap + col * 12
    ld l, a
    ld h, 0
    add hl, hl          ; *2
    add hl, hl          ; *4
    ld d, h
    ld e, l
    add hl, hl          ; *8
    add hl, de          ; *12
    ld de, wLevelMap
    add hl, de          ; HL = src

    ld a, b
    and 31
    ld e, a
    ld d, 0
    push hl
    ld hl, _SCRN0 + 4 * 32
    add hl, de
    ld d, h
    ld e, l             ; DE = VRAM dst
    pop hl

    ld c, 12
.lp:
    ld a, [hl+]
    ld [de], a
    ; add 32 to DE
    ld a, e
    add a, 32
    ld e, a
    jr nc, .noCy
    inc d
.noCy:
    dec c
    jr nz, .lp
    ret


InitEntitiesFromROM:
    ; Clear wEntities first
    push hl
    ld hl, wEntities
    ld b, MAX_ENTITIES * 8
    xor a
.clr:
    ld [hl+], a
    dec b
    jr nz, .clr
    pop hl

    ld de, wEntities
.nextEnt:
    ld a, [hl+]         ; type
    or a
    ret z
    ld [de], a          ; +0: type
    ld b, a
    inc de
    ld a, [hl+]         ; +1: wx_lo
    ld [de], a
    inc de
    ld a, [hl+]         ; +2: wx_hi
    ld [de], a
    inc de
    ld a, [hl+]         ; +3: wy
    ld [de], a
    inc de

    ; Default HP by entity type
    ld a, 1
    ld c, b
    ld a, c
    cp ENT_DRONE
    jr z, .hp2
    cp ENT_MITE
    jr z, .hp2
    cp ENT_HOPPER
    jr z, .hp3
    cp ENT_TURRET
    jr z, .hp3
    cp ENT_BOSS
    jr z, .hpBoss
    ld a, 1
    jr .setHp
.hp2:
    ld a, 2
    jr .setHp
.hp3:
    ld a, 3
    jr .setHp
.hpBoss:
    ld a, 16            ; 16-hit Reactor Boss!
.setHp:
    ld [de], a          ; +4: hp
    inc de
    ld a, 1             ; +5: initial patrol dir (left)
    ld [de], a
    inc de
    xor a
    ld [de], a          ; +6: timer
    inc de
    ld [de], a          ; +7: flash_timer
    inc de
    jr .nextEnt

; ==============================================================================
; MAIN 60 FPS GAMEPLAY UPDATE LOOP
; ==============================================================================

UpdateGameplay:
    call WaitVBlank
    call ReadJoypad
    call AudioUpdate

    ; Check Pause toggle (START)
    ld a, [wJoyPressed]
    bit PADB_START, a
    jr z, .chkPaused
    ld a, [wPaused]
    xor 1
    ld [wPaused], a
    jr z, .unpause
    ld a, %10010000     ; Dim playfield while paused
    ld [wTargetBGP], a
    call PlaySfxCore
    ret
.unpause:
    ld a, %11100100
    ld [wTargetBGP], a
    call PlaySfxCore
.chkPaused:
    ld a, [wPaused]
    or a
    ret nz

    ; Handle Screen Shake decay
    ld a, [wShakeTimer]
    or a
    jr z, .noShake
    dec a
    ld [wShakeTimer], a
    and 2
    jr z, .shkUp
    ld a, 2
    jr .setShk
.shkUp:
    ld a, -2
.setShk:
    ld [wShakeSCY], a
    jr .afterShake
.noShake:
    xor a
    ld [wShakeSCY], a
.afterShake:

    ; Check Stage Clear countdown (after entering open gate or defeating Boss!)
    ld a, [wStageClearTimer]
    or a
    jr z, .normalTick
    ; During boss defeat fireworks, spawn random explosions!
    ld a, [wHasBoss]
    or a
    jr z, .decClr
    ld a, [wStageClearTimer]
    and 7
    jr nz, .decClr
    call NextRandom
    and 31
    add a, 120
    ld c, a             ; screen/world approx
    ld a, [wCameraX]
    add a, 70
    ld e, a
    ld a, [wCameraX + 1]
    adc a, 0
    ld d, a
    ld a, c
    and 31
    add a, 52
    ld b, a
    call SpawnExplosion
    call PlaySfxExplode
.decClr:
    ld hl, wStageClearTimer
    dec [hl]
    jr nz, .renderOnly
    ; Advance to next stage or Victory!
    call FadeOutBGP
    ld a, [wPlayerHP]
    cp MAX_HP
    jr nc, .hpFull
    inc a               ; +1 HP bonus between sectors
    ld [wPlayerHP], a
.hpFull:
    ld a, [wStageIndex]
    inc a
    cp 4
    jr nc, .allClear
    ld [wStageIndex], a
    ld a, STATE_INTRO
    ld [wGameState], a
    ret
.allClear:
    call InitVictoryScreen
    ret

.normalTick:
    call UpdatePlayer
    call UpdateCameraAndStream
    call UpdatePlayerBullets
    call UpdateEntities
    call UpdateEnemyBullets
    call UpdateExplosions
    call BuildHudBuffers

    ; Check Player Death
    ld a, [wPlayerHP]
    or a
    jr nz, .renderOnly
    call PlaySfxExplode
    call FadeOutBGP
    call InitGameOverScreen
    ret

.renderOnly:
    call RenderAllSprites
    ret

; ==============================================================================
; PLAYER PHYSICS, JETPACK THRUSTERS, BLASTER & LEVEL COLLISION
; ==============================================================================

UpdatePlayer:
    ; Decrement timers
    ld a, [wPlayerInvuln]
    or a
    jr z, .noInv
    dec a
    ld [wPlayerInvuln], a
.noInv:
    ld a, [wShootCooldown]
    or a
    jr z, .noCd
    dec a
    ld [wShootCooldown], a
.noCd:

    ; --- 1. Horizontal Acceleration & Friction (4.4 signed fixed point) ---
    ld a, [wJoyHeld]
    bit PADB_RIGHT, a
    jr z, .chkLeft
    xor a
    ld [wPlayerDir], a
    ld a, [wPlayerVX]
    cp 24               ; +1.5 px/frame max speed
    jr z, .doneHorizAccel
    bit 7, a
    jr nz, .incVxFast
    add a, 3
    cp 25
    jr c, .storeVx
    ld a, 24
    jr .storeVx
.incVxFast:
    add a, 4
    jr .storeVx

.chkLeft:
    bit PADB_LEFT, a
    jr z, .applyFriction
    ld a, 1
    ld [wPlayerDir], a
    ld a, [wPlayerVX]
    cp -24 & $FF
    jr z, .doneHorizAccel
    bit 7, a
    jr z, .decVxFast
    sub 3
    cp (-24 & $FF)
    jr nc, .storeVx
    ld a, -24 & $FF
    jr .storeVx
.decVxFast:
    sub 4
    jr .storeVx

.applyFriction:
    ld a, [wPlayerVX]
    or a
    jr z, .doneHorizAccel
    bit 7, a
    jr nz, .fricNeg
    sub 3
    jr nc, .storeVx
    xor a
    jr .storeVx
.fricNeg:
    add a, 3
    jr c, .zeroVx
    jr .storeVx
.zeroVx:
    xor a
.storeVx:
    ld [wPlayerVX], a
.doneHorizAccel:

    ; Integrate PlayerVX into 16-bit PlayerX + 8-bit SubX
    ld a, [wPlayerVX]
    or a
    jr z, .doneMoveX
    ; Sign-extend 4.4 VX: integer delta = arithmetic shift right 4, frac = (VX & $0F) << 4
    ld c, a
    and $0F
    swap a              ; low nibble -> upper 4 bits of subpixel
    ld b, a
    ld a, [wPlayerSubX]
    add a, b
    ld [wPlayerSubX], a
    ld e, 0
    jr nc, .noSubCarryX
    inc e
.noSubCarryX:
    ; Arithmetic shift right 4 on C
    ld a, c
    sra a
    sra a
    sra a
    sra a
    add a, e            ; signed pixel delta (-2..+2)
    or a
    jr z, .doneMoveX
    call MovePlayerX
.doneMoveX:

    ; --- 2. Jump & Carbon-Thruster Jetpack ---
    xor a
    ld [wPlayerJetting], a

    ; Unlock post-drop jetpack lockout as soon as A is released
    ld a, [wJoyHeld]
    bit PADB_A, a
    jr nz, .keepJetLock
    xor a
    ld [wJetWaitRelease], a
.keepJetLock:

    ld a, [wPlayerOnGround]
    or a
    jr z, .inAir

    ; On Ground: recharge Jetpack fuel rapidly!
    xor a
    ld [wAirJumpReady], a
    ld a, [wJetFuel]
    add a, 2
    cp MAX_JET_FUEL
    jr c, .setFuel
    ld a, MAX_JET_FUEL
.setFuel:
    ld [wJetFuel], a
    ld a, 1
    ld [wHudDirty], a

    ; Check Jump press (`A`) — or `DOWN + A` to drop through a one-way catwalk!
    ld a, [wJoyPressed]
    bit PADB_A, a
    jp z, .applyGravity
    ld a, [wJoyHeld]
    bit PADB_DOWN, a
    jr z, .normalJump
    ; Check if standing purely on one-way catwalk ($B0..$B7, neither foot on solid $A0..$AF)
    call CheckStandingOnCatwalk
    jr z, .normalJump
    ; Advance +5 px so feet (wPlayerY + 15) clear the top 4 px (0..3) catwalk surface immediately,
    ; seed downward VY, and wait for A release before igniting the jetpack!
    ld a, [wPlayerY]
    add a, 5
    ld [wPlayerY], a
    xor a
    ld [wPlayerOnGround], a
    ld [wPlayerSubY], a
    ld [wJumpHoldTimer], a
    ld [wAirJumpReady], a
    ld a, 16
    ld [wPlayerVY], a
    ld a, 1
    ld [wJetWaitRelease], a
    jp .afterMoveY

.normalJump:
    xor a
    ld [wJetWaitRelease], a
    ld a, -42 & $FF     ; Crisp -2.625 px/frame initial jump impulse
    ld [wPlayerVY], a
    xor a
    ld [wPlayerOnGround], a
    ld a, 10
    ld [wJumpHoldTimer], a
    call PlaySfxJump
    jr .integrateY

.inAir:
    ; Variable jump height while `A` held during initial ascent
    ld a, [wJumpHoldTimer]
    or a
    jr z, .chkJetReady
    ld b, a
    ld a, [wJoyHeld]
    bit PADB_A, a
    jr z, .endJumpHold
    ld a, b
    dec a
    ld [wJumpHoldTimer], a
    jr .applyGravity
.endJumpHold:
    xor a
    ld [wJumpHoldTimer], a
    ld a, 1
    ld [wAirJumpReady], a
    jr .applyGravity

.chkJetReady:
    ; Wait until A has been released after a Down+A catwalk drop before allowing Jetpack thrust!
    ld a, [wJetWaitRelease]
    or a
    jr nz, .applyGravity
    ; Once initial jump hold ends (or player walked off ledge), holding/pressing `A` fires Jetpack!
    ld a, [wJoyHeld]
    bit PADB_A, a
    jr z, .armJet
    ld a, [wJetFuel]
    or a
    jr z, .applyGravity
    ; Fire Carbon-Thruster Jetpack!
    dec a
    ld [wJetFuel], a
    ld a, 1
    ld [wPlayerJetting], a
    ld [wHudDirty], a
    call PlaySfxJetpack
    ; Thrust upward: subtract 6 from VY, clamped at -22 (-1.375 px/frame controlled hover/climb)
    ld a, [wPlayerVY]
    bit 7, a
    jr nz, .jetAlreadyNeg
    sub 7
    jr .storeJetVy
.jetAlreadyNeg:
    sub 5
    cp (-22 & $FF)
    jr nc, .storeJetVy
    ld a, -22 & $FF
.storeJetVy:
    ld [wPlayerVY], a
    jr .integrateY

.armJet:
    ld a, 1
    ld [wAirJumpReady], a

.applyGravity:
    ld a, [wPlayerVY]
    bit 7, a
    jr nz, .gravNeg
    add a, 3
    cp 40               ; Terminal fall speed +2.5 px/frame
    jr c, .storeVy
    ld a, 40
    jr .storeVy
.gravNeg:
    add a, 3
.storeVy:
    ld [wPlayerVY], a

.integrateY:
    ld a, [wPlayerVY]
    ld c, a
    and $0F
    swap a
    ld b, a
    ld a, [wPlayerSubY]
    add a, b
    ld [wPlayerSubY], a
    ld e, 0
    jr nc, .noSubCyY
    inc e
.noSubCyY:
    ld a, c
    sra a
    sra a
    sra a
    sra a
    add a, e
    call MovePlayerY
.afterMoveY:

    ; --- 3. Phase-Pulse Blaster (`B` Button) ---
    ld a, [wJoyPressed]
    bit PADB_B, a
    jr z, .chkHazards
    ld a, [wShootCooldown]
    or a
    jr nz, .chkHazards
    call FirePlayerBullet

.chkHazards:
    ; --- 4. Check Spike / Molten Slag Hazard & Unlocked Exit Gate at Player Center ---
    ld a, [wPlayerX]
    add a, 8
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    ld a, [wPlayerY]
    add a, 12
    ld c, a
    call GetWorldTileAt ; A = tile ID at player lower body
    cp $B8
    jr c, .chkGate
    cp $C0
    jr nc, .chkGate
    ; Hit plasma spikes or molten slag!
    call DamagePlayer
    ; Bounce upward out of hazard
    ld a, -32 & $FF
    ld [wPlayerVY], a
    ret

.chkGate:
    ld a, [wGateUnlocked]
    or a
    ret z
    ; Check if tile at player center is $8C..$8F (Unlocked Quantum Exit Portal!)
    ld a, [wPlayerX]
    add a, 8
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    ld a, [wPlayerY]
    add a, 8
    ld c, a
    call GetWorldTileAt
    cp $8C
    ret c
    cp $90
    ret nc
    ; Entered Unlocked Portal! Award 500 BCD bonus & advance sector!
    ld bc, $0500
    call AddScoreBCD
    call PlaySfxUnlock
    ld a, 35
    ld [wStageClearTimer], a
    ld a, 8
    ld [wFlashTimer], a
    ret

; Move player horizontally by signed A pixels (-3..+3) with hitbox [X+3 .. X+12, Y+2 .. Y+15]
MovePlayerX:
    bit 7, a
    jr nz, .moveLeft
    ; Moving Right (+A)
    ld b, a
    ld a, [wPlayerX]
    add a, b
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    ; Clamp right world boundary (496)
    ld a, d
    cp 1
    jr c, .chkRightWall
    jr nz, .clampRight
    ld a, e
    cp 240              ; 256 + 240 = 496
    jr c, .chkRightWall
.clampRight:
    ld de, 496
    xor a
    ld [wPlayerVX], a
    jr .commitX

.chkRightWall:
    ; Test right edge (DE + 12) at Y+3 and Y+14
    push de
    ld hl, 12
    add hl, de
    ld d, h
    ld e, l
    ld a, [wPlayerY]
    add a, 3
    ld c, a
    push de
    call IsSolidWallAt
    pop de
    jr nz, .hitRight
    ld a, [wPlayerY]
    add a, 14
    ld c, a
    call IsSolidWallAt
    jr nz, .hitRight
    pop de
    jr .commitX
.hitRight:
    pop de
    xor a
    ld [wPlayerVX], a
    ret

.moveLeft:
    ; A is negative
    ld b, a
    ld a, [wPlayerX]
    add a, b
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, $FF
    ld d, a
    bit 7, d
    jr z, .chkLeftWall
    ld de, 0
    xor a
    ld [wPlayerVX], a
    jr .commitX

.chkLeftWall:
    ; Test left edge (DE + 3) at Y+3 and Y+14
    push de
    inc de
    inc de
    inc de
    ld a, [wPlayerY]
    add a, 3
    ld c, a
    push de
    call IsSolidWallAt
    pop de
    jr nz, .hitLeft
    ld a, [wPlayerY]
    add a, 14
    ld c, a
    call IsSolidWallAt
    jr nz, .hitLeft
    pop de
    jr .commitX
.hitLeft:
    pop de
    xor a
    ld [wPlayerVX], a
    ret

.commitX:
    ld a, e
    ld [wPlayerX], a
    ld a, d
    ld [wPlayerX + 1], a
    ret

; Move player vertically by signed A pixels
MovePlayerY:
    or a
    jr nz, .nonZeroY
    ; Even if delta == 0, if VY >= 0 verify ground beneath feet so walking off ledge falls!
    ld a, [wPlayerVY]
    bit 7, a
    ret nz
    ld a, [wPlayerY]
    add a, 16
    ld c, a
    call CheckFloorAtC
    jr nz, .stillGrounded
    xor a
    ld [wPlayerOnGround], a
    ret
.stillGrounded:
    ld a, 1
    ld [wPlayerOnGround], a
    ret

.nonZeroY:
    bit 7, a
    jr nz, .moveUp
    ; Moving Down (+A)
    ld b, a
    ld a, [wPlayerY]
    ld h, a             ; H = old PlayerY
    add a, b
    cp 112              ; Max Y before bottom bedrock
    jr c, .chkDown
    ld a, 112
.chkDown:
    ld l, a             ; L = candidate PlayerY
    ; Check feet at L + 15 across X+4 and X+11
    add a, 15
    ld c, a
    push hl
    call CheckFloorAtC  ; checks solid ($A0..$AF) OR catwalk ($B0..$B7 if crossed top!)
    pop hl
    jr z, .noFloorHit
    ; Snap feet flush to top of tile row: newY = ((L + 15) & $F8) - 16
    ld a, l
    add a, 15
    and $F8
    sub 16
    ld [wPlayerY], a
    xor a
    ld [wPlayerVY], a
    ld [wPlayerSubY], a
    ld a, 1
    ld [wPlayerOnGround], a
    ret
.noFloorHit:
    ld a, l
    ld [wPlayerY], a
    xor a
    ld [wPlayerOnGround], a
    ret

.moveUp:
    ld hl, wPlayerY
    add a, [hl]
    cp 34
    jr nc, .chkCeil
    ld a, 34
.chkCeil:
    ld l, a
    add a, 2
    ld c, a
    push hl
    call CheckCeilingAtC
    pop hl
    jr z, .noCeilHit
    xor a
    ld [wPlayerVY], a
    ld [wJumpHoldTimer], a
    ret
.noCeilHit:
    ld a, l
    ld [wPlayerY], a
    xor a
    ld [wPlayerOnGround], a
    ret

; Check solid OR catwalk top at Y = C for X+4 and X+11. Returns NZ if floor hit.
CheckFloorAtC:
    ; For catwalk ($B0..$B7), only collide if (C & 7) <= 3 (entering top half of grate)
    ld a, [wPlayerX]
    add a, 4
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    push bc
    call IsFloorTileAt
    pop bc
    ret nz

    ld a, [wPlayerX]
    add a, 11
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    jp IsFloorTileAt

IsFloorTileAt:
    ld a, c
    and 7
    ld b, a             ; offset within 8px tile
    push bc
    call GetWorldTileAt
    pop bc
    cp $A0
    jr c, .notFloor
    cp $B0
    jr c, .yesFloor     ; $A0..$AF solid block!
    cp $B8
    jr nc, .notFloor
    ; $B0..$B7 one-way catwalk: solid only near top surface (offset 0..3)
    ld a, b
    cp 4
    jr c, .yesFloor
.notFloor:
    xor a
    ret
.yesFloor:
    ld a, 1
    or a
    ret

CheckStandingOnCatwalk:
    ld a, [wPlayerY]
    add a, 16
    ld c, a
    ; Test left foot (X + 4): reject if solid ($A0..$AF), note if catwalk ($B0..$B7)
    ld a, [wPlayerX]
    add a, 4
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    push bc
    call GetWorldTileAt
    pop bc
    ld l, 0
    cp $A0
    jr c, .chkRightFoot
    cp $B0
    jr c, .no           ; Left foot rests on solid block -> cannot drop through
    cp $B8
    jr nc, .chkRightFoot
    ld l, 1
.chkRightFoot:
    ; Test right foot (X + 11): reject if solid ($A0..$AF), note if catwalk ($B0..$B7)
    ld a, [wPlayerX]
    add a, 11
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    push hl
    call GetWorldTileAt
    pop hl
    cp $A0
    jr c, .doneFeet
    cp $B0
    jr c, .no           ; Right foot rests on solid block -> cannot drop through
    cp $B8
    jr nc, .doneFeet
    ld l, 1
.doneFeet:
    ld a, l
    or a
    ret
.no:
    xor a
    ret

CheckCeilingAtC:
    ld a, [wPlayerX]
    add a, 4
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    push bc
    call IsSolidWallAt
    pop bc
    ret nz
    ld a, [wPlayerX]
    add a, 11
    ld e, a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld d, a
    jp IsSolidWallAt

; Input: DE = World X (0..511), C = World Y (32..127). Returns NZ if solid ($A0..$AF).
IsSolidWallAt:
    call GetWorldTileAt
    cp $A0
    jr c, .no
    cp $B0
    jr nc, .no
    ld a, 1
    or a
    ret
.no:
    xor a
    ret

; Input: DE = World X (0..511), C = World Y (32..127). Output: A = BG tile ID from wLevelMap.
GetWorldTileAt:
    ; Clamp Y into 32..127 -> row = (C - 32) >> 3 (0..11)
    ld a, c
    sub 32
    jr nc, .yOk
    xor a
.yOk:
    srl a
    srl a
    srl a
    cp 12
    jr c, .rowOk
    ld a, 11
.rowOk:
    ld b, a             ; B = row (0..11)

    ; col = DE >> 3 (0..63)
    srl d
    rr e
    srl d
    rr e
    srl d
    rr e
    ld a, e
    and 63              ; A = col (0..63)

    ; offset = col * 12 + row
    ld l, a
    ld h, 0
    add hl, hl          ; *2
    add hl, hl          ; *4
    ld d, h
    ld e, l
    add hl, hl          ; *8
    add hl, de          ; *12
    ld e, b
    ld d, 0
    add hl, de
    ld de, wLevelMap
    add hl, de
    ld a, [hl]
    ret

DamagePlayer:
    ld a, [wPlayerInvuln]
    or a
    ret nz
    ld a, [wStageClearTimer]
    or a
    ret nz
    ld a, [wPlayerHP]
    or a
    ret z
    dec a
    ld [wPlayerHP], a
    ld a, 60            ; 1 second invulnerability frames
    ld [wPlayerInvuln], a
    ld a, 8
    ld [wShakeTimer], a
    ld a, 4
    ld [wFlashTimer], a
    ld a, 1
    ld [wHudDirty], a
    jp PlaySfxHit

; ==============================================================================
; HORIZONTAL CAMERA & SEAMLESS COLUMN STREAMING
; ==============================================================================

UpdateCameraAndStream:
    ; Target CameraX = clamp(PlayerX - 72, 0, 352)
    ld a, [wPlayerX]
    sub 72
    ld e, a
    ld a, [wPlayerX + 1]
    sbc a, 0
    ld d, a
    bit 7, d
    jr z, .chkMaxCam
    ld de, 0
    jr .gotTargetCam
.chkMaxCam:
    ; 352 = $0160
    ld a, d
    cp 1
    jr c, .gotTargetCam
    jr nz, .clampMaxCam
    ld a, e
    cp $60
    jr c, .gotTargetCam
.clampMaxCam:
    ld de, 352
.gotTargetCam:
    ld a, e
    ld [wCameraX], a
    ld [wPlayfieldSCX], a
    ld a, d
    ld [wCameraX + 1], a

    ; Parallax upper ceiling scrolls at CameraX >> 2
    srl d
    rr e
    srl d
    rr e
    ld a, e
    ld [wParallaxSCX], a

    ; Check if (CameraX >> 3) moved left or right relative to wStreamBaseCol
    ld a, [wCameraX + 1]
    ld d, a
    ld a, [wCameraX]
    ld e, a
    srl d
    rr e
    srl d
    rr e
    srl d
    rr e                ; E = current base column (0..44)
    ld a, [wStreamBaseCol]
    cp e
    ret z
    jr c, .scrolledRight

    ; Scrolled Left: stream column E (left edge)
    ld a, e
    ld [wStreamBaseCol], a
    jr QueueVramColumn

.scrolledRight:
    ; Scrolled Right: stream column (E + 21), clamped <= 63
    ld a, e
    ld [wStreamBaseCol], a
    add a, 21
    cp 64
    ret nc

; A = world column (0..63) to copy into wVramColBuf for VBlankISR
QueueVramColumn:
    ld [wVramColTarget], a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    ld d, h
    ld e, l
    add hl, hl
    add hl, de          ; *12
    ld de, wLevelMap
    add hl, de
    ld de, wVramColBuf
    ld b, 12
.cp:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .cp
    ld a, 1
    ld [wVramColPending], a
    ret

; ==============================================================================
; PLAYER PROJECTILES, ENEMIES, BOSS AI & COLLISIONS
; ==============================================================================

FirePlayerBullet:
    ld hl, wPBullets
    ld b, MAX_PBULLETS
.find:
    ld a, [hl]
    or a
    jr z, .spawn
    ld de, 5
    add hl, de
    dec b
    jr nz, .find
    ret

.spawn:
    ld a, 10
    ld [wShootCooldown], a
    ld [hl], 1          ; active = 1
    inc hl
    ; Spawn X = PlayerX + (dir==0 ? 14 : -4)
    ld a, [wPlayerDir]
    or a
    jr nz, .leftShot
    ld a, [wPlayerX]
    add a, 14
    ld [hl+], a
    ld a, [wPlayerX + 1]
    adc a, 0
    ld [hl+], a
    jr .setShotY
.leftShot:
    ld a, [wPlayerX]
    sub 4
    ld [hl+], a
    ld a, [wPlayerX + 1]
    sbc a, 0
    ld [hl+], a
.setShotY:
    ld a, [wPlayerY]
    add a, 6
    ld [hl+], a
    ld a, [wPlayerDir]
    ld [hl], a
    jp PlaySfxShoot

UpdatePlayerBullets:
    ld hl, wPBullets
    ld b, MAX_PBULLETS
.loop:
    push bc
    ld a, [hl]
    or a
    jr z, .nextSlot

    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]          ; DE = bullet world X
    inc hl
    ld c, [hl]          ; C = bullet Y
    inc hl
    ld a, [hl]          ; A = dir (0=right, 1=left)
    or a
    jr nz, .mvL
    inc de
    inc de
    inc de
    inc de              ; +4 px/frame
    jr .chkBounds
.mvL:
    dec de
    dec de
    dec de
    dec de              ; -4 px/frame

.chkBounds:
    pop hl
    ; Check off-world or off-camera (> 168px from CameraX)
    bit 7, d
    jr nz, .killBullet
    ld a, d
    cp 2
    jr nc, .killBullet
    ; Subtract CameraX
    ld a, [wCameraX]
    ld b, a
    ld a, e
    sub b
    ld b, a
    ld a, [wCameraX + 1]
    ld c, a
    ld a, d
    sbc a, c
    jr nz, .killBullet
    ld a, b
    cp 164
    jr nc, .killBullet

    ; Write back updated X
    push hl
    inc hl
    ld [hl], e
    inc hl
    ld [hl], d
    inc hl
    ld c, [hl]          ; C = Y
    pop hl

    ; Solid wall check at (DE+4, C+4)
    push hl
    inc de
    inc de
    inc de
    inc de
    ld a, c
    add a, 4
    ld c, a
    call IsSolidWallAt
    pop hl
    jr nz, .killBullet
    jr .nextSlot

.killBullet:
    ld [hl], 0

.nextSlot:
    ld de, 5
    add hl, de
    pop bc
    dec b
    jr nz, .loop
    ret

; Spawn Enemy Energy Orb at world DE, Y=C, signed velocity B=VX, A=VY
SpawnEnemyBullet:
    push hl
    ld l, a             ; save VY in L temporarily? Wait: use stack!
    pop hl
    ld [wTmpVY], a
    ld a, b
    ld [wTmpVX], a
    ld hl, wEBullets
    ld b, MAX_EBULLETS
.find:
    ld a, [hl]
    or a
    jr z, .found
    push de
    ld de, 6
    add hl, de
    pop de
    dec b
    jr nz, .find
    ret
.found:
    ld [hl], 1
    inc hl
    ld [hl], e
    inc hl
    ld [hl], d
    inc hl
    ld [hl], c
    inc hl
    ld a, [wTmpVX]
    ld [hl+], a
    ld a, [wTmpVY]
    ld [hl], a
    ret

SECTION "ScratchVars", WRAM0
wTmpVX: db
wTmpVY: db
wEntX:  dw
wEntY:  db
wEntBox:db

SECTION "EntitiesCode", ROM0

UpdateEnemyBullets:
    ld hl, wEBullets
    ld b, MAX_EBULLETS
.loop:
    push bc
    ld a, [hl]
    or a
    jp z, .next

    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld c, [hl]          ; Y
    inc hl
    ld a, [hl+]         ; signed VX
    ld b, a
    ld a, [hl]          ; signed VY (read before using H as sext scratch)
    add a, c
    ld c, a
    ; DE += sext(B): compute sext(B) in H BEFORE `add a, b` so Carry is preserved for `adc a, h`!
    ld a, b
    rlca
    sbc a, a            ; $00 or $FF
    ld h, a
    ld a, e
    add a, b
    ld e, a
    ld a, d
    adc a, h
    ld d, a
    pop hl

    ; Bounds check Y in 32..126 and on-screen X
    ld a, c
    cp 32
    jr c, .kill
    cp 126
    jr nc, .kill
    ld a, [wCameraX]
    ld b, a
    ld a, e
    sub b
    ld b, a
    ld a, [wCameraX + 1]
    push hl
    ld l, a
    ld a, d
    sbc a, l
    pop hl
    jr nz, .kill
    ld a, b
    cp 164
    jr nc, .kill

    ; Save updated X, Y
    push hl
    inc hl
    ld [hl], e
    inc hl
    ld [hl], d
    inc hl
    ld [hl], c
    pop hl

    ; Player collision (8x8 orb vs 16x16 player)
    push hl
    ld a, e
    ld [wEntX], a
    ld a, d
    ld [wEntX + 1], a
    ld a, c
    ld [wEntY], a
    ld a, 8
    ld [wEntBox], a
    call CheckEntityTouchesPlayer
    pop hl
    jr z, .next
    ld [hl], 0
    call DamagePlayer
    jr .next

.kill:
    ld [hl], 0
.next:
    ld de, 6
    add hl, de
    pop bc
    dec b
    jp nz, .loop
    ret

UpdateEntities:
    ld hl, wEntities
    ld b, MAX_ENTITIES
.loop:
    push bc
    ld a, [hl]
    or a
    jp z, .nextEnt

    push hl
    call UpdateSingleEntity
    pop hl

.nextEnt:
    ld de, 8
    add hl, de
    pop bc
    dec b
    jp nz, .loop
    ret

; HL = pointer to 8-byte entity slot
UpdateSingleEntity:
    ; Increment timer (+6) and decrement flash (+7)
    push hl
    ld de, 6
    add hl, de
    inc [hl]
    inc hl
    ld a, [hl]
    or a
    jr z, .noFlDec
    dec [hl]
.noFlDec:
    pop hl

    ld a, [hl]          ; type
    cp ENT_CORE
    jp z, .doCore
    cp ENT_HEART
    jp z, .doHeart
    cp ENT_DRONE
    jp z, .doDrone
    cp ENT_MITE
    jp z, .doMite
    cp ENT_HOPPER
    jp z, .doHopper
    cp ENT_TURRET
    jp z, .doTurret
    cp ENT_BOSS
    jp z, .doBoss
    ret

; --- PICKUP 1: Carbon-6 Diamond Core ---
.doCore:
    call LoadEntPos8
    call CheckEntityTouchesPlayer
    ret z
    ; Collected Carbon-6 Core!
    ld [hl], 0
    ld bc, $0100        ; +100 BCD points
    call AddScoreBCD
    ld a, 1
    ld [wHudDirty], a
    ld a, [wCoresCollected]
    inc a
    ld [wCoresCollected], a
    ld b, a
    ld a, [wCoresRequired]
    cp b
    jp nz, PlaySfxCore
    ; All cores collected -> Unlock Quantum Exit Gate (if stage has gate)!
    ld a, [wGateCol]
    cp 255
    jp z, PlaySfxUnlock
    jp UnlockStageGate

; --- PICKUP 2: Nano-Repair Heart (+1 HP & Full Jet Fuel!) ---
.doHeart:
    call LoadEntPos8
    call CheckEntityTouchesPlayer
    ret z
    ld [hl], 0
    ld a, [wPlayerHP]
    cp MAX_HP
    jr nc, .refillJet
    inc a
    ld [wPlayerHP], a
.refillJet:
    ld a, MAX_JET_FUEL
    ld [wJetFuel], a
    ld a, 1
    ld [wHudDirty], a
    ld bc, $0050
    call AddScoreBCD
    jp PlaySfxCore

; --- ENEMY 1: Silicon Patrol Drone (hovers back & forth horizontally) ---
.doDrone:
    ; Move 1px every 2nd frame, reverse on wall or after 64 ticks
    push hl
    ld de, 6
    add hl, de
    ld a, [hl]          ; timer
    pop hl
    and 1
    jr nz, .droneCollisions

    push hl
    ld de, 5
    add hl, de
    ld a, [hl]          ; dir (0=right, 1=left)
    inc hl
    ld b, [hl]          ; timer
    pop hl
    ld c, a
    ld a, b
    and 63
    jr nz, .droneStep
    ; Flip patrol direction every 64 moves
    ld a, c
    xor 1
    push hl
    ld de, 5
    add hl, de
    ld [hl], a
    pop hl
    ld c, a
.droneStep:
    ld a, c
    call StepEntityHoriz16
.droneCollisions:
    call LoadEntPos16
    jp HandleStandardEnemyCombat

; --- ENEMY 2: Magma Mite Crawler (patrols platform, turns at walls AND ledge drops!) ---
.doMite:
    push hl
    ld de, 6
    add hl, de
    ld a, [hl]
    pop hl
    and 1
    jr nz, .miteCombat

    push hl
    ld de, 5
    add hl, de
    ld a, [hl]          ; dir
    pop hl
    call StepEntityHorizWithLedgeCheck
.miteCombat:
    call LoadEntPos16
    jp HandleStandardEnemyCombat

; --- ENEMY 3: Spring Hopper-Bot (coils, leaps up & down) ---
.doHopper:
    push hl
    ld de, 6
    add hl, de
    ld a, [hl]          ; timer 0..63
    pop hl
    and 63
    cp 20
    jr nc, .hopDown
    ; Rising phase (ticks 0..19)
    and 1
    jr nz, .hopCombat
    push hl
    inc hl
    inc hl
    inc hl
    ld a, [hl]
    cp 40
    jr c, .hopPop
    dec [hl]
    dec [hl]
.hopPop:
    pop hl
    jr .hopCombat
.hopDown:
    cp 40
    jr nc, .hopCombat
    and 1
    jr nz, .hopCombat
    push hl
    inc hl
    inc hl
    inc hl
    ld a, [hl]
    add a, 2
    ld [hl], a
    ; Clamp at solid floor below
    add a, 15
    ld c, a
    pop hl
    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc de
    inc de
    inc de
    inc de
    call IsFloorTileAt
    pop hl
    jr z, .hopCombat
    push hl
    inc hl
    inc hl
    inc hl
    ld a, [hl]
    add a, 15
    and $F8
    sub 16
    ld [hl], a
    pop hl
.hopCombat:
    call LoadEntPos16
    jp HandleStandardEnemyCombat

; --- ENEMY 4: Ion-Turret (stationary armored cannon firing orbs toward player) ---
.doTurret:
    push hl
    ld de, 6
    add hl, de
    ld a, [hl]
    pop hl
    and 127
    cp 96
    jr nz, .turretCombat
    ; Fire energy orb left (-2, 0) if on-screen!
    call LoadEntPos16
    ld a, [wEntX]
    ld e, a
    ld a, [wEntX + 1]
    ld d, a
    ; Only fire if within 160px of camera
    ld a, [wCameraX]
    ld b, a
    ld a, e
    sub b
    ld b, a
    ld a, [wCameraX + 1]
    ld c, a
    ld a, d
    sbc a, c
    jr nz, .turretCombat
    ld a, b
    cp 160
    jr nc, .turretCombat

    push hl
    ld a, [wEntY]
    add a, 4
    ld c, a
    ld b, -2 & $FF
    xor a
    call SpawnEnemyBullet
    pop hl

.turretCombat:
    call LoadEntPos16
    jp HandleStandardEnemyCombat

; --- STAGE 4 BOSS: 24x24 ENTROPY REACTOR CORE ---
.doBoss:
    ; Sinusoidal vertical hover + horizontal arena sweep (X = 272 .. 456)
    push hl
    ld de, 5
    add hl, de
    ld c, [hl]          ; dir (0=right, 1=left)
    inc hl
    ld b, [hl]          ; timer
    pop hl

    ; Horizontal sweep (faster when HP <= 8!)
    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]          ; DE = Boss X
    inc hl
    inc hl
    ld a, [hl]          ; Boss HP
    pop hl
    cp 9
    ld a, 1
    jr nc, .bossSpdSet
    ld a, 2             ; Enraged Phase 2 speed!
.bossSpdSet:
    bit 0, c
    jr nz, .bossLeft
    ; Move Right up to X = 456 ($01C8)
    add a, e
    ld e, a
    ld a, d
    adc a, 0
    ld d, a
    cp 1
    jr c, .bossSaveX
    ld a, e
    cp $C8
    jr c, .bossSaveX
    ld c, 1
    jr .bossSaveDir
.bossLeft:
    ; Move Left down to X = 272 ($0110)
    ld b, a
    ld a, e
    sub b
    ld e, a
    ld a, d
    sbc a, 0
    ld d, a
    cp 1
    jr nz, .flipBossR
    ld a, e
    cp $10
    jr nc, .bossSaveX
.flipBossR:
    ld c, 0
.bossSaveDir:
    push hl
    push de
    ld de, 5
    add hl, de
    ld [hl], c
    pop de
    pop hl
.bossSaveX:
    push hl
    inc hl
    ld [hl], e
    inc hl
    ld [hl], d
    inc hl
    ; Vertical oscillation (Y = 56..86)
    ld a, [wFrameTick]
    srl a
    srl a
    and 15
    push hl
    ld hl, BossWaveY
    ld c, a
    ld b, 0
    add hl, bc
    ld a, [hl]
    pop hl
    ld [hl], a          ; Boss Y
    pop hl

    ; Periodic twin energy-orb barrage every 64 frames when player is in arena!
    ld a, [wPlayerX + 1]
    or a
    jr nz, .inBossRoom
    ld a, [wPlayerX]
    cp 180
    jr c, .bossCombat
.inBossRoom:
    ld a, [wFrameTick]
    and 63
    cp 32
    jr nz, .bossCombat
    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld a, [hl]
    add a, 8
    ld c, a
    push de
    push bc
    ld b, -2 & $FF
    xor a
    call SpawnEnemyBullet
    pop bc
    pop de
    push de
    push bc
    ld b, 2
    xor a
    call SpawnEnemyBullet
    pop bc
    pop de
    ld b, -1 & $FF
    ld a, 1
    call SpawnEnemyBullet
    pop hl

.bossCombat:
    call LoadEntPos24
    ; Check bullet hits against 24x24 Boss
    call CheckPlayerBulletHitsEnt
    jr z, .chkBossTouchPlayer
    ; Boss took a hit!
    push hl
    ld de, 7
    add hl, de
    ld [hl], 8          ; flash OBP1 for 8 frames
    dec hl
    dec hl
    dec hl              ; +4: HP
    dec [hl]
    jr nz, .bossAlive
    ; BOSS DEFEATED!!
    pop hl
    ld [hl], 0
    ld a, 1
    ld [wBossDefeated], a
    ld a, 90            ; 1.5 seconds of fireworks before Victory Screen!
    ld [wStageClearTimer], a
    ld a, 30
    ld [wShakeTimer], a
    ld a, 10
    ld [wFlashTimer], a
    ld bc, $2500        ; +2500 BCD Boss bonus!
    call AddScoreBCD
    jp PlaySfxExplode
.bossAlive:
    pop hl
    ld bc, $0025
    call AddScoreBCD
    call PlaySfxHit
    ret

.chkBossTouchPlayer:
    call CheckEntityTouchesPlayer
    ret z
    jp DamagePlayer

BossWaveY:
    db 56, 58, 62, 67, 72, 77, 81, 84, 86, 84, 81, 77, 72, 67, 62, 58

; Standard 16x16 enemy bullet hit + player contact damage handler
HandleStandardEnemyCombat:
    call CheckPlayerBulletHitsEnt
    jr z, .chkTouch
    push hl
    ld de, 7
    add hl, de
    ld [hl], 6          ; flash OBP1
    dec hl
    dec hl
    dec hl              ; +4: HP
    dec [hl]
    jr nz, .stillUp
    ; Destroyed enemy!
    pop hl
    ld [hl], 0
    ld a, [wEntX]
    ld e, a
    ld a, [wEntX + 1]
    ld d, a
    ld a, [wEntY]
    ld b, a
    call SpawnExplosion
    ld bc, $0150        ; +150 BCD points!
    call AddScoreBCD
    jp PlaySfxExplode
.stillUp:
    pop hl
    jp PlaySfxCore

.chkTouch:
    call CheckEntityTouchesPlayer
    ret z
    jp DamagePlayer

; Move 16x16 entity horizontally 1px in direction A (0=right, 1=left), reversing on wall
StepEntityHoriz16:
    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld c, [hl]          ; Y
    pop hl
    or a
    jr nz, .left
    inc de
    push hl
    push de
    ld hl, 15
    add hl, de
    ld d, h
    ld e, l
    ld a, c
    add a, 8
    ld c, a
    call IsSolidWallAt
    pop de
    pop hl
    jr nz, .flip
    jr .save
.left:
    dec de
    push hl
    push de
    ld a, c
    add a, 8
    ld c, a
    call IsSolidWallAt
    pop de
    pop hl
    jr nz, .flip
.save:
    push hl
    inc hl
    ld [hl], e
    inc hl
    ld [hl], d
    pop hl
    ret
.flip:
    push hl
    ld de, 5
    add hl, de
    ld a, [hl]
    xor 1
    ld [hl], a
    pop hl
    ret

StepEntityHorizWithLedgeCheck:
    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld c, [hl]
    pop hl
    or a
    jr nz, .left
    ; Check wall at (DE+16, C+8) AND floor at (DE+16, C+17)
    push hl
    push de
    ld hl, 16
    add hl, de
    ld d, h
    ld e, l
    push de
    push bc
    ld a, c
    add a, 8
    ld c, a
    call IsSolidWallAt
    pop bc
    pop de
    jr nz, .turnPop
    ld a, c
    add a, 17
    ld c, a
    call IsFloorTileAt
    jr z, .turnPop
    pop de
    pop hl
    inc de
    jr .commit
.left:
    push hl
    push de
    dec de
    push de
    push bc
    ld a, c
    add a, 8
    ld c, a
    call IsSolidWallAt
    pop bc
    pop de
    jr nz, .turnPop
    ld a, c
    add a, 17
    ld c, a
    call IsFloorTileAt
    jr z, .turnPop
    pop de
    pop hl
    dec de
.commit:
    push hl
    inc hl
    ld [hl], e
    inc hl
    ld [hl], d
    pop hl
    ret
.turnPop:
    pop de
    pop hl
    push hl
    ld de, 5
    add hl, de
    ld a, [hl]
    xor 1
    ld [hl], a
    pop hl
    ret

LoadEntPos8:
    ld a, 8
    jr LoadEntPosCommon
LoadEntPos16:
    ld a, 15
    jr LoadEntPosCommon
LoadEntPos24:
    ld a, 23
LoadEntPosCommon:
    ld [wEntBox], a
    push hl
    inc hl
    ld a, [hl+]
    ld [wEntX], a
    ld a, [hl+]
    ld [wEntX + 1], a
    ld a, [hl]
    ld [wEntY], a
    pop hl
    ret

; Returns NZ if Entity [wEntX, wEntY, size wEntBox] overlaps Player [PlayerX+2..+13, PlayerY+2..+14]
CheckEntityTouchesPlayer:
    ; Y overlap: (PlayerY + 14 >= EntY) && (EntY + Box >= PlayerY + 2)
    ld a, [wPlayerY]
    add a, 14
    ld b, a
    ld a, [wEntY]
    cp b
    jr nc, .no          ; EntY >= PlayerY+14 -> no
    ld b, a
    ld a, [wEntBox]
    add a, b
    ld b, a             ; B = EntY + Box
    ld a, [wPlayerY]
    add a, 2
    cp b
    jr nc, .no

    ; 16-bit X overlap: |(EntX + Box/2) - (PlayerX + 8)| < (Box/2 + 6)
    ld a, [wEntBox]
    srl a
    ld c, a             ; C = half-box
    ld a, [wEntX]
    add a, c
    ld e, a
    ld a, [wEntX + 1]
    adc a, 0
    ld d, a             ; DE = EntCenterX

    ld a, [wPlayerX]
    add a, 8
    ld b, a
    ld a, [wPlayerX + 1]
    adc a, 0            ; Consume carry from LOW(wPlayerX) + 8 before `sub` clobbers Carry!
    push hl
    ld h, a
    ld a, e
    sub b
    ld e, a
    ld a, d
    sbc a, h
    ld d, a             ; DE = signed (EntCenterX - PlayerCenterX)
    pop hl
    bit 7, d
    jr z, .posDx
    ; Negate DE
    ld a, d
     cp $FF
    jr nz, .no
    ld a, e
    cpl
    inc a
    ld e, a
    jr .cmpDx
.posDx:
    ld a, d
    or a
    jr nz, .no
.cmpDx:
    ld a, c
    add a, 6
    cp e
    jr c, .no
    ld a, 1
    or a
    ret
.no:
    xor a
    ret

; Checks all active player bullets against [wEntX, wEntY, wEntBox]. Consumes bullet & returns NZ on hit.
CheckPlayerBulletHitsEnt:
    push hl
    ld hl, wPBullets
    ld b, MAX_PBULLETS
.lp:
    ld a, [hl]
    or a
    jr z, .nxt
    push hl
    push bc
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld c, [hl]          ; C = bullet Y

    ; Y check: bullet center (C + 4) inside [wEntY - 2 .. wEntY + wEntBox + 2]
    ld a, c
    add a, 4
    ld c, a
    ld a, [wEntY]
    sub 2
    cp c
    jr nc, .miss
    ld a, [wEntY]
    ld b, a
    ld a, [wEntBox]
    add a, b
    add a, 2
    cp c
    jr c, .miss

    ; X check: (DE + 4) - wEntX in [0 .. wEntBox + 4]
    ld a, e
    add a, 4
    ld e, a
    ld a, d
    adc a, 0
    ld d, a

    ld a, [wEntX]
    ld b, a
    ld a, e
    sub b
    ld e, a
    ld a, [wEntX + 1]
    ld b, a
    ld a, d
    sbc a, b
    jr nz, .miss
    ld a, [wEntBox]
    add a, 4
    cp e
    jr c, .miss

    ; HIT! Deactivate bullet and return NZ
    pop bc
    pop hl
    ld [hl], 0
    pop hl
    ld a, 1
    or a
    ret

.miss:
    pop bc
    pop hl
.nxt:
    ld de, 5
    add hl, de
    dec b
    jr nz, .lp
    pop hl
    xor a
    ret

UnlockStageGate:
    ld a, 1
    ld [wGateUnlocked], a
    ld a, 6
    ld [wFlashTimer], a

    ; Update 2x2 gate tiles in wLevelMap so future camera scrolls keep it unlocked!
    ld a, [wGateCol]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    ld d, h
    ld e, l
    add hl, hl
    add hl, de          ; col * 12
    ld a, [wGateRow]
    ld e, a
    ld d, 0
    add hl, de
    ld de, wLevelMap
    add hl, de
    ld [hl], $8C
    inc hl
    ld [hl], $8E
    ld de, 11
    add hl, de
    ld [hl], $8D
    inc hl
    ld [hl], $8F

    ; Also schedule immediate VBlank VRAM write if gate is within current 32-col ring window
    ld a, [wGateCol]
    ld b, a
    ld a, [wStreamBaseCol]
    cp b
    jr z, .vis
    jr nc, .doneGate
    add a, 22
    cp b
    jr c, .doneGate
.vis:
    ld a, 1
    ld [wGateVramPending], a
.doneGate:
    jp PlaySfxUnlock

; DE = world X, B = Y
SpawnExplosion:
    push hl
    ld hl, wFxSlots
    ld c, MAX_FX
.find:
    ld a, [hl]
    or a
    jr z, .put
    inc hl
    inc hl
    inc hl
    inc hl
    dec c
    jr nz, .find
    pop hl
    ret
.put:
    ld [hl], 15         ; 15-frame 3-stage burst
    inc hl
    ld [hl], e
    inc hl
    ld [hl], d
    inc hl
    ld [hl], b
    pop hl
    ret

UpdateExplosions:
    ld hl, wFxSlots
    ld b, MAX_FX
.lp:
    ld a, [hl]
    or a
    jr z, .nx
    dec [hl]
.nx:
    inc hl
    inc hl
    inc hl
    inc hl
    dec b
    jr nz, .lp
    ret

; ==============================================================================
; HARDWARE DAA BCD SCORE & 2-ROW WINDOW HUD ($9C00)
; ==============================================================================

; BC = 4-digit BCD points to add (B = hundreds/thousands BCD, C = ones/tens BCD)
AddScoreBCD:
    push hl
    ld hl, wScoreBCD + 2 ; low byte (ones/tens)
    ld a, [hl]
    add a, c
    daa
    ld [hl-], a

    ld a, [hl]          ; mid byte (hundreds/thousands)
    adc a, b
    daa
    ld [hl-], a

    ld a, [hl]          ; high byte (ten-thousands/hundred-thousands)
    adc a, 0
    daa
    ld [hl], a

    ld a, 1
    ld [wHudDirty], a
    pop hl
    ret

BuildHudBuffers:
    ; Row 0 (20 tiles): "HP:" + 5 hearts ($02/$03) + " JET:" + 4 fuel gauge tiles ($04..$08) + "   "
    ld hl, wHudRow0
    ld a, 'H'
    ld [hl+], a
    ld a, 'P'
    ld [hl+], a
    ld a, ':'
    ld [hl+], a

    ld a, [wPlayerHP]
    ld c, a
    ld b, MAX_HP
.hpLoop:
    ld a, c
    or a
    jr z, .emptyHeart
    dec c
    ld a, $02           ; Full heart tile
    jr .putHeart
.emptyHeart:
    ld a, $03           ; Empty heart tile
.putHeart:
    ld [hl+], a
    dec b
    jr nz, .hpLoop

    ld a, ' '
    ld [hl+], a
    ld a, 'J'
    ld [hl+], a
    ld a, 'E'
    ld [hl+], a
    ld a, 'T'
    ld [hl+], a
    ld a, ':'
    ld [hl+], a

    ; wJetFuel is 0..64 -> 4 segments of 16 units each (each tile shows 0..4 sub-bars!)
    ld a, [wJetFuel]
    srl a
    srl a               ; 0..16 total sub-bars
    ld c, a
    ld b, 4
.jetLoop:
    ld a, c
    cp 4
    jr nc, .fullSeg
    add a, $04          ; $04 + (0..3)
    ld [hl+], a
    ld c, 0
    jr .nextSeg
.fullSeg:
    sub 4
    ld c, a
    ld a, $08           ; Full 4/4 segment
    ld [hl+], a
.nextSeg:
    dec b
    jr nz, .jetLoop

    ld a, ' '
    ld [hl+], a
    ld [hl+], a
    ld [hl+], a

    ; Row 1 (20 tiles): [$09] "0/6 S1 SCR:000000  "
    ld hl, wHudRow1
    ld a, $09           ; Mini Carbon Diamond icon
    ld [hl+], a
    ld a, [wCoresCollected]
    add a, '0'
    ld [hl+], a
    ld a, '/'
    ld [hl+], a
    ld a, [wCoresRequired]
    add a, '0'
    ld [hl+], a
    ld a, ' '
    ld [hl+], a
    ld a, 'S'
    ld [hl+], a
    ld a, [wStageIndex]
    add a, '1'
    ld [hl+], a
    ld a, ' '
    ld [hl+], a
    ld a, 'S'
    ld [hl+], a
    ld a, 'C'
    ld [hl+], a
    ld a, 'R'
    ld [hl+], a
    ld a, ':'
    ld [hl+], a

    ; 6 BCD digits from wScoreBCD[0..2]
    ld de, wScoreBCD
    ld b, 3
.bcdLoop:
    ld a, [de]
    inc de
    ld c, a
    swap a
    and $0F
    add a, '0'
    ld [hl+], a
    ld a, c
    and $0F
    add a, '0'
    ld [hl+], a
    dec b
    jr nz, .bcdLoop

    ld a, ' '
    ld [hl+], a
    ld [hl+], a
    ret

; ==============================================================================
; HARDWARE OAM SPRITE RENDERER (8x8, 16x16 with OAMF_XFLIP, and 24x24 Boss!)
; ==============================================================================

RenderAllSprites:
    call ClearShadowOAM

    ; 1. Render Player Unit C-6 (blink every 2nd frame during invulnerability)
    ld a, [wPlayerInvuln]
    and 2
    jr nz, .skipPlayerSpr

    ; Convert Player World X -> Screen X
    ld a, [wPlayerX]
    ld hl, wCameraX
    sub [hl]
    ld b, a             ; B = Screen X
    ld a, [wPlayerY]
    ld c, a             ; C = Screen Y

    ; Choose pose base tile: Jetpack ($1C), Air ($18), Run ($0C/$10/$14), or Idle ($04/$08)
    ld a, [wPlayerJetting]
    or a
    jr z, .notJetPose
    ld d, $1C
    jr .drawHero
.notJetPose:
    ld a, [wPlayerOnGround]
    or a
    jr nz, .groundPose
    ld d, $18
    jr .drawHero
.groundPose:
    ld a, [wPlayerVX]
    or a
    jr z, .idlePose
    ld a, [wFrameTick]
    srl a
    srl a
    and 3
    cp 3
    jr nz, .runIdxOk
    ld a, 1
.runIdxOk:
    add a, a
    add a, a            ; *4
    add a, $0C
    ld d, a
    jr .drawHero
.idlePose:
    ld a, [wFrameTick]
    bit 4, a
    ld d, $04
    jr z, .drawHero
    ld d, $08

.drawHero:
    ld a, [wPlayerDir]  ; 0=Right, 1=Left
    ld e, 0
    or a
    jr z, .heroFaceR
    ld e, OAMF_XFLIP
.heroFaceR:
    push bc
    call PushMetaSprite16
    pop bc

    ; Draw Jetpack Flame sprite under backpack when jetting!
    ld a, [wPlayerJetting]
    or a
    jr z, .skipPlayerSpr
    ld a, [wPlayerDir]
    or a
    jr nz, .flameRightSide
    ld a, b
    jr .flamePosOk
.flameRightSide:
    ld a, b
    add a, 8
.flamePosOk:
    ld b, a
    ld a, c
    add a, 14
    ld c, a
    ld a, [wFrameTick]
    and 2
    srl a
    add a, $20
    ld d, a
    ld e, OAMF_PAL1
    call PushSprite8

.skipPlayerSpr:

    ; 2. Render Player Bullets
    ld hl, wPBullets
    ld b, MAX_PBULLETS
.pbLoop:
    push bc
    ld a, [hl]
    or a
    jr z, .pbNext
    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld c, [hl]
    call WorldXToScreenB
    jr nz, .pbOff
    ld a, [wFrameTick]
    and 2
    srl a
    add a, $22
    ld d, a
    ld e, 0
    call PushSprite8
.pbOff:
    pop hl
.pbNext:
    ld de, 5
    add hl, de
    pop bc
    dec b
    jr nz, .pbLoop

    ; 3. Render Enemy Bullets
    ld hl, wEBullets
    ld b, MAX_EBULLETS
.ebLoop:
    push bc
    ld a, [hl]
    or a
    jr z, .ebNext
    push hl
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld c, [hl]
    call WorldXToScreenB
    jr nz, .ebOff
    ld a, [wFrameTick]
    and 4
    srl a
    srl a
    add a, $2D
    ld d, a
    ld e, OAMF_PAL1
    call PushSprite8
.ebOff:
    pop hl
.ebNext:
    ld de, 6
    add hl, de
    pop bc
    dec b
    jr nz, .ebLoop

    ; 4. Render Particle Explosions
    ld hl, wFxSlots
    ld b, MAX_FX
.fxLoop:
    push bc
    ld a, [hl]
    or a
    jr z, .fxNext
    push hl
    ld b, a             ; timer 1..15
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld c, [hl]
    push bc
    call WorldXToScreenB
    pop de              ; D = timer (preserves Z flag returned by WorldXToScreenB!)
    jr nz, .fxOff
    ld a, d
    ld d, $2A
    cp 10
    jr nc, .fxDraw
    ld d, $2B
    cp 5
    jr nc, .fxDraw
    ld d, $2C
.fxDraw:
    ld e, OAMF_PAL1
    call PushSprite8
.fxOff:
    pop hl
.fxNext:
    inc hl
    inc hl
    inc hl
    inc hl
    pop bc
    dec b
    jr nz, .fxLoop

    ; 5. Render Entities & Boss
    ld hl, wEntities
    ld b, MAX_ENTITIES
.entLoop:
    push bc
    ld a, [hl]
    or a
    jr z, .entNext
    push hl
    call RenderSingleEntity
    pop hl
.entNext:
    ld de, 8
    add hl, de
    pop bc
    dec b
    jr nz, .entLoop
    ret

RenderSingleEntity:
    ld a, [hl+]         ; type
    ld [wTmpVX], a
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld c, [hl]          ; Y
    inc hl
    inc hl              ; skip HP
    ld a, [hl+]         ; dir (+5)
    ld [wTmpVY], a
    inc hl              ; skip timer (+6)
    ld a, [hl]          ; flash_timer (+7)
    or a
    ld a, 0
    jr z, .noFl
    ld a, OAMF_PAL1
.noFl:
    push af             ; save palette attr

    call WorldXToScreenB
    jr nz, .offScr

    ld a, [wTmpVX]
    cp ENT_CORE
    jr z, .sprCore
    cp ENT_HEART
    jr z, .sprHeart
    cp ENT_DRONE
    jr z, .sprDrone
    cp ENT_MITE
    jr z, .sprMite
    cp ENT_HOPPER
    jr z, .sprHopper
    cp ENT_TURRET
    jr z, .sprTurret
    cp ENT_BOSS
    jr z, .sprBoss
.offScr:
    pop af
    ret

.sprCore:
    pop af
    ld e, a
    ld a, [wFrameTick]
    srl a
    srl a
    srl a
    and 3
    add a, $24
    ld d, a
    jp PushSprite8

.sprHeart:
    pop af
    ld e, a
    ld a, [wFrameTick]
    bit 4, a
    ld d, $28
    jr z, .goH
    ld d, $29
.goH:
    jp PushSprite8

.sprDrone:
    pop af
    ld e, a
    ld a, [wFrameTick]
    bit 2, a
    ld d, $30
    jr z, .go16
    ld d, $34
    jr .go16

.sprMite:
    pop af
    ld e, a
    ld a, [wFrameTick]
    bit 3, a
    ld d, $38
    jr z, .go16
    ld d, $3C
    jr .go16

.sprHopper:
    pop af
    ld e, a
    ld a, [wFrameTick]
    bit 4, a
    ld d, $40
    jr z, .go16
    ld d, $44
    jr .go16

.sprTurret:
    pop af
    ld e, a
    ld a, [wFrameTick]
    and 127
    cp 84
    ld d, $48
    jr c, .go16
    ld d, $4C
.go16:
    jp PushMetaSprite16

.sprBoss:
    pop af
    ld e, a
    ld a, [wFrameTick]
    bit 3, a
    ld d, $50
    jr z, .go24
    ld d, $59
.go24:
    jp PushMetaSprite24

; Converts World X in DE -> Screen X in B. Returns Z if visible (-16..160), NZ if culled.
WorldXToScreenB:
    ; Compute DE - CameraX + 16, test if in 0..176, then B = result - 16
    ld a, e
    add a, 16
    ld e, a
    ld a, d
    adc a, 0
    ld d, a

    ld a, [wCameraX]
    ld b, a
    ld a, e
    sub b
    ld e, a
    ld a, [wCameraX + 1]
    ld b, a
    ld a, d
    sbc a, b
    ret nz              ; outside 0..255 -> culled!
    ld a, e
    cp 176
    jr nc, .cull
    sub 16
    ld b, a
    xor a               ; Z = visible!
    ret
.cull:
    ld a, 1
    or a                ; NZ = culled
    ret

; B = Screen X, C = Screen Y, D = Tile ID, E = Attr
PushSprite8:
    ld a, [wOamCursor]
    cp 160
    ret nc
    ld l, a
    ld h, HIGH(wShadowOAM)
    ld a, c
    add a, 16           ; Hardware OAM Y = Screen Y + 16
    ld [hl+], a
    ld a, b
    add a, 8            ; Hardware OAM X = Screen X + 8
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, l
    ld [wOamCursor], a
    ret

; B = Screen X, C = Screen Y, D = Base Tile (TL, TR, BL, BR), E = Attr (supports OAMF_XFLIP!)
PushMetaSprite16:
    bit 5, e            ; Check OAMF_XFLIP
    jr nz, .flipped
    ; Normal: TL@(X,Y), TR@(X+8,Y), BL@(X,Y+8), BR@(X+8,Y+8)
    push bc
    push de
    call PushSprite8
    pop de
    pop bc

    push bc
    push de
    ld a, b
    add a, 8
    ld b, a
    inc d
    call PushSprite8
    pop de
    pop bc

    push bc
    push de
    ld a, c
    add a, 8
    ld c, a
    inc d
    inc d
    call PushSprite8
    pop de
    pop bc

    ld a, b
    add a, 8
    ld b, a
    ld a, c
    add a, 8
    ld c, a
    inc d
    inc d
    inc d
    jp PushSprite8

.flipped:
    ; Horizontally mirrored: TR@(X,Y), TL@(X+8,Y), BR@(X,Y+8), BL@(X+8,Y+8)
    push bc
    push de
    inc d
    call PushSprite8
    pop de
    pop bc

    push bc
    push de
    ld a, b
    add a, 8
    ld b, a
    call PushSprite8
    pop de
    pop bc

    push bc
    push de
    ld a, c
    add a, 8
    ld c, a
    inc d
    inc d
    inc d
    call PushSprite8
    pop de
    pop bc

    ld a, b
    add a, 8
    ld b, a
    ld a, c
    add a, 8
    ld c, a
    inc d
    inc d
    jp PushSprite8

; 24x24 Boss MetaSprite (3x3 = 9 hardware sprites starting at tile D)
PushMetaSprite24:
    ld a, 3
.rowLp:
    push af
    push bc
    ; Col 0
    push bc
    push de
    call PushSprite8
    pop de
    pop bc
    inc d
    ; Col 1
    push bc
    push de
    ld a, b
    add a, 8
    ld b, a
    call PushSprite8
    pop de
    pop bc
    inc d
    ; Col 2
    push bc
    push de
    ld a, b
    add a, 16
    ld b, a
    call PushSprite8
    pop de
    pop bc
    inc d

    pop bc
    ld a, c
    add a, 8
    ld c, a
    pop af
    dec a
    jr nz, .rowLp
    ret

; ==============================================================================
; GAME OVER & VICTORY / CREDITS SCREENS
; ==============================================================================

InitGameOverScreen:
    di
    call SafeDisableLCD
    call ClearShadowOAM
    call ClearBGMap
    call DrawParallaxCeiling

    ld b, 5
    ld c, 9
    call DrawTechBox20

    ld hl, _SCRN0 + 7 * 32 + 3
    ld de, StrGameOver1
    call PrintAtHL

    ld hl, _SCRN0 + 9 * 32 + 2
    ld de, StrGameOver2
    call PrintAtHL

    ld hl, _SCRN0 + 11 * 32 + 2
    ld de, StrGameOver3
    call PrintAtHL

    ld hl, _SCRN0 + 16 * 32
    call DrawCreditPlaqueAtHL

    xor a
    ld [wParallaxSCX], a
    ld [wPlayfieldSCX], a
    ld [wGameplayHUD], a
    ld a, 1
    ld [wUseSplitHUD], a
    ld a, LCDC_MENU
    ldh [rLCDC], a
    xor a
    call AudioPlayTrack
    ld a, STATE_GAMEOVER
    ld [wGameState], a
    ei
    call FadeInBGP
    ret

UpdateGameOver:
    call WaitVBlank
    call ReadJoypad
    ld a, [wJoyPressed]
    bit PADB_B, a
    jr z, .chkRetry
    call FadeOutBGP
    jp InitTitleScreen
.chkRetry:
    and (PADF_START | PADF_A)
    ret z
    call PlaySfxUnlock
    call FadeOutBGP
    ld a, MAX_HP
    ld [wPlayerHP], a
    ld a, STATE_INTRO
    ld [wGameState], a
    ret

StrGameOver1: db "UNIT C-6 OFFLINE", 0
StrGameOver2: db "START: RETRY STAGE", 0
StrGameOver3: db "B: TITLE SCREEN   ", 0

InitVictoryScreen:
    di
    call SafeDisableLCD
    call ClearShadowOAM
    call ClearBGMap
    call DrawParallaxCeiling

    ld b, 4
    ld c, 12
    call DrawTechBox20

    ld hl, _SCRN0 + 5 * 32 + 1
    ld de, StrVic1
    call PrintAtHL

    ld hl, _SCRN0 + 7 * 32 + 1
    ld de, StrVic2
    call PrintAtHL

    ; Print Final BCD Score at row 9 cols 1..13 (leaving cols 14..18 clear for Unit C-6!)
    ld hl, _SCRN0 + 9 * 32 + 1
    ld de, StrVicScore
    call PrintAtHL
    ld hl, _SCRN0 + 9 * 32 + 8
    ld de, wScoreBCD
    ld b, 3
.vScr:
    ld a, [de]
    inc de
    ld c, a
    swap a
    and $0F
    add a, '0'
    ld [hl+], a
    ld a, c
    and $0F
    add a, '0'
    ld [hl+], a
    dec b
    jr nz, .vScr

    ld hl, _SCRN0 + 11 * 32 + 1
    ld de, StrVic3
    call PrintAtHL

    ld hl, _SCRN0 + 13 * 32 + 1
    ld de, StrVic4
    call PrintAtHL

    ; Row 16: Full single-line "Made with Gemini 4 Carbon" plaque!
    ld hl, _SCRN0 + 16 * 32
    call DrawCreditPlaqueAtHL

    ; Row 17: Press Start prompt
    ld hl, _SCRN0 + 17 * 32
    ld de, StrVicFoot
    call PrintAtHL

    xor a
    ld [wPlayfieldSCX], a
    ld [wParallaxSCX], a
    ld [wGameplayHUD], a
    ld a, 1
    ld [wUseSplitHUD], a
    ld a, LCDC_MENU
    ldh [rLCDC], a

    ld a, TRACK_VICTORY
    call AudioPlayTrack

    ld a, STATE_VICTORY
    ld [wGameState], a
    ei
    call FadeInBGP
    ret

UpdateVictory:
    call WaitVBlank
    call ReadJoypad
    call AudioUpdate

    ld a, [wFrameTick]
    srl a
    ld [wParallaxSCX], a

    ; Celebrate with hovering Unit C-6 + 4 orbiting Carbon-6 Diamonds!
    call ClearShadowOAM
    ld a, [wFrameTick]
    srl a
    srl a
    and 7
    ld hl, HoverBobTable
    ld e, a
    ld d, 0
    add hl, de
    ld a, [hl]
    add a, 65
    ld c, a
    ld b, 126
    ld d, $1C
    ld e, 0
    call PushMetaSprite16

    ld a, [wFrameTick]
    srl a
    srl a
    srl a
    and 3
    add a, $24
    ld d, a
    push de
    ld b, 116
    ld c, 70
    ld e, 0
    call PushSprite8
    pop de
    ld b, 142
    ld c, 70
    ld e, 0
    call PushSprite8

    ld a, [wJoyPressed]
    and (PADF_START | PADF_A | PADF_B)
    ret z
    call FadeOutBGP
    jp InitTitleScreen

StrVic1:      db "LATTICE STABILIZED", 0
StrVic2:      db "ALL CORES SECURED!", 0
StrVicScore:  db "SCORE: ", 0
StrVic3:      db "Made with Gemini 4", 0
StrVic4:      db "Carbon for nitdmg!", 0
StrVicFoot:   db "   PRESS START!     ", 0

; ==============================================================================
; INCLUDE SUBMODULES & AUTO-GENERATED TILE/LEVEL ASSETS
; ==============================================================================

INCLUDE "src/audio.asm"
INCLUDE "src/diag.asm"
INCLUDE "src/assets.inc"
