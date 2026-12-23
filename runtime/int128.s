# Native two-word integers. RDX:RAX = left, R8:RCX = right.
# Private ABI preserves RBX, RBP, R12-R15; others are scratch.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_mul128
.endif
bjs_mul128:
    imul r8,rax
    mov r9,rdx
    imul r9,rcx
    mul rcx
    add rdx,r8
    add rdx,r9
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_shl128
.endif
bjs_shl128:
    and ecx,127
    cmp ecx,64
    jae .L128_shl_high
    shld rdx,rax,cl
    shl rax,cl
    ret
.L128_shl_high:
    mov rdx,rax
    shl rdx,cl
    xor eax,eax
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_shr128
.endif
bjs_shr128:
    and ecx,127
    cmp ecx,64
    jae .L128_shr_high
    shrd rax,rdx,cl
    shr rdx,cl
    ret
.L128_shr_high:
    mov rax,rdx
    shr rax,cl
    xor edx,edx
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_sar128
.endif
bjs_sar128:
    and ecx,127
    cmp ecx,64
    jae .L128_sar_high
    shrd rax,rdx,cl
    sar rdx,cl
    ret
.L128_sar_high:
    mov rax,rdx
    sar rax,cl
    sar rdx,63
    ret

# Compare signed/unsigned high word; low word always unsigned.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_cmp_i128
.endif
bjs_cmp_i128:
    cmp rdx,r8
    jl .L128_cmp_less
    jg .L128_cmp_more
    jmp .L128_cmp_low
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_cmp_u128
.endif
bjs_cmp_u128:
    cmp rdx,r8
    jb .L128_cmp_less
    ja .L128_cmp_more
.L128_cmp_low:
    cmp rax,rcx
    jb .L128_cmp_less
    ja .L128_cmp_more
    xor eax,eax
    ret
.L128_cmp_less:
    mov eax,-1
    ret
.L128_cmp_more:
    mov eax,1
    ret

# Unsigned restoring long division. Quotient RDX:RAX, remainder R8:RCX.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_div_u128
.endif
bjs_div_u128:
    mov r9,r8
    or r9,rcx
    jz bjs_udiv_error
    xor r9d,r9d # remainder high
    xor r10d,r10d # remainder low
    mov r11d,128
.L128_div_loop:
    add rax,rax
    adc rdx,rdx
    adc r10,r10
    adc r9,r9
    jc .L128_div_sub
    cmp r9,r8
    jb .L128_div_next
    ja .L128_div_sub
    cmp r10,rcx
    jb .L128_div_next
.L128_div_sub:
    sub r10,rcx
    sbb r9,r8
    or rax,1
.L128_div_next:
    dec r11d
    jnz .L128_div_loop
    mov rcx,r10
    mov r8,r9
    ret

# Signed division: same truncation/remainder convention as i64.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_div_i128
.endif
bjs_div_i128:
    mov r9,r8
    or r9,rcx
    jz bjs_div_error
    cmp r8,-1
    jne .L128_div_signs
    cmp rcx,-1
    jne .L128_div_signs
    test rax,rax
    jne .L128_div_signs
    movabs r9,0x8000000000000000
    cmp rdx,r9
    je bjs_div_error
.L128_div_signs:
    push r12
    push r13
    mov r12,rdx
    sar r12,63
    mov r13,r8
    sar r13,63
    xor r13,r12
    test r12,r12
    jz .L128_div_rhs_abs
    neg rax
    adc rdx,0
    neg rdx
.L128_div_rhs_abs:
    test r8,r8
    jns .L128_div_abs
    neg rcx
    adc r8,0
    neg r8
.L128_div_abs:
    call bjs_div_u128
    test r13,r13
    jz .L128_div_rem_sign
    neg rax
    adc rdx,0
    neg rdx
.L128_div_rem_sign:
    test r12,r12
    jz .L128_div_signed_done
    neg rcx
    adc r8,0
    neg r8
.L128_div_signed_done:
    pop r13
    pop r12
    ret

# Exponentiation modulo 2^128: at most 128 squarings.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_pow128
.endif
bjs_pow128:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r13,rdx
    mov r14,rcx
    mov r15,r8
    mov ebx,1
    xor ebp,ebp
.L128_pow_loop:
    mov rax,r14
    or rax,r15
    jz .L128_pow_done
    test r14b,1
    jz .L128_pow_square
    mov rax,rbx
    mov rdx,rbp
    mov rcx,r12
    mov r8,r13
    call bjs_mul128
    mov rbx,rax
    mov rbp,rdx
.L128_pow_square:
    mov rax,r12
    mov rdx,r13
    mov rcx,r12
    mov r8,r13
    call bjs_mul128
    mov r12,rax
    mov r13,rdx
    shrd r14,r15,1
    shr r15,1
    jmp .L128_pow_loop
.L128_pow_done:
    mov rax,rbx
    mov rdx,rbp
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

# Convert a two-word integer to an owned decimal string.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_i128
.endif
bjs_print_i128:
    call bjs_string_from_i128
    jmp bjs_print_string
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_print_u128
.endif
bjs_print_u128:
    call bjs_string_from_u128
    jmp bjs_print_string
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_from_i128
.endif
bjs_string_from_i128:
    xor r8d,r8d
    test rdx,rdx
    jns .L128_decimal
    mov r8d,1
    neg rax
    adc rdx,0
    neg rdx
    jmp .L128_decimal
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_from_u128
.endif
bjs_string_from_u128:
    xor r8d,r8d
.L128_decimal:
    push rbp
    mov rbp,rsp
    sub rsp,48
    mov rdi,rbp
    mov ecx,10
.L128_decimal_digit:
    mov r9,rax
    mov rax,rdx
    xor edx,edx
    div rcx
    mov r10,rax
    mov rax,r9
    div rcx
    add dl,48
    dec rdi
    mov [rdi],dl
    mov rdx,r10
    mov r9,rax
    or r9,rdx
    jnz .L128_decimal_digit
    test r8d,r8d
    jz .L128_decimal_make
    dec rdi
    mov byte ptr [rdi],45
.L128_decimal_make:
    mov rsi,rbp
    sub rsi,rdi
    call str_from_buffer
    leave
    ret
