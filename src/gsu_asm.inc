; Minimal ca65 macro layer for the GSU-1/Super FX instruction set.
; This project intentionally defines only the opcodes its renderer uses.
; Branches and jumps have one delay slot; call sites make that slot explicit.

.setcpu "none"

R0  = 0
R1  = 1
R2  = 2
R3  = 3
R4  = 4
R5  = 5
R6  = 6
R7  = 7
R8  = 8
R9  = 9
R10 = 10
R11 = 11
R12 = 12
R13 = 13
R14 = 14
R15 = 15

.macro g_stop
    .byte $00
.endmacro

.macro g_nop
    .byte $01
.endmacro

.macro g_cache
    .byte $02
.endmacro

.macro g_to reg
    .byte $10 + reg
.endmacro

.macro g_with reg
    .byte $20 + reg
.endmacro

.macro g_from reg
    .byte $b0 + reg
.endmacro

.macro g_iwt reg, value
    .byte $f0 + reg
    .word .loword(value)
.endmacro

.macro g_ibt reg, value
    .byte $a0 + reg
    .byte .lobyte(value)
.endmacro

.macro g_mov dst, src
    ; WITH src / TO dst forms the non-flag-setting MOVE instruction.
    g_with src
    g_to dst
.endmacro

.macro g_add dst, left, right
    g_to dst
    g_from left
    .byte $50 + right
.endmacro

.macro g_sub dst, left, right
    g_to dst
    g_from left
    .byte $60 + right
.endmacro

.macro g_mul dst, left, right
    ; Signed low-byte multiply, producing a signed 16-bit result.
    g_to dst
    g_from left
    .byte $80 + right
.endmacro

.macro g_cmp left, right
    g_from left
    .byte $3f                 ; ALT3 turns SUB into CMP
    .byte $60 + right
.endmacro

.macro g_and_imm reg, value
    .assert value >= 1 && value <= 15, error, "GSU immediate AND is limited to 1..15"
    g_with reg
    .byte $3e                 ; ALT2 selects immediate logical operands
    .byte $70 + value         ; $71 is AND #1
.endmacro

.macro g_inc reg
    .byte $d0 + reg
.endmacro

.macro g_dec reg
    .byte $e0 + reg
.endmacro

.macro g_asr reg
    g_with reg
    .byte $96
.endmacro

.macro g_asr_n reg, count
    .repeat count
        g_asr reg
    .endrepeat
.endmacro

.macro g_sex reg
    g_with reg
    .byte $95
.endmacro

.macro g_lob reg
    g_with reg
    .byte $9e
.endmacro

.macro g_loadb dst, pointer
    .assert pointer <= R11, error, "LDB pointer must be R0..R11"
    g_with dst
    .byte $3d                 ; ALT1 selects byte access
    .byte $40 + pointer
.endmacro

.macro g_loadw dst, pointer
    .assert pointer <= R11, error, "LDW pointer must be R0..R11"
    g_with dst
    .byte $40 + pointer
.endmacro

.macro g_storeb pointer, src
    .assert pointer <= R11, error, "STB pointer must be R0..R11"
    g_with src
    .byte $3d                 ; ALT1 selects byte access
    .byte $30 + pointer
.endmacro

.macro g_storew pointer, src
    .assert pointer <= R11, error, "STW pointer must be R0..R11"
    g_with src
    .byte $30 + pointer
.endmacro

.macro g_color reg
    g_with reg
    .byte $4e
.endmacro

.macro g_cmode reg
    g_with reg
    .byte $3d
    .byte $4e
.endmacro

.macro g_ramb reg
    g_with reg
    .byte $3e
    .byte $df
.endmacro

.macro g_plot
    .byte $4c
.endmacro

.macro g_branch opcode, target
    ; Keep the internal anchor cheap-local so it does not change the caller's
    ; cheap-local-label scope.
    .local @next
    .byte opcode
    .byte <(target - @next)
@next:
.endmacro

.macro g_bra target
    g_branch $05, target
.endmacro

.macro g_bge target
    g_branch $06, target
.endmacro

.macro g_blt target
    g_branch $07, target
.endmacro

.macro g_bne target
    g_branch $08, target
.endmacro

.macro g_beq target
    g_branch $09, target
.endmacro

.macro g_bpl target
    g_branch $0a, target
.endmacro

.macro g_bmi target
    g_branch $0b, target
.endmacro

.macro g_bcc target
    g_branch $0c, target
.endmacro

.macro g_bcs target
    g_branch $0d, target
.endmacro

.macro g_jump target
    g_iwt R15, target
    g_nop                     ; jump delay slot
.endmacro

.macro g_jal target
    .byte $94                 ; LINK #4
    g_iwt R15, target
    g_nop                     ; jump delay slot
.endmacro

.macro g_ret
    .byte $9b                 ; JMP R11
    g_nop                     ; jump delay slot
.endmacro
