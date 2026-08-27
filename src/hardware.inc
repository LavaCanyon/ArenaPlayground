; SNES CPU-side hardware definitions used by Vector Lab.

; PPU
INIDISP     = $2100
OAMADDL     = $2102
BGMODE      = $2105
MOSAIC      = $2106
BG1SC       = $2107
BG2SC       = $2108
BG12NBA     = $210b
BG1HOFS     = $210d
BG1VOFS     = $210e
BG2HOFS     = $210f
BG2VOFS     = $2110
VMAIN       = $2115
VMADDL      = $2116
VMDATAL     = $2118
VMDATAH     = $2119
CGADD       = $2121
CGDATA      = $2122
TM          = $212c
TS          = $212d
CGWSEL      = $2130
CGADSUB     = $2131
COLDATA     = $2132
SETINI      = $2133

; CPU I/O and DMA
NMITIMEN    = $4200
MDMAEN      = $420b
HVBJOY      = $4212
JOY1L       = $4218
DMAP0       = $4300
BBAD0       = $4301
A1T0L       = $4302
A1B0        = $4304
DAS0L       = $4305

; GSU / Super FX CPU-visible registers
GSU_R15     = $301e
GSU_SFR     = $3030
GSU_CFGR    = $3037
GSU_SCBR    = $3038
GSU_CLSR    = $3039
GSU_SCMR    = $303a
GSU_VCR     = $303b
GSU_RAMBR   = $303c
GSU_PBR     = $3034

GSU_GO      = $20
GSU_RAN     = $08
GSU_RON     = $10
GSU_2BPP_H128 = $00

; Joypad bit layout after automatic polling ($4218)
JOY_B       = $8000
JOY_Y       = $4000
JOY_SELECT  = $2000
JOY_START   = $1000
JOY_UP      = $0800
JOY_DOWN    = $0400
JOY_LEFT    = $0200
JOY_RIGHT   = $0100
JOY_A       = $0080
JOY_X       = $0040
JOY_L       = $0020
JOY_R       = $0010

; Shared Game Pak RAM protocol
PARAM_MODEL     = $700000
PARAM_ANGLE_X   = $700002
PARAM_ANGLE_Y   = $700004
PARAM_FLAGS     = $700006
PARAM_FRAME     = $700008
FRAMEBUFFER     = $702000
FRAMEBUFFER_SIZE = $1410       ; 20*16 native 2bpp tiles plus one clear guard tile

BG1_MAP_VRAM    = $0000
BG2_MAP_VRAM    = $0400
BG1_CHARS_A     = $1000
BG1_CHARS_B     = $2000
BG2_CHARS       = $3000
BG1_CHAR_A_REG  = $01
BG1_CHAR_B_REG  = $02
BG2_CHAR_REG    = $30
