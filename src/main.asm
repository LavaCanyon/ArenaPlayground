; =============================================================================
; SUPER FX / VECTOR LAB
; An original 256 KiB Super Nintendo tech-demo ROM using the cartridge GSU.
; =============================================================================

.p816
.smart
.a8
.i16

.include "hardware.inc"

.import __GSUDATA_LOAD__, __GSUDATA_RUN__, __GSUDATA_SIZE__
.import __WRAM_CODE_LOAD__, __WRAM_CODE_RUN__, __WRAM_CODE_SIZE__

.segment "ZEROPAGE"
zero_byte:          .res 2

.segment "BSS"
joy_now:            .res 2
joy_previous:       .res 2
joy_pressed:        .res 2
frame_counter:      .res 2
angle_x:            .res 2
angle_y:            .res 2
model_id:           .res 2
auto_mode:          .res 2
nodes_enabled:      .res 2
paused:             .res 2
buffer_select:      .res 2
target_char_reg:    .res 2
target_vram:        .res 2
hud_attribute:      .res 2
gsu_version:        .res 2

; -----------------------------------------------------------------------------
; DMA helpers used only while the CPU owns the ROM and Game Pak RAM buses.
; -----------------------------------------------------------------------------

.macro DMA_VRAM source, destination, length
    rep #$20
    lda #destination
    sta VMADDL
    lda #.loword(source)
    sta A1T0L
    lda #length
    sta DAS0L
    sep #$20
    lda #^source
    sta A1B0
    lda #$01                    ; mode 1: $2118/$2119 alternating
    sta DMAP0
    lda #$18
    sta BBAD0
    lda #$01
    sta MDMAEN
.endmacro

.macro DMA_CGRAM source, destination, length
    sep #$20
    lda #destination
    sta CGADD
    rep #$20
    lda #.loword(source)
    sta A1T0L
    lda #length
    sta DAS0L
    sep #$20
    lda #^source
    sta A1B0
    stz DMAP0                   ; mode 0: one register ($2122)
    lda #$22
    sta BBAD0
    lda #$01
    sta MDMAEN
.endmacro

.segment "CODE"

Reset:
    sei
    clc
    xce                          ; native 65C816 mode
    rep #$38                     ; 16-bit A/X/Y, clear decimal mode
    lda #$0000
    tcd
    ldx #$1fff
    txs
    phk
    plb                          ; data bank = $00
    sep #$20                     ; 8-bit A, 16-bit index registers

    stz NMITIMEN
    lda #$80
    sta INIDISP

    ; Clear low WRAM used by the demo so startup is deterministic on hardware.
    ldx #$01ff
@clear_bss:
    stz $0200,x
    dex
    bpl @clear_bss

    jsr InitializePPU
    jsr CopyRuntimeBlocks

    ; Initial interaction state.
    rep #$20
    lda #$0018
    sta angle_x
    lda #$001c
    sta angle_y
    lda #$0001
    sta auto_mode
    sta nodes_enabled
    stz model_id
    stz paused
    stz buffer_select
    sep #$20

    ; GSU cartridge setup: 21.47 MHz, IRQ masked, bitmap starts at $70:2000.
    lda #$80
    sta GSU_CFGR
    lda #$01
    sta GSU_CLSR
    lda #$08
    sta GSU_SCBR
    stz GSU_SCMR
    lda GSU_VCR
    sta gsu_version

    ; Shared launch parameters are 16-bit words for atomic CPU/GSU exchange.
    rep #$20
    lda model_id
    sta f:PARAM_MODEL
    lda angle_x
    sta f:PARAM_ANGLE_X
    lda angle_y
    sta f:PARAM_ANGLE_Y
    lda nodes_enabled
    sta f:PARAM_FLAGS
    lda #$0000
    sta f:PARAM_FRAME
    sep #$20

    ; Dynamic HUD and model palette are legal at any time during forced blank.
    jsr WriteHUD
    jsr WriteModelPalette

    ; Enable automatic controller polling (without NMI), then reveal the PPU.
    lda #$01
    sta NMITIMEN
    jsr WaitForVBlank
    lda #$0f
    sta INIDISP

    ; The launch itself must happen in WRAM: once RON is set, ROM is exclusively
    ; owned by the GSU and even an interrupt-vector fetch would be unsafe.
    jml WRAM_StartGSU

; Called from the WRAM ownership stub after each completed GSU frame.
ROM_Frame:
    .a8
    .i16
    ; The variables still describe the frame the GSU just completed. Present it
    ; first, then update its matching HUD/palette during the second VBlank.
    jsr WaitForVBlank
    jsr PresentFramebuffer
    jsr WriteModelPalette
    jsr WriteHUD

    ; Sample input only after the coherent old frame is visible, then publish
    ; the parameter set for the next GSU job. This keeps model labels in lockstep
    ; with the geometry despite the two-VBlank transfer pipeline.
    jsr ReadControllerAndAnimate
    rep #$20
    lda model_id
    sta f:PARAM_MODEL
    lda angle_x
    sta f:PARAM_ANGLE_X
    lda angle_y
    sta f:PARAM_ANGLE_Y
    lda nodes_enabled
    sta f:PARAM_FLAGS
    sep #$20
    jml WRAM_StartGSU

; -----------------------------------------------------------------------------
; PPU and memory initialization
; -----------------------------------------------------------------------------

.proc InitializePPU
    .a8
    .i16
    lda #$80
    sta INIDISP
    stz OAMADDL
    stz OAMADDL+1
    stz BGMODE
    stz MOSAIC
    stz BG1SC
    lda #$04
    sta BG2SC
    lda #(BG2_CHAR_REG | BG1_CHAR_A_REG)
    sta BG12NBA
    stz TM
    stz TS
    stz CGWSEL
    stz CGADSUB
    stz COLDATA
    stz SETINI

    ; VMAIN=$80: increment the VRAM word address after writes to $2119.
    lda #$80
    sta VMAIN

    ; Clear all 64 KiB VRAM with a fixed zero-byte source.
    rep #$20
    stz VMADDL
    lda #.loword(zero_byte)
    sta A1T0L
    stz DAS0L                    ; DMA length 0 means 65536 bytes
    sep #$20
    stz A1B0
    lda #$09                     ; fixed A-bus source, mode 1
    sta DMAP0
    lda #$18
    sta BBAD0
    lda #$01
    sta MDMAEN

    DMA_CGRAM initial_palette, 0, (initial_palette_end-initial_palette)
    DMA_VRAM bg1_map, BG1_MAP_VRAM, (bg1_map_end-bg1_map)
    DMA_VRAM bg2_map, BG2_MAP_VRAM, (bg2_map_end-bg2_map)
    DMA_VRAM font_tiles, BG2_CHARS, (font_tiles_end-font_tiles)

    ; BG1 is offset into the transparent viewport inside the BG2 instrument UI.
    lda #$f8                     ; -8 modulo 1024
    sta BG1HOFS
    lda #$03
    sta BG1HOFS
    lda #$d8                     ; -40 modulo 1024
    sta BG1VOFS
    lda #$03
    sta BG1VOFS
    stz BG2HOFS
    stz BG2HOFS
    stz BG2VOFS
    stz BG2VOFS

    stz BGMODE                   ; Mode 0: four native 2bpp backgrounds
    lda #$03                     ; main screen: BG1 bitmap + BG2 interface
    sta TM
    rts
.endproc

.proc CopyRuntimeBlocks
    .a8
    .i16
    rep #$20
    ldx #$0000
@copy_gsu_data:
    lda f:__GSUDATA_LOAD__,x
    sta f:__GSUDATA_RUN__,x
    inx
    inx
    cpx #.loword(__GSUDATA_SIZE__)
    bcc @copy_gsu_data

    ldx #$0000
@copy_wram_code:
    lda f:__WRAM_CODE_LOAD__,x
    sta f:__WRAM_CODE_RUN__,x
    inx
    inx
    cpx #.loword(__WRAM_CODE_SIZE__)
    bcc @copy_wram_code
    sep #$20
    rts
.endproc

; Wait for the next *start* of vertical blank, even when called during one.
.proc WaitForVBlank
    .a8
@leave_current:
    bit HVBJOY
    bmi @leave_current
@wait_next:
    bit HVBJOY
    bpl @wait_next
    rts
.endproc

; -----------------------------------------------------------------------------
; Per-frame CPU work
; -----------------------------------------------------------------------------

.proc ReadControllerAndAnimate
    .a8
    .i16
    rep #$30
    lda JOY1L
    sta joy_now
    eor joy_previous
    and joy_now
    sta joy_pressed
    lda joy_now
    sta joy_previous
    inc frame_counter

    ; Shoulder buttons select one of the three actual GSU model structures.
    lda joy_pressed
    and #JOY_R
    beq @not_next_model
    lda model_id
    inc a
    cmp #3
    bcc :+
    lda #0
:   sta model_id
@not_next_model:
    lda joy_pressed
    and #JOY_L
    beq @not_previous_model
    lda model_id
    bne :+
    lda #3
:   dec a
    sta model_id
@not_previous_model:

    lda joy_pressed
    and #JOY_A
    beq @not_toggle_auto
    lda auto_mode
    eor #1
    sta auto_mode
@not_toggle_auto:

    lda joy_pressed
    and #JOY_X
    beq @not_toggle_nodes
    lda nodes_enabled
    eor #1
    sta nodes_enabled
@not_toggle_nodes:

    lda joy_pressed
    and #JOY_START
    beq @not_toggle_pause
    lda paused
    eor #1
    sta paused
@not_toggle_pause:

    lda paused
    bne @animation_done

    ; Any held D-pad direction switches naturally into manual rotation.
    lda joy_now
    and #(JOY_UP | JOY_DOWN | JOY_LEFT | JOY_RIGHT)
    beq @no_manual_input
    stz auto_mode
    lda joy_now
    and #JOY_LEFT
    beq :+
    lda angle_y
    sec
    sbc #3
    sta angle_y
:   lda joy_now
    and #JOY_RIGHT
    beq :+
    lda angle_y
    clc
    adc #3
    sta angle_y
:   lda joy_now
    and #JOY_UP
    beq :+
    lda angle_x
    sec
    sbc #3
    sta angle_x
:   lda joy_now
    and #JOY_DOWN
    beq @animation_done
    lda angle_x
    clc
    adc #3
    sta angle_x
    bra @animation_done

@no_manual_input:
    lda auto_mode
    beq @animation_done
    lda angle_y
    clc
    adc #2
    sta angle_y
    lda frame_counter
    and #1
    bne @animation_done
    inc angle_x

@animation_done:
    sep #$20
    rts
.endproc

.proc PresentFramebuffer
    .a8
    .i16
    ; Upload into the hidden character bank. The 5 KiB native bitmap is staged
    ; across two VBlanks ($0a00 bytes each), then BG1 swaps banks atomically.
    ; This is comfortably inside real NTSC DMA budgets, not just emulator-safe.
    lda buffer_select
    eor #1
    sta buffer_select
    beq @target_a
@target_b:
    lda #BG1_CHAR_B_REG
    sta target_char_reg
    rep #$20
    lda #BG1_CHARS_B
    bra @have_target
@target_a:
    lda #BG1_CHAR_A_REG
    sta target_char_reg
    rep #$20
    lda #BG1_CHARS_A
@have_target:
    sta target_vram
    sta VMADDL
    lda #.loword(FRAMEBUFFER)
    sta A1T0L
    lda #$0a00
    sta DAS0L
    sep #$20
    lda #$70
    sta A1B0
    lda #$01
    sta DMAP0
    lda #$18
    sta BBAD0
    lda #$01
    sta MDMAEN

    ; Keep showing the complete front bank while the back bank is half loaded.
    jsr WaitForVBlank
    rep #$20
    lda target_vram
    clc
    adc #$0500                  ; $0a00 bytes = $0500 VRAM words
    sta VMADDL
    lda #.loword(FRAMEBUFFER + $0a00)
    sta A1T0L
    lda #$0a00
    sta DAS0L
    sep #$20
    lda #$70
    sta A1B0
    lda #$01
    sta MDMAEN

    lda target_char_reg
    ora #BG2_CHAR_REG
    sta BG12NBA
    rts
.endproc

; Write exactly nine font tiles from bank $00:X into BG2 at VRAM A.
.proc WriteNineCharacters
    .a16
    .i16
    sta VMADDL
    ldy #9
    sep #$20
@character:
    lda $0000,x
    sec
    sbc #31                     ; tile 1 is ASCII space (code 32)
    sta VMDATAL
    lda hud_attribute
    sta VMDATAH
    inx
    dey
    bne @character
    rep #$20
    rts
.endproc

.proc WriteHUD
    .a8
    .i16
    rep #$30
    lda #$0024                  ; priority + UI palette 1
    sta hud_attribute

    lda model_id
    asl a
    tay
    ldx model_name_ptrs,y
    lda #(BG2_MAP_VRAM + 7*32 + 23)
    jsr WriteNineCharacters

    lda model_id
    asl a
    tay
    ldx model_geometry_ptrs,y
    lda #(BG2_MAP_VRAM + 11*32 + 23)
    jsr WriteNineCharacters

    lda auto_mode
    beq @manual
    ldx #mode_auto_text
    bra @write_mode
@manual:
    ldx #mode_manual_text
@write_mode:
    lda #(BG2_MAP_VRAM + 18*32 + 23)
    jsr WriteNineCharacters

    lda nodes_enabled
    beq @nodes_off
    ldx #nodes_on_text
    bra @write_nodes
@nodes_off:
    ldx #nodes_off_text
@write_nodes:
    lda #(BG2_MAP_VRAM + 19*32 + 23)
    jsr WriteNineCharacters

    lda paused
    beq @running
    ldx #paused_text
    bra @write_run_state
@running:
    ldx #running_text
@write_run_state:
    lda #(BG2_MAP_VRAM + 20*32 + 23)
    jsr WriteNineCharacters

    sep #$20
    rts
.endproc

.proc WriteModelPalette
    .a8
    .i16
    rep #$30
    lda model_id
    asl a
    sta zero_byte
    asl a
    clc
    adc zero_byte                ; six bytes per model palette
    tax
    sep #$20
    ; Reassert the backdrop as well as the three model colors. This makes the
    ; palette state deterministic even on power-on-randomized PPU silicon.
    stz CGADD
    lda #$00                    ; BGR555 $0800: deep navy
    sta CGDATA
    lda #$08
    sta CGDATA
    lda #1
    sta CGADD
    ldy #6
@color_byte:
    lda model_colors,x
    sta CGDATA
    inx
    dey
    bne @color_byte
    rts
.endproc

InterruptHandler:
    rti

; -----------------------------------------------------------------------------
; This loop executes from $7e:2000 while GSU_RON owns the cartridge ROM bus.
; -----------------------------------------------------------------------------

.segment "WRAM_CODE"

WRAM_StartGSU:
    .a8
    .i16
    sep #$20
    rep #$10
    lda #(GSU_RAN | GSU_RON | GSU_2BPP_H128)
    sta f:GSU_SCMR
    lda #^GSU_Entry
    sta f:GSU_PBR
    rep #$20
    lda #.loword(GSU_Entry)
    sta f:GSU_R15                ; writing R15 starts the coprocessor
    sep #$20

@wait_for_gsu:
    lda f:GSU_SFR
    and #GSU_GO
    bne @wait_for_gsu

    ; Reclaim RAM and ROM before fetching any cartridge instruction or vector.
    lda #$00
    sta f:GSU_SCMR
    jml ROM_Frame

WRAM_Code_End:

; -----------------------------------------------------------------------------
; Original assets, cartridge metadata, vectors, and the GSU program.
; -----------------------------------------------------------------------------

.include "assets.asm"

.segment "HEADER"
    .byte "00"                   ; extended maker code
    .byte "SFXL"                 ; game code
    .byte 0, 0, 0, 0, 0, 0, 0
    .byte $06                     ; 64 KiB GSU work RAM
    .byte $00                     ; special version
    .byte $00                     ; chipset subtype
    .byte "SUPER FX VECTOR LAB  " ; exactly 21 bytes
    .byte $20                     ; slow Mode-20 / LoROM
    .byte $14                     ; ROM + GSU + volatile RAM
    .byte $08                     ; 2 Mbit / 256 KiB ROM
    .byte $00                     ; no battery-backed SRAM
    .byte $01                     ; NTSC, USA/Canada
    .byte $33                     ; extended maker-code marker
    .byte $00                     ; version 1.00
    .word $0000                   ; checksum complement (patched after link)
    .word $0000                   ; checksum (patched after link)

.segment "VECTORS"
    .word InterruptHandler        ; native COP
    .word InterruptHandler        ; native BRK
    .word InterruptHandler        ; native ABORT
    .word InterruptHandler        ; native NMI (NMI remains disabled)
    .word InterruptHandler        ; native unused
    .word InterruptHandler        ; native IRQ
    .word $0000, $0000
    .word InterruptHandler        ; emulation COP
    .word InterruptHandler        ; emulation unused
    .word InterruptHandler        ; emulation ABORT
    .word InterruptHandler        ; emulation NMI
    .word Reset                   ; emulation RESET
    .word InterruptHandler        ; emulation IRQ/BRK

; Keep GSU source last because its macro layer switches ca65 to raw-opcode mode.
.include "gsu.asm"
