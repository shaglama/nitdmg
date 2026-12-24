; ==============================================================================
; hardware.inc — Clean-room Sharp SM83 / DMG Game Boy Hardware Definitions
; Part of CARBON CORE (nitdmg bundled test ROM)
; Made with Gemini 4 Carbon
; ==============================================================================

    IF !DEF(HARDWARE_INC)
DEF HARDWARE_INC EQU 1

; Memory Map Constants
DEF _VRAM        EQU $8000
DEF _VRAM8000    EQU $8000
DEF _VRAM8800    EQU $8800
DEF _VRAM9000    EQU $9000
DEF _SCRN0       EQU $9800
DEF _SCRN1       EQU $9C00
DEF _RAM         EQU $C000
DEF _OAMRAM      EQU $FE00
DEF _HRAM        EQU $FF80

; Hardware I/O Registers ($FF00-$FFFF)
DEF rP1          EQU $FF00 ; Joypad
DEF rSB          EQU $FF01 ; Serial transfer data
DEF rSC          EQU $FF02 ; Serial transfer control
DEF rDIV         EQU $FF04 ; Divider register (16384 Hz)
DEF rTIMA        EQU $FF05 ; Timer counter
DEF rTMA         EQU $FF06 ; Timer modulo
DEF rTAC         EQU $FF07 ; Timer control
DEF rIF          EQU $FF0F ; Interrupt flag

; APU Channel 1 (Pulse A + Sweep)
DEF rNR10        EQU $FF10
DEF rNR11        EQU $FF11
DEF rNR12        EQU $FF12
DEF rNR13        EQU $FF13
DEF rNR14        EQU $FF14

; APU Channel 2 (Pulse B)
DEF rNR21        EQU $FF16
DEF rNR22        EQU $FF17
DEF rNR23        EQU $FF18
DEF rNR24        EQU $FF19

; APU Channel 3 (Wave)
DEF rNR30        EQU $FF1A
DEF rNR31        EQU $FF1B
DEF rNR32        EQU $FF1C
DEF rNR33        EQU $FF1D
DEF rNR34        EQU $FF1E
DEF rWAVE        EQU $FF30 ; 16 bytes ($FF30-$FF3F)

; APU Channel 4 (LFSR Noise)
DEF rNR41        EQU $FF20
DEF rNR42        EQU $FF21
DEF rNR43        EQU $FF22
DEF rNR44        EQU $FF23

; APU Master Control
DEF rNR50        EQU $FF24
DEF rNR51        EQU $FF25
DEF rNR52        EQU $FF26

; PPU / LCD Registers
DEF rLCDC        EQU $FF40
DEF rSTAT        EQU $FF41
DEF rSCY         EQU $FF42
DEF rSCX         EQU $FF43
DEF rLY          EQU $FF44
DEF rLYC         EQU $FF45
DEF rDMA         EQU $FF46
DEF rBGP         EQU $FF47
DEF rOBP0        EQU $FF48
DEF rOBP1        EQU $FF49
DEF rWY          EQU $FF4A
DEF rWX          EQU $FF4B

DEF rIE          EQU $FFFF

; rP1 Bits
DEF P1F_GET_BTN  EQU $10   ; Select Action Buttons (bit 5 = 0, bit 4 = 1)
DEF P1F_GET_DPAD EQU $20   ; Select Direction Pad  (bit 5 = 1, bit 4 = 0)
DEF P1F_GET_NONE EQU $30   ; Deselect both lines

; Joypad Mask Bits (Combined byte: High nibble = Buttons, Low nibble = D-Pad)
DEF PADF_RIGHT   EQU $01
DEF PADF_LEFT    EQU $02
DEF PADF_UP      EQU $04
DEF PADF_DOWN    EQU $08
DEF PADF_A       EQU $10
DEF PADF_B       EQU $20
DEF PADF_SELECT  EQU $40
DEF PADF_START   EQU $80

DEF PADB_RIGHT   EQU 0
DEF PADB_LEFT    EQU 1
DEF PADB_UP      EQU 2
DEF PADB_DOWN    EQU 3
DEF PADB_A       EQU 4
DEF PADB_B       EQU 5
DEF PADB_SELECT  EQU 6
DEF PADB_START   EQU 7

; rLCDC Bits
DEF LCDCF_OFF     EQU $00
DEF LCDCF_BGON    EQU $01
DEF LCDCF_OBJON   EQU $02
DEF LCDCF_OBJ8    EQU $00
DEF LCDCF_OBJ16   EQU $04
DEF LCDCF_BG9800  EQU $00
DEF LCDCF_BG9C00  EQU $08
DEF LCDCF_BG8800  EQU $00
DEF LCDCF_BG8000  EQU $10
DEF LCDCF_WINOFF  EQU $00
DEF LCDCF_WINON   EQU $20
DEF LCDCF_WIN9800 EQU $00
DEF LCDCF_WIN9C00 EQU $40
DEF LCDCF_ON      EQU $80

; Standard Gameplay LCDC: LCD On, Win@$9C00, Win On, BG/Win@$8800, BG@$9800, OBJ 8x8, OBJ On, BG On
DEF LCDC_GAME     EQU (LCDCF_ON | LCDCF_WIN9C00 | LCDCF_WINON | LCDCF_BG8800 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON)
DEF LCDC_GAME_NOOBJ EQU (LCDCF_ON | LCDCF_WIN9C00 | LCDCF_WINON | LCDCF_BG8800 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_BGON)
DEF LCDC_MENU     EQU (LCDCF_ON | LCDCF_WIN9C00 | LCDCF_WINOFF | LCDCF_BG8800 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON)

; rSTAT Bits
DEF STATF_LYC     EQU $40
DEF STATF_MODE10  EQU $20
DEF STATF_MODE01  EQU $10
DEF STATF_MODE00  EQU $08
DEF STATF_LYCF    EQU $04
DEF STATF_BUSY    EQU $02  ; Bit 1 set -> Mode 2 (OAM) or Mode 3 (Transfer)

; rTAC Bits
DEF TACF_START    EQU $04
DEF TACF_STOP     EQU $00
DEF TACF_4KHZ     EQU $00
DEF TACF_262KHZ   EQU $01
DEF TACF_65KHZ    EQU $02
DEF TACF_16KHZ    EQU $03

; Interrupt Flags (rIE / rIF)
DEF IEF_VBLANK    EQU $01
DEF IEF_STAT      EQU $02
DEF IEF_TIMER     EQU $04
DEF IEF_SERIAL    EQU $08
DEF IEF_HILO      EQU $10

; OAM Attribute Flags
DEF OAMF_PRI      EQU $80
DEF OAMF_YFLIP    EQU $40
DEF OAMF_XFLIP    EQU $20
DEF OAMF_PAL0     EQU $00
DEF OAMF_PAL1     EQU $10

    ENDC
