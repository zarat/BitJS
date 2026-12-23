# A minimal PE32+ image, assembled as a flat file. File alignment equals
# section alignment; headers/text/data are separately protected by the loader.
.section .text
.intel_syntax noprefix
image_start:
.word 0x5a4d
.org 0x3c
.long pe_header-image_start
.org 0x80
pe_header:
.long 0x00004550
.word 0x8664,2
.long 0,0,0
.word 240,0x0023              # executable, large-address-aware, no relocations
.word 0x20b
.byte 0,0
.long data_start-text_start, image_end-data_start, 0
.long _start-image_start, text_start-image_start
.quad 0x140000000
.long 4096,4096
.word 6,0,0,0,6,0
.long 0,image_end-image_start,4096,0
.word 3,0x0100                # console subsystem, NX compatible
.quad 0x100000,0x1000,0x100000,0x1000
.long 0,16
.quad 0
.long import_table-image_start, import_end-import_table
.rept 10
.quad 0
.endr
.long iat_start-image_start, iat_end-iat_start
.rept 3
.quad 0
.endr
.ascii ".text\0\0\0"
.long data_start-text_start,text_start-image_start,data_start-text_start,text_start-image_start
.long 0,0
.word 0,0
.long 0x60000020
.ascii ".data\0\0\0"
.long image_end-data_start,data_start-image_start,image_end-data_start,data_start-image_start
.long 0,0
.word 0,0
.long 0xc0000040
.org 4096
text_start:
