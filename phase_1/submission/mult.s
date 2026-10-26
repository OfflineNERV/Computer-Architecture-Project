.data
a: .word 22
b: .word 59
c: .word 0

.text
.globl main

main:
        lui t5, 0x10010 # Base address
        
        lw t1, 0(t5) #t1 = a
        lw t2, 4(t5) #t2 = b
        
        addi t0, zero, 0 # result = 0 
        addi t3, zero, 0 # loop counter = 0
        addi s1, zero, 32 # loop limit = 32

loop:
        andi t4, t2, 1  # rightmost bit check
        beq t4, zero, shift # skip shifting if bit is 0
        add t0, t0, t1 # running result
  
shift:
        slli t1, t1, 1 # shifts a to the left
        srli t2, t2, 1 # shifts b to the right
        addi t3, t3, 1 # loop++
        bltu t3, s1, loop # checks that loop limit is not reached
        sw t0, 8(t5) # stores final result in c
        addi a7, zero, 10 # sys_exit
        ecall
  