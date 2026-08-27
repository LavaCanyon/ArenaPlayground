# Vector Lab architecture

## Cartridge image

| Property | Value |
|---|---:|
| Mapping | Mode 20 / LoROM (`$20`) |
| ROM | 256 KiB, eight 32 KiB banks |
| Coprocessor | GSU / Super FX (`$14`) |
| Game Pak RAM | 64 KiB volatile work RAM |
| Region | NTSC |
| CPU | WDC 65C816 |
| Coprocessor clock | 21.47 MHz (`CLSR=1`) |

The release ROM is headerless. Its internal title, reset vector, complement/checksum pair, and extended GSU RAM field are patched or checked during every build.

## Work split

### 65C816

- Initializes the PPU in Mode 0.
- Uploads the static UI, tilemaps, font, and palettes.
- Copies the sine table and four model structures into shared Game Pak RAM.
- Polls the controller and publishes a compact parameter block.
- Reclaims the Game Pak buses after `STOP`.
- Uploads the completed native GSU framebuffer into a hidden VRAM character bank.
- Swaps the visible BG1 character bank only after both DMA halves are complete.

### GSU

- Clears its native 2bpp tiled framebuffer.
- Fetches the selected mesh and Q1.7 sine/cosine values from Game Pak RAM.
- Applies signed Y and X rotations to every vertex.
- Applies the first-order perspective term `p' = p - (p*z)/256`.
- Writes projected X/Y and transformed Z streams.
- Chooses one of three line colors from average edge depth.
- Runs a signed integer Bresenham line loop and emits pixels with `PLOT`.
- Optionally draws 2×2 vertex nodes.
- Increments a shared GSU frame counter and executes a padded `STOP`.

No projected animation frames are stored in ROM.

## Shared RAM layout

| GSU address | CPU address | Purpose |
|---:|---:|---|
| `$0000` | `$70:0000` | Model ID |
| `$0002` | `$70:0002` | X angle |
| `$0004` | `$70:0004` | Y angle |
| `$0006` | `$70:0006` | Render flags |
| `$0008` | `$70:0008` | GSU-completed-frame counter |
| `$0020–01bf` | `$70:0020–01bf` | Renderer temporaries/projected streams |
| `$0400–06c1` | `$70:0400–06c1` | Sine LUT and four model structures |
| `$2000–340f` | `$70:2000–340f` | 160×128 2bpp framebuffer + guard tile |

The Super FX framebuffer is tiled in **column-major** order. For a 128-pixel-high 2bpp screen, each 8-pixel column occupies 16 tiles × 16 bytes = 256 contiguous bytes. The PPU tilemap compensates with:

```text
tile_number = tile_column * 16 + tile_row
```

## Frame handshake

1. The CPU publishes controls while `SCMR=0` (CPU owns ROM/RAM).
2. A WRAM routine sets `RAN|RON`, PBR, and R15.
3. The GSU renders and ends on `STOP`.
4. The WRAM routine observes GO clear and writes `SCMR=0`.
5. During VBlank A, the CPU uploads framebuffer bytes `$0000–09ff` to the hidden VRAM bank.
6. During VBlank B, it uploads `$0a00–13ff` and changes `BG12NBA` to reveal the completed bank.
7. The next GSU frame begins while the PPU displays the coherent previous frame.

This two-stage transfer deliberately favors real-hardware timing margin over a risky 5 KiB single-VBlank DMA.

## ROM bank allocation

| Bank | Contents |
|---:|---|
| `$00` | Reset/init, frame controller, WRAM copier, HUD, header/vectors |
| `$01` | Raw GSU instruction stream |
| `$02` | BG maps, font tiles, initial CGRAM palette |
| `$03` | Load images for shared GSU data and the WRAM ownership stub |
| `$04–07` | Reserved/fill to the declared 256 KiB image size |
