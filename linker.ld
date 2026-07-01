MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 0x1000 /* 4KB */
}

SECTIONS
{
    .text :
    {
        *(.text.start)
        *(.text)
        *(.text.*)
    } > RAM

    .data :
    {
        *(.data)
        *(.data.*)
        *(.rodata)
        *(.rodata.*)
        *(.sdata)
        *(.sdata.*)
    } > RAM

    .bss :
    {
        *(.bss)
        *(.bss.*)
        *(.sbss)
        *(.sbss.*)
    } > RAM

    . = ALIGN(4);
    _end = .;
}
