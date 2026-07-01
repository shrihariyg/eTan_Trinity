.section .text.start
.global _start

_start:
    /* Set stack pointer to end of RAM */
    li sp, 0x1000
    call main

1:  j 1b
