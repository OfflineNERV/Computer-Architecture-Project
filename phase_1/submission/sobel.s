.data
a:      .word 10, 9, 9, 4, 0
        .word 0, 6, 6, 2, 2
        .word 5, 9, 8, 4, 3
        .word 7, 5, 5, 4, 3
        .word 8, 10, 8, 5, 0

gx:     .word -1, 0, 1
        .word -2, 0, 2
        .word -1, 0, 1

gy:     .word 1, 2, 1
        .word 0, 0, 0
        .word -1, -2, -1

c:      .word 0, 0, 0
        .word 0, 0, 0
        .word 0, 0, 0

.text
.globl main

main:
    lui  t0, 0x10010       # Data base
    addi s0, x0, 0         # output row = 0

output_row_loop:
    addi s1, x0, 0         # output column = 0

output_col_loop:
    addi s4, x0, 0         # gx accumulator
    addi s5, x0, 0         # gy accumulator
    addi s2, x0, 0         # kernel row = 0

kernel_row_loop:
    addi s3, x0, 0         # kernel column = 0

kernel_col_loop:
    # Load A[output_row + kernel_row]
    #       [output_col + kernel_col]
    add  t1, s0, s2        # source row

    # source_row * 5
    slli t2, t1, 2         # source_row * 4
    add  t2, t2, t1        # source_row * 5

    add  t3, s1, s3        # source column
    add  t2, t2, t3        # element index
    slli t2, t2, 2         # convert to byte offset
    add  t3, t0, t2
    lw   t4, 0(t3)         # t4 = source pixel

    # Kernel index = kernel_row * 3 + kernel_col
    slli t1, s2, 1         # kernel_row * 2
    add  t1, t1, s2        # kernel_row * 3
    add  t1, t1, s3
    slli t1, t1, 2         # convert to byte offset
    add  t2, t0, t1

    # gx begins at byte 100
    # gy begins at byte 136
    lw   t5, 100(t2)       # gx value
    lw   t6, 136(t2)       # gy value

    # Multiply pixel * gx
    add  a0, t4, x0        # multiplicand
    add  a1, t5, x0        # multiplier
    addi a2, x0, 0         # product
    addi a3, x0, 32

gx_multiply_loop:
    andi a4, a1, 1
    beq  a4, x0, gx_multiply_skip
    add  a2, a2, a0

gx_multiply_skip:
    slli a0, a0, 1
    srli a1, a1, 1
    addi a3, a3, -1
    bne  a3, x0, gx_multiply_loop

    add  s4, s4, a2        # gx accumulator += product

    # Multiply pixel * gy
    add  a0, t4, x0
    add  a1, t6, x0
    addi a2, x0, 0
    addi a3, x0, 32

gy_multiply_loop:
    andi a4, a1, 1
    beq  a4, x0, gy_multiply_skip
    add  a2, a2, a0

gy_multiply_skip:
    slli a0, a0, 1
    srli a1, a1, 1
    addi a3, a3, -1
    bne  a3, x0, gy_multiply_loop

    add  s5, s5, a2        # gy accumulator += product

    addi s3, s3, 1         # kernel column++
    addi t1, x0, 3
    blt  s3, t1, kernel_col_loop

    addi s2, s2, 1         # kernel row++
    addi t1, x0, 3
    blt  s2, t1, kernel_row_loop

    # C[row][column] = gx accumulator + gy accumulator
    add  t1, s4, s5

    # Output index = row * 3 + column
    slli t2, s0, 1
    add  t2, t2, s0
    add  t2, t2, s1
    slli t2, t2, 2

    # C begins at byte 172
    add  t3, t0, t2
    sw   t1, 172(t3)

    addi s1, s1, 1         # output column++
    addi t1, x0, 3
    blt  s1, t1, output_col_loop

    addi s0, s0, 1         # output row++
    addi t1, x0, 3
    blt  s0, t1, output_row_loop

done:
    addi a0, x0, 0
    addi a7, x0, 93
    ecall