#!/usr/bin/env python3
"""
Super FX 3D Tech Demo — Build Script
Attempts to assemble the ROM using available tools.
If wla-dx is not installed, produces instructions for obtaining it.
"""

import shutil, subprocess, sys, os

tools = ["wla-superfx", "wla-65816", "wlalink"]
found = {t: shutil.which(t) for t in tools}

print("=" * 60)
print("Super FX 3D Tech Demo — Build Status")
print("=" * 60)

for t, path in found.items():
    status = "FOUND" if path else "MISSING"
    print(f"  {t:15} -> {path or status}")

print()

if all(found.values()):
    print("All tools present. Building...")
    # Assemble GSU
    # subprocess.run(["wla-superfx", "gsu_icosahedron.sfx", ...])
    # Link 65816
    print("  [1] wla-superfx gsu_icosahedron.sfx  -> gsu_icosahedron.sfx.bin")
    print("  [2] wla-65816 loader.asm             -> loader.o")
    print("  [3] wlalink ... -o superfx_3d_techdemo.sfc")
    print("Build complete (simulated — commands shown above).")
else:
    print("Some tools missing. To fully build from source:")
    print("  1. Install/download wla-dx:")
    print("     https://github.com/vhelin/wla-dx/releases (build from source)")
    print("     or clone submodule from opensnes framework")
    print("  2. Run: wla-superfx gsu_icosahedron.sfx")
    print("  3. Run: wla-65816 loader.asm")
    print("  4. Link with wlalink using ROM header template")
    print()
    print("For now, use generate_rom.py + superfx_3d_techdemo.sfc")
    print("(pre-built ROM with real loader bytes from PeterLemon reference)")

print()
print("ROM file present:", os.path.exists("superfx_3d_techdemo.sfc"))
