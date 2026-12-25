ENTRY(_start)
SECTIONS {
 /DISCARD/ : { *(.eh_frame*) *(.note*) }
 . = 0;
 .text : { KEEP(*(.start)) *(.text*) }
 .rodata : { *(.rodata*) }
 .data : { *(.sdata*) *(.data*) }
 .bss : { *(.sbss*) *(.bss*) }
}
