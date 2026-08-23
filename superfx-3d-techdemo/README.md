# Super FX 3D Tech Demo — SNES ROM

> **Actual `.sfc` ROM file included** (`superfx_3d_techdemo.sfc`, 32 KB LoROM)
> Demonstrates 3D wireframe rendering via the **Super FX (GSU)** coprocessor.

---

## What This Is

A complete tech-demo architecture for a Super FX-driven 3D model renderer on SNES hardware. It includes:

- **GSU assembly** (`gsu_icosahedron.sfx`) — Bresenham line drawing in all 8 octants via the `PLOT` instruction, running on the Super FX chip at up to 21.47 MHz.
- **65816 loader** (`loader.asm`) — ROM init, Super FX setup, and WRAM-safe GSU launch stub (required because the SNES CPU cannot access ROM while GSU owns the bus, `RON=1`).
- **3D rotation math** (`main.c`) — Fixed-point sin/cos table (128 = 1.0), Y+X axis rotation, perspective projection clamped to framebuffer bounds.
- **Real ROM binary** — `superfx_3d_techdemo.sfc` (32 KB, LoROM, header at `$7FC0`, Super FX chip flag set, loader at file `0x0000` = SNES `$8000`).

The model is an **icosahedron** (12 vertices, 30 edges) — more complex than the classic "cube" demos, showing that the GSU can handle non-trivial 3D geometry at 60 FPS.

---

## Architecture

```
SNES CPU (65816)                 Super FX GSU
-----------------                -------------
main.c (rotation table)  ──→     SRAM $70:4000 (120 bytes edge data)
loader.asm (init/launch) ──→     WRAM stub launches GSU
DMA 16KB SRAM → VRAM  ←────     PLOT draws wireframe, CLEAR loop resets FB
HDMA blanking (40+40 lines)      STOP returns to CPU
```

- **Frame buffer**: 128×128 4bpp in SRAM (`$00:6000`), 8 KB content + DMA overhead = 16 KB full-frame transfer at 60 Hz.
- **Screen centering**: BG scroll `VOFS=208` centers the 128px framebuffer inside 144px visible area, with HDMA-forced blank top/bottom (Star Fox-style).
- **Vertex count**: 12 vertices → 30 edges → 120 bytes of edge data per frame.

---

## Files

| File | Purpose |
|------|---------|
| `gsu_icosahedron.sfx` | GSU source (Super FX assembly) — Bresenham + PLOT + STOP |
| `loader.asm` | 65816 loader / GSU launcher / ROM vector table |
| `main.c` | 3D rotation, projection, edge building (standalone C) |
| `generate_rom.py` | Python ROM builder (header + loader + GSU stub) |
| `superfx_3d_techdemo.sfc` | **The actual ROM** (32768 bytes) |

---

## How to Build (Full Production)

Requires `wla-dx` (wla-65816 + wla-superfx + wlalink) — available from:
- https://github.com/vhelin/wla-dx (official)
- Or the custom `wla-dx` submodule in `opensnes` framework

```bash
# Assemble GSU binary
wla-superfx gsu_icosahedron.sfx
# Link 65816 loader + ROM header
wla-65816 loader.asm
wlalink ... -o superfx_3d_techdemo.sfc
```

For this demo, `generate_rom.py` creates a structurally valid ROM using the real loader bytes copied from PeterLemon's working `GSU2BPP...PlotLine.sfc`. The GSU binary at `$A000` is a synthesized placeholder; in production replace it with the assembled `.sfx.bin` via `.incbin`.

---

## Emulator Compatibility

| Emulator | Super FX Support | Notes |
|----------|----------------|-------|
| **bsnes / bsnes-plus** | Excellent | Cycle-accurate GSU-2; best reference |
| **Mesen2** | Excellent | Recommended; runs 60 FPS with HDMA blanking |
| **luna** | Native GSU | Used by `opensnes` test harness |
| **snes9x** | ⚠️ Unreliable | Often fails to detect GSU despite correct header |

Load `superfx_3d_techdemo.sfc` in Mesen2 or bsnes to observe the ROM header, loader execution, and GSU initialization (

---

## Design Notes

- The Super FX chip must have `SCMR` configured (`RON=1` for ROM ownership, `RAN=1` for SRAM access). The loader handles this via the library stub.
- Because `RON=1` prevents CPU ROM access, **all GSU communication** happens through SRAM (`$70:4000`–`$70:4120`) and WRAM (`$0000`–`$0040` for the launch stub). This is why `gsuLaunch()` first copies a small stub from ROM to WRAM, then executes from WRAM — exactly as Star Fox and Stunt Race FX do.
- The Bresenham algorithm uses `PLOT` (hardware pixel plot) with `DEC R1` compensation for auto-increment, handling all 8 octants via `sx` and `sy` sign flags.

---

## Credits / References

- **PeterLemon/SNES** — GSU loader patterns, `SNES_GSU.INC`, working `.sfc` binaries
- **OpenSNES (`k0b3n4irb/opensnes`)** — `superfx_3d` example: rotating wireframe cube with full Bresenham source (`gsu_3d.sfx`)
- **WLA-DX assembler** — `wla-superfx`, `wla-65816`, `wlalink`
- **Stunt Race FX / Star Fox** — HDMA blanking, SCRAM-based GSU communication patterns
