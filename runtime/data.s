.bss
.balign 8
live_strings: .quad 0
live_arrays: .quad 0
live_records: .quad 0
# Program stdin: 4096-byte UTF-8 read-ahead, 1 MiB line scratch.
.balign 8
input_pos: .quad 0
input_len: .quad 0
input_eof: .byte 0
.balign 8
input_buffer: .zero 4096
input_line_buffer: .zero INPUT_LINE_MAX+4
.if WINDOWS
input_pending: .long 0
.balign 2
input_wide_buffer: .zero 1024
.endif
# Private exact decimal-to-binary64 workspaces, not owned strings.
.balign 8
input_float_num: .zero FLOAT_BIG_WORDS*8
input_float_den: .zero FLOAT_BIG_WORDS*8

# Statically declared class fields, process-lifetime owned storage.
.balign 8
static_base: .quad 0
static_size: .quad 0
static_ready: .quad 0
