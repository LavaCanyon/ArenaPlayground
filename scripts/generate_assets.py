#!/usr/bin/env python3
"""Generate all original, dependency-free graphics and model data for the ROM."""

from __future__ import annotations

import argparse
import json
import math
import struct
from pathlib import Path

# Compact 5x7 uppercase display face. Each hexadecimal row encodes five pixels.
FONT: dict[str, tuple[int, ...]] = {
    " ": (0, 0, 0, 0, 0, 0, 0),
    "!": (4, 4, 4, 4, 4, 0, 4),
    '"': (10, 10, 0, 0, 0, 0, 0),
    "#": (10, 31, 10, 31, 10, 0, 0),
    "$": (14, 20, 14, 5, 14, 0, 0),
    "%": (17, 2, 4, 8, 17, 0, 0),
    "&": (12, 18, 12, 21, 18, 13, 0),
    "'": (4, 4, 0, 0, 0, 0, 0),
    "(": (2, 4, 8, 8, 8, 4, 2),
    ")": (8, 4, 2, 2, 2, 4, 8),
    "*": (0, 21, 14, 31, 14, 21, 0),
    "+": (0, 4, 4, 31, 4, 4, 0),
    ",": (0, 0, 0, 0, 4, 4, 8),
    "-": (0, 0, 0, 31, 0, 0, 0),
    ".": (0, 0, 0, 0, 0, 12, 12),
    "/": (1, 2, 4, 8, 16, 0, 0),
    "0": (14, 17, 19, 21, 25, 17, 14),
    "1": (4, 12, 4, 4, 4, 4, 14),
    "2": (14, 17, 1, 2, 4, 8, 31),
    "3": (30, 1, 1, 14, 1, 1, 30),
    "4": (2, 6, 10, 18, 31, 2, 2),
    "5": (31, 16, 16, 30, 1, 1, 30),
    "6": (7, 8, 16, 30, 17, 17, 14),
    "7": (31, 1, 2, 4, 8, 8, 8),
    "8": (14, 17, 17, 14, 17, 17, 14),
    "9": (14, 17, 17, 15, 1, 2, 28),
    ":": (0, 12, 12, 0, 12, 12, 0),
    ";": (0, 12, 12, 0, 4, 4, 8),
    "<": (2, 4, 8, 16, 8, 4, 2),
    "=": (0, 31, 0, 31, 0, 0, 0),
    ">": (8, 4, 2, 1, 2, 4, 8),
    "?": (14, 17, 1, 2, 4, 0, 4),
    "@": (14, 17, 23, 21, 23, 16, 14),
    "A": (14, 17, 17, 31, 17, 17, 17),
    "B": (30, 17, 17, 30, 17, 17, 30),
    "C": (14, 17, 16, 16, 16, 17, 14),
    "D": (30, 17, 17, 17, 17, 17, 30),
    "E": (31, 16, 16, 30, 16, 16, 31),
    "F": (31, 16, 16, 30, 16, 16, 16),
    "G": (14, 17, 16, 23, 17, 17, 15),
    "H": (17, 17, 17, 31, 17, 17, 17),
    "I": (14, 4, 4, 4, 4, 4, 14),
    "J": (7, 2, 2, 2, 2, 18, 12),
    "K": (17, 18, 20, 24, 20, 18, 17),
    "L": (16, 16, 16, 16, 16, 16, 31),
    "M": (17, 27, 21, 21, 17, 17, 17),
    "N": (17, 25, 21, 19, 17, 17, 17),
    "O": (14, 17, 17, 17, 17, 17, 14),
    "P": (30, 17, 17, 30, 16, 16, 16),
    "Q": (14, 17, 17, 17, 21, 18, 13),
    "R": (30, 17, 17, 30, 20, 18, 17),
    "S": (15, 16, 16, 14, 1, 1, 30),
    "T": (31, 4, 4, 4, 4, 4, 4),
    "U": (17, 17, 17, 17, 17, 17, 14),
    "V": (17, 17, 17, 17, 17, 10, 4),
    "W": (17, 17, 17, 21, 21, 21, 10),
    "X": (17, 17, 10, 4, 10, 17, 17),
    "Y": (17, 17, 10, 4, 4, 4, 4),
    "Z": (31, 1, 2, 4, 8, 16, 31),
    "[": (14, 8, 8, 8, 8, 8, 14),
    "\\": (16, 8, 4, 2, 1, 0, 0),
    "]": (14, 2, 2, 2, 2, 2, 14),
    "^": (4, 10, 17, 0, 0, 0, 0),
    "_": (0, 0, 0, 0, 0, 0, 31),
}

ASCII_FIRST = 32
ASCII_LAST = 95
ASCII_TILE_BASE = 1


def planar_tile(pixels: list[list[int]]) -> bytes:
    """Encode an 8x8 indexed tile in native SNES 2bpp planar form."""
    encoded = bytearray()
    for row in pixels:
        p0 = 0
        p1 = 0
        for x, value in enumerate(row):
            bit = 7 - x
            p0 |= (value & 1) << bit
            p1 |= ((value >> 1) & 1) << bit
        encoded.extend((p0, p1))
    return bytes(encoded)


def glyph_tile(ch: str) -> bytes:
    rows = FONT.get(ch, FONT["?"])
    # UI glyphs carry an opaque color-1 backing. This masks BG1 outside the
    # viewport and avoids depending on an off-screen guard tile.
    pixels = [[1] * 8 for _ in range(8)]
    for y, bits in enumerate(rows):
        for x in range(5):
            if bits & (1 << (4 - x)):
                pixels[y][x + 1] = 3
    return planar_tile(pixels)


def custom_tile(kind: str) -> bytes:
    px = [[1] * 8 for _ in range(8)]
    if kind == "solid":
        pass
    elif kind == "h":
        for x in range(8):
            px[3][x] = 2
    elif kind == "v":
        for y in range(8):
            px[y][3] = 2
    elif kind == "tl":
        for x in range(3, 8):
            px[3][x] = 2
        for y in range(3, 8):
            px[y][3] = 2
    elif kind == "tr":
        for x in range(0, 4):
            px[3][x] = 2
        for y in range(3, 8):
            px[y][3] = 2
    elif kind == "bl":
        for x in range(3, 8):
            px[3][x] = 2
        for y in range(0, 4):
            px[y][3] = 2
    elif kind == "br":
        for x in range(0, 4):
            px[3][x] = 2
        for y in range(0, 4):
            px[y][3] = 2
    elif kind == "pip":
        for y in range(2, 6):
            for x in range(2, 6):
                px[y][x] = 2
    else:
        raise ValueError(kind)
    return planar_tile(px)


def snes_color(rgb: str) -> int:
    rgb = rgb.removeprefix("#")
    r, g, b = (int(rgb[i : i + 2], 16) for i in (0, 2, 4))
    return (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10)


def encode_model(vertices: list[tuple[int, int, int]], edges: list[tuple[int, int]]) -> bytes:
    if len(vertices) > 31 or len(edges) > 63:
        raise ValueError("model exceeds renderer limits")
    out = bytearray((len(vertices), len(edges)))
    for x, y, z in vertices:
        if not all(-128 <= n <= 127 for n in (x, y, z)):
            raise ValueError("vertex outside signed-byte range")
        out.extend(struct.pack("bbbB", x, y, z, 0))
    for a, b in edges:
        if not (0 <= a < len(vertices) and 0 <= b < len(vertices)):
            raise ValueError("edge references an invalid vertex")
        out.extend((a, b))
    if len(out) & 1:
        out.append(0)
    return bytes(out)


def load_obj_wireframe(
    path: Path, target_radius: float = 48.0
) -> tuple[list[tuple[int, int, int]], list[tuple[int, int]]]:
    """Load OBJ vertices and visible face/line boundaries for the GSU renderer.

    OBJ's conventional Y-up coordinates become screen-friendly (X, -Y, Z),
    then the centered mesh is uniformly normalized and signed-byte quantized.
    """
    source_vertices: list[tuple[float, float, float]] = []
    edges: set[tuple[int, int]] = set()

    def vertex_index(token: str) -> int:
        raw = int(token.split("/", 1)[0])
        index = raw - 1 if raw > 0 else len(source_vertices) + raw
        if not 0 <= index < len(source_vertices):
            raise ValueError(f"{path}: vertex index {raw} is out of range")
        return index

    for line_number, raw_line in enumerate(path.read_text().splitlines(), 1):
        fields = raw_line.strip().split()
        if not fields or fields[0].startswith("#"):
            continue
        if fields[0] == "v":
            if len(fields) < 4:
                raise ValueError(f"{path}:{line_number}: malformed vertex")
            source_vertices.append(tuple(float(value) for value in fields[1:4]))
        elif fields[0] in {"f", "l"}:
            indices = [vertex_index(token) for token in fields[1:]]
            if len(indices) < 2:
                raise ValueError(f"{path}:{line_number}: malformed {fields[0]} record")
            if fields[0] == "f":
                pairs = zip(indices, indices[1:] + indices[:1])
            else:
                pairs = zip(indices, indices[1:])
            for first, second in pairs:
                if first != second:
                    edges.add(tuple(sorted((first, second))))

    if not source_vertices:
        raise ValueError(f"{path}: OBJ contains no vertices")
    if not edges:
        raise ValueError(f"{path}: OBJ contains no face or line edges")

    bounds = list(zip(*source_vertices))
    center = tuple((min(axis) + max(axis)) * 0.5 for axis in bounds)
    centered = [
        (x - center[0], -(y - center[1]), z - center[2])
        for x, y, z in source_vertices
    ]
    radius = max(math.sqrt(x * x + y * y + z * z) for x, y, z in centered)
    if radius == 0:
        raise ValueError(f"{path}: OBJ has zero spatial extent")

    scale = target_radius / radius
    vertices = [
        (round(x * scale), round(y * scale), round(z * scale))
        for x, y, z in centered
    ]
    if len(set(vertices)) != len(vertices):
        raise ValueError(f"{path}: signed-byte quantization merged two vertices")

    final_edges = sorted(edges)
    return vertices, final_edges


def make_models() -> dict[str, tuple[list[tuple[int, int, int]], list[tuple[int, int]]]]:
    cube_v = [
        (-32, -32, -32), (32, -32, -32), (32, 32, -32), (-32, 32, -32),
        (-32, -32, 32), (32, -32, 32), (32, 32, 32), (-32, 32, 32),
    ]
    cube_e = [
        (0, 1), (1, 2), (2, 3), (3, 0),
        (4, 5), (5, 6), (6, 7), (7, 4),
        (0, 4), (1, 5), (2, 6), (3, 7),
    ]

    # Integer approximation of an icosahedron: (0, ±1, ±phi), etc.
    a, b = 25, 41
    icosa_v = [
        (0, -a, -b), (0, -a, b), (0, a, -b), (0, a, b),
        (-a, -b, 0), (-a, b, 0), (a, -b, 0), (a, b, 0),
        (-b, 0, -a), (b, 0, -a), (-b, 0, a), (b, 0, a),
    ]
    distances = sorted(
        {
            (x1 - x2) ** 2 + (y1 - y2) ** 2 + (z1 - z2) ** 2
            for i, (x1, y1, z1) in enumerate(icosa_v)
            for x2, y2, z2 in icosa_v[i + 1 :]
        }
    )
    # Integer rounding splits the mathematically equal edge length across the
    # first two squared distances (2500 and 2562), six plus twenty-four edges.
    edge_distances = set(distances[:2])
    icosa_e = [
        (i, j)
        for i, (x1, y1, z1) in enumerate(icosa_v)
        for j, (x2, y2, z2) in enumerate(icosa_v[i + 1 :], i + 1)
        if (x1 - x2) ** 2 + (y1 - y2) ** 2 + (z1 - z2) ** 2 in edge_distances
    ]
    assert len(icosa_e) == 30

    # Original low-poly interceptor, designed specifically for this demo.
    raptor_v = [
        (0, 0, -56),       # 0 nose
        (0, -13, -8),      # 1 canopy crown
        (-13, 0, -10),     # 2 left forward fuselage
        (13, 0, -10),      # 3 right forward fuselage
        (0, 5, 34),        # 4 tail centre
        (-52, 5, 20),      # 5 left wing tip
        (52, 5, 20),       # 6 right wing tip
        (-22, 2, -12),     # 7 left wing root/front
        (22, 2, -12),      # 8 right wing root/front
        (-17, -20, 30),    # 9 left tail fin
        (17, -20, 30),     # 10 right tail fin
        (0, 16, 18),       # 11 lower keel
        (-15, 9, 31),      # 12 left engine
        (15, 9, 31),       # 13 right engine
    ]
    raptor_e = [
        (0, 1), (0, 2), (0, 3), (0, 11),
        (1, 2), (1, 3), (1, 4),
        (2, 3), (2, 4), (3, 4),
        (7, 2), (7, 5), (5, 12), (12, 4), (7, 12),
        (8, 3), (8, 6), (6, 13), (13, 4), (8, 13),
        (4, 9), (9, 12), (4, 10), (10, 13),
        (2, 11), (3, 11), (11, 12), (11, 13),
        (12, 13),
    ]

    statue_v, statue_e = load_obj_wireframe(
        Path(__file__).resolve().parents[1] / "assets/models/statue.obj",
        target_radius=54.0,
    )
    assert len(statue_v) == 21
    assert len(statue_e) == 40

    return {
        "cube": (cube_v, cube_e),
        "icosa": (icosa_v, icosa_e),
        "raptor": (raptor_v, raptor_e),
        "statue": (statue_v, statue_e),
    }


def tile_word(tile: int, palette: int = 0, priority: bool = True) -> int:
    return tile | (palette << 10) | ((1 if priority else 0) << 13)


def generate(output: Path) -> None:
    output.mkdir(parents=True, exist_ok=True)

    # Tile zero is transparent. Printable ASCII follows at a predictable offset.
    font_tiles = bytearray(16)
    for code in range(ASCII_FIRST, ASCII_LAST + 1):
        font_tiles.extend(glyph_tile(chr(code)))
    custom_ids: dict[str, int] = {}
    for kind in ("solid", "h", "v", "tl", "tr", "bl", "br", "pip"):
        custom_ids[kind] = len(font_tiles) // 16
        font_tiles.extend(custom_tile(kind))
    (output / "font_tiles.bin").write_bytes(font_tiles)

    # BG1 is the GSU bitmap: 20 tile columns by 16 rows in column-major order.
    # Tile 320 is an always-clear guard tile used outside the 160x128 viewport.
    bg1 = [tile_word(320, priority=False)] * (32 * 32)
    for row in range(16):
        for col in range(20):
            bg1[row * 32 + col] = tile_word(col * 16 + row, priority=False)
    (output / "bg1_map.bin").write_bytes(b"".join(struct.pack("<H", x) for x in bg1))

    # BG2 is an opaque instrument panel everywhere except the 160x128 viewport.
    # It therefore masks BG1's wrapped/guard area on cycle-accurate PPUs.
    bg2 = [tile_word(custom_ids["solid"], 0)] * (32 * 32)
    for row in range(5, 21):
        for col in range(1, 21):
            bg2[row * 32 + col] = 0

    def put_text(row: int, col: int, text: str, palette: int = 0) -> None:
        if not (0 <= row < 32 and 0 <= col <= 32 - len(text)):
            raise ValueError(f"text does not fit at {row},{col}: {text!r}")
        for i, ch in enumerate(text.upper()):
            code = ord(ch)
            if not ASCII_FIRST <= code <= ASCII_LAST:
                code = ord("?")
            tile = ASCII_TILE_BASE + code - ASCII_FIRST
            bg2[row * 32 + col + i] = tile_word(tile, palette)

    # Header and restrained instrumentation typography.
    put_text(1, 1, "SUPER FX / VECTOR LAB", palette=1)
    put_text(2, 1, "REAL SILICON  REAL ROM", palette=2)
    put_text(5, 23, "MODEL", palette=2)
    put_text(9, 23, "GEOMETRY", palette=2)
    put_text(14, 23, "GSU CLOCK", palette=2)
    put_text(15, 23, "21.4 MHZ", palette=3)
    put_text(17, 23, "RENDER", palette=2)
    put_text(23, 1, "L/R MODEL   D-PAD ROTATE", palette=2)
    put_text(25, 1, "A AUTO  X NODES  START PAUSE", palette=2)
    put_text(27, 1, "COPROCESSOR ONLINE", palette=1)

    # Pixel-perfect viewport frame: screen x=0..175, y=32..175.
    left, right, top, bottom = 0, 21, 4, 21
    bg2[top * 32 + left] = tile_word(custom_ids["tl"], 1)
    bg2[top * 32 + right] = tile_word(custom_ids["tr"], 1)
    bg2[bottom * 32 + left] = tile_word(custom_ids["bl"], 1)
    bg2[bottom * 32 + right] = tile_word(custom_ids["br"], 1)
    for col in range(left + 1, right):
        bg2[top * 32 + col] = tile_word(custom_ids["h"], 1)
        bg2[bottom * 32 + col] = tile_word(custom_ids["h"], 1)
    for row in range(top + 1, bottom):
        bg2[row * 32 + left] = tile_word(custom_ids["v"], 1)
        bg2[row * 32 + right] = tile_word(custom_ids["v"], 1)
    bg2[27 * 32 + 29] = tile_word(custom_ids["pip"], 1)
    (output / "bg2_map.bin").write_bytes(b"".join(struct.pack("<H", x) for x in bg2))

    palette = [0] * 256
    palette[0] = snes_color("#020611")
    # GSU bitmap palette. Entries 1..3 are replaced on model changes at runtime.
    palette[1] = snes_color("#0b3249")
    palette[2] = snes_color("#10b8d0")
    palette[3] = snes_color("#e6fbff")
    # Mode-0 BG2 starts at CGRAM index 32; each four-color palette is distinct.
    ui_palettes = [
        ("#020611", "#020611", "#1d7391", "#dcebf1"),
        ("#020611", "#020611", "#1dc4d8", "#66f3ff"),
        ("#020611", "#020611", "#23415c", "#607b91"),
        ("#020611", "#020611", "#cb7f2c", "#ffd27a"),
    ]
    for pal_index, colors in enumerate(ui_palettes):
        for color_index, color in enumerate(colors):
            palette[32 + pal_index * 4 + color_index] = snes_color(color)
    (output / "palette.bin").write_bytes(
        b"".join(struct.pack("<H", color) for color in palette)
    )

    sine = bytes(round(math.sin(i * math.tau / 256) * 127) & 0xFF for i in range(256))
    (output / "sine.bin").write_bytes(sine)

    models = make_models()
    manifest: dict[str, object] = {
        "font_tiles": len(font_tiles) // 16,
        "viewport": {"width": 160, "height": 128, "framebuffer_bytes": 5136},
        "models": {},
    }
    for name, (vertices, edges) in models.items():
        blob = encode_model(vertices, edges)
        (output / f"{name}.bin").write_bytes(blob)
        manifest["models"][name] = {
            "vertices": len(vertices),
            "edges": len(edges),
            "bytes": len(blob),
        }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    generate(args.output)
