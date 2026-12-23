.intel_syntax noprefix
.text
# The entry remains in .text; other units are separate sections in the
# native-template bootstrap only. Normal legacy/GNU and compiler-host
# assembly keep the original contiguous implementation.
.ifdef RUNTIME_LINK_PARTS
.macro RT_PART name
    .section .text.rt_\name,"ax"
rt_part_\name:
.endm
rt_part_entry:
.endif
.global _start
_start:
.ifdef NATIVE_TEMPLATE
    # Fixed five-byte rel32 jump; export offsets immediately after it.
    .byte 0xe9
    .long .Lnative_entry - . - 4
    .macro NATIVE_API name
        .long \name - _start
    .endm
    .include "runtime/native_exports.inc"
    .purgem NATIVE_API
.Lnative_entry:
.endif
    and rsp,-16
    call bjs_main
    cmp qword ptr [rip+live_records],0
    jne bjs_record_error
    cmp qword ptr [rip+live_arrays],0
    jne bjs_array_ownership_error
    cmp qword ptr [rip+live_strings],0
    jne bjs_ownership_error
    mov edi,eax
    jmp terminate
# rax holds value; internal routines preserve r12-r15, rbp.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_string
.endif
bjs_print_string:
    call bjs_write_string
    jmp print_newline
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_write_string
.endif
bjs_write_string:
    push r12
    mov r12,rax
    mov rsi,[rax+8]
    lea rdi,[rax+16]
    call write_out
    mov rax,r12
    call bjs_string_release
    pop r12
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_bool
.endif
bjs_print_bool:
    test rax,rax
    jz .Lfalse
    lea rdi,[rip+.Ltrue_text]
    mov esi,4
    jmp .Lprint_bool
.Lfalse:
    lea rdi,[rip+.Lfalse_text]
    mov esi,5
.Lprint_bool:
    call write_out
    jmp print_newline
.Ltrue_text: .ascii "true"
.Lfalse_text: .ascii "false"
.ifdef RUNTIME_LINK_PARTS
    RT_PART print_newline
.endif
print_newline:
    lea rdi,[rip+.Lnewline]
    mov esi,1
    jmp write_out
.Lnewline: .byte 10
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_int
.endif
bjs_print_int:
    call print_int_raw
    jmp print_newline
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_uint
.endif
bjs_print_uint:
    call print_uint_raw
    jmp print_newline
.ifdef RUNTIME_LINK_PARTS
    RT_PART print_uint_raw
.endif
print_uint_raw:
    push rbp
    mov rbp,rsp
    sub rsp,40
    lea rdi,[rbp]
    xor r8d,r8d
    jmp .Lint_digits
print_int_raw:
    push rbp
    mov rbp,rsp
    sub rsp,40
    lea rdi,[rbp]
    xor r8d,r8d
    test rax,rax
    jns .Lint_digits
    mov r8d,1
    neg rax
.Lint_digits:
    mov ecx,10
.Ldigit:
    xor edx,edx
    div rcx
    add dl,48
    dec rdi
    mov [rdi],dl
    test rax,rax
    jnz .Ldigit
    test r8d,r8d
    jz .Lint_write
    dec rdi
    mov byte ptr [rdi],45
.Lint_write:
    mov rsi,rbp
    sub rsi,rdi
    call write_out
    leave
    ret
# f32/f64: simple fixed-point decimal display (up to 6 fraction digits,
# truncates towards zero; explicitly reports magnitudes >= 10^12).
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_f32
.endif
bjs_print_f32:
    call bjs_string_from_f32
    jmp bjs_print_string
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_f64
.endif
bjs_print_f64:
    call bjs_string_from_f64
    jmp bjs_print_string
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_div_error
.endif
bjs_div_error:
    lea rdi,[rip+.Ldiv_text]
    mov esi,.Ldiv_end-.Ldiv_text
    call write_err
    mov edi,70
    jmp terminate
.Ldiv_text: .ascii "BitJS runtime error: invalid signed division\n"
.Ldiv_end:

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_udiv_error
.endif
bjs_udiv_error:
    lea rdi,[rip+.Ludiv_text]
    mov esi,.Ludiv_end-.Ludiv_text
    call write_err
    mov edi,70
    jmp terminate
.Ludiv_text: .ascii "BitJS runtime error: unsigned division by zero\n"
.Ludiv_end:

# Reject out-of-range and surrogate scalar values (including negative).
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_check_char
.endif
bjs_check_char:
    cmp rax,0x10ffff
    ja bjs_cast_error
    cmp eax,0xd800
    jb .Lchar_valid
    cmp eax,0xdfff
    jbe bjs_cast_error
.Lchar_valid:
    ret

# Encode char to UTF-8 for output, with one trailing newline.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_char
.endif
bjs_print_char:
    call bjs_string_from_char
    jmp bjs_print_string
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_from_char
.endif
bjs_string_from_char:
    call bjs_check_char
    push rbp
    mov rbp,rsp
    sub rsp,16
    mov edx,eax
    lea rdi,[rbp-4]
    mov esi,1
    cmp eax,0x80
    jb .Lpc_ascii
    cmp eax,0x800
    jb .Lpc_two
    cmp eax,0x10000
    jb .Lpc_three
    mov esi,4
    mov eax,edx
    and eax,63
    or eax,0x80
    mov [rdi+3],al
    shr edx,6
    mov eax,edx
    and eax,63
    or eax,0x80
    mov [rdi+2],al
    shr edx,6
    mov eax,edx
    and eax,63
    or eax,0x80
    mov [rdi+1],al
    shr edx,6
    or edx,0xf0
    jmp .Lpc_ascii
.Lpc_three:
    mov esi,3
    mov eax,edx
    and eax,63
    or eax,0x80
    mov [rdi+2],al
    shr edx,6
    mov eax,edx
    and eax,63
    or eax,0x80
    mov [rdi+1],al
    shr edx,6
    or edx,0xe0
    jmp .Lpc_ascii
.Lpc_two:
    mov esi,2
    mov eax,edx
    and eax,63
    or eax,0x80
    mov [rdi+1],al
    shr edx,6
    or edx,0xc0
.Lpc_ascii:
    mov [rdi],dl
    call str_from_buffer
    leave
    ret

# xmm0=binary64; ECX=width, EDX=unsigned. Round toward zero, trap for
# nonfinite/out-of-range. Binary32 is exactly widened by the caller.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_float_to_int
.endif
bjs_float_to_int:
    ucomisd xmm0,xmm0
    jp bjs_cast_error
    test edx,edx
    jnz .Lfti_unsigned
    movabs rax,0xc3e0000000000000 # -2^63
    movq xmm1,rax
    ucomisd xmm0,xmm1
    jb bjs_cast_error
    movabs rax,0x43e0000000000000 # +2^63 exclusive
    movq xmm1,rax
    ucomisd xmm0,xmm1
    jae bjs_cast_error
    cvttsd2si rax,xmm0
    dec ecx
    mov rdx,1
    shl rdx,cl
    neg rdx
    cmp rax,rdx
    jl bjs_cast_error
    not rdx
    cmp rax,rdx
    jg bjs_cast_error
    ret
.Lfti_unsigned:
    movabs rax,0xbff0000000000000 # -1, exclusive
    movq xmm1,rax
    ucomisd xmm0,xmm1
    jbe bjs_cast_error
    movabs rax,0x43f0000000000000 # 2^64 exclusive
    movq xmm1,rax
    ucomisd xmm0,xmm1
    jae bjs_cast_error
    movabs rax,0x43e0000000000000
    movq xmm1,rax
    ucomisd xmm0,xmm1
    jb .Lfti_low
    subsd xmm0,xmm1
    cvttsd2si rax,xmm0
    bts rax,63
    jmp .Lfti_range
.Lfti_low:
    cvttsd2si rax,xmm0
.Lfti_range:
    neg ecx
    and ecx,63
    mov rdx,-1
    shr rdx,cl
    cmp rax,rdx
    ja bjs_cast_error
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_cast_error
.endif
bjs_cast_error:
    lea rdi,[rip+.Lcast_text]
    mov esi,.Lcast_end-.Lcast_text
    call write_err
    mov edi,73
    jmp terminate
.Lcast_text: .ascii "BitJS runtime error: invalid numeric or char conversion\n"
.Lcast_end:


# Integer exponentiation by repeated squaring, modulo 2^64.
# RAX=base, RCX=nonnegative exponent. Width normalization follows at caller.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_pow64
.endif
bjs_pow64:
    mov rdx,rax
    mov eax,1
.Lpow64_loop:
    test rcx,rcx
    jz .Lpow64_end
    test cl,1
    jz .Lpow64_square
    imul rax,rdx
.Lpow64_square:
    imul rdx,rdx
    shr rcx,1
    jmp .Lpow64_loop
.Lpow64_end:
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_pow_error
.endif
bjs_pow_error:
    lea rdi,[rip+.Lpow_text]
    mov esi,.Lpow_text_end-.Lpow_text
    call write_err
    mov edi,75
    jmp terminate
.Lpow_text: .ascii "BitJS runtime error: negative integer exponent\n"
.Lpow_text_end:

# Process-lifetime storage (globals and statics) lives in a separate RW/NX OS allocation, not in the
# generated RX image. The entry wrapper initializes/drops typed slots.
# rax=total byte size, positive and 16-aligned.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_static_alloc
.endif
bjs_static_alloc:
    test rax,rax
    jle bjs_record_error
    test rax,15
    jnz bjs_record_error
    cmp qword ptr [rip+static_base],0
    jne bjs_record_error
    mov [rip+static_size],rax
    mov rdi,rax
    call os_alloc
    test rax,rax
    jz bjs_record_error
    mov [rip+static_base],rax
    ret

# rcx=aligned byte offset. Load (unretained) or store both ABI words.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_static_load
.endif
bjs_static_load:
    cmp rcx,[rip+static_ready]
    jae bjs_static_init_error
    mov r8,[rip+static_base]
    mov rax,[r8+rcx]
    mov rdx,[r8+rcx+8]
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_static_store
.endif
bjs_static_store:
    cmp rcx,[rip+static_ready]
    jae bjs_static_init_error
    mov r8,[rip+static_base]
    mov [r8+rcx],rax
    mov [r8+rcx+8],rdx
    ret
# Initializer publication must be strictly sequential.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_static_init_store
.endif
bjs_static_init_store:
    cmp rcx,[rip+static_ready]
    jne bjs_static_init_error
    cmp rcx,[rip+static_size]
    jae bjs_static_init_error
    mov r8,[rip+static_base]
    mov [r8+rcx],rax
    mov [r8+rcx+8],rdx
    add qword ptr [rip+static_ready],16
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_static_init_error
.endif
bjs_static_init_error:
    lea rdi,[rip+.Lstatic_init_text]
    mov esi,.Lstatic_init_text_end-.Lstatic_init_text
    call write_err
    mov edi,83
    jmp terminate
.Lstatic_init_text: .ascii "BitJS runtime error: global or static binding accessed before initialization\n"
.Lstatic_init_text_end:
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_static_free
.endif
bjs_static_free:
    mov rdi,[rip+static_base]
    mov rsi,[rip+static_size]
    call os_free
    test rax,rax
    jnz bjs_record_error
    mov qword ptr [rip+static_base],0
    mov qword ptr [rip+static_size],0
    mov qword ptr [rip+static_ready],0
    ret
