.include "src/typed_ir.s"

# Unmigrated managed/nominal binary operations, retaining original
# ownership and type rules. Scalar typing lives in ir_infer_binary.
binary_emit_legacy:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12d,edi
    mov r13d,esi
    mov r14d,edx
    push r13
    xor ebx,ebx
    E "    mov rcx,rax\n    pop rax\n"
    cmp r13d,TSTRING
    je .Lbinary_string
    cmp r13d,TENUM
    jb .Lbad_binary
    cmp r13d,TARRAY
    jae .Lbad_binary
    cmp r13d,TCLASS
    jae .Lbinary_class
    cmp r13d,TSTRUCT
    jae .Lbad_binary
    cmp r13d,r14d
    jne .Lbad_binary
    cmp r12d,OP_EQ
    je .Lint_cmp
    cmp r12d,OP_NE
    je .Lint_cmp
    jmp .Lbad_binary
.Lbinary_class:
    mov eax,r13d
    mov edi,r14d
    call reference_overlap
    test eax,eax
    jz .Lbad_binary
    cmp r12d,OP_EQ
    je .Lclass_equal
    cmp r12d,OP_NE
    jne .Lbad_binary
    E "    call bjs_record_eq\n    xor eax,1\n"
    jmp .Lbinary_bool_type
.Lclass_equal:
    E "    call bjs_record_eq\n"
    jmp .Lbinary_bool_type

# rdi=verified typed binary instruction. Use its promoted type, width
# and signedness instead of performing type inference during emission.
binary_lower_scalar:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12d,[rdi+IR_OP]
    mov r13d,[rdi+IR_COMMON]
    mov r14d,[rdi+IR_RHS]
    mov r15d,[rdi+IR_BITS]
    mov ebx,[rdi+IR_FLAGS]
    and ebx,IRF_UNSIGNED
    mov eax,[rdi+IR_LHS]
    push rax
    E "    mov rcx,rax\n    pop rax\n"
    cmp r13d,TF32
    je .Lbinary_float
    cmp r13d,TF64
    je .Lbinary_float
    cmp r13d,TBOOL
    je .Lint_cmp
    cmp r13d,TCHAR
    je .Lint_cmp
.Lint_type:
    cmp r15d,128
    je .Lint_wide
    cmp r12d,43
    je .Ladd
    cmp r12d,45
    je .Lsub
    cmp r12d,42
    je .Lmul
    cmp r12d,OP_POWER
    je .Lpow
    cmp r12d,47
    je .Ldiv
    cmp r12d,37
    je .Ldiv
    cmp r12d,38
    je .Lbitand
    cmp r12d,124
    je .Lbitor
    cmp r12d,94
    je .Lbitxor
    cmp r12d,OP_SHL
    je .Lshl
    cmp r12d,OP_SHR
    je .Lshr
    cmp r12d,OP_USHR
    je .Lushr
    jmp .Lint_cmp
.Lint_wide:
    mov eax,r14d
    call int_info
    cmp eax,128
    je .Lwide_rhs_high
    test edx,edx
    jnz .Lwide_rhs_zero
    E "    mov r8,rcx\n    sar r8,63\n"
    jmp .Lwide_lhs
.Lwide_rhs_zero:
    E "    xor r8d,r8d\n"
    jmp .Lwide_lhs
.Lwide_rhs_high:
    E "    mov r8,rdx\n"
.Lwide_lhs:
    mov eax,[rsp]
    call int_info
    cmp eax,128
    je .Lwide_lhs_high
    test edx,edx
    jnz .Lwide_lhs_zero
    E "    cqo\n"
    jmp .Lwide_dispatch
.Lwide_lhs_zero:
    E "    xor edx,edx\n"
    jmp .Lwide_dispatch
.Lwide_lhs_high:
    E "    pop rdx\n"
.Lwide_dispatch:
    cmp r12d,43
    je .Lwide_add
    cmp r12d,45
    je .Lwide_sub
    cmp r12d,42
    je .Lwide_mul
    cmp r12d,47
    je .Lwide_div
    cmp r12d,37
    je .Lwide_div
    cmp r12d,OP_POWER
    je .Lwide_pow
    cmp r12d,38
    je .Lwide_and
    cmp r12d,124
    je .Lwide_or
    cmp r12d,94
    je .Lwide_xor
    cmp r12d,OP_SHL
    je .Lwide_shl
    cmp r12d,OP_SHR
    je .Lwide_shr
    cmp r12d,OP_USHR
    je .Lwide_ushr
    test ebx,ebx
    jnz .Lwide_ucmp
    E "    call bjs_cmp_i128\n"
    jmp .Lwide_compare
.Lwide_ucmp:
    E "    call bjs_cmp_u128\n"
.Lwide_compare:
    E "    cmp eax,0\n"
    xor ebx,ebx
    jmp .Lint_cmp_flags
.Lwide_add: E "    add rax,rcx\n    adc rdx,r8\n"; jmp .Lbinary_type
.Lwide_sub: E "    sub rax,rcx\n    sbb rdx,r8\n"; jmp .Lbinary_type
.Lwide_mul: E "    call bjs_mul128\n"; jmp .Lbinary_type
.Lwide_and: E "    and rax,rcx\n    and rdx,r8\n"; jmp .Lbinary_type
.Lwide_or: E "    or rax,rcx\n    or rdx,r8\n"; jmp .Lbinary_type
.Lwide_xor: E "    xor rax,rcx\n    xor rdx,r8\n"; jmp .Lbinary_type
.Lwide_shl: E "    call bjs_shl128\n"; jmp .Lbinary_type
.Lwide_shr:
    test ebx,ebx
    jnz .Lwide_ushr
    E "    call bjs_sar128\n"
    jmp .Lbinary_type
.Lwide_ushr: E "    call bjs_shr128\n"; jmp .Lbinary_type
.Lwide_div:
    test ebx,ebx
    jnz .Lwide_udiv
    E "    call bjs_div_i128\n"
    jmp .Lwide_div_result
.Lwide_udiv:
    E "    call bjs_div_u128\n"
.Lwide_div_result:
    cmp r12d,37
    jne .Lbinary_type
    E "    mov rax,rcx\n    mov rdx,r8\n"
    jmp .Lbinary_type
.Lwide_pow:
    test ebx,ebx
    jnz .Lwide_pow_emit
    E "    test r8,r8\n    js bjs_pow_error\n"
.Lwide_pow_emit:
    E "    call bjs_pow128\n"
    jmp .Lbinary_type
.Ladd:
    E "    add rax,rcx\n"
    jmp .Lint_normalize
.Lsub:
    E "    sub rax,rcx\n"
    jmp .Lint_normalize
.Lmul:
    E "    imul rax,rcx\n"
    jmp .Lint_normalize
.Lpow:
    test ebx,ebx
    jnz .Lpow_emit
    E "    test rcx,rcx\n    js bjs_pow_error\n"
.Lpow_emit:
    E "    call bjs_pow64\n"
    jmp .Lint_normalize
 .Ldiv:
    test ebx,ebx
    jnz .Ldiv_unsigned
    E "    test rcx,rcx\n    jz bjs_div_error\n"
    E "    cmp rcx,-1\n    jne 1f\n    movabs rdx,"
    mov ecx,r15d
    dec ecx
    mov rdi,1
    shl rdi,cl
    neg rdi
    call emit_num
    E "\n    cmp rax,rdx\n    je bjs_div_error\n1:  cqo\n    idiv rcx\n"
    jmp .Ldiv_result
.Ldiv_unsigned:
    E "    test rcx,rcx\n    jz bjs_udiv_error\n    xor edx,edx\n    div rcx\n"
.Ldiv_result:
    cmp r12d,37
    jne .Lint_normalize
    E "    mov rax,rdx\n"
    jmp .Lint_normalize
.Lbitand:
    E "    and rax,rcx\n"
    jmp .Lint_normalize
.Lbitor:
    E "    or rax,rcx\n"
    jmp .Lint_normalize
.Lbitxor:
    E "    xor rax,rcx\n"
    jmp .Lint_normalize
 .Lshl:
    call emit_shift_mask
    E "    shl rax,cl\n"
    jmp .Lint_normalize
.Lshr:
    test ebx,ebx
    jnz .Lushr
    call emit_shift_mask
    E "    sar rax,cl\n"
    jmp .Lint_normalize
.Lushr:
    call emit_shift_mask
    cmp r15d,8
    je .Lushr8
    cmp r15d,16
    je .Lushr16
    cmp r15d,32
    je .Lushr32
    jmp .Lushr_exec
.Lushr8:
    E "    movzx eax,al\n"
    jmp .Lushr_exec
.Lushr16:
    E "    movzx eax,ax\n"
    jmp .Lushr_exec
.Lushr32:
    E "    mov eax,eax\n"
.Lushr_exec:
    E "    shr rax,cl\n"
.Lint_normalize:
    mov eax,r13d
    call normalize_integer
    jmp .Lbinary_type
emit_shift_mask:
    E "    and ecx,"
    lea edi,[r15d-1]
    call emit_num
    E "\n"
    ret
.Lbinary_string:
    cmp r14d,TSTRING
    jne .Lbad_binary
    cmp r12d,43
    je .Lstr_concat
    cmp r12d,OP_EQ
    je .Lstr_eq
    cmp r12d,OP_NE
    jne .Lbad_binary
    E "    call bjs_string_eq\n    xor eax,1\n"
    jmp .Lbinary_bool_type
.Lstr_concat:
    E "    call bjs_string_concat\n"
    jmp .Lbinary_type
.Lstr_eq:
    E "    call bjs_string_eq\n"
    jmp .Lbinary_bool_type
.Lint_cmp:
    E "    cmp rax,rcx\n"
.Lint_cmp_flags:
    cmp r12d,OP_EQ
    je .Lcmp_eq
    cmp r12d,OP_NE
    je .Lcmp_ne
    cmp r12d,60
    je .Lcmp_lt
    cmp r12d,62
    je .Lcmp_gt
    cmp r12d,OP_LE
    je .Lcmp_le
    cmp r12d,OP_GE
    je .Lcmp_ge
    jmp .Lbad_binary
.Lcmp_eq: E "    sete al\n"; jmp .Lcmp_finish
.Lcmp_ne: E "    setne al\n"; jmp .Lcmp_finish
.Lcmp_lt:
    test ebx,ebx
    jnz .Lcmp_ult
    E "    setl al\n"
    jmp .Lcmp_finish
.Lcmp_gt:
    test ebx,ebx
    jnz .Lcmp_ugt
    E "    setg al\n"
    jmp .Lcmp_finish
.Lcmp_le:
    test ebx,ebx
    jnz .Lcmp_ule
    E "    setle al\n"
    jmp .Lcmp_finish
.Lcmp_ge:
    test ebx,ebx
    jnz .Lcmp_uge
    E "    setge al\n"
    jmp .Lcmp_finish
.Lcmp_ult: E "    setb al\n"; jmp .Lcmp_finish
.Lcmp_ugt: E "    seta al\n"; jmp .Lcmp_finish
.Lcmp_ule: E "    setbe al\n"; jmp .Lcmp_finish
.Lcmp_uge: E "    setae al\n"; jmp .Lcmp_finish
.Lcmp_finish:
    E "    movzx eax,al\n"
    jmp .Lbinary_bool_type
.Lbinary_float:
    cmp r13d,r14d
    jne .Lbad_binary
    cmp r13d,TF32
    je .Lbinary_f32
    E "    movq xmm0,rax\n    movq xmm1,rcx\n"
    cmp r12d,43
    je .Laddsd
    cmp r12d,45
    je .Lsubsd
    cmp r12d,42
    je .Lmulsd
    cmp r12d,47
    je .Ldivsd
    E "    ucomisd xmm0,xmm1\n"
    jmp .Lfloat_cmp
.Laddsd: E "    addsd xmm0,xmm1\n"; jmp .Lfloat64_out
.Lsubsd: E "    subsd xmm0,xmm1\n"; jmp .Lfloat64_out
.Lmulsd: E "    mulsd xmm0,xmm1\n"; jmp .Lfloat64_out
.Ldivsd: E "    divsd xmm0,xmm1\n"
.Lfloat64_out:
    E "    movq rax,xmm0\n"
    jmp .Lbinary_type
.Lbinary_f32:
    E "    movd xmm0,eax\n    movd xmm1,ecx\n"
    cmp r12d,43
    je .Laddss
    cmp r12d,45
    je .Lsubss
    cmp r12d,42
    je .Lmulss
    cmp r12d,47
    je .Ldivss
    E "    ucomiss xmm0,xmm1\n"
    jmp .Lfloat_cmp
.Laddss: E "    addss xmm0,xmm1\n"; jmp .Lfloat32_out
.Lsubss: E "    subss xmm0,xmm1\n"; jmp .Lfloat32_out
.Lmulss: E "    mulss xmm0,xmm1\n"; jmp .Lfloat32_out
.Ldivss: E "    divss xmm0,xmm1\n"
.Lfloat32_out:
    E "    movd eax,xmm0\n"
    jmp .Lbinary_type
.Lfloat_cmp:
    cmp r12d,OP_EQ
    je .Lf_eq
    cmp r12d,OP_NE
    je .Lf_ne
    cmp r12d,60
    je .Lf_lt
    cmp r12d,OP_LE
    je .Lf_le
    cmp r12d,62
    je .Lf_gt
    cmp r12d,OP_GE
    je .Lf_ge
    jmp .Lbad_binary
.Lf_eq: E "    sete al\n"; jmp .Lf_ordered
.Lf_lt: E "    setb al\n"; jmp .Lf_ordered
.Lf_le: E "    setbe al\n"; jmp .Lf_ordered
.Lf_ne: E "    setne al\n    setp dl\n    or al,dl\n"; jmp .Lcmp_finish
.Lf_gt: E "    seta al\n"; jmp .Lcmp_finish
.Lf_ge: E "    setae al\n"; jmp .Lcmp_finish
.Lf_ordered:
    E "    setnp dl\n    and al,dl\n"
    jmp .Lcmp_finish
.Lbinary_bool_type:
    mov r13d,TBOOL
.Lbinary_type:
    mov eax,r13d
    add rsp,8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.Lbad_binary:
    ERR "invalid operand types for binary operator"
