# O1 conservative region-local folding. Runs AFTER parser/ownership decisions.
# Input: hybrid stream and IR records. Verify EACH original record/anchor
# before moving it; compact both buffers in place. Raw spans are barriers.
# No control-flow or variable propagation: only typed contiguous producers:
# CONST, UNARY; CONST, PUSH, CONST, BINARY. Keep original IDs in read stream,
# rewrite dense IDs in compacted stream. No allocation, no pointer invalidation.
ir_fold_regions:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp,8
    mov r12,[rip+output]
    mov r13,[rip+out_ptr]
    mov r14,r12
    xor r15d,r15d # original record index
    xor ebx,ebx   # compacted record count
    mov qword ptr [rsp],0 # adjacent anchor run length
.Lfold_scan:
    cmp r12,r13
    jae .Lfold_finish
    cmp byte ptr [r12],IR_ANCHOR
    je .Lfold_anchor
    # Copy a whole raw span, not one byte at a time; it breaks adjacency.
    mov rdi,r12
    mov rcx,r13
    sub rcx,r12
    mov al,IR_ANCHOR
    cld
    repne scasb
    jne .Lfold_raw_tail
    dec rdi
.Lfold_raw_tail:
    mov rcx,rdi
    sub rcx,r12
    mov rsi,r12
    mov rdi,r14
    rep movsb
    mov r12,rsi
    mov r14,rdi
    mov qword ptr [rsp],0
    jmp .Lfold_scan
.Lfold_anchor:
    lea rax,[r12+IR_ANCHOR_SIZE]
    cmp rax,r13
    ja ir_internal_error
    cmp [r12+1],r15
    jne ir_internal_error
    cmp r15,[rip+ir_count]
    jae ir_internal_error
    mov rdi,r15
    shl rdi,IR_SHIFT
    add rdi,[rip+ir_records]
    call ir_verify_record
    # Destination slot <= original slot, and slots don't partially overlap.
    mov rsi,r15
    shl rsi,IR_SHIFT
    add rsi,[rip+ir_records]
    mov rdi,rbx
    shl rdi,IR_SHIFT
    add rdi,[rip+ir_records]
    mov ecx,IR_SIZE/8
    cld
    rep movsq
    mov byte ptr [r14],IR_ANCHOR
    mov [r14+1],rbx
    add r14,IR_ANCHOR_SIZE
    add r12,IR_ANCHOR_SIZE
    inc r15
    inc rbx
    inc qword ptr [rsp]
    cmp dword ptr [rdi-IR_SIZE+IR_KIND],IR_UNARY
    je .Lfold_try_unary
    cmp dword ptr [rdi-IR_SIZE+IR_KIND],IR_BRANCH
    je .Lfold_try_branch
    cmp dword ptr [rdi-IR_SIZE+IR_KIND],IR_BINARY
    jne .Lfold_scan
    cmp qword ptr [rsp],4
    jb .Lfold_scan
    sub rdi,IR_SIZE*4
    call ir_fold_binary
    test eax,eax
    jz .Lfold_scan
    sub rbx,3
    sub qword ptr [rsp],3
    sub r14,IR_ANCHOR_SIZE*3
    jmp .Lfold_scan
.Lfold_try_branch:
    cmp qword ptr [rsp],2
    jb .Lfold_scan
    sub rdi,IR_SIZE*2
    call ir_fold_branch
    test eax,eax
    jz .Lfold_scan
    jmp .Lfold_remove_one
.Lfold_try_unary:
    cmp qword ptr [rsp],2
    jb .Lfold_scan
    sub rdi,IR_SIZE*2
    call ir_fold_unary
    test eax,eax
    jz .Lfold_scan
.Lfold_remove_one:
    dec rbx
    dec qword ptr [rsp]
    sub r14,IR_ANCHOR_SIZE
    jmp .Lfold_scan
.Lfold_finish:
    cmp r15,[rip+ir_count]
    jne ir_internal_error
    mov [rip+ir_count],rbx
    mov [rip+out_ptr],r14
    mov byte ptr [r14],0
    add rsp,8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

# A pure bool result feeds the dead-on-both-edges statement condition.
# Keep target, replace branch with unconditional jump or empty fallthrough.
ir_fold_branch:
    cmp dword ptr [rdi+IR_KIND],IR_CONST
    jne .Lfold_branch_no
    cmp dword ptr [rdi+IR_RESULT],TBOOL
    jne .Lfold_branch_no
    lea rsi,[rdi+IR_SIZE]
    mov eax,[rsi+IR_OP]
    cmp eax,1
    ja .Lfold_branch_no
    cmp eax,[rdi+IR_LOW] # jz if 0, jnz if 1
    sete dl
    movzx edx,dl
    mov eax,3
    sub eax,edx
    push rdi
    mov ecx,IR_SIZE/8
    cld
    rep movsq
    pop rdi
    mov [rdi+IR_OP],eax
    call ir_verify_record
    mov eax,1
    ret
.Lfold_branch_no:
    xor eax,eax
    ret

# rdi=first candidate slot. All records validated by region scanner.
# Returns 1 if replacement occurred, 0 otherwise.
ir_fold_unary:
    push rbx
    push r12
    push r13
    push r15
    mov r12,rdi
    lea r13,[r12+IR_SIZE]
    cmp dword ptr [r12+IR_KIND],IR_CONST
    jne .Lfold_unary_no
    mov eax,[r12+IR_RESULT]
    cmp eax,[r13+IR_RESULT]
    jne .Lfold_unary_no
    mov r15d,[r13+IR_BITS]
    mov ebx,[r13+IR_FLAGS]
    mov rax,[r12+IR_LOW]
    mov rdx,[r12+IR_HIGH]
    cmp dword ptr [r13+IR_OP],33
    je .Lfold_unary_bool
    cmp dword ptr [r13+IR_OP],45
    jne .Lfold_unary_not
    neg rax
    adc rdx,0
    neg rdx
    jmp .Lfold_unary_norm
.Lfold_unary_not:
    not rax
    not rdx
.Lfold_unary_norm:
    call ir_fold_normalize
    jmp .Lfold_unary_commit
.Lfold_unary_bool:
    xor eax,1
    xor edx,edx
.Lfold_unary_commit:
    mov rdi,r12
    mov rsi,r13
    call ir_fold_commit
    jmp .Lfold_unary_return
.Lfold_unary_no:
    xor eax,eax
.Lfold_unary_return:
    pop r15
    pop r13
    pop r12
    pop rbx
    ret

# Exactly CONST, PUSH, CONST, BINARY; no raw lines between. Both types,
# save width and consume width must agree. Only scalar pure folds.
ir_fold_binary:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    lea r13,[rdi+IR_SIZE*3]
    lea r14,[rdi+IR_SIZE*2]
    cmp dword ptr [r12+IR_KIND],IR_CONST
    jne .Lfold_bin_no
    cmp dword ptr [r12+IR_SIZE+IR_KIND],IR_PUSH
    jne .Lfold_bin_no
    cmp dword ptr [r14+IR_KIND],IR_CONST
    jne .Lfold_bin_no
    mov eax,[r12+IR_RESULT]
    cmp eax,[r13+IR_LHS]
    jne .Lfold_bin_no
    cmp eax,[r12+IR_SIZE+IR_RESULT]
    jne .Lfold_bin_no
    mov eax,[r12+IR_SIZE+IR_LWORDS]
    cmp eax,[r13+IR_LWORDS]
    jne .Lfold_bin_no
    mov eax,[r14+IR_RESULT]
    cmp eax,[r13+IR_RHS]
    jne .Lfold_bin_no
    mov ebx,[r13+IR_FLAGS]
    test ebx,IRF_FLOAT
    jnz .Lfold_bin_no # preserve IEEE operations including exception/NaN behavior
    mov r15d,[r13+IR_BITS]
    mov r9d,[r13+IR_OP]
    mov rax,[r12+IR_LOW]
    mov rcx,[r14+IR_LOW]
    xor edx,edx
    cmp r15d,128
    je .Lfold_wide
    test ebx,IRF_COMPARE
    jnz .Lfold_cmp_narrow
    cmp r9d,43
    je .Lfold_add
    cmp r9d,45
    je .Lfold_sub
    cmp r9d,42
    je .Lfold_mul
    cmp r9d,38
    je .Lfold_and
    cmp r9d,124
    je .Lfold_or
    cmp r9d,94
    je .Lfold_xor
    cmp r9d,OP_SHL
    je .Lfold_shl
    cmp r9d,OP_SHR
    je .Lfold_shr
    cmp r9d,OP_USHR
    je .Lfold_ushr
    cmp r9d,47
    je .Lfold_div
    cmp r9d,37
    je .Lfold_div
    cmp r9d,OP_POWER
    je .Lfold_pow
    jmp .Lfold_bin_no
.Lfold_add:
    add rax,rcx
    jmp .Lfold_norm
.Lfold_sub:
    sub rax,rcx
    jmp .Lfold_norm
.Lfold_mul:
    imul rax,rcx
    jmp .Lfold_norm
.Lfold_and:
    and rax,rcx
    jmp .Lfold_norm
.Lfold_or:
    or rax,rcx
    jmp .Lfold_norm
.Lfold_xor:
    xor rax,rcx
    jmp .Lfold_norm
.Lfold_shl:
    lea r10d,[r15d-1]
    and ecx,r10d
    shl rax,cl
    jmp .Lfold_norm
.Lfold_shr:
    test ebx,IRF_UNSIGNED
    jnz .Lfold_ushr
    lea r10d,[r15d-1]
    and ecx,r10d
    sar rax,cl
    jmp .Lfold_norm
.Lfold_ushr:
    # First zero-extend to common width, then logical right shift.
    mov r10,rcx
    mov ecx,64
    sub ecx,r15d
    shl rax,cl
    shr rax,cl
    mov rcx,r10
    lea r10d,[r15d-1]
    and ecx,r10d
    shr rax,cl
    jmp .Lfold_norm
.Lfold_div:
    test rcx,rcx
    jz .Lfold_bin_no # preserve runtime divide-by-zero trap
    test ebx,IRF_UNSIGNED
    jnz .Lfold_udiv
    cmp rcx,-1
    jne .Lfold_sdiv
    # Even narrow MIN/-1 is a language trap; don't execute idiv on it.
    mov ecx,r15d
    dec ecx
    mov r10,1
    shl r10,cl
    neg r10
    cmp rax,r10
    je .Lfold_bin_no
    mov rcx,-1
.Lfold_sdiv:
    cqo
    idiv rcx
    jmp .Lfold_div_result
.Lfold_udiv:
    xor edx,edx
    div rcx
.Lfold_div_result:
    cmp r9d,37
    jne .Lfold_norm
    mov rax,rdx
    jmp .Lfold_norm
.Lfold_pow:
    test ebx,IRF_UNSIGNED
    jnz .Lfold_pow_start
    test rcx,rcx
    js .Lfold_bin_no # keep negative signed exponent trap
.Lfold_pow_start:
    mov r10,rax
    mov eax,1
.Lfold_pow_loop:
    test rcx,rcx
    jz .Lfold_norm
    test cl,1
    jz .Lfold_pow_square
    imul rax,r10
.Lfold_pow_square:
    imul r10,r10
    shr rcx,1
    jmp .Lfold_pow_loop

# Extend narrower operands to two words using the original operand category.
.Lfold_wide:
    mov rdx,[r12+IR_HIGH]
    cmp dword ptr [r12+IR_BITS],128
    je .Lfold_rhs_high
    test dword ptr [r12+IR_FLAGS],IRF_UNSIGNED
    jnz .Lfold_rhs_high
    cqo
.Lfold_rhs_high:
    mov r8,[r14+IR_HIGH]
    cmp dword ptr [r14+IR_BITS],128
    je .Lfold_wide_dispatch
    test dword ptr [r14+IR_FLAGS],IRF_UNSIGNED
    jnz .Lfold_wide_dispatch
    mov r8,rcx
    sar r8,63
.Lfold_wide_dispatch:
    test ebx,IRF_COMPARE
    jnz .Lfold_cmp_wide
    cmp r9d,43
    je .Lfold_wadd
    cmp r9d,45
    je .Lfold_wsub
    cmp r9d,42
    je .Lfold_wmul
    cmp r9d,38
    je .Lfold_wand
    cmp r9d,124
    je .Lfold_wor
    cmp r9d,94
    je .Lfold_wxor
    cmp r9d,OP_SHL
    je .Lfold_wshl
    cmp r9d,OP_SHR
    je .Lfold_wshr
    cmp r9d,OP_USHR
    je .Lfold_wushr
    # Wide div/mod/pow remain native runtime ops (including all their traps).
    jmp .Lfold_bin_no
.Lfold_wadd:
    add rax,rcx
    adc rdx,r8
    jmp .Lfold_commit
.Lfold_wsub:
    sub rax,rcx
    sbb rdx,r8
    jmp .Lfold_commit
.Lfold_wmul:
    imul r8,rax
    imul rdx,rcx
    add r8,rdx
    mul rcx
    add rdx,r8
    jmp .Lfold_commit
.Lfold_wand:
    and rax,rcx
    and rdx,r8
    jmp .Lfold_commit
.Lfold_wor:
    or rax,rcx
    or rdx,r8
    jmp .Lfold_commit
.Lfold_wxor:
    xor rax,rcx
    xor rdx,r8
    jmp .Lfold_commit
.Lfold_wshl:
    and ecx,127
    cmp ecx,64
    jae .Lfold_wshl_high
    shld rdx,rax,cl
    shl rax,cl
    jmp .Lfold_commit
.Lfold_wshl_high:
    mov rdx,rax
    shl rdx,cl
    xor eax,eax
    jmp .Lfold_commit
.Lfold_wshr:
    test ebx,IRF_UNSIGNED
    jnz .Lfold_wushr
    and ecx,127
    cmp ecx,64
    jae .Lfold_wsar_high
    shrd rax,rdx,cl
    sar rdx,cl
    jmp .Lfold_commit
.Lfold_wsar_high:
    mov rax,rdx
    sar rax,cl
    sar rdx,63
    jmp .Lfold_commit
.Lfold_wushr:
    and ecx,127
    cmp ecx,64
    jae .Lfold_wushr_high
    shrd rax,rdx,cl
    shr rdx,cl
    jmp .Lfold_commit
.Lfold_wushr_high:
    mov rax,rdx
    shr rax,cl
    xor edx,edx
    jmp .Lfold_commit

# Compute three-way compare, then map operator to boolean.
.Lfold_cmp_narrow:
    test ebx,IRF_UNSIGNED
    jnz .Lfold_cmp_low
    cmp rax,rcx
    jl .Lfold_cmp_less
    jg .Lfold_cmp_more
    jmp .Lfold_cmp_equal
.Lfold_cmp_wide:
    test ebx,IRF_UNSIGNED
    jnz .Lfold_cmp_wide_unsigned
    cmp rdx,r8
    jl .Lfold_cmp_less
    jg .Lfold_cmp_more
    jmp .Lfold_cmp_low
.Lfold_cmp_wide_unsigned:
    cmp rdx,r8
    jb .Lfold_cmp_less
    ja .Lfold_cmp_more
.Lfold_cmp_low:
    cmp rax,rcx
    jb .Lfold_cmp_less
    ja .Lfold_cmp_more
.Lfold_cmp_equal:
    xor r10d,r10d
    jmp .Lfold_cmp_op
.Lfold_cmp_less:
    mov r10d,-1
    jmp .Lfold_cmp_op
.Lfold_cmp_more:
    mov r10d,1
.Lfold_cmp_op:
    xor eax,eax
    xor edx,edx
    cmp r9d,OP_EQ
    je .Lfold_cmp_eq
    cmp r9d,OP_NE
    je .Lfold_cmp_ne
    cmp r9d,60
    je .Lfold_cmp_lt
    cmp r9d,62
    je .Lfold_cmp_gt
    cmp r9d,OP_LE
    je .Lfold_cmp_le
    cmp r9d,OP_GE
    jne .Lfold_bin_no
    test r10d,r10d
    setge al
    jmp .Lfold_commit
.Lfold_cmp_eq:
    test r10d,r10d
    sete al
    jmp .Lfold_commit
.Lfold_cmp_ne:
    test r10d,r10d
    setne al
    jmp .Lfold_commit
.Lfold_cmp_lt:
    test r10d,r10d
    setl al
    jmp .Lfold_commit
.Lfold_cmp_gt:
    test r10d,r10d
    setg al
    jmp .Lfold_commit
.Lfold_cmp_le:
    test r10d,r10d
    setle al
    jmp .Lfold_commit
.Lfold_norm:
    call ir_fold_normalize
.Lfold_commit:
    mov rdi,r12
    mov rsi,r13
    call ir_fold_commit
    jmp .Lfold_bin_return
.Lfold_bin_no:
    xor eax,eax
.Lfold_bin_return:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

# RDX:RAX raw answer; r15d=width, ebx=flags. Canonical lane representation.
ir_fold_normalize:
    cmp r15d,128
    je .Lfold_normalized
    xor edx,edx
    mov ecx,64
    sub ecx,r15d
    shl rax,cl
    test ebx,IRF_UNSIGNED
    jnz .Lfold_normalize_unsigned
    sar rax,cl
    ret
.Lfold_normalize_unsigned:
    shr rax,cl
.Lfold_normalized:
    ret

# Commit after evaluation succeeds; reuse first Record, no partially folded
# region on failure. Carry operator offset into synthesized constant.
# rdi=dest, rsi=operator record, rdx:rax=canonical result bits.
ir_fold_commit:
    mov [rdi+IR_LOW],rax
    mov [rdi+IR_HIGH],rdx
    mov eax,[rsi+IR_RESULT]
    mov rcx,[rsi+IR_SOURCE]
    mov [rdi+IR_SOURCE],rcx
    mov dword ptr [rdi+IR_KIND],IR_CONST
    mov dword ptr [rdi+IR_OP],0
    mov qword ptr [rdi+IR_LHS],0
    mov [rdi+IR_COMMON],eax
    mov [rdi+IR_RESULT],eax
    mov qword ptr [rdi+IR_LWORDS],0
    call ir_const_type
    mov [rdi+IR_BITS],edx
    mov [rdi+IR_FLAGS],r8d
    call ir_verify_record
    mov eax,1
    ret
