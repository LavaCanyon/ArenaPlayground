; Generated assets. Run `make assets` to recreate every binary below.

.segment "RODATA0"

model_name_ptrs:
    .word model_name_cube, model_name_icosa, model_name_raptor, model_name_statue
model_geometry_ptrs:
    .word model_geometry_cube, model_geometry_icosa, model_geometry_raptor
    .word model_geometry_statue

model_name_cube:        .byte "CUBE     "
model_name_icosa:       .byte "ICOSA    "
model_name_raptor:      .byte "RAPTOR   "
model_name_statue:      .byte "STATUE   "
model_geometry_cube:    .byte "08V  12E "
model_geometry_icosa:   .byte "12V  30E "
model_geometry_raptor:  .byte "14V  29E "
model_geometry_statue:  .byte "21V  40E "

mode_auto_text:         .byte "AUTO SPIN"
mode_manual_text:       .byte "MANUAL   "
nodes_on_text:          .byte "NODES ON "
nodes_off_text:         .byte "NODES OFF"
running_text:           .byte "RUNNING  "
paused_text:            .byte "PAUSED   "

; Three BGR555 entries (depth, body, highlight) per model.
model_colors:
    ; cyan / ice
    .word $2484, $4ee2, $7fff
    ; violet / rose
    .word $2488, $5d5a, $7f5f
    ; green / amber
    .word $14c4, $32ea, $6b7f
    ; magenta / pink (STATUE)
    .word $2449, $54fc, $7b5f

.segment "RODATA"

bg1_map:
    .incbin "generated/bg1_map.bin"
bg1_map_end:

bg2_map:
    .incbin "generated/bg2_map.bin"
bg2_map_end:

font_tiles:
    .incbin "generated/font_tiles.bin"
font_tiles_end:

initial_palette:
    .incbin "generated/palette.bin"
initial_palette_end:

.segment "GSUDATA"

gsu_sine_table:
    .incbin "generated/sine.bin"

model_cube_data:
    .incbin "generated/cube.bin"

model_icosa_data:
    .incbin "generated/icosa.bin"

model_raptor_data:
    .incbin "generated/raptor.bin"

model_statue_data:
    .incbin "generated/statue.bin"

gsu_data_end:
