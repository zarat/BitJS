# Exact decimal -> binary64 conversion for readFloat().
# 64 64-bit limbs = 4096 bits; <=768 significant decimal digits.
# After decimal order filtering the largest denominator is 10^1091.
# Integer-only arithmetic, round-to-nearest ties-to-even, including subnormals.
.equ FLOAT_BIG_WORDS,64
.equ FLOAT_MAX_DIGITS,768
.equ FLOAT_MAX_EXP,1000000

# IEEE payload returned in RAX, consistent with BitJS f64 ABI.
.ifndef COMPILER_DECIMAL
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_read_float
.endif
bjs_read_float:
    call input_numeric_span
    mov edx,64
    jmp bjs_decimal_span
.endif
# RDI/RSI = start/end of validated decimal span, EDX = 32 or 64.
# Compiler literal backend uses same exact rational parser, without double rounding.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_decimal_span
.endif
bjs_decimal_span:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi  # cursor
    mov r13,rsi  # end
    xor r14d,r14d # sign bit 0, decimal point bit 1, any digit bit 2, f32 bit 3
    cmp edx,32
    jne .Lflt_rf_precision
    or r14d,8
.Lflt_rf_precision:
    xor ebx,ebx   # fraction digit count
    xor r15d,r15d # significant digit count (starting at first non-zero)
    lea rdi,[rip+input_float_num]
    xor eax,eax
    mov ecx,FLOAT_BIG_WORDS*2
    cld
    rep stosq
    mov qword ptr [rip+input_float_den],1
    cmp byte ptr [r12],45
    jne .Lflt_rf_plus
    or r14d,1
    inc r12
    jmp .Lflt_rf_mantissa
.Lflt_rf_plus:
    cmp byte ptr [r12],43
    jne .Lflt_rf_mantissa
    inc r12
.Lflt_rf_mantissa:
    cmp r12,r13
    jae .Lflt_rf_mantissa_done
    movzx esi,byte ptr [r12]
    cmp esi,46
    je .Lflt_rf_point
    cmp esi,101
    je .Lflt_rf_mantissa_done
    cmp esi,69
    je .Lflt_rf_mantissa_done
    sub esi,48
    cmp esi,9
    ja bjs_input_number_error
    or r14d,4
    test r14d,2
    jz .Lflt_rf_digit
    inc rbx
.Lflt_rf_digit:
    inc r12
    test r15,r15
    jnz .Lflt_rf_accum
    test esi,esi
    jz .Lflt_rf_mantissa
.Lflt_rf_accum:
    inc r15d
    cmp r15d,FLOAT_MAX_DIGITS
    ja bjs_input_number_error
    lea rdi,[rip+input_float_num]
    call input_big_mul10_add
    jmp .Lflt_rf_mantissa
.Lflt_rf_point:
    test r14d,2
    jnz bjs_input_number_error
    or r14d,2
    inc r12
    jmp .Lflt_rf_mantissa
.Lflt_rf_mantissa_done:
    test r14d,4
    jz bjs_input_number_error
    neg rbx  # effective exponent = parsed exponent - fraction digits
    cmp r12,r13
    jae .Lflt_rf_order
    inc r12  # 'e' or 'E'
    xor r10d,r10d
    cmp r12,r13
    jae bjs_input_number_error
    cmp byte ptr [r12],45
    jne .Lflt_rf_exp_plus
    mov r10d,1
    inc r12
    jmp .Lflt_rf_exp_start
.Lflt_rf_exp_plus:
    cmp byte ptr [r12],43
    jne .Lflt_rf_exp_start
    inc r12
.Lflt_rf_exp_start:
    cmp r12,r13
    jae bjs_input_number_error
    xor r11d,r11d
.Lflt_rf_exp_digit:
    movzx eax,byte ptr [r12]
    sub eax,48
    cmp eax,9
    ja bjs_input_number_error
    imul r11d,r11d,10
    add r11d,eax
    cmp r11d,FLOAT_MAX_EXP
    ja bjs_input_number_error
    inc r12
    cmp r12,r13
    jb .Lflt_rf_exp_digit
    test r10d,r10d
    jz .Lflt_rf_exp_add
    neg r11d
.Lflt_rf_exp_add:
    movsxd r11,r11d
    add rbx,r11
.Lflt_rf_order:
    test r15d,r15d
    jz .Lflt_rf_zero
    lea rax,[rbx+r15-1] # highest decimal digit exponent
    cmp rax,308
    jg bjs_input_number_error
    cmp rax,-324
    jl .Lflt_rf_zero
    # Build rational numerator / denominator exactly.
    test rbx,rbx
    jz .Lflt_rf_normalize
    js .Lflt_rf_scale_den
.Lflt_rf_scale_num:
    lea rdi,[rip+input_float_num]
    xor esi,esi
    call input_big_mul10_add
    dec rbx
    jnz .Lflt_rf_scale_num
    jmp .Lflt_rf_normalize
.Lflt_rf_scale_den:
    lea rdi,[rip+input_float_den]
    xor esi,esi
    call input_big_mul10_add
    inc rbx
    jnz .Lflt_rf_scale_den
.Lflt_rf_normalize:
    lea rdi,[rip+input_float_num]
    call input_big_bitlen
    mov rbx,rax
    lea rdi,[rip+input_float_den]
    call input_big_bitlen
    sub rbx,rax  # candidate unbiased binary exponent
    jz .Lflt_rf_check_ratio
    js .Lflt_rf_shift_num
    lea rdi,[rip+input_float_den]
    mov esi,ebx
    call input_big_shift
    jmp .Lflt_rf_check_ratio
.Lflt_rf_shift_num:
    lea rdi,[rip+input_float_num]
    mov esi,ebx
    neg esi
    call input_big_shift
.Lflt_rf_check_ratio:
    lea rdi,[rip+input_float_num]
    lea rsi,[rip+input_float_den]
    call input_big_cmp
    test eax,eax
    jns .Lflt_rf_range
    lea rdi,[rip+input_float_num]
    mov esi,1
    call input_big_shift
    dec rbx
.Lflt_rf_range:
    # Rational now in [1,2), original magnitude = ratio * 2^RBX.
    test r14d,8
    jnz .Lflt_rf_range32
    cmp rbx,1023
    jg bjs_input_number_error
    cmp rbx,-1075
    jl .Lflt_rf_zero
    je .Lflt_rf_half_min
    # Emit one leading bit plus fraction bits. For subnormals,
    # absolute unit is 2^-1074, so fewer explicit bits are needed.
    mov r15d,1
    mov r12d,52
    cmp rbx,-1022
    jge .Lflt_rf_initial_sub
    lea r12,[rbx+1074]
    jmp .Lflt_rf_initial_sub
.Lflt_rf_range32:
    cmp rbx,127
    jg bjs_input_number_error
    cmp rbx,-150
    jl .Lflt_rf_zero
    je .Lflt_rf_half_min
    mov r15d,1
    mov r12d,23
    cmp rbx,-126
    jge .Lflt_rf_initial_sub
    lea r12,[rbx+149]
.Lflt_rf_initial_sub:
    lea rdi,[rip+input_float_num]
    lea rsi,[rip+input_float_den]
    call input_big_sub
.Lflt_rf_bit:
    test r12,r12
    jz .Lflt_rf_round
    shl r15,1
    lea rdi,[rip+input_float_num]
    mov esi,1
    call input_big_shift
    lea rdi,[rip+input_float_num]
    lea rsi,[rip+input_float_den]
    call input_big_cmp
    test eax,eax
    js .Lflt_rf_next_bit
    lea rdi,[rip+input_float_num]
    lea rsi,[rip+input_float_den]
    call input_big_sub
    inc r15
.Lflt_rf_next_bit:
    dec r12
    jmp .Lflt_rf_bit
.Lflt_rf_round:
    # compare 2*remainder to denominator. Round exact ties to even.
    lea rdi,[rip+input_float_num]
    mov esi,1
    call input_big_shift
    lea rdi,[rip+input_float_num]
    lea rsi,[rip+input_float_den]
    call input_big_cmp
    test eax,eax
    jg .Lflt_rf_round_up
    js .Lflt_rf_pack
    test r15b,1
    jz .Lflt_rf_pack
.Lflt_rf_round_up:
    inc r15
.Lflt_rf_pack:
    test r14d,8
    jnz .Lflt_rf_pack32
    cmp rbx,-1022
    jl .Lflt_rf_subnormal
    bt r15,53
    jnc .Lflt_rf_normal_pack
    shr r15,1
    inc rbx
    cmp rbx,1023
    jg bjs_input_number_error
.Lflt_rf_normal_pack:
    btr r15,52
    lea rax,[rbx+1023]
    shl rax,52
    or rax,r15
    jmp .Lflt_rf_sign
.Lflt_rf_pack32:
    cmp rbx,-126
    jl .Lflt_rf_subnormal
    bt r15,24
    jnc .Lflt_rf_normal_pack32
    shr r15,1
    inc rbx
    cmp rbx,127
    jg bjs_input_number_error
.Lflt_rf_normal_pack32:
    btr r15,23
    lea rax,[rbx+127]
    shl rax,23
    or rax,r15
    jmp .Lflt_rf_sign
.Lflt_rf_subnormal:
    # If rounding reaches bit 52 this encodes minimum normal already.
    mov rax,r15
    jmp .Lflt_rf_sign
.Lflt_rf_half_min:
    # ratio==1 is exactly halfway to smallest subnormal: ties to zero.
    lea rdi,[rip+input_float_num]
    lea rsi,[rip+input_float_den]
    call input_big_cmp
    test eax,eax
    setg al
    movzx eax,al
    jmp .Lflt_rf_sign
.Lflt_rf_zero:
    xor eax,eax
.Lflt_rf_sign:
    test r14d,1
    jz .Lflt_rf_return
    test r14d,8
    jz .Lflt_rf_negative64
    bts rax,31
    jmp .Lflt_rf_return
.Lflt_rf_negative64:
    bts rax,63
.Lflt_rf_return:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

# Fixed-width unsigned limb helpers. Little-endian limbs.
# rdi pointer, esi added digit (0..9). Overflow is a numeric error.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_big_mul10_add
.endif
input_big_mul10_add:
    mov r8d,esi
    mov ecx,FLOAT_BIG_WORDS
    mov r9d,10
.Lflt_bm_loop:
    mov rax,[rdi]
    mul r9
    add rax,r8
    adc rdx,0
    mov [rdi],rax
    mov r8,rdx
    add rdi,8
    dec ecx
    jnz .Lflt_bm_loop
    test r8,r8
    jnz bjs_input_number_error
    ret

# rdi=pointer -> RAX bit length (zero for zero).
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_big_bitlen
.endif
input_big_bitlen:
    mov ecx,FLOAT_BIG_WORDS-1
.Lflt_bb_scan:
    mov rax,[rdi+rcx*8]
    test rax,rax
    jnz .Lflt_bb_found
    dec ecx
    jns .Lflt_bb_scan
    xor eax,eax
    ret
.Lflt_bb_found:
    bsr rax,rax
    shl ecx,6
    lea rax,[rax+rcx+1]
    ret

# rdi=pointer, esi=nonnegative shift count. Single-bit loops, carry
# chained across all limbs. Maximum shifts are bounded by input range.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_big_shift
.endif
input_big_shift:
    test esi,esi
    jz .Lflt_bs_done
    mov r8,rdi
.Lflt_bs_outer:
    mov rdi,r8
    mov ecx,FLOAT_BIG_WORDS
    clc
.Lflt_bs_limb:
    rcl qword ptr [rdi],1
    lea rdi,[rdi+8]
    dec ecx
    jnz .Lflt_bs_limb
    jc bjs_input_number_error
    dec esi
    jnz .Lflt_bs_outer
.Lflt_bs_done:
    ret

# rdi, rsi pointers -> EAX=-1, 0, 1.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_big_cmp
.endif
input_big_cmp:
    mov ecx,FLOAT_BIG_WORDS-1
.Lflt_bc_loop:
    mov rax,[rdi+rcx*8]
    cmp rax,[rsi+rcx*8]
    jb .Lflt_bc_less
    ja .Lflt_bc_greater
    dec ecx
    jns .Lflt_bc_loop
    xor eax,eax
    ret
.Lflt_bc_less:
    mov eax,-1
    ret
.Lflt_bc_greater:
    mov eax,1
    ret

# rdi -= rsi, requires nonnegative difference.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_big_sub
.endif
input_big_sub:
    mov ecx,FLOAT_BIG_WORDS
    clc
.Lflt_bsub_loop:
    mov rax,[rdi]
    sbb rax,[rsi]
    mov [rdi],rax
    lea rdi,[rdi+8]
    lea rsi,[rsi+8]
    dec ecx
    jnz .Lflt_bsub_loop
    jc bjs_input_number_error
    ret
