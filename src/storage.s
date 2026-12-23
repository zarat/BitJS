# Zero-fill static storage; linker assigns the BSS section.
.bss
.balign 8
cursor: .quad 0
source_end: .quad 0
out_ptr: .quad 0
opt_level: .long 0
tok: .long 0
return_type: .long 0
tok_ptr: .quad 0
tok_len: .quad 0
tok_val: .quad 0
tok_high: .quad 0
tok_numtype: .long 0
literal_valid: .long 0
literal_value: .quad 0
array_literal_context: .long 0
.balign 8
float_literal_ptr: .quad 0
float_literal_len: .quad 0
float_literal_offset: .quad 0
float_literal_negative: .long 0
main_id: .quad 0
function_count: .quad 0
local_count: .quad 0
scope_depth: .quad 0
next_slot: .quad 0
frame_peak: .quad 0
label_id: .quad 0
loop_start: .quad 0
loop_end: .quad 0
loop_limit: .quad 0
expr_depth: .quad 0
unary_depth: .quad 0
statement_depth: .quad 0
# Dynamic pointer/byte-capacity vectors.
functions: .zero 16
locals: .zero 16
source: .zero 16
output: .zero 16
arena_next: .quad 0
arena_end: .quad 0
.balign 8
current_class: .quad 0  # nonzero only during class method definitions
class_pass: .long 0  # 1 signatures, 2 bodies
class_scan_depth: .long 0
decl_count: .quad 0
decls: .zero 16
.balign 8
array_type_count: .quad 0
array_types: .zero 16

# Class modifiers and ordered process-slot records (statics and globals).
.balign 8
class_flags: .long 0
current_method_flags: .long 0
static_fields: .zero 16
static_count: .quad 0

.balign 8
current_function: .quad 0

# File-scope bindings, also present in the ordered process-slot list.
.balign 8
globals: .zero 16
global_count: .quad 0

# Scratch for exact decimal conversion in both compiler paths.
.balign 8
input_float_num: .zero FLOAT_BIG_WORDS*8
input_float_den: .zero FLOAT_BIG_WORDS*8

.balign 8
function_index: .zero 24
decl_index: .zero 24
global_index: .zero 24
local_buckets: .zero 16
type_headers: .zero 24
decl_resolution_depth: .quad 0

.balign 8
ir_records: .zero 16
ir_count: .quad 0
