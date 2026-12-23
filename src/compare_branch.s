# O1 lowering of adjacent verified BINARY compare and statement BRANCH.
# RDI=binary record, RSI=branch record. Both verified by ir_finish.
# Returns EAX=1 on fusion, 0 with no emission. The comparison's bool
# is dead on BOTH edges by IR_BRANCH contract; short circuit, ternary,
# stored/returned/printed booleans and any intervening raw span are untouched.
# Direct comparisons retain the common type and signedness. For relational
# floating comparisons, use greater/greater-equal (possibly swapping inputs):
# unordered is false exactly as before. Float equal/not-equal and wide compare
# retain original lowering (parity handling and helper call respectively).
ir_lower_cmp_branch:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,rsi
    cmp dword ptr [r13+IR_KIND],IR_BRANCH
    jne .Lcb_no
    cmp dword ptr [r13+IR_OP],1
    ja .Lcb_no
    cmp dword ptr [r12+IR_RESULT],TBOOL
    jne .Lcb_no
    test dword ptr [r12+IR_FLAGS],IRF_COMPARE
    jz .Lcb_no
    cmp dword ptr [r12+IR_BITS],64
    ja .Lcb_no
    mov eax,[r12+IR_OP]
    test dword ptr [r12+IR_FLAGS],IRF_FLOAT
    jnz .Lcb_float
    cmp eax,OP_EQ
    je .Lcb_eq
    cmp eax,OP_NE
    je .Lcb_ne
    # True condition-code nibble. Opposite condition is cc XOR 1.
    test dword ptr [r12+IR_FLAGS],IRF_UNSIGNED
    jnz .Lcb_unsigned
    cmp eax,60
    je .Lcb_signed_lt
    cmp eax,62
    je .Lcb_signed_gt
    cmp eax,OP_LE
    je .Lcb_signed_le
    cmp eax,OP_GE
    jne .Lcb_no
    mov r14d,13
    jmp .Lcb_int
.Lcb_signed_lt: mov r14d,12; jmp .Lcb_int
.Lcb_signed_gt: mov r14d,15; jmp .Lcb_int
.Lcb_signed_le: mov r14d,14; jmp .Lcb_int
.Lcb_eq: mov r14d,4; jmp .Lcb_int
.Lcb_ne: mov r14d,5; jmp .Lcb_int
.Lcb_unsigned:
    cmp eax,60
    je .Lcb_unsigned_lt
    cmp eax,62
    je .Lcb_unsigned_gt
    cmp eax,OP_LE
    je .Lcb_unsigned_le
    cmp eax,OP_GE
    jne .Lcb_no
    mov r14d,3
    jmp .Lcb_int
.Lcb_unsigned_lt: mov r14d,2; jmp .Lcb_int
.Lcb_unsigned_gt: mov r14d,7; jmp .Lcb_int
.Lcb_unsigned_le: mov r14d,6
.Lcb_int:
    E "    mov rcx,rax\n    pop rax\n    cmp rax,rcx\n"
    jmp .Lcb_condition
.Lcb_float:
    # Float relational operations: < and <= reverse comparison operands.
    # UCOMI on unordered sets CF=ZF=PF=1: JA/JAE are both false.
    cmp eax,60
    je .Lcb_float_gt
    cmp eax,62
    je .Lcb_float_gt
    cmp eax,OP_LE
    je .Lcb_float_ge
    cmp eax,OP_GE
    jne .Lcb_no
.Lcb_float_ge: mov r14d,3; jmp .Lcb_float_emit
.Lcb_float_gt: mov r14d,7
.Lcb_float_emit:
    E "    mov rcx,rax\n    pop rax\n"
    cmp dword ptr [r12+IR_BITS],32
    je .Lcb_f32
    E "    movq xmm0,rax\n    movq xmm1,rcx\n"
    cmp dword ptr [r12+IR_OP],60
    je .Lcb_f64_swap
    cmp dword ptr [r12+IR_OP],OP_LE
    je .Lcb_f64_swap
    E "    ucomisd xmm0,xmm1\n"
    jmp .Lcb_condition
.Lcb_f64_swap:
    E "    ucomisd xmm1,xmm0\n"
    jmp .Lcb_condition
.Lcb_f32:
    E "    movd xmm0,eax\n    movd xmm1,ecx\n"
    cmp dword ptr [r12+IR_OP],60
    je .Lcb_f32_swap
    cmp dword ptr [r12+IR_OP],OP_LE
    je .Lcb_f32_swap
    E "    ucomiss xmm0,xmm1\n"
    jmp .Lcb_condition
.Lcb_f32_swap:
    E "    ucomiss xmm1,xmm0\n"
.Lcb_condition:
    cmp dword ptr [r13+IR_OP],0
    jne .Lcb_emit_jump
    xor r14d,1
.Lcb_emit_jump:
    E "    "
    lea rdi,[rip+.Lcb_jcc]
    lea rax,[r14+r14*4]
    add rdi,rax
    call emit
    mov rdi,[r13+IR_LOW]
    call emit_label_ref
    E "\n"
    mov eax,1
    jmp .Lcb_ret
.Lcb_no:
    xor eax,eax
.Lcb_ret:
    pop r14
    pop r13
    pop r12
    ret
# Five bytes per x86 condition nibble (unused nibbles zero).
.Lcb_jcc:
    .zero 10
    .asciz "jb "; .byte 0
    .asciz "jae "
    .asciz "je "; .byte 0
    .asciz "jne "
    .asciz "jbe "
    .asciz "ja "; .byte 0
    .zero 20
    .asciz "jl "; .byte 0
    .asciz "jge "
    .asciz "jle "
    .asciz "jg "; .byte 0
