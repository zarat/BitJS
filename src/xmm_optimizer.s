# O1 straight-line scalar XMM lowering after physical allocation.
# Closed patterns only; unknown instructions/labels/calls break the pattern.
# RAX is overwritten by the exact arithmetic result, RCX is preserved by
# retaining the original RHS load. XMM0/1 are expression scratch (all other
# frontend uses define them before use). No reassociation or FMA.
# A final transfer/store to an XMM home is merged only if the next exact
# instruction independently overwrites RAX. f32 stores retain canonical zero
# extension; the movq store merge is deliberately limited to f64/64-bit bits.

# RDI decimal digit, accepts register 8..15, exact terminated by LF.
# EAX register; RDX next line; EAX=-1 on mismatch.
xf_high_reg_line:
    cmp byte ptr [rdi],'0'
    jb .Lxf_reg_no
    cmp byte ptr [rdi],'9'
    ja .Lxf_reg_no
    call nb_uint
    cmp eax,8
    jb .Lxf_reg_no
    cmp rax,15
    ja .Lxf_reg_no
    cmp byte ptr [rdx],10
    jne .Lxf_reg_no
    inc rdx
    ret
.Lxf_reg_no:
    mov eax,-1
    ret

# Match a simple RHS instruction independent of RAX. Return EAX=1 for
# retained normal load, 2 for high-XMM copy, 0 otherwise.
# RDX next line, ECX XMM id (if 2).
xf_rhs:
    push r12
    mov r12,rdi
    lea rsi,[rip+.Lxf_rcx_xmm]
    call nb_prefix
    test rax,rax
    jz .Lxf_rhs_normal
    mov rdi,rax
    call xf_high_reg_line
    test eax,eax
    js .Lxf_rhs_no
    mov ecx,eax
    mov eax,2
    jmp .Lxf_rhs_ret
.Lxf_rhs_normal:
    # Immediate or RBP-based loads, exact syntax; no RAX dependency.
    lea rsi,[rip+.Lxf_rcx_imm]
    mov rdi,r12
    call nb_prefix
    test rax,rax
    jnz .Lxf_rhs_num
    lea rsi,[rip+.Lxf_ecx_imm]
    mov rdi,r12
    call nb_prefix
    test rax,rax
    jnz .Lxf_rhs_num
    lea rsi,[rip+.Lxf_rcx_frame]
    mov rdi,r12
    call nb_prefix
    test rax,rax
    jnz .Lxf_rhs_mem
    lea rsi,[rip+.Lxf_rcx_gpr]
    mov rdi,r12
    call nb_prefix
    test rax,rax
    jz .Lxf_rhs_no
    mov rdi,rax
    cmp byte ptr [rdi],'2'
    jb .Lxf_rhs_no
    cmp byte ptr [rdi],'5'
    ja .Lxf_rhs_no
    cmp byte ptr [rdi+1],10
    jne .Lxf_rhs_no
    lea rdx,[rdi+2]
    jmp .Lxf_rhs_yes
.Lxf_rhs_mem:
    mov rdi,rax
    call nb_uint
    cmp byte ptr [rdx],']'
    jne .Lxf_rhs_no
    inc rdx
    jmp .Lxf_rhs_lf
.Lxf_rhs_num:
    mov rdi,rax
    call nb_uint
.Lxf_rhs_lf:
    cmp byte ptr [rdx],10
    jne .Lxf_rhs_no
    inc rdx
.Lxf_rhs_yes:
    mov eax,1
    jmp .Lxf_rhs_ret
.Lxf_rhs_no:
    xor eax,eax
.Lxf_rhs_ret:
    pop r12
    ret

# Exact independent RAX kills; prefix is sufficient for the first four
# because none have implicit RAX operands or an address based on RAX.
# All known compiler-emitted forms. Do not cross a label or call.
xf_rax_kill:
    push r12
    mov r12,rdi
    lea rsi,[rip+.Lxf_kills]
.Lxf_kill_loop:
    cmp byte ptr [rsi],0
    je .Lxf_kill_no
    push rsi
    mov rdi,r12
    call nb_prefix
    pop rsi
    test rax,rax
    jnz .Lxf_kill_yes
.Lxf_kill_next:
    lodsb
    test al,al
    jnz .Lxf_kill_next
    jmp .Lxf_kill_loop
.Lxf_kill_yes:
    mov eax,1
    pop r12
    ret
.Lxf_kill_no:
    xor eax,eax
    pop r12
    ret

# Try arithmetic fusion at RDI, RSI next line limit (whole stream end).
# Returns RAX first unconsumed source byte, or zero. Emits only on complete
# match. Leave binary output MOV for next iteration (chained operations).
xf_arith:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r15,rsi
    xor ebx,ebx # low bits source XMM; bit 8 = only f32
    lea rsi,[rip+.Lxf_out64]
    call nb_prefix
    test rax,rax
    jnz .Lxf_lhs_done
    mov rdi,r12
    lea rsi,[rip+.Lxf_out32]
    call nb_prefix
    test rax,rax
    jz .Lxf_lhs_high
    mov ebx,256
    jmp .Lxf_lhs_done
.Lxf_lhs_high:
    mov rdi,r12
    lea rsi,[rip+.Lxf_rax_xmm]
    call nb_prefix
    test rax,rax
    jz .Lxf_arith_no
    mov rdi,rax
    call xf_high_reg_line
    test eax,eax
    js .Lxf_arith_no
    mov ebx,eax
    mov rax,rdx
.Lxf_lhs_done:
    cmp rax,r15
    jae .Lxf_arith_no
    mov r13,rax
    mov rdi,rax
    call xf_rhs
    test eax,eax
    jz .Lxf_arith_no
    cmp eax,2
    jne .Lxf_arith_rhs
    shl ecx,16
    or ebx,ecx
.Lxf_arith_rhs:
    mov r14,rdx # RHS end (start of original transfer)
    mov rdi,rdx
    lea rsi,[rip+.Lxf_inputs64]
    call nb_prefix
    test rax,rax
    jz .Lxf_arith_32
    test ebx,256
    jnz .Lxf_arith_no
    jmp .Lxf_arith_op
.Lxf_arith_32:
    mov rdi,r14
    lea rsi,[rip+.Lxf_inputs32]
    call nb_prefix
    test rax,rax
    jz .Lxf_arith_no
    or ebx,256
.Lxf_arith_op:
    # Validate exactly one of eight binary arithmetic mnemonics and operands.
    mov r12,rax
    mov eax,[r12+4]
    cmp eax,0x73646461 # adds (little endian: 'adds')
    je .Lxf_arith_mnemonic
    cmp eax,0x73627573 # subs
    je .Lxf_arith_mnemonic
    cmp eax,0x736c756d # muls
    je .Lxf_arith_mnemonic
    cmp eax,0x73766964 # divs
    jne .Lxf_arith_no
.Lxf_arith_mnemonic:
    cmp dword ptr [r12],0x20202020
    jne .Lxf_arith_no
    mov al,'d'
    test ebx,256
    jz .Lxf_arith_width
    mov al,'s'
.Lxf_arith_width:
    cmp [r12+8],al
    jne .Lxf_arith_no
    lea rdi,[r12+9]
    lea rsi,[rip+.Lxf_op_suffix]
    call nb_prefix
    test rax,rax
    jz .Lxf_arith_no
    mov r15,rax # output line (not consumed)
    mov rdi,rax
    lea rsi,[rip+.Lxf_out64]
    test ebx,256
    jz .Lxf_arith_result
    lea rsi,[rip+.Lxf_out32]
.Lxf_arith_result:
    call nb_prefix
    test rax,rax
    jz .Lxf_arith_no
    # Verified complete original operation. RAX at output is equivalent.
    # Copy low XMM bits directly (no integer roundtrip); MOVQ clears upper
    # 64, and only the relevant f32/f64 lane participates.
    mov edi,ebx
    and edi,255
    jz .Lxf_arith_copyrhs
    push rdi
    E "    movq xmm0,"
    pop rdi
    call ra_xname
    E "\n"
.Lxf_arith_copyrhs:
    # Preserve RCX exactly, even when using direct XMM RHS.
    mov rdi,r13
    mov rsi,r14
    sub rsi,r13
    call emit_span
    mov edi,ebx
    shr edi,16
    jnz .Lxf_arith_direct
    test ebx,256
    jnz .Lxf_arith_rhs32
    E "    movq xmm1,rcx\n"
    jmp .Lxf_arith_original
.Lxf_arith_rhs32:
    E "    movd xmm1,ecx\n"
.Lxf_arith_original:
    mov rdi,r12
    mov rsi,r15
    sub rsi,r12
    call emit_span
    jmp .Lxf_arith_yes
.Lxf_arith_direct:
    # Copy mnemonic and " xmm0," then use the already resident RHS.
    mov rdi,r12
    mov esi,15
    call emit_span
    mov edi,ebx
    shr edi,16
    call ra_xname
    E "\n"
.Lxf_arith_yes:
    mov rax,r15
    jmp .Lxf_arith_ret
.Lxf_arith_no:
    xor eax,eax
.Lxf_arith_ret:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

# Try f64 MOVQ output and XMM home store, with independent RAX overwrite.
xf_store:
    push r12
    push r13
    lea rsi,[rip+.Lxf_out64]
    call nb_prefix
    test rax,rax
    jz .Lxf_store_no
    mov rdi,rax
    lea rsi,[rip+.Lxf_store_prefix]
    call nb_prefix
    test rax,rax
    jz .Lxf_store_no
    mov rdi,rax
    cmp byte ptr [rdi],'0'
    jb .Lxf_store_no
    cmp byte ptr [rdi],'9'
    ja .Lxf_store_no
    call nb_uint
    cmp rax,8
    jb .Lxf_store_no
    cmp rax,15
    ja .Lxf_store_no
    mov r12,rax
    cmp dword ptr [rdx],0x7861722c # ,rax
    jne .Lxf_store_no
    cmp byte ptr [rdx+4],10
    jne .Lxf_store_no
    lea r13,[rdx+5]
    mov rdi,r13
    call xf_rax_kill
    test eax,eax
    jz .Lxf_store_no
    E "    movq "
    mov rdi,r12
    call ra_xname
    E ",xmm0\n"
    mov rax,r13
    jmp .Lxf_store_ret
.Lxf_store_no:
    xor eax,eax
.Lxf_store_ret:
    pop r13
    pop r12
    ret

# Immutable old vector, copy nonmatched spans in bulk. No work for code
# without the eligible leading MOVQ/MOVD prefixes except line scanning.
native_xmm_peephole:
    push r12
    push r13
    push r14
    push r15
    mov r12,[rip+output]
    mov r13,[rip+out_ptr]
    test r12,r12
    jz .Lxf_done
    push r12
    push qword ptr [rip+output+8]
    mov r14,r12
    mov qword ptr [rip+output],0
    mov qword ptr [rip+output+8],0
    mov qword ptr [rip+out_ptr],0
    lea rdi,[rip+output]
    mov rsi,r13
    sub rsi,r12
    inc rsi
    call vec_ensure
    mov [rip+out_ptr],rax
.Lxf_loop:
    cmp r12,r13
    jae .Lxf_tail
    cmp dword ptr [r12],0x20202020
    jne .Lxf_next
    mov eax,[r12+4]
    cmp eax,0x71766f6d # movq
    je .Lxf_possible
    cmp eax,0x64766f6d # movd
    jne .Lxf_next
.Lxf_possible:
    # Flush pending bytes before a possible emission. Nonmatching MOVQ/MOVD
    # stays pending from its start. The pass never observes partially emitted text.
    mov rdi,r14
    mov rsi,r12
    sub rsi,r14
    call emit_span
    mov r14,r12
    mov rdi,r12
    mov rsi,r13
    call xf_arith
    test rax,rax
    jnz .Lxf_rewritten
    mov rdi,r12
    call xf_store
    test rax,rax
    jz .Lxf_next
.Lxf_rewritten:
    mov r12,rax
    mov r14,rax
    jmp .Lxf_loop
.Lxf_next:
    mov rdi,r12
    mov rsi,r13
    call ra_next_line
    mov r12,rax
    jmp .Lxf_loop
.Lxf_tail:
    mov rdi,r14
    mov rsi,r13
    sub rsi,r14
    call emit_span
    pop rsi
    pop rdi
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Lxf_done:
    pop r15
    pop r14
    pop r13
    pop r12
    ret

.Lxf_rax_xmm: .asciz "    movq rax,xmm"
.Lxf_rcx_xmm: .asciz "    movq rcx,xmm"
.Lxf_out64: .asciz "    movq rax,xmm0\n"
.Lxf_out32: .asciz "    movd eax,xmm0\n"
.Lxf_rcx_imm: .asciz "    movabs rcx,"
.Lxf_ecx_imm: .asciz "    mov ecx,"
.Lxf_rcx_frame: .asciz "    mov rcx,[rbp-"
.Lxf_rcx_gpr: .asciz "    mov rcx,r1"
.Lxf_inputs64: .asciz "    movq xmm0,rax\n    movq xmm1,rcx\n"
.Lxf_inputs32: .asciz "    movd xmm0,eax\n    movd xmm1,ecx\n"
.Lxf_op_suffix: .asciz " xmm0,xmm1\n"
.Lxf_store_prefix: .asciz "    movq xmm"
.Lxf_kills:
    .asciz "    movabs rax,","    mov eax,","    mov rax,[rbp-","    mov rax,[rbp+"
    .asciz "    movq rax,xmm","    mov rax,r12\n","    mov rax,r13\n","    mov rax,r14\n","    mov rax,r15\n"
    .asciz "    xor eax,eax\n"
    .byte 0
