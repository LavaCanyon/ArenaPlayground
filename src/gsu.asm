; -----------------------------------------------------------------------------
; Vector Lab GSU program
; Genuine Super FX code: clears the native tiled framebuffer, transforms each
; model in fixed point, applies a low-cost perspective term, depth-cues edges,
; and rasterizes every line with integer Bresenham stepping.
; -----------------------------------------------------------------------------

.include "gsu_asm.inc"

; GSU-visible offsets in Game Pak RAM bank 0.
S_MODEL         = $0000
S_ANGLE_X       = $0002
S_ANGLE_Y       = $0004
S_FLAGS         = $0006
S_FRAME         = $0008

T_VERT_COUNT    = $0020
T_EDGE_COUNT    = $0022
T_VERTEX_PTR    = $0024
T_EDGE_PTR      = $0026
T_SIN_X         = $0028
T_COS_X         = $002a
T_SIN_Y         = $002c
T_COS_Y         = $002e
T_X_PTR         = $0030
T_Y_PTR         = $0032
T_Z_PTR         = $0034

X_ARRAY         = $0100
Y_ARRAY         = $0140
Z_ARRAY         = $0180
GSU_FRAMEBUFFER = $2000
GSU_FB_WORDS    = $0a08          ; $1410 bytes, including the clear guard tile

.segment "GSU_CODE"

GSU_Entry:
    ; Select $70:0000-$70:ffff and normal transparent PLOT behavior.
    g_ibt R0, $00
    g_ramb R0
    g_ibt R0, $00
    g_cmode R0

    ; Clear exactly the 160x128 viewport plus one tile used outside its window.
    g_iwt R7, GSU_FRAMEBUFFER
    g_iwt R5, GSU_FB_WORDS
    g_iwt R0, $0000
@clear_loop:
    g_storew R7, R0
    g_inc R7
    g_inc R7
    g_dec R5
    g_bne @clear_loop
    g_nop

    ; A subtle dotted floor/reference line, also rendered through hardware PLOT.
    g_ibt R0, 1
    g_color R0
    g_ibt R1, 8
    g_ibt R2, 116
    g_ibt R5, 19
@floor_loop:
    g_plot                         ; PLOT advances R1 once
    g_ibt R6, 7
    g_add R1, R1, R6             ; net stride = 8 pixels
    g_dec R5
    g_bne @floor_loop
    g_nop

    ; Resolve model ID to a structure in shared RAM.
    g_iwt R7, S_MODEL
    g_loadw R0, R7
    g_lob R0
    g_ibt R1, 1
    g_cmp R0, R1
    g_beq @select_icosa
    g_nop
    g_ibt R1, 2
    g_cmp R0, R1
    g_beq @select_raptor
    g_nop
    g_ibt R1, 3
    g_cmp R0, R1
    g_beq @select_statue
    g_nop
@select_cube:
    g_iwt R8, model_cube_data
    g_bra @model_selected
    g_nop
@select_icosa:
    g_iwt R8, model_icosa_data
    g_bra @model_selected
    g_nop
@select_raptor:
    g_iwt R8, model_raptor_data
    g_bra @model_selected
    g_nop
@select_statue:
    g_iwt R8, model_statue_data
@model_selected:

    ; Header: unsigned vertex count, unsigned edge count, then 4-byte vertices.
    g_loadb R5, R8
    g_lob R5
    g_inc R8
    g_loadb R6, R8
    g_lob R6
    g_inc R8
    g_iwt R7, T_VERT_COUNT
    g_storew R7, R5
    g_iwt R7, T_EDGE_COUNT
    g_storew R7, R6
    g_iwt R7, T_VERTEX_PTR
    g_storew R7, R8

    ; Look up signed Q1.7 sine/cosine coefficients inside Game Pak RAM.
    g_iwt R7, S_ANGLE_X
    g_loadw R0, R7
    g_lob R0
    g_iwt R6, gsu_sine_table
    g_add R6, R6, R0
    g_loadb R1, R6
    g_sex R1
    g_iwt R7, T_SIN_X
    g_storew R7, R1

    g_ibt R2, 64
    g_add R0, R0, R2
    g_lob R0
    g_iwt R6, gsu_sine_table
    g_add R6, R6, R0
    g_loadb R1, R6
    g_sex R1
    g_iwt R7, T_COS_X
    g_storew R7, R1

    g_iwt R7, S_ANGLE_Y
    g_loadw R0, R7
    g_lob R0
    g_iwt R6, gsu_sine_table
    g_add R6, R6, R0
    g_loadb R1, R6
    g_sex R1
    g_iwt R7, T_SIN_Y
    g_storew R7, R1

    g_ibt R2, 64
    g_add R0, R0, R2
    g_lob R0
    g_iwt R6, gsu_sine_table
    g_add R6, R6, R0
    g_loadb R1, R6
    g_sex R1
    g_iwt R7, T_COS_Y
    g_storew R7, R1

    ; Initialize the three independent projected-coordinate streams.
    g_iwt R7, T_X_PTR
    g_iwt R6, X_ARRAY
    g_storew R7, R6
    g_iwt R7, T_Y_PTR
    g_iwt R6, Y_ARRAY
    g_storew R7, R6
    g_iwt R7, T_Z_PTR
    g_iwt R6, Z_ARRAY
    g_storew R7, R6
    g_iwt R7, T_VERT_COUNT
    g_loadw R12, R7
    g_iwt R7, T_VERTEX_PTR
    g_loadw R8, R7

; Each vertex uses signed-byte object coordinates and Q1.7 rotation matrices.
@transform_vertex:
    g_loadb R3, R8                 ; object X
    g_sex R3
    g_inc R8
    g_loadb R4, R8                 ; object Y
    g_sex R4
    g_inc R8
    g_loadb R5, R8                 ; object Z
    g_sex R5
    g_inc R8
    g_inc R8                       ; structure pad byte
    g_iwt R7, T_VERTEX_PTR
    g_storew R7, R8

    ; Rotate around Y: xr=(x*cy+z*sy)>>7, zr=(z*cy-x*sy)>>7.
    g_iwt R7, T_COS_Y
    g_loadw R7, R7
    g_iwt R6, T_SIN_Y
    g_loadw R6, R6
    g_mul R8, R3, R7
    g_mul R10, R5, R6
    g_add R8, R8, R10
    g_asr_n R8, 7
    g_mul R10, R5, R7
    g_mul R3, R3, R6
    g_sub R10, R10, R3
    g_asr_n R10, 7

    ; Rotate around X: yr=(y*cx-zr*sx)>>7, z2=(y*sx+zr*cx)>>7.
    g_iwt R7, T_COS_X
    g_loadw R7, R7
    g_iwt R6, T_SIN_X
    g_loadw R6, R6
    g_mul R3, R4, R7
    g_mul R5, R10, R6
    g_sub R3, R3, R5
    g_asr_n R3, 7
    g_mul R4, R4, R6
    g_mul R5, R10, R7
    g_add R10, R4, R5
    g_asr_n R10, 7

    ; First-order perspective: p' = p - (p*z)/256. It is inexpensive,
    ; stable over this demo's depth range, and visibly separates near/far edges.
    g_mul R5, R8, R10
    g_asr_n R5, 8
    g_sub R8, R8, R5
    g_ibt R7, 80
    g_add R8, R8, R7

    g_mul R5, R3, R10
    g_asr_n R5, 8
    g_sub R3, R3, R5
    g_ibt R7, 64
    g_add R3, R3, R7

    ; Store projected X, Y, and transformed Z as word arrays.
    g_iwt R7, T_X_PTR
    g_loadw R6, R7
    g_storew R6, R8
    g_inc R6
    g_inc R6
    g_storew R7, R6

    g_iwt R7, T_Y_PTR
    g_loadw R6, R7
    g_storew R6, R3
    g_inc R6
    g_inc R6
    g_storew R7, R6

    g_iwt R7, T_Z_PTR
    g_loadw R6, R7
    g_storew R6, R10
    g_inc R6
    g_inc R6
    g_storew R7, R6

    g_iwt R7, T_VERTEX_PTR
    g_loadw R8, R7
    g_dec R12
    g_beq @transform_done
    g_nop
    g_jump @transform_vertex
@transform_done:
    ; R8 now points at the packed edge-index pairs.
    g_iwt R7, T_EDGE_PTR
    g_storew R7, R8
    g_iwt R7, T_EDGE_COUNT
    g_loadw R12, R7

; Fetch projected endpoints, select one of three depth colors, then draw.
@edge_loop:
    g_loadb R5, R8                  ; endpoint A index
    g_lob R5
    g_inc R8
    g_loadb R6, R8                  ; endpoint B index
    g_lob R6
    g_inc R8
    g_iwt R7, T_EDGE_PTR
    g_storew R7, R8
    g_add R5, R5, R5               ; word-array byte offsets
    g_add R6, R6, R6

    g_iwt R7, X_ARRAY
    g_add R7, R7, R5
    g_loadw R1, R7
    g_iwt R7, Y_ARRAY
    g_add R7, R7, R5
    g_loadw R2, R7
    g_iwt R7, X_ARRAY
    g_add R7, R7, R6
    g_loadw R3, R7
    g_iwt R7, Y_ARRAY
    g_add R7, R7, R6
    g_loadw R4, R7

    g_iwt R7, Z_ARRAY
    g_add R7, R7, R5
    g_loadw R7, R7                  ; depth A
    g_iwt R8, Z_ARRAY
    g_add R8, R8, R6
    g_loadw R8, R8                  ; depth B
    g_add R7, R7, R8

    g_iwt R0, 0
    g_cmp R7, R0
    g_bmi @edge_bright
    g_nop
    g_ibt R9, 24
    g_cmp R7, R9
    g_bge @edge_dim
    g_nop
@edge_mid:
    g_ibt R0, 2
    g_color R0
    g_bra @edge_color_ready
    g_nop
@edge_bright:
    g_ibt R0, 3
    g_color R0
    g_bra @edge_color_ready
    g_nop
@edge_dim:
    g_ibt R0, 1
    g_color R0
@edge_color_ready:
    g_jal DrawLine

    g_iwt R7, T_EDGE_PTR
    g_loadw R8, R7
    g_dec R12
    g_beq @edges_done
    g_nop
    g_jump @edge_loop
@edges_done:

    ; Optional 2x2 vertex markers, toggled by X on the controller.
    g_iwt R7, S_FLAGS
    g_loadw R0, R7
    g_and_imm R0, 1
    g_beq @nodes_done
    g_nop
    g_ibt R0, 3
    g_color R0
    g_iwt R8, X_ARRAY
    g_iwt R9, Y_ARRAY
    g_iwt R7, T_VERT_COUNT
    g_loadw R12, R7
@node_loop:
    g_loadw R1, R8
    g_loadw R2, R9
    g_plot
    g_plot
    g_dec R1
    g_dec R1
    g_inc R2
    g_plot
    g_plot
    g_inc R8
    g_inc R8
    g_inc R9
    g_inc R9
    g_dec R12
    g_bne @node_loop
    g_nop
@nodes_done:

    ; A shared monotonic counter lets the CPU-side HUD verify GSU progress.
    g_iwt R7, S_FRAME
    g_loadw R0, R7
    g_inc R0
    g_storew R7, R0

    ; STOP is padded for original GSU silicon as well as cycle-level emulators.
    g_nop
    g_nop
    g_stop
    g_nop

; -----------------------------------------------------------------------------
; Signed integer Bresenham line rasterizer
; Input: R1=x0, R2=y0, R3=x1, R4=y1, current COLOR register
; Clobbers R5-R10. R12 (edge loop count) is deliberately preserved.
; -----------------------------------------------------------------------------
DrawLine:
    ; dx=abs(x1-x0), sx=sign(x1-x0)
    g_sub R5, R3, R1
    g_bpl @dx_positive
    g_nop
    g_iwt R7, $ffff
    g_iwt R0, 0
    g_sub R5, R0, R5
    g_bra @dx_ready
    g_nop
@dx_positive:
    g_iwt R7, 1
@dx_ready:

    ; dy=-abs(y1-y0), sy=sign(y1-y0)
    g_sub R6, R4, R2
    g_bpl @dy_positive
    g_nop
    g_iwt R8, $ffff
    g_iwt R0, 0
    g_sub R6, R0, R6
    g_bra @dy_abs_ready
    g_nop
@dy_positive:
    g_iwt R8, 1
@dy_abs_ready:
    g_iwt R0, 0
    g_sub R6, R0, R6
    g_add R9, R5, R6              ; err = dx + dy

@line_loop:
    g_plot
    g_dec R1                       ; cancel PLOT's automatic X increment
    g_cmp R1, R3
    g_bne @line_step
    g_nop
    g_cmp R2, R4
    g_beq @line_done
    g_nop

@line_step:
    g_add R10, R9, R9             ; e2 = 2*err
    g_cmp R10, R6
    g_blt @skip_x
    g_nop
    g_add R9, R9, R6
    g_add R1, R1, R7
@skip_x:
    g_cmp R5, R10                  ; e2 <= dx  <=>  dx >= e2
    g_blt @skip_y
    g_nop
    g_add R9, R9, R5
    g_add R2, R2, R8
@skip_y:
    g_jump @line_loop

@line_done:
    g_ret

GSU_Code_End:
