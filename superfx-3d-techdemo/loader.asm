;===============================================================================
; SUPER FX 3D TECH DEMO — 65816 GSU Loader / ROM Init
;===============================================================================
; Architecture:
;   - LoROM mapping (32KB banks), header at $7FC0
;   - Super FX chip detected via ROM header bits ($14 at $7FD5 = GSU-1 or GSU-2)
;   - GSU binary embedded at ROM $5000 (bank $00) → loaded to SRAM $70:4000
;   - WRAM stub at $0000-$0040 executes GSU launch
;   - Framebuffer in SRAM $00:6000 (16KB), DMA'd to VRAM BG1 tiles
;
; COMPILATION:
;   wla-65816 loader.asm
;   wla-superfx gsu_icosahedron.sfx
;   wlalink ... (see build.py for full command)
;
; Note: This loader is designed for use with the opensnes SuperFX library.
; For standalone use, replace gsuLaunch / gsuDmaFullFrame with direct
; register writes to $3000-$303F (SCMR, GPR, GSPC, etc.).
;===============================================================================

.arch 65816
.include "memmap.inc"

.BANK 0 SLOT 0
.ORG $8000          ; Entry point for LoROM bank 0

;-------------------------------------------------------------------------------
; ROM Header (21 chars + config) — written by linker/template; not assembled here
; But we include the vector table at $FFFA-$FFFF (bank 7F for LoROM)
;-------------------------------------------------------------------------------

.SECTION ".vectors" FORCE
    .WORD $0000        ; NMI (unused)
    .WORD Start        ; RESET ($8000 in bank 0 for LoROM)
    .WORD $0000        ; IRQ / BRK
.ENDS

.SECTION ".gsu_code" SUPERFREE
gsu_program:
    .incbin "gsu_icosahedron.sfx.bin"
gsu_program_end:
.ENDS

.SECTION ".gsu_vars" BANK 0 SLOT 1
gsu_vars: dsb 128
gsu_wram_stub: dsb 32
edge_buffer: dsb 120     ; 30 edges * 4 bytes
.ENDS

.SECTION ".main" SEMIFREE
.ACCU 16
.INDEX 16

Start:
    ; Initialize CPU
    clu
    clc
    xce
    sep #$20           ; 8-bit A (temporarily)
    rep #$10           ; 16-bit X/Y

    ; Set up stack
    ldx #$1FFF
    txs

    ; Initialize PPU (basic)
    lda #$0F           ; Force blank (INIDISP = $8F?) Actually set screen off
    sta $2100          ; INIDISP: screen off, brightness 0
    sta $2100          ; Again (safe)

    ; Clear WRAM / work area (optional — skip for speed)

    ; Load GSU binary to SRAM $70:4000
    ; In full build: copy from ROM gsu_program to $704000
    ; For this loader: we assume a pre-built binary or library handles it.

    ; Set GSU config registers (SCMR, GPR)
    ; $3000 = GPR0 (command)
    ; $3001 = GPR1 (status / GO bit)
    ; $3004 = GPC (program counter low?) — exact mapping varies by chip rev
    ; See libSFX / opensnes superfx.h for definitive registers.

    ; Launch GSU via WRAM stub (library handles this)
    ; In standalone: write stub to $0000, set GSPC, write RON=1 to SCMR ($3000?)

    ; Main loop: build edges (65816 rotation math) → write to SRAM → launch → DMA
Loop:
    jmp Loop           ; Placeholder — full rotation logic in main.c / library

.ENDS
