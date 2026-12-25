.section .start,"ax"
.globl _start
_start:
    lui sp,16
    call play
    ebreak
