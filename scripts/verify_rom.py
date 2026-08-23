#!/usr/bin/env python3
"""Structural checks for the generated Super FX cartridge image."""

from __future__ import annotations

import argparse
from pathlib import Path

HEADER = 0x7FC0


def fail(message: str) -> None:
    raise SystemExit(f"ROM verification failed: {message}")


def verify(path: Path) -> None:
    rom = path.read_bytes()
    if len(rom) != 256 * 1024:
        fail(f"expected 262144 bytes, found {len(rom)}")
    if len(rom) % 0x8000:
        fail("image has a copier header or a partial LoROM bank")

    title = rom[HEADER : HEADER + 21].decode("ascii", errors="replace")
    map_mode = rom[HEADER + 0x15]
    cart_type = rom[HEADER + 0x16]
    rom_size = rom[HEADER + 0x17]
    reset = int.from_bytes(rom[0x7FFC:0x7FFE], "little")
    complement = int.from_bytes(rom[HEADER + 0x1C : HEADER + 0x1E], "little")
    checksum = int.from_bytes(rom[HEADER + 0x1E : HEADER + 0x20], "little")

    if map_mode != 0x20:
        fail(f"map mode is ${map_mode:02x}, expected $20")
    if cart_type != 0x14:
        fail(f"cartridge type is ${cart_type:02x}, expected Super FX + RAM ($14)")
    if rom_size != 0x08:
        fail(f"ROM size code is ${rom_size:02x}, expected $08")
    if reset < 0x8000:
        fail(f"reset vector ${reset:04x} does not point into LoROM")
    if (checksum ^ complement) != 0xFFFF:
        fail("checksum and complement are not inverses")
    if (sum(rom) & 0xFFFF) != checksum:
        fail(
            f"header checksum ${checksum:04x} does not match byte sum "
            f"${sum(rom) & 0xffff:04x}"
        )

    print(
        f"OK  {path}  |  {len(rom) // 1024} KiB  |  {title.rstrip()}  |  "
        f"LoROM $20  |  GSU $14  |  checksum ${checksum:04X}"
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("rom", type=Path)
    args = parser.parse_args()
    verify(args.rom)
