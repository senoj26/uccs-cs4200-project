# add/sub-less add/sub

li a0, 13
li a1, 15
jal ra, adder
ebreak


# adder: a0 = a0 + a1:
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