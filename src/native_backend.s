# Closed-world x86-64 encoder for the BitJS frontend's internal assembly IR.
# Not a general-purpose assembler. No external process, no executable scratch memory.
# All emitted code is written to a file; buffers in this compiler are RW/NX.
.text
.equ NB_IMM32,1
.equ NB_IMM64,2
.equ NB_NEG32,3
.equ NB_REL32,4
.equ NB_FRAME,5
.equ NB_XSAVE,6

# RDI input, RSI zero-terminated prefix; RAX=end or zero.
nb_prefix:
    mov rax,rdi
.Lnp:
    mov dl,[rsi]
    test dl,dl
    jz .Lnp_yes
    cmp dl,[rax]
    jne .Lnp_no
    inc rsi
    inc rax
    jmp .Lnp
.Lnp_no:
    xor eax,eax
.Lnp_yes:
    ret

# RDI decimal digit span, RAX uint64, RDX first non-digit. Overflow checked.
nb_uint:
    mov rcx,rdi
    xor eax,eax
    movzx esi,byte ptr [rcx]
    sub esi,48
    cmp esi,9
    ja nb_bad
.Lnu_digit:
    mov r8d,10
    mul r8
    test rdx,rdx
    jnz nb_bad
    add rax,rsi
    jc nb_bad
    inc rcx
    movzx esi,byte ptr [rcx]
    sub esi,48
    cmp esi,9
    jbe .Lnu_digit
    mov rdx,rcx
    ret

# Parse a frontend label name and locate its cell. Return cell RAX, end RDX.
# Numeric local definitions/forward references are handled separately.
nb_slot:
    push rbx
    mov rbx,rdi
    lea rsi,[rip+.Lnb_label_frame]
    call nb_prefix
    test rax,rax
    jnz .Lns_frame
    mov rdi,rbx
    lea rsi,[rip+.Lnb_label_func]
    call nb_prefix
    test rax,rax
    jnz .Lns_func
    mov rdi,rbx
    lea rsi,[rip+.Lnb_label_block]
    call nb_prefix
    test rax,rax
    jz nb_bad
    mov rbx,[rip+nb_blocks]
    mov rdi,[rip+label_id]
    jmp .Lns_num
.Lns_frame:
    mov rbx,[rip+nb_frames]
    mov rdi,[rip+function_count]
    jmp .Lns_num
.Lns_func:
    mov rbx,[rip+nb_funcs]
    mov rdi,[rip+function_count]
.Lns_num:
    push rdi
    mov rdi,rax
    call nb_uint
    pop rdi
    cmp rax,rdi
    jae nb_bad
    lea rax,[rbx+rax*8]
    pop rbx
    ret

# eax=local numeric label group, rdx=occurrence index.
nb_numeric_cell:
    push rdx
    shl rax,4
    lea rdi,[rip+nb_nums]
    add rdi,rax
    lea rsi,[rdx+1]
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    pop rdx
    lea rax,[rax+rdx*8]
    ret

# RDI label reference, RAX = address relative to user section, RDX=end.
nb_symbol:
    push rbx
    push r12
    mov rbx,rdi
    cmp byte ptr [rdi],'.'
    je .Lny_symbol
    movzx eax,byte ptr [rdi]
    sub eax,49
    cmp eax,1
    ja .Lny_runtime
    cmp byte ptr [rdi+1],'f'
    jne nb_bad
    lea rcx,[rip+nb_num_counts]
    mov rcx,[rcx+rax*8]
    mov rdx,rcx
    call nb_numeric_cell
    lea rdx,[rbx+2]
    jmp .Lny_cell
.Lny_symbol:
    call nb_slot
.Lny_cell:
    cmp dword ptr [rip+nb_pass],1
    je .Lny_dummy
    mov rax,[rax]
    test rax,rax
    jz nb_bad
    dec rax
    jmp .Lny_return
.Lny_dummy:
    xor eax,eax
    jmp .Lny_return
.Lny_runtime:
    lea r12,[rip+nb_runtime_names]
    xor ecx,ecx
.Lny_name:
    cmp byte ptr [r12],0
    je nb_bad
    push rcx
    mov rdi,rbx
    mov rsi,r12
    call nb_prefix
    pop rcx
    test rax,rax
    jnz .Lny_found
.Lny_skip:
    cmp byte ptr [r12],0
    lea r12,[r12+1]
    jne .Lny_skip
    inc ecx
    jmp .Lny_name
.Lny_found:
    # All runtime references are a complete line, not a prefix of another name.
    cmp byte ptr [rax],0
    jne .Lny_skip
    mov rdx,rax
    cmp dword ptr [rip+nb_pass],1
    jne .Lny_lookup
    lea rax,[rip+nb_rt_used_exports]
    mov byte ptr [rax+rcx],1
.Lny_lookup:
    mov rax,[rip+nb_exports]
    movsxd rax,dword ptr [rax+rcx*4]
    test rax,rax
    jz nb_bad
    add rax,[rip+nb_runtime_delta]
.Lny_return:
    pop r12
    pop rbx
    ret

# RAX cell, RCX value; pass 1 define once; pass 2 verify identical layout.
nb_define:
    inc rcx
    cmp dword ptr [rip+nb_pass],1
    jne .Lnd_verify
    cmp qword ptr [rax],0
    jne nb_bad
    mov [rax],rcx
    ret
.Lnd_verify:
    cmp [rax],rcx
    jne nb_bad
    ret

# Native machine code writer. R14 = beginning of generated section, R15 = cursor.
# RDI current zero-terminated line; all dynamic patterns carry explicit patch kind.
nb_line:
    push rbx
    push r12
    push r13
    mov rbx,rdi
.Lnl_trim:
    cmp byte ptr [rbx],32
    jne .Lnl_tab
    inc rbx
    jmp .Lnl_trim
.Lnl_tab:
    cmp byte ptr [rbx],9
    jne .Lnl_start
    inc rbx
    jmp .Lnl_trim
.Lnl_start:
    cmp byte ptr [rbx],0
    je .Lnl_done
    cmp byte ptr [rbx],'.'
    jne .Lnl_numeric
    cmp byte ptr [rbx+1],'L'
    jne .Lnl_directives
    mov rdi,rbx
    call nb_slot
    cmp byte ptr [rdx],':'
    jne nb_bad
    mov rcx,r15
    sub rcx,r14
    call nb_define
    lea rbx,[rdx+1]
    jmp .Lnl_trim
.Lnl_numeric:
    movzx eax,byte ptr [rbx]
    sub eax,49
    cmp eax,1
    ja .Lnl_fixed
    cmp byte ptr [rbx+1],':'
    jne .Lnl_fixed
    lea rcx,[rip+nb_num_counts]
    mov rdx,[rcx+rax*8]
    inc qword ptr [rcx+rax*8]
    call nb_numeric_cell
    mov rcx,r15
    sub rcx,r14
    call nb_define
    add rbx,2
    jmp .Lnl_trim

.Lnl_directives:
    mov rdi,rbx
    lea rsi,[rip+.Lnb_align]
    call nb_prefix
    test rax,rax
    jz .Lnl_byte
    cmp byte ptr [rax],0
    jne nb_bad
    mov rcx,r15
    sub rcx,r14
    neg rcx
    and ecx,7
    xor eax,eax
    mov rdi,r15
    rep stosb
    mov r15,rdi
    jmp .Lnl_done
.Lnl_byte:
    mov rdi,rbx
    lea rsi,[rip+.Lnb_byte]
    call nb_prefix
    test rax,rax
    jz .Lnl_quad
    mov rdi,rax
    call nb_uint
    cmp rax,255
    ja nb_bad
    cmp byte ptr [rdx],0
    jne nb_bad
    mov [r15],al
    inc r15
    jmp .Lnl_done
.Lnl_quad:
    mov rdi,rbx
    lea rsi,[rip+.Lnb_quad]
    call nb_prefix
    test rax,rax
    jz .Lnl_float
    mov rdi,rax
    cmp word ptr [rdi],0x312d # -1
    jne .Lnl_difference
    cmp byte ptr [rdi+2],0
    jne nb_bad
    mov rax,-1
    jmp .Lnl_qwrite
.Lnl_difference:
    cmp byte ptr [rdi],48
    jb .Lnl_label_difference
    cmp byte ptr [rdi],57
    ja .Lnl_label_difference
    call nb_uint
    cmp byte ptr [rdx],0
    jne nb_bad
    jmp .Lnl_qwrite
.Lnl_label_difference:
    call nb_symbol
    mov r12,rax
    cmp byte ptr [rdx],'-'
    jne nb_bad
    lea rdi,[rdx+1]
    call nb_symbol
    cmp byte ptr [rdx],0
    jne nb_bad
    sub r12,rax
    mov rax,r12
.Lnl_qwrite:
    mov [r15],rax
    add r15,8
    jmp .Lnl_done
.Lnl_float:
    mov rdi,rbx
    lea rsi,[rip+.Lnb_float]
    call nb_prefix
    mov r12d,32
    test rax,rax
    jnz .Lnl_decimal
    mov rdi,rbx
    lea rsi,[rip+.Lnb_double]
    call nb_prefix
    mov r12d,64
    test rax,rax
    jz .Lnl_set
.Lnl_decimal:
    xor eax,eax
    cmp dword ptr [rip+nb_pass],1 # layout only
    je .Lnl_float_write
    mov rdi,rbx
    lea rsi,[rip+.Lnb_double]
    cmp r12d,64
    je .Lnl_decimal_start
    lea rsi,[rip+.Lnb_float]
.Lnl_decimal_start:
    call nb_prefix
    mov rdi,rax
    mov rsi,rax
.Lnl_decimal_end:
    cmp byte ptr [rsi],0
    je .Lnl_decimal_call
    inc rsi
    jmp .Lnl_decimal_end
.Lnl_decimal_call:
    mov edx,r12d
    call bjs_decimal_span
.Lnl_float_write:
    cmp r12d,32
    jne .Lnl_f64
    mov [r15],eax
    add r15,4
    jmp .Lnl_done
.Lnl_f64:
    mov [r15],rax
    add r15,8
    jmp .Lnl_done
.Lnl_set:
    mov rdi,rbx
    lea rsi,[rip+.Lnb_main]
    call nb_prefix
    test rax,rax
    jz .Lnl_frame_set
    mov rdi,rax
    call nb_symbol
    cmp byte ptr [rdx],0
    jne nb_bad
    cmp dword ptr [rip+nb_pass],2
    jne .Lnl_done
    mov byte ptr [r14],0xe9
    sub rax,5
    mov [r14+1],eax
    jmp .Lnl_done
.Lnl_frame_set:
    mov rdi,rbx
    lea rsi,[rip+.Lnb_set]
    call nb_prefix
    test rax,rax
    jz nb_bad
    mov rdi,rax
    call nb_slot
    mov r12,rax
    cmp byte ptr [rdx],','
    jne nb_bad
    lea rdi,[rdx+1]
    call nb_uint
    cmp rax,MAX_FRAME
    ja nb_bad
    cmp byte ptr [rdx],0
    jne nb_bad
    mov rcx,rax
    mov rax,r12
    call nb_define
    jmp .Lnl_done

.Lnl_fixed:
    lea r12,[rip+nb_fixed_table]
.Lnl_fixed_loop:
    cmp byte ptr [r12],0
    je .Lnl_fixed_miss
    mov rdi,rbx
    mov rsi,r12
    call nb_prefix
    mov r13,rax
.Lnl_fixed_end:
    cmp byte ptr [r12],0
    lea r12,[r12+1]
    jne .Lnl_fixed_end
    movzx ecx,byte ptr [r12]
    inc r12
    test r13,r13
    jz .Lnl_fixed_skip
    cmp byte ptr [r13],0
    jne .Lnl_fixed_skip
    mov rsi,r12
    mov rdi,r15
    rep movsb
    mov r15,rdi
    jmp .Lnl_done
.Lnl_fixed_skip:
    add r12,rcx
    jmp .Lnl_fixed_loop

.Lnl_fixed_miss:
    # Do not burden every immediate/branch/frame encoding with a long
    # search of XMM-only forms. Existing fixed opcodes retain first priority.
    lea rax,[rip+nb_fixed_table_end]
    cmp r12,rax
    jne .Lnl_dynamic
    mov eax,[rbx]
    cmp eax,0x71766f6d # movq
    je .Lnl_xmm_fixed
    cmp eax,0x73646461 # adds
    je .Lnl_xmm_fixed
    cmp eax,0x73627573 # subs
    je .Lnl_xmm_fixed
    cmp eax,0x736c756d # muls
    je .Lnl_xmm_fixed
    cmp eax,0x73766964 # divs
    jne .Lnl_dynamic
.Lnl_xmm_fixed:
    lea r12,[rip+nb_xmm_fixed_table]
    jmp .Lnl_fixed_loop

.Lnl_dynamic:
    lea r12,[rip+nb_dynamic_table]
.Lnl_dyn_loop:
    cmp byte ptr [r12],0
    je nb_bad
    mov rdi,rbx
    mov rsi,r12
    call nb_prefix
    mov r13,rax
.Lnl_dyn_end:
    cmp byte ptr [r12],0
    lea r12,[r12+1]
    jne .Lnl_dyn_end
    # kind, opcode length, opcode bytes, suffix string
    movzx ecx,byte ptr [r12+1]
    test r13,r13
    jnz .Lnl_dyn_match
    lea r12,[r12+rcx+2]
.Lnl_dyn_skip:
    cmp byte ptr [r12],0
    lea r12,[r12+1]
    jne .Lnl_dyn_skip
    jmp .Lnl_dyn_loop
.Lnl_dyn_match:
    lea rsi,[r12+2]
    mov rdi,r15
    rep movsb
    mov r15,rdi
    mov rdi,r13
    movzx r13d,byte ptr [r12]
    movzx ecx,byte ptr [r12+1]
    lea r12,[r12+rcx+2] # suffix
    cmp r13d,NB_REL32
    je .Lnl_dyn_symbol
    cmp r13d,NB_FRAME
    je .Lnl_dyn_symbol
    call nb_uint
    cmp r13d,NB_XSAVE
    je .Lnl_dyn_xsave
    cmp r13d,NB_NEG32
    jne .Lnl_dyn_check
    # Shared store prefix. ModRM 0x85 for RAX, 0x95 for RDX.
    cmp byte ptr [r15-2],0x89
    jne .Lnl_dyn_negate
    cmp dword ptr [rdx],0x31722c5d # "],r1"
    jne .Lnl_dyn_store_rdx
    movzx ecx,byte ptr [rdx+4]
    sub ecx,'2'
    cmp ecx,3
    ja nb_bad
    mov byte ptr [r15-3],0x4c
    lea esi,[rcx*8+0xa5]
    mov [r15-1],sil
    lea r12,[rip+.Lnb_store_r12]
    lea r12,[r12+rcx*8]
    jmp .Lnl_dyn_negate
.Lnl_dyn_store_rdx:
    cmp dword ptr [rdx],0x64722c5d # "],rd"
    jne .Lnl_dyn_negate
    cmp byte ptr [rdx+4],'x'
    jne nb_bad
    mov byte ptr [r15-1],0x95
    lea r12,[rip+.Lnb_store_rdx]
    jmp .Lnl_dyn_negate
.Lnl_dyn_xsave:
    # Validate exactly ],xmm8..15, preserve displacement and encode REX.R.
    cmp rax,0x7fffffff
    ja nb_bad
    push rax
    mov rdi,rdx
    lea rsi,[rip+.Lnb_xsave_suffix]
    call nb_prefix
    test rax,rax
    jz nb_bad
    mov rdi,rax
    call nb_uint
    sub rax,8
    cmp rax,7
    ja nb_bad
    cmp byte ptr [rdx],0
    jne nb_bad
    lea eax,[rax*8+0x85]
    mov [r15-1],al
    pop rax
    neg eax
    mov [r15],eax
    add r15,4
    jmp .Lnl_done
.Lnl_dyn_negate:
    cmp rax,0x7fffffff
    ja nb_bad
    neg rax
    jmp .Lnl_dyn_suffix
.Lnl_dyn_check:
    cmp r13d,NB_IMM64
    je .Lnl_dyn_suffix
    mov ecx,eax
    cmp rax,rcx
    jne nb_bad
    jmp .Lnl_dyn_suffix
.Lnl_dyn_symbol:
    call nb_symbol
    cmp r13d,NB_REL32
    jne .Lnl_dyn_suffix
    mov rcx,r15
    sub rcx,r14
    add rcx,4
    sub rax,rcx
    movsxd rcx,eax
    cmp rcx,rax
    jne nb_bad
.Lnl_dyn_suffix:
    push rax
    mov rdi,rdx
    mov rsi,r12
    call nb_prefix
    test rax,rax
    jz nb_bad
    cmp byte ptr [rax],0
    jne nb_bad
    pop rax
    cmp r13d,NB_IMM64
    je .Lnl_qwrite
    mov [r15],eax
    add r15,4
.Lnl_done:
    pop r13
    pop r12
    pop rbx
    ret

# Prefix matches are ordered where one prefix could contain another.
.macro NB_DYN prefix,kind,suffix,op:vararg
    .asciz "\prefix"
    .byte \kind,2f-1f
1:  .byte \op
2:  .asciz "\suffix"
.endm
nb_dynamic_table:
    NB_DYN "movabs rax,",NB_IMM64,"",0x48,0xb8
    NB_DYN "movabs rdx,",NB_IMM64,"",0x48,0xba
    NB_DYN "movabs rcx,",NB_IMM64,"",0x48,0xb9
    NB_DYN "mov ecx,",NB_IMM32,"",0xb9
    NB_DYN "mov edx,",NB_IMM32,"",0xba
    NB_DYN "and ecx,",NB_IMM32,"",0x81,0xe1
    NB_DYN "add rsp,",NB_IMM32,"",0x48,0x81,0xc4
    NB_DYN "mov eax, OFFSET FLAT:",NB_FRAME,"",0xb8
    NB_DYN "sub rsp, OFFSET FLAT:",NB_FRAME,"",0x48,0x81,0xec
    NB_DYN "mov rax,[rsp+",NB_IMM32,"]",0x48,0x8b,0x84,0x24
    NB_DYN "mov [rsp+",NB_IMM32,"],rdx",0x48,0x89,0x94,0x24
    NB_DYN "mov rax,[rbp+",NB_IMM32,"]",0x48,0x8b,0x85
    NB_DYN "mov rax,[rbp-",NB_NEG32,"]",0x48,0x8b,0x85
    NB_DYN "mov rcx,[rbp-",NB_NEG32,"]",0x48,0x8b,0x8d
    NB_DYN "mov rdx,[rbp+",NB_IMM32,"]",0x48,0x8b,0x95
    NB_DYN "mov rdx,[rbp-",NB_NEG32,"]",0x48,0x8b,0x95
    NB_DYN "mov r12,[rbp-",NB_NEG32,"]",0x4c,0x8b,0xa5
    NB_DYN "mov r13,[rbp-",NB_NEG32,"]",0x4c,0x8b,0xad
    NB_DYN "mov r14,[rbp-",NB_NEG32,"]",0x4c,0x8b,0xb5
    NB_DYN "mov r15,[rbp-",NB_NEG32,"]",0x4c,0x8b,0xbd
    NB_DYN "mov [rbp-",NB_NEG32,"],rax",0x48,0x89,0x85
    NB_DYN "movdqu xmm8,[rbp-",NB_NEG32,"]",0xf3,0x44,0x0f,0x6f,0x85
    NB_DYN "movdqu xmm9,[rbp-",NB_NEG32,"]",0xf3,0x44,0x0f,0x6f,0x8d
    NB_DYN "movdqu xmm10,[rbp-",NB_NEG32,"]",0xf3,0x44,0x0f,0x6f,0x95
    NB_DYN "movdqu xmm11,[rbp-",NB_NEG32,"]",0xf3,0x44,0x0f,0x6f,0x9d
    NB_DYN "movdqu xmm12,[rbp-",NB_NEG32,"]",0xf3,0x44,0x0f,0x6f,0xa5
    NB_DYN "movdqu xmm13,[rbp-",NB_NEG32,"]",0xf3,0x44,0x0f,0x6f,0xad
    NB_DYN "movdqu xmm14,[rbp-",NB_NEG32,"]",0xf3,0x44,0x0f,0x6f,0xb5
    NB_DYN "movdqu xmm15,[rbp-",NB_NEG32,"]",0xf3,0x44,0x0f,0x6f,0xbd
    NB_DYN "movdqu [rbp-",NB_XSAVE,"",0xf3,0x44,0x0f,0x7f,0x85
    NB_DYN "lea rax,[rip+",NB_REL32,"]",0x48,0x8d,0x05
    NB_DYN "mov rax,[rip+",NB_REL32,"]",0x48,0x8b,0x05
    NB_DYN "mov eax,[rip+",NB_REL32,"]",0x8b,0x05
    NB_DYN "mov eax,",NB_IMM32,"",0xb8
    NB_DYN "call ",NB_REL32,"",0xe8
    NB_DYN "jmp ",NB_REL32,"",0xe9
    NB_DYN "jz ",NB_REL32,"",0x0f,0x84
    NB_DYN "je ",NB_REL32,"",0x0f,0x84
    NB_DYN "jnz ",NB_REL32,"",0x0f,0x85
    NB_DYN "jne ",NB_REL32,"",0x0f,0x85
    NB_DYN "js ",NB_REL32,"",0x0f,0x88
    NB_DYN "jns ",NB_REL32,"",0x0f,0x89
    NB_DYN "jae ",NB_REL32,"",0x0f,0x83
    NB_DYN "jb ",NB_REL32,"",0x0f,0x82
    NB_DYN "jbe ",NB_REL32,"",0x0f,0x86
    NB_DYN "ja ",NB_REL32,"",0x0f,0x87
    NB_DYN "jl ",NB_REL32,"",0x0f,0x8c
    NB_DYN "jge ",NB_REL32,"",0x0f,0x8d
    NB_DYN "jle ",NB_REL32,"",0x0f,0x8e
    NB_DYN "jg ",NB_REL32,"",0x0f,0x8f
    NB_DYN "lea rdx,[rsp-",NB_NEG32,"]",0x48,0x8d,0x94,0x24
    .byte 0
.purgem NB_DYN
.Lnb_xsave_suffix: .asciz "],xmm"
.Lnb_store_rdx: .asciz "],rdx"
.Lnb_store_r12:
    .ascii "],r12"; .zero 3
    .ascii "],r13"; .zero 3
    .ascii "],r14"; .zero 3
    .ascii "],r15"; .zero 3
.Lnb_align: .asciz ".balign 8,0"
.Lnb_byte: .asciz ".byte "
.Lnb_quad: .asciz ".quad "
.Lnb_float: .asciz ".float "
.Lnb_double: .asciz ".double "
.Lnb_main: .asciz ".set bjs_main, "
.Lnb_set: .asciz ".set "
.Lnb_label_func: .asciz ".LF"
.Lnb_label_block: .asciz ".LB"
.Lnb_label_frame: .asciz ".Lframe"
nb_runtime_names:
.macro NATIVE_API name
    .asciz "\name"
.endm
.include "runtime/native_exports.inc"
.purgem NATIVE_API
    .byte 0
.include "src/native_encodings.inc"

nb_bad:
    lea rdi,[rip+.Lnb_error]
    mov esi,.Lnb_error_end-.Lnb_error
    call write_err
    mov rdi,[rip+nb_bad_line]
    test rdi,rdi
    jz .Lnb_exit
    call err_cstr
    lea rdi,[rip+.Lnb_newline]
    mov esi,1
    call write_err
.Lnb_exit:
    mov edi,1
    jmp terminate
.Lnb_error: .ascii "bitjs: error: native encoding/layout failed: "
.Lnb_error_end:
.Lnb_newline: .byte 10

.include "src/optimizer.s"
.include "src/call_optimizer.s"
.include "src/register_allocator.s"
.include "src/xmm_optimizer.s"

# Main two-pass encode driver. Image initialized by nb_prepare_image.
nb_assemble:
    lea rdi,[rip+nb_funcs]
    mov rsi,[rip+function_count]
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    lea rdi,[rip+nb_frames]
    mov rsi,[rip+function_count]
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    lea rdi,[rip+nb_blocks]
    mov rsi,[rip+label_id]
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    call nb_prepare_image
    mov r14,[rip+nb_code_start]
    mov dword ptr [rip+nb_pass],1
.Lna_pass:
    mov r12,[rip+output]
    lea r15,[r14+5]
    mov qword ptr [rip+nb_num_counts],0
    mov qword ptr [rip+nb_num_counts+8],0
.Lna_line:
    cmp r12,[rip+out_ptr]
    jae .Lna_end
    mov [rip+nb_bad_line],r12
    mov r13,r12
.Lna_scan:
    cmp r13,[rip+out_ptr]
    jae .Lna_term
    mov al,[r13]
    test al,al
    jz .Lna_term
    cmp al,10
    je .Lna_term
    inc r13
    jmp .Lna_scan
.Lna_term:
    mov byte ptr [r13],0
    inc r13
    # Keep image under the signed rel32 span, accounting for runtime distance
    # and final section alignment. No arbitrary machine-code buffer limit.
    mov rbx,r15
    sub rbx,r14
    mov rax,rbx
    sub rax,[rip+nb_runtime_delta]
    cmp rax,0x7fffe000
    ja compiler_capacity_error
    mov rsi,[rip+nb_prefix_size]
    add rsi,rbx
    add rsi,544
    cmp rsi,[rip+nb_image+8]
    jbe .Lna_room
    lea rdi,[rip+nb_image]
    call vec_ensure
    mov r14,rax
    add r14,[rip+nb_prefix_size]
    mov [rip+nb_code_start],r14
    lea r15,[r14+rbx]
.Lna_room:
    mov rdi,r12
    call nb_line
    mov r12,r13
    jmp .Lna_line
.Lna_end:
    cmp dword ptr [rip+nb_pass],2
    je .Lna_finish
    mov dword ptr [rip+nb_pass],2
    # All labels are relative to the user section. Replace only its runtime
    # prefix before pass two, and resolve each runtime displacement again.
    mov rax,r15
    sub rax,r14
    mov [rip+nb_first_size],rax
    cmp dword ptr [rip+opt_level],1
    jne .Lna_pass
    call nb_link_runtime
    mov r14,[rip+nb_code_start]
    jmp .Lna_pass
.Lna_finish:
    mov rax,r15
    sub rax,r14
    cmp rax,[rip+nb_first_size]
    jne nb_bad
    cmp byte ptr [r14],0xe9
    jne nb_bad
    mov rax,r15
    sub rax,r14
    mov [rip+nb_code_size],rax
    jmp nb_finish_image

.bss
.balign 8
nb_pass: .long 0
.balign 8
nb_bad_line: .quad 0
nb_first_size: .quad 0
nb_code_size: .quad 0
nb_num_counts: .zero 16
nb_funcs: .zero 16
nb_frames: .zero 16
nb_blocks: .zero 16
nb_nums: .zero 32
