.data
a:  .word 1, 2, 5, 7
    .word 3, 9, 2, 5
    .word 1, 9, 8, 2
    .word 4, 1, 6, 6
b:  .word 3, 4, 9, 2
    .word 1, 8, 7, 3
    .word 8, 9, 1, 2
    .word 6, 3, 7, 5
c:  .word 0, 0, 0, 0
    .word 0, 0, 0, 0
    .word 0, 0, 0, 0
    .word 0, 0, 0, 0

.text
.globl main

main:
        lui t3, 0x10010 #A base address
                
        lui t4, 0x10010 
        addi t4, t4, 64 #B base address with offset
        
        lui t5, 0x10010 
        addi t5, t5, 128 # #C base address offset

        addi t0, zero, 0 # m = 0 
        addi s1, zero, 4 # loop limit = 4
       
outer_loop:
	addi t1, zero, 0 # reset n 
	
middle_loop:
        addi t2, zero, 0 # reset k 
        addi t6, zero, 0 # reset sum
        
inner_loop:
	# index of A[m][k]
        slli s4, t0, 2 # s4 = m * 4
        add s4, s4, t2 # s4  = s4 + k
        
        slli s4, s4, 2 # s4 = s4 * 4 to get byte offset
        add s4, s4, t3 # add A base address
        lw s2, 0(s4) # load A[m][k]
        
        #index of B[k][n]
        slli s5, t2, 2 
        add s5, s5, t1
        
        slli s5, s5, 2 
        add s5, s5, t4
        lw s3, 0(s5)
        
        # initialize multiplication
        addi s6, zero, 0
        addi s8, zero, 0 
        addi s9, zero, 32 
        
multiply:
        andi s7, s3, 1 
        beq s7, zero, shift  
        add s8, s8, s2
        
shift:
        slli s2, s2, 1
        srli s3, s3, 1
        addi s6, s6, 1
        bltu s6, s9, multiply 
                     
        add t6, t6, s8 # add multiplication to running sum
        
        # k++
        addi t2, t2, 1
        bltu t2, s1, inner_loop
             
        #index of C[m][n]    
        slli s4, t0, 2 
        add s4, s4, t1 
        
        slli s4, s4, 2 
        add s4, s4, t5
        sw t6, 0(s4)   
           
        addi t1, t1, 1 # n++
        bltu t1, s1, middle_loop # do while n < 4
                
        addi t0, t0, 1 # m++
        bltu t0, s1, outer_loop # do while m < 4
                
        addi a7, zero, 10 #sys_exit
        ecall