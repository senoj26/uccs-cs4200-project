# RV32I unsigned column sums. Standalone QtRVSim source.
# API: a0=matrix base, a1=nrow, a2=ncol, a3=output base.
# Returns a0=1 if ANY data addition carried, else 0; results wrap mod 2^32.
# Nonnegative dimensions, valid aligned disjoint buffers; output has ncol words.
# Preserves sp, ra, s0-s11. a*/t* are caller-saved.
# Only stack adjustments use addi in software functions. Runner la/li are outside.
.text
.globl main
main:
        la   sp, stack_top
        andi sp, sp, -16     # keep stack aligned to 16 bytes
        la   a0, test_array
        xor  a1, a1, a1 # clear a1
        ori  a1, 2 # set a1 = nrow = 2
        xor  a2, a2, a2 # set a2 = ncol = 3
        ori  a2, 3
        la   a3, sum
benchmark_start:
        ebreak # lets us read the address of sum from a3
        jal  ra, sum_columns # call sum_columns
benchmark_end:
        ebreak
halt:
        j    halt

# do_add(a0, a1) -> a0: low 32-bit sum, a1: unsigned carry-out (0/1).
# Caller-saved: t0-t2, a0-a1. No signed-overflow interpretation.
# adder is retained as an alias for the original entry point.
# Implemented as an iterative carry-propogation adder
do_add:
adder:
        xor  t0, t0, t0         # clear t0 so we can use it for overflow flag.
        		        # can't use li as it aliases to addi. xor with itself returns 0
adder_loop:
        beq  a1, x0, adder_done   # no carry left -> finished
        and  t1, a0, a1         # carry bits (finds where both are 1, which is when we have a carry)
        xor  a0, a0, a1         # partial sum (sets every sum bit, just like above sets every carry bit)
        srli t2, t1, 31         # place msb of t1 in t2
        or   t0, t0, t2         # if msb we just set is 1, overflow occurred. set the overflow flag, t0, to match.
        slli a1, t1, 1          # carry moves up one bit
        j    adder_loop
adder_done:
        or   a1, t0, x0         # copy overflow flag, t0, into a1 for return (or with 0 passes value of t0 through)
        jalr x0, 0(ra)		   # return to the caller, we are done.
		
# ------------------------------------------------------------
# sum_columns
#   s0 = pointer to matrix[0][i]     
#   s1 = nrow        
#   s2 = ncol        
#   s3 = i   
#   s4 = k
#   s5 = running sum
#   s6 = pointer to matrix[k][i]
#   s7 = pointer to sum[i]
#   s8 = row stride in bytes (ncol*4)
#   s9 = accumulated overflow flag
# ------------------------------------------------------------
sum_columns:
        # save ra/s registers from caller
        addi sp, sp, -48
        sw   ra, 44(sp)
        sw   s0, 40(sp)
        sw   s1, 36(sp)
        sw   s2, 32(sp)
        sw   s3, 28(sp)
        sw   s4, 24(sp)
        sw   s5, 20(sp)
        sw   s6, 16(sp)
        sw   s7, 12(sp)
        sw   s8, 8(sp)
        sw   s9, 4(sp)

        # preserve arguments
        or   s0, a0, x0
        or   s1, a1, x0
        or   s2, a2, x0
        or   s7, a3, x0
        
        # setup other vars
        slli s8, s2, 2  # calculate ncol (s2) * 4, which is the number of bytes per row
        xor  s9, s9, s9 # clear s9 to store error flag
        xor  s3, s3, s3 # i = 0

col_loop:
        bgeu s3, s2, sum_columns_finish # while (i < ncol) continue, otherwise jump to sum_columns_finish

        xor  s5, s5, s5 # sum = 0
        xor  s4, s4, s4 # k = 0
        or   s6, s0, x0 # set pointer to row 0, column j as defined in s0

row_loop:
        bgeu s4, s1, row_done # while (k < nrow) continue, otherwise jump to row_done
        
        lw   a1, 0(s6) # get matrix data at s6
        or   a0, s5, x0 # store current sum in a0
        
        jal  ra, do_add # add new matrix data to current sum in a0, result saved to a0
        
        or   s5, a0, x0 # copy new sum into s5
        or   s9, s9, a1 # copy overflow flag into s9

        # increment k
        or   a0, s4, x0 # load k into a0
        ori  a1, x0, 1 # load 1 into a1
        jal  ra, do_add
        or   s4, a0, x0 # place newly calculated k where it belongs in s4

        # increment row
        or   a0, s6, x0 # load pointer into a0
        or   a1, s8, x0 # load bytes per row into a1
        jal  ra, do_add
        or   s6, a0, x0 # save result to s6

        j    row_loop

row_done:
        sw   s5, 0(s7) # save running sum (s5) to row[column pointer (s7)]

        # increment column pointer (s7)
        or   a0, s7, x0 # load pointer value into a0
        ori  a1, x0, 4 # load 4 (increment amount) into a1
        jal  ra, do_add
        or   s7, a0, x0 # save result back to s7

        # increment column pointer (same process as above)
        or   a0, s0, x0
        ori  a1, x0, 4 
        jal  ra, do_add
        or   s0, a0, x0

        # increment i
        or   a0, s3, x0
        ori  a1, x0, 1
        jal  ra, do_add
        or   s3, a0, x0
        
        j    col_loop

sum_columns_finish:
        or   a0, s9, x0 # save error flag to return register
        
        # restore ra/s registers from caller
        lw   ra, 44(sp)
        lw   s0, 40(sp)
        lw   s1, 36(sp)
        lw   s2, 32(sp)
        lw   s3, 28(sp)
        lw   s4, 24(sp)
        lw   s5, 20(sp)
        lw   s6, 16(sp)
        lw   s7, 12(sp)
        lw   s8, 8(sp)
        lw   s9, 4(sp)
        addi sp, sp, 48
        
        jr   ra # return

.data
test_array:
        .word 0, 1, 2, 1, 2, 3
sum:
        .space 12
stack:
        .space 4096
stack_top:
