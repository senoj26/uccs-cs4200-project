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
        la   a3, sum # address of sum => a3 (output base)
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
        xor  t0, t0, t0
adder_loop:
        beq  a1, x0, adder_done
        and  t1, a0, a1
        xor  a0, a0, a1
        srli t2, t1, 31
        or   t0, t0, t2
        slli a1, t1, 1
        j    adder_loop
adder_done:
        or   a1, t0, x0
        jalr x0, 0(ra)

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

        # Preserve dimensions and output base. Input is contiguous row-major words.
        or   s0, a0, x0       # next matrix word
        or   s1, a1, x0       # nrow
        or   s2, a2, x0       # ncol
        or   s7, a3, x0       # output base
        xor  s9, s9, s9       # sticky DATA overflow flag

        # Initialize sum on EVERY call, including nrow == 0.
        xor  s3, s3, s3
        or   s6, s7, x0
zero_loop:
        bgeu s3, s2, zero_done
        sw   x0, 0(s6)
        or   a0, s6, x0
        ori  a1, x0, 4
        jal  ra, do_add
        or   s6, a0, x0
        or   a0, s3, x0
        ori  a1, x0, 1
        jal  ra, do_add
        or   s3, a0, x0
        j    zero_loop
zero_done:
        xor  s3, s3, s3       # row = 0
        beq  s2, x0, sum_columns_finish
row_loop:
        bgeu s3, s1, sum_columns_finish
        xor  s4, s4, s4       # column = 0
        or   s6, s7, x0
col_loop:
        bgeu s4, s2, row_done
        lw   a0, 0(s6)
        lw   a1, 0(s0)
        jal  ra, do_add
        sw   a0, 0(s6)
        or   s9, s9, a1       # retain every matrix-add carry

        or   a0, s0, x0
        ori  a1, x0, 4
        jal  ra, do_add
        or   s0, a0, x0
        or   a0, s6, x0
        ori  a1, x0, 4
        jal  ra, do_add
        or   s6, a0, x0
        or   a0, s4, x0
        ori  a1, x0, 1
        jal  ra, do_add
        or   s4, a0, x0
        j    col_loop
row_done:
        or   a0, s3, x0
        ori  a1, x0, 1
        jal  ra, do_add
        or   s3, a0, x0
        j    row_loop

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
