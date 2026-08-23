#!/usr/bin/env python3
"""Patch a headerless LoROM image with a canonical SNES checksum."""

from __future__ import annotations

import argparse
from pathlib import Path

HEADER = 0x7FC0
CHECKSUM_COMPLEMENT = HEADER + 0x1C
CHECKSUM = HEADER + 0x1E


def finalize(path: Path) -> None:
    rom = bytearray(path.read_bytes())
    if not rom or len(rom) & (len(rom) - 1):
        raise SystemExit(f"ROM size must be a non-zero power of two, got {len(rom)} bytes")
    if len(rom) < 0x8000:
        raise SystemExit("ROM is too small to contain a LoROM header")

    rom[CHECKSUM_COMPLEMENT : CHECKSUM + 2] = b"\x00\x00\x00\x00"
    # The four final checksum bytes always contribute 0x1fe to the byte sum:
    # checksum + (checksum XOR $ffff), considered as four individual bytes.
    checksum = (sum(rom) + 0x1FE) & 0xFFFF
    complement = checksum ^ 0xFFFF
    rom[CHECKSUM_COMPLEMENT : CHECKSUM_COMPLEMENT + 2] = complement.to_bytes(2, "little")
    rom[CHECKSUM : CHECKSUM + 2] = checksum.to_bytes(2, "little")
    path.write_bytes(rom)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("rom", type=Path)
    args = parser.parse_args()
    finalize(args.rom)
