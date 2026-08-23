#!/usr/bin/env python3
with open('/tmp/peterlemon_snes/CHIP/GSU/2BPP/PlotLine/256x160/GSU2BPP256x160PlotLine.sfc', 'rb') as f:
    ref = f.read()

rom = bytearray(32768)
rom[:] = b'\x00' * 32768

# Header
header = bytearray(ref[0x7fc0:0x7fc0+32])
header[:21] = b'SUPERFX 3D TECHDEMO  '
rom[0x7fc0:0x7fc0+32] = header

# Loader at file 0 (SNES $8000)
loader = ref[0x0000:0x0200]
rom[0x0000:0x0200] = loader

# GSU placeholder at file 0x2000
rom[0x2000:0x2010] = bytes([
    0x55, 0x70, 0x28, 0x00, 0xA0, 0x00, 0xC5, 0x08,
    0xF0, 0x00, 0xF0, 0x00, 0x01, 0x00, 0x00,
])

# End marker (small, fits at end)
marker = b'TECHDEMO'
rom[-len(marker):] = marker

# Vectors at 0x7ffa
rom[0x7ffa:] = bytes([0x00, 0x80, 0x00, 0x80, 0x00, 0x80])

with open('superfx_3d_techdemo.sfc', 'wb') as f:
    f.write(bytes(rom))

print('ROM rebuilt:', len(rom), 'bytes')
print('Name:', rom[0x7fc0:0x7fc0+21])
