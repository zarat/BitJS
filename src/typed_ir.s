# Hybrid typed IR, version 1. Scalar instructions live in stable fixed-size
# records, referenced by binary anchors within unmigrated raw ASM fragments.
# No target assembly for these records is emitted until ir_finish.
# Anchor: reserved byte 0x1e followed by a little-endian u64 record index.
.equ IR_ANCHOR,30
.equ IR_ANCHOR_SIZE,9
.equ IR_KIND,0
.equ IR_OP,4
.equ IR_LHS,8
.equ IR_RHS,12
.equ IR_COMMON,16
.equ IR_RESULT,20
.equ IR_BITS,24
.equ IR_FLAGS,28
.equ IR_LWORDS,32
.equ IR_RESERVED,36
.equ IR_SOURCE,40
.equ IR_LOW,48
.equ IR_HIGH,56
.equ IR_SHIFT,6
.equ IR_SIZE,1<<IR_SHIFT
.equ IR_BINARY,1
.equ IR_CONST,2
.equ IR_PUSH,3
.equ IR_UNARY,4
.equ IR_BRANCH,5
.equ IRF_CALL,1
.equ IRF_TRAP,2
.equ IRF_UNSIGNED,4
.equ IRF_INT,8
.equ IRF_FLOAT,16
.equ IRF_BOOL,32
.equ IRF_CHAR,64
.equ IRF_COMPARE,128

# Scalar binary typing. Inputs edi=op, esi=left type, edx=right type.
# Outputs eax=result (0=unmigrated, -1=invalid), ecx=common, edx=width,
# r8d=effects/category/signedness. This function emits no code.
ir_infer_binary:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12d,edi
    mov r13d,esi
    mov r14d,edx
    mov eax,r13d
    call int_info
    test eax,eax
    jnz .Ltir_infer_int
    cmp r13d,TF32
    je .Ltir_infer_f32
    cmp r13d,TF64
    je .Ltir_infer_f64
    cmp r13d,TBOOL
    je .Ltir_infer_bool
    cmp r13d,TCHAR
    je .Ltir_infer_char
    xor eax,eax          # retain existing managed/nominal path
    jmp .Ltir_infer_exit
.Ltir_infer_int:
    mov r15d,eax
    mov ebx,edx
    mov eax,r14d
    call int_info
    test eax,eax
    jz .Ltir_infer_invalid
    cmp edx,ebx
    jne .Ltir_infer_mixed
    cmp eax,r15d
    jbe .Ltir_infer_int_ops
    jmp .Ltir_infer_promote
.Ltir_infer_mixed:
    test ebx,ebx
    jnz .Ltir_infer_left_unsigned
    cmp r15d,eax
    ja .Ltir_infer_int_ops
    jmp .Ltir_infer_invalid
.Ltir_infer_left_unsigned:
    cmp eax,r15d
    jbe .Ltir_infer_invalid
.Ltir_infer_promote:
    mov r13d,r14d
    mov r15d,eax
    mov ebx,edx
.Ltir_infer_int_ops:
    mov r8d,IRF_INT
    test ebx,ebx
    jz .Ltir_infer_int_signed
    or r8d,IRF_UNSIGNED
.Ltir_infer_int_signed:
    cmp r12d,43
    je .Ltir_infer_result
    cmp r12d,45
    je .Ltir_infer_result
    cmp r12d,38
    je .Ltir_infer_result
    cmp r12d,124
    je .Ltir_infer_result
    cmp r12d,94
    je .Ltir_infer_result
    cmp r12d,42
    je .Ltir_infer_wide_helper
    cmp r12d,OP_SHL
    je .Ltir_infer_wide_helper
    cmp r12d,OP_SHR
    je .Ltir_infer_wide_helper
    cmp r12d,OP_USHR
    je .Ltir_infer_wide_helper
    cmp r12d,47
    je .Ltir_infer_div
    cmp r12d,37
    je .Ltir_infer_div
    cmp r12d,OP_POWER
    je .Ltir_infer_pow
    cmp r15d,128
    jne .Ltir_infer_compare
    or r8d,IRF_CALL
    jmp .Ltir_infer_compare
.Ltir_infer_wide_helper:
    cmp r15d,128
    jne .Ltir_infer_result
    or r8d,IRF_CALL
    jmp .Ltir_infer_result
.Ltir_infer_div:
    or r8d,IRF_TRAP
    jmp .Ltir_infer_wide_helper
.Ltir_infer_pow:
    or r8d,IRF_CALL
    test ebx,ebx
    jnz .Ltir_infer_result
    or r8d,IRF_TRAP
    jmp .Ltir_infer_result
.Ltir_infer_f32:
    mov r15d,32
    jmp .Ltir_infer_float
.Ltir_infer_f64:
    mov r15d,64
.Ltir_infer_float:
    cmp r13d,r14d
    jne .Ltir_infer_invalid
    mov r8d,IRF_FLOAT
    cmp r12d,43
    je .Ltir_infer_result
    cmp r12d,45
    je .Ltir_infer_result
    cmp r12d,42
    je .Ltir_infer_result
    cmp r12d,47
    je .Ltir_infer_result
    jmp .Ltir_infer_compare
.Ltir_infer_bool:
    cmp r14d,TBOOL
    jne .Ltir_infer_invalid
    mov r15d,1
    mov r8d,IRF_BOOL
    cmp r12d,OP_EQ
    je .Ltir_infer_cmp_result
    cmp r12d,OP_NE
    je .Ltir_infer_cmp_result
    jmp .Ltir_infer_invalid
.Ltir_infer_char:
    cmp r14d,TCHAR
    jne .Ltir_infer_invalid
    mov r15d,32
    mov r8d,IRF_CHAR|IRF_UNSIGNED
.Ltir_infer_compare:
    cmp r12d,OP_EQ
    je .Ltir_infer_cmp_result
    cmp r12d,OP_NE
    je .Ltir_infer_cmp_result
    cmp r12d,60
    je .Ltir_infer_cmp_result
    cmp r12d,62
    je .Ltir_infer_cmp_result
    cmp r12d,OP_LE
    je .Ltir_infer_cmp_result
    cmp r12d,OP_GE
    jne .Ltir_infer_invalid
.Ltir_infer_cmp_result:
    or r8d,IRF_COMPARE
    mov eax,TBOOL
    jmp .Ltir_infer_finish
.Ltir_infer_result:
    mov eax,r13d
.Ltir_infer_finish:
    mov ecx,r13d
    mov edx,r15d
    jmp .Ltir_infer_exit
.Ltir_infer_invalid:
    mov eax,-1
.Ltir_infer_exit:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

# rdi=pointer to stack record, immutable. Append record, then anchor.
# rax=result type. The vector may move; anchors never store pointers.
ir_append:
    push r12
    push r13
    mov r12,rdi
    mov r13,[rip+ir_count]
    mov rsi,r13
    inc rsi
    imul rsi,IR_SIZE
    jo compiler_capacity_error
    lea rdi,[rip+ir_records]
    call vec_ensure
    mov rdi,r13
    shl rdi,IR_SHIFT
    add rdi,rax
    mov rsi,r12
    mov ecx,IR_SIZE/8
    cld
    rep movsq
    inc qword ptr [rip+ir_count]
    sub rsp,16
    mov byte ptr [rsp],IR_ANCHOR
    mov [rsp+1],r13
    mov rdi,rsp
    mov esi,IR_ANCHOR_SIZE
    call emit_span
    add rsp,16
    mov eax,[r12+IR_RESULT]
    pop r13
    pop r12
    ret

# Parser API replacing scalar binary emission. rcx=operator token pointer.
# Managed values and nominal comparisons continue through the legacy emitter.
binary_emit:
    sub rsp,IR_SIZE
    mov dword ptr [rsp+IR_KIND],IR_BINARY
    mov [rsp+IR_OP],edi
    mov [rsp+IR_LHS],esi
    mov [rsp+IR_RHS],edx
    sub rcx,[rip+source]
    mov [rsp+IR_SOURCE],rcx
    call ir_infer_binary
    test eax,eax
    jz .Ltir_binary_legacy
    js .Lbad_binary
    mov [rsp+IR_COMMON],ecx
    mov [rsp+IR_RESULT],eax
    mov [rsp+IR_BITS],edx
    mov [rsp+IR_FLAGS],r8d
    mov eax,[rsp+IR_LHS]
    call int_info
    xor ecx,ecx
    cmp eax,128
    sete cl
    inc ecx
    mov [rsp+IR_LWORDS],ecx
    mov dword ptr [rsp+IR_RESERVED],0
    mov qword ptr [rsp+IR_LOW],0
    mov qword ptr [rsp+IR_HIGH],0
    mov rdi,rsp
    call ir_append
    add rsp,IR_SIZE
    ret
.Ltir_binary_legacy:
    mov edi,[rsp+IR_OP]
    mov esi,[rsp+IR_LHS]
    mov edx,[rsp+IR_RHS]
    add rsp,IR_SIZE
    jmp binary_emit_legacy

# Typed operand-save delimiting an expression, and pure integer/bool unary.
# EAX=type, RCX=operator source pointer. For PUSH, R8 flags are derived;
# non-scalar operands retain the original raw push. No new parser semantics.
ir_emit_push:
    push rcx
    call ir_const_type
    pop rcx
    test edx,edx
    jz emit_push_lhs
    mov edi,IR_PUSH
    xor esi,esi
    jmp ir_emit_aux
# EAX=type, ESI=operator, RCX=source pointer.
ir_emit_unary:
    mov edi,IR_UNARY
ir_emit_aux:
    sub rsp,IR_SIZE
    mov [rsp+IR_KIND],edi
    mov [rsp+IR_OP],esi
    mov qword ptr [rsp+IR_LHS],0
    mov [rsp+IR_COMMON],eax
    mov [rsp+IR_RESULT],eax
    mov qword ptr [rsp+IR_LWORDS],0
    sub rcx,[rip+source]
    mov [rsp+IR_SOURCE],rcx
    mov qword ptr [rsp+IR_LOW],0
    mov qword ptr [rsp+IR_HIGH],0
    call ir_const_type
    test edx,edx
    jz ir_internal_error
    mov [rsp+IR_BITS],edx
    mov [rsp+IR_FLAGS],r8d
    cmp dword ptr [rsp+IR_KIND],IR_PUSH
    jne .Ltir_aux_append
    xor eax,eax
    cmp edx,128
    sete al
    inc eax
    mov [rsp+IR_LWORDS],eax
.Ltir_aux_append:
    mov rdi,rsp
    call ir_append
    add rsp,IR_SIZE
    ret

# Statement-only conditional branch: RDI = target label, ESI = 0 for
# jz, 1 for jnz; RCX = position. The bool is consumed (not live on either
# edge), unlike the short-circuit expression implementation.
ir_emit_branch:
    sub rsp,IR_SIZE
    mov dword ptr [rsp+IR_KIND],IR_BRANCH
    mov [rsp+IR_OP],esi
    mov qword ptr [rsp+IR_LHS],0
    mov dword ptr [rsp+IR_COMMON],TBOOL
    mov dword ptr [rsp+IR_RESULT],TBOOL
    mov dword ptr [rsp+IR_BITS],1
    mov dword ptr [rsp+IR_FLAGS],IRF_BOOL
    mov qword ptr [rsp+IR_LWORDS],0
    sub rcx,[rip+source]
    mov [rsp+IR_SOURCE],rcx
    mov [rsp+IR_LOW],rdi
    mov qword ptr [rsp+IR_HIGH],0
    mov rdi,rsp
    call ir_append
    add rsp,IR_SIZE
    ret

# Constant type metadata. EAX=type -> EDX width, R8D flags; EDX=0 invalid.
ir_const_type:
    push rax
    call int_info
    mov r8d,IRF_INT
    test edx,edx
    jz .Ltir_const_width
    or r8d,IRF_UNSIGNED
.Ltir_const_width:
    mov edx,eax
    pop rax
    test edx,edx
    jnz .Ltir_const_type_ret
    cmp eax,TBOOL
    je .Ltir_const_bool
    cmp eax,TCHAR
    je .Ltir_const_char
    cmp eax,TF32
    je .Ltir_const_f32
    cmp eax,TF64
    jne .Ltir_const_type_ret
    mov edx,64
    mov r8d,IRF_FLOAT
    ret
.Ltir_const_f32:
    mov edx,32
    mov r8d,IRF_FLOAT
    ret
.Ltir_const_bool:
    mov edx,1
    mov r8d,IRF_BOOL
    ret
.Ltir_const_char:
    mov edx,32
    mov r8d,IRF_CHAR|IRF_UNSIGNED
.Ltir_const_type_ret:
    ret

# edi=scalar type, rsi=low, rdx=high (zero if <=64 bits),
# rcx=source token pointer. Constants have no stack input/effects.
ir_emit_const:
    sub rsp,IR_SIZE
    mov dword ptr [rsp+IR_KIND],IR_CONST
    mov dword ptr [rsp+IR_OP],0
    mov qword ptr [rsp+IR_LHS],0
    mov [rsp+IR_COMMON],edi
    mov [rsp+IR_RESULT],edi
    mov qword ptr [rsp+IR_LWORDS],0
    sub rcx,[rip+source]
    mov [rsp+IR_SOURCE],rcx
    mov [rsp+IR_LOW],rsi
    mov [rsp+IR_HIGH],rdx
    mov eax,edi
    call ir_const_type
    test edx,edx
    jz ir_internal_error
    mov [rsp+IR_BITS],edx
    mov [rsp+IR_FLAGS],r8d
    mov rdi,rsp
    call ir_append
    add rsp,IR_SIZE
    ret

# A sole F64 literal may be replaced by exact F32 rounding. The parser
# guarantees no intervening typed instructions except that constant;
# verify the tail anchor and discard its record before rewriting the span.
# RDI = address at float_literal_offset (within the current output vector).
ir_rewind_float:
    mov rax,[rip+ir_count]
    test rax,rax
    jz ir_internal_error
    dec rax
    lea rcx,[rdi+IR_ANCHOR_SIZE]
    cmp rcx,[rip+out_ptr]
    ja ir_internal_error
    cmp byte ptr [rdi],IR_ANCHOR
    jne ir_internal_error
    cmp [rdi+1],rax
    jne ir_internal_error
    mov rdx,rax
    shl rdx,IR_SHIFT
    add rdx,[rip+ir_records]
    cmp dword ptr [rdx+IR_KIND],IR_CONST
    jne ir_internal_error
    cmp dword ptr [rdx+IR_RESULT],TF64
    jne ir_internal_error
    mov [rip+ir_count],rax
    ret

# Verifier: recompute canonical contract from opcode and operand types,
# enforce exact metadata, location bounds, reserved fields and value lanes.
# Does not emit code and is used even at -O0 and on typed dump.
ir_verify_record:
    push r12
    mov r12,rdi
    cmp dword ptr [r12+IR_RESERVED],0
    jne ir_internal_error
    mov rax,[rip+source_end]
    sub rax,[rip+source]
    cmp [r12+IR_SOURCE],rax
    ja ir_internal_error
    cmp dword ptr [r12+IR_KIND],IR_CONST
    je .Ltir_verify_const
    cmp dword ptr [r12+IR_KIND],IR_PUSH
    je .Ltir_verify_aux
    cmp dword ptr [r12+IR_KIND],IR_UNARY
    je .Ltir_verify_aux
    cmp dword ptr [r12+IR_KIND],IR_BRANCH
    je .Ltir_verify_branch
    cmp dword ptr [r12+IR_KIND],IR_BINARY
    jne ir_internal_error
    mov rax,[r12+IR_LOW]
    or rax,[r12+IR_HIGH]
    jnz ir_internal_error
    mov edi,[r12+IR_OP]
    mov esi,[r12+IR_LHS]
    mov edx,[r12+IR_RHS]
    call ir_infer_binary
    test eax,eax
    jle ir_internal_error
    cmp eax,[r12+IR_RESULT]
    jne ir_internal_error
    cmp ecx,[r12+IR_COMMON]
    jne ir_internal_error
    cmp edx,[r12+IR_BITS]
    jne ir_internal_error
    cmp r8d,[r12+IR_FLAGS]
    jne ir_internal_error
    mov eax,[r12+IR_LHS]
    call int_info
    xor ecx,ecx
    cmp eax,128
    sete cl
    inc ecx
    cmp [r12+IR_LWORDS],ecx
    jne ir_internal_error
    pop r12
    ret
.Ltir_verify_branch:
    cmp dword ptr [r12+IR_OP],3
    ja ir_internal_error
    mov rax,[r12+IR_LHS]
    or rax,[r12+IR_LWORDS]
    or rax,[r12+IR_HIGH]
    jnz ir_internal_error
    cmp dword ptr [r12+IR_COMMON],TBOOL
    jne ir_internal_error
    cmp dword ptr [r12+IR_RESULT],TBOOL
    jne ir_internal_error
    cmp dword ptr [r12+IR_BITS],1
    jne ir_internal_error
    cmp dword ptr [r12+IR_FLAGS],IRF_BOOL
    jne ir_internal_error
    mov rax,[r12+IR_LOW]
    cmp rax,[rip+label_id]
    jae ir_internal_error
    jmp .Ltir_verify_ok
.Ltir_verify_aux:
    mov rax,[r12+IR_LOW]
    or rax,[r12+IR_HIGH]
    or rax,[r12+IR_LHS]
    jnz ir_internal_error
    mov eax,[r12+IR_RESULT]
    cmp eax,[r12+IR_COMMON]
    jne ir_internal_error
    call ir_const_type
    test edx,edx
    jz ir_internal_error
    cmp edx,[r12+IR_BITS]
    jne ir_internal_error
    cmp r8d,[r12+IR_FLAGS]
    jne ir_internal_error
    cmp dword ptr [r12+IR_KIND],IR_PUSH
    jne .Ltir_verify_unary
    cmp dword ptr [r12+IR_OP],0
    jne ir_internal_error
    xor eax,eax
    cmp edx,128
    sete al
    inc eax
    cmp [r12+IR_LWORDS],eax
    jne ir_internal_error
    jmp .Ltir_verify_ok
.Ltir_verify_unary:
    cmp dword ptr [r12+IR_LWORDS],0
    jne ir_internal_error
    cmp dword ptr [r12+IR_OP],33
    je .Ltir_verify_not_bool
    test r8d,IRF_INT
    jz ir_internal_error
    cmp dword ptr [r12+IR_OP],45
    je .Ltir_verify_ok
    cmp dword ptr [r12+IR_OP],126
    je .Ltir_verify_ok
    jmp ir_internal_error
.Ltir_verify_not_bool:
    cmp eax,TBOOL
    jne ir_internal_error
    jmp .Ltir_verify_ok
.Ltir_verify_const:
    cmp dword ptr [r12+IR_OP],0
    jne ir_internal_error
    cmp qword ptr [r12+IR_LHS],0
    jne ir_internal_error
    cmp dword ptr [r12+IR_LWORDS],0
    jne ir_internal_error
    mov eax,[r12+IR_RESULT]
    cmp eax,[r12+IR_COMMON]
    jne ir_internal_error
    call ir_const_type
    test edx,edx
    jz ir_internal_error
    cmp edx,[r12+IR_BITS]
    jne ir_internal_error
    cmp r8d,[r12+IR_FLAGS]
    jne ir_internal_error
    cmp edx,128
    je .Ltir_verify_ok
    cmp qword ptr [r12+IR_HIGH],0
    jne ir_internal_error
    mov rax,[r12+IR_LOW]
    cmp edx,64
    je .Ltir_verify_ok
    # Canonical narrow integer sign-extension or unsigned/float/bool/char
    # zero-extension. Width is in [1,32] here.
    mov ecx,64
    sub ecx,edx
    mov rdx,rax
    shl rdx,cl
    test r8d,IRF_INT
    jz .Ltir_verify_unsigned
    test r8d,IRF_UNSIGNED
    jnz .Ltir_verify_unsigned
    sar rdx,cl
    jmp .Ltir_verify_bits
.Ltir_verify_unsigned:
    shr rdx,cl
.Ltir_verify_bits:
    cmp rdx,rax
    jne ir_internal_error
    test r8d,IRF_CHAR
    jz .Ltir_verify_ok
    cmp eax,0x10ffff
    ja ir_internal_error
    cmp eax,0xd800
    jb .Ltir_verify_ok
    cmp eax,0xdfff
    jbe ir_internal_error
.Ltir_verify_ok:
    pop r12
    ret

# Verified constant lowering. Preserve exact 0.0.22 assembler sequences,
# including xor for false and the high lane of 128-bit constants.
ir_lower_const:
    push r12
    mov r12,rdi
    mov eax,[r12+IR_RESULT]
    cmp eax,TBOOL
    jne .Ltir_lower_const_char
    cmp qword ptr [r12+IR_LOW],0
    je .Ltir_const_false
    E "    mov eax,1\n"
    jmp .Ltir_const_ret
.Ltir_const_false:
    E "    xor eax,eax\n"
    jmp .Ltir_const_ret
.Ltir_lower_const_char:
    cmp eax,TCHAR
    je .Ltir_const_low32
    cmp eax,TF32
    je .Ltir_const_low32
    E "    movabs rax,"
    jmp .Ltir_const_low
.Ltir_const_low32:
    E "    mov eax,"
.Ltir_const_low:
    mov rdi,[r12+IR_LOW]
    call emit_num
    E "\n"
    cmp dword ptr [r12+IR_BITS],128
    jne .Ltir_const_ret
    E "    movabs rdx,"
    mov rdi,[r12+IR_HIGH]
    call emit_num
    E "\n"
.Ltir_const_ret:
    mov eax,[r12+IR_RESULT]
    pop r12
    ret

# Verified operand save and unary operations; identical O0 lowering.
ir_lower_aux:
    push r12
    mov r12,rdi
    mov eax,[r12+IR_RESULT]
    cmp dword ptr [r12+IR_KIND],IR_PUSH
    jne .Ltir_lower_unary
    call emit_push_lhs
    jmp .Ltir_lower_aux_done
.Ltir_lower_unary:
    cmp dword ptr [r12+IR_OP],33
    jne .Ltir_lower_int_unary
    E "    xor eax,1\n"
    jmp .Ltir_lower_aux_done
.Ltir_lower_int_unary:
    cmp dword ptr [r12+IR_OP],45
    jne .Ltir_lower_bit_not
    E "    neg rax\n"
    cmp dword ptr [r12+IR_BITS],128
    jne .Ltir_lower_normalize
    E "    adc rdx,0\n    neg rdx\n"
    jmp .Ltir_lower_normalize
.Ltir_lower_bit_not:
    E "    not rax\n"
    cmp dword ptr [r12+IR_BITS],128
    jne .Ltir_lower_normalize
    E "    not rdx\n"
.Ltir_lower_normalize:
    mov eax,[r12+IR_RESULT]
    call normalize_integer
.Ltir_lower_aux_done:
    mov eax,[r12+IR_RESULT]
    pop r12
    ret

# Branch mode 0/1 is jz/jnz; 2/3 are proven taken/fallthrough.
ir_lower_branch:
    push r12
    mov r12,rdi
    cmp dword ptr [r12+IR_OP],3
    je .Ltir_branch_done
    cmp dword ptr [r12+IR_OP],2
    je .Ltir_branch_jump
    E "    test rax,rax\n"
    cmp dword ptr [r12+IR_OP],0
    jne .Ltir_branch_nonzero
    E "    jz "
    jmp .Ltir_branch_label
.Ltir_branch_nonzero:
    E "    jnz "
    jmp .Ltir_branch_label
.Ltir_branch_jump:
    E "    jmp "
.Ltir_branch_label:
    mov rdi,[r12+IR_LOW]
    call emit_label_ref
    E "\n"
.Ltir_branch_done:
    mov eax,TBOOL
    pop r12
    ret

.include "src/ir_optimizer.s"
.include "src/compare_branch.s"

# Process completed hybrid stream. Move raw spans into a new output vector
# and replace anchors by lowering, or by readable typed records in dump mode.
# Anchor IDs must be exactly 0..count-1 in order, not skipped or repeated.
# Every record is verified before its lowering; no executable is published
# until the whole pass succeeds. Old raw buffer remains immutable.
ir_finish:
.ifdef NATIVE_DRIVER
    cmp dword ptr [rip+opt_level],1
    jne .Ltir_skip_opt
    cmp dword ptr [rip+native_ir],2
    je .Ltir_skip_opt
    cmp qword ptr [rip+ir_count],0
    je .Ltir_skip_opt
    call ir_fold_regions
.Ltir_skip_opt:
.endif
    cmp qword ptr [rip+ir_count],0
    jne .Ltir_finish_start
.ifdef NATIVE_DRIVER
    cmp dword ptr [rip+native_ir],2
    je .Ltir_finish_start
.endif
    # Zero-record fast path still rejects a stray anchor.
    mov rdi,[rip+output]
    mov rcx,[rip+out_ptr]
    sub rcx,rdi
    jz .Ltir_finish_empty
    mov al,IR_ANCHOR
    cld
    repne scasb
    je ir_internal_error
.Ltir_finish_empty:
    ret
.Ltir_finish_start:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,[rip+output]
    push r12
    mov r13,[rip+out_ptr]
    mov r15,[rip+output+8]
    mov qword ptr [rip+output],0
    mov qword ptr [rip+output+8],0
    mov qword ptr [rip+out_ptr],0
    lea rdi,[rip+output]
    mov rsi,r13
    sub rsi,r12
    inc rsi
    call vec_ensure
    mov [rip+out_ptr],rax
    xor ebx,ebx
.ifdef NATIVE_DRIVER
    cmp dword ptr [rip+native_ir],2
    jne .Ltir_finish_loop
    E "; BitJS typed IR v2 (hybrid scalar records + raw ASM)\n"
    E "; source offsets refer to lowered source; operands use current stack/register ABI\n"
.endif
.Ltir_finish_loop:
    cmp r12,r13
    jae .Ltir_finish_done
    mov rdi,r12
    mov rcx,r13
    sub rcx,r12
    mov al,IR_ANCHOR
    cld
    repne scasb
    jne .Ltir_finish_tail
    lea r14,[rdi-1]
    mov rsi,r14
    sub rsi,r12
    mov rdi,r12
    call emit_span
    mov r12,r14
    lea rax,[r12+IR_ANCHOR_SIZE]
    cmp rax,r13
    ja ir_internal_error
    cmp [r12+1],rbx
    jne ir_internal_error
    cmp rbx,[rip+ir_count]
    jae ir_internal_error
    mov r14,rbx
    shl r14,IR_SHIFT
    add r14,[rip+ir_records]
    mov rdi,r14
    call ir_verify_record
    mov rdi,r14
.ifdef NATIVE_DRIVER
    cmp dword ptr [rip+native_ir],2
    jne .Ltir_finish_lower
    mov rsi,rbx
    call ir_dump_record
    jmp .Ltir_finish_next
.Ltir_finish_lower:
.endif
    cmp dword ptr [r14+IR_KIND],IR_CONST
    jne .Ltir_finish_binary
    call ir_lower_const
    jmp .Ltir_finish_result
.Ltir_finish_binary:
    cmp dword ptr [r14+IR_KIND],IR_BINARY
    jne .Ltir_finish_aux
.ifdef NATIVE_DRIVER
    cmp dword ptr [rip+opt_level],1
    jne .Ltir_binary_regular
    test dword ptr [r14+IR_FLAGS],IRF_COMPARE
    jz .Ltir_binary_regular
    lea rax,[r12+IR_ANCHOR_SIZE*2]
    cmp rax,r13
    ja .Ltir_binary_regular
    cmp byte ptr [r12+IR_ANCHOR_SIZE],IR_ANCHOR
    jne .Ltir_binary_regular
    lea rax,[rbx+1]
    cmp [r12+IR_ANCHOR_SIZE+1],rax
    jne ir_internal_error
    cmp rax,[rip+ir_count]
    jae ir_internal_error
    lea rdi,[r14+IR_SIZE]
    call ir_verify_record
    mov rdi,r14
    lea rsi,[r14+IR_SIZE]
    call ir_lower_cmp_branch
    test eax,eax
    jz .Ltir_binary_regular
    # Both original records and anchor IDs were checked. Consume following
    # statement branch as well; do not lower or re-materialize its bool.
    add r12,IR_ANCHOR_SIZE
    inc rbx
    jmp .Ltir_finish_next
.Ltir_binary_regular:
    mov rdi,r14
.endif
    call binary_lower_scalar
    jmp .Ltir_finish_result
.Ltir_finish_aux:
    cmp dword ptr [r14+IR_KIND],IR_BRANCH
    jne .Ltir_finish_aux_other
    call ir_lower_branch
    jmp .Ltir_finish_result
.Ltir_finish_aux_other:
    call ir_lower_aux
.Ltir_finish_result:
    cmp eax,[r14+IR_RESULT]
    jne ir_internal_error
.Ltir_finish_next:
    add r12,IR_ANCHOR_SIZE
    inc rbx
    jmp .Ltir_finish_loop
.Ltir_finish_tail:
    mov rdi,r12
    mov rsi,r13
    sub rsi,r12
    call emit_span
    mov r12,r13
.Ltir_finish_done:
    cmp rbx,[rip+ir_count]
    jne ir_internal_error
    pop rdi
    mov rsi,r15
    call os_free
    test rax,rax
    jnz compiler_memory_error
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

ir_internal_error:
    lea rdi,[rip+.Ltir_internal]
    call err_cstr
    mov edi,1
    jmp terminate
.Ltir_internal: .asciz "bitjs: error: internal typed IR verification failed\n"

# Human-readable hybrid IR. This is diagnostic output, not encoder input.
# rdi=verified record, rsi=id.
ir_dump_record:
    push r12
    push r13
    mov r12,rdi
    mov r13,rsi
    E "    @"
    mov rdi,r13
    call emit_num
    cmp dword ptr [r12+IR_KIND],IR_CONST
    je .Ltir_dump_const
    cmp dword ptr [r12+IR_KIND],IR_PUSH
    je .Ltir_dump_push
    cmp dword ptr [r12+IR_KIND],IR_UNARY
    je .Ltir_dump_unary
    cmp dword ptr [r12+IR_KIND],IR_BRANCH
    je .Ltir_dump_branch
    E " binary "
    mov edi,[r12+IR_OP]
    call ir_dump_op
    E " lhs="
    mov edi,[r12+IR_LHS]
    call ir_dump_type
    E " rhs="
    mov edi,[r12+IR_RHS]
    call ir_dump_type
    E " common="
    mov edi,[r12+IR_COMMON]
    call ir_dump_type
    E " lhs_words="
    mov edi,[r12+IR_LWORDS]
    call emit_num
    jmp .Ltir_dump_result
.Ltir_dump_branch:
    E " branch mode="
    mov edi,[r12+IR_OP]
    call emit_num
    E " label="
    mov rdi,[r12+IR_LOW]
    call emit_num
    jmp .Ltir_dump_result
.Ltir_dump_push:
    E " push lhs_words="
    mov edi,[r12+IR_LWORDS]
    call emit_num
    jmp .Ltir_dump_result
.Ltir_dump_unary:
    E " unary "
    cmp dword ptr [r12+IR_OP],33
    je .Ltir_dump_not
    cmp dword ptr [r12+IR_OP],45
    je .Ltir_dump_neg
    E "bitnot"
    jmp .Ltir_dump_result
.Ltir_dump_not:
    E "not"
    jmp .Ltir_dump_result
.Ltir_dump_neg:
    E "neg"
    jmp .Ltir_dump_result
.Ltir_dump_const:
    E " const low="
    mov rdi,[r12+IR_LOW]
    call emit_num
    cmp dword ptr [r12+IR_BITS],128
    jne .Ltir_dump_result
    E " high="
    mov rdi,[r12+IR_HIGH]
    call emit_num
.Ltir_dump_result:
    E " result="
    mov edi,[r12+IR_RESULT]
    call ir_dump_type
    E " bits="
    mov edi,[r12+IR_BITS]
    call emit_num
    E " flags="
    mov edi,[r12+IR_FLAGS]
    call emit_num
    E " src="
    mov rdi,[r12+IR_SOURCE]
    call emit_num
    E "\n"
    pop r13
    pop r12
    ret
ir_dump_type:
    lea rax,[rip+.Ltir_type_table]
    movsxd rdi,dword ptr [rax+rdi*4]
    add rdi,rax
    jmp emit
.Ltir_type_table:
    .long .Ltir_tnone-.Ltir_type_table
    .long .Ltir_ti32-.Ltir_type_table,.Ltir_ti64-.Ltir_type_table
    .long .Ltir_tbool-.Ltir_type_table,.Ltir_tf32-.Ltir_type_table,.Ltir_tf64-.Ltir_type_table
    .long .Ltir_tnone-.Ltir_type_table,.Ltir_tnone-.Ltir_type_table
    .long .Ltir_ti8-.Ltir_type_table,.Ltir_ti16-.Ltir_type_table,.Ltir_tu8-.Ltir_type_table,.Ltir_tu16-.Ltir_type_table
    .long .Ltir_tu32-.Ltir_type_table,.Ltir_tu64-.Ltir_type_table,.Ltir_tchar-.Ltir_type_table,.Ltir_ti128-.Ltir_type_table,.Ltir_tu128-.Ltir_type_table
.Ltir_tnone: .asciz "none"
.Ltir_ti32: .asciz "i32"
.Ltir_ti64: .asciz "i64"
.Ltir_tbool: .asciz "bool"
.Ltir_tf32: .asciz "f32"
.Ltir_tf64: .asciz "f64"
.Ltir_ti8: .asciz "i8"
.Ltir_ti16: .asciz "i16"
.Ltir_tu8: .asciz "u8"
.Ltir_tu16: .asciz "u16"
.Ltir_tu32: .asciz "u32"
.Ltir_tu64: .asciz "u64"
.Ltir_tchar: .asciz "char"
.Ltir_ti128: .asciz "i128"
.Ltir_tu128: .asciz "u128"
ir_dump_op:
    lea rax,[rip+.Ltir_op_table]
.Ltir_op_next:
    cmp dword ptr [rax],0
    je ir_internal_error
    cmp edi,[rax]
    je .Ltir_op_found
    add rax,8
    jmp .Ltir_op_next
.Ltir_op_found:
    movsxd rdi,dword ptr [rax+4]
    add rdi,rax
    jmp emit
.macro TIR_OP token,name
    .long \token
    .long \name - . + 4
.endm
.Ltir_op_table:
    TIR_OP 43,.Ltir_add
    TIR_OP 45,.Ltir_sub
    TIR_OP 42,.Ltir_mul
    TIR_OP 47,.Ltir_div
    TIR_OP 37,.Ltir_mod
    TIR_OP OP_POWER,.Ltir_pow
    TIR_OP 38,.Ltir_and
    TIR_OP 124,.Ltir_or
    TIR_OP 94,.Ltir_xor
    TIR_OP OP_SHL,.Ltir_shl
    TIR_OP OP_SHR,.Ltir_shr
    TIR_OP OP_USHR,.Ltir_ushr
    TIR_OP OP_EQ,.Ltir_eq
    TIR_OP OP_NE,.Ltir_ne
    TIR_OP 60,.Ltir_lt
    TIR_OP 62,.Ltir_gt
    TIR_OP OP_LE,.Ltir_le
    TIR_OP OP_GE,.Ltir_ge
    .long 0,0
.Ltir_add: .asciz "add"
.Ltir_sub: .asciz "sub"
.Ltir_mul: .asciz "mul"
.Ltir_div: .asciz "div"
.Ltir_mod: .asciz "mod"
.Ltir_pow: .asciz "pow"
.Ltir_and: .asciz "and"
.Ltir_or: .asciz "or"
.Ltir_xor: .asciz "xor"
.Ltir_shl: .asciz "shl"
.Ltir_shr: .asciz "shr"
.Ltir_ushr: .asciz "ushr"
.Ltir_eq: .asciz "eq"
.Ltir_ne: .asciz "ne"
.Ltir_lt: .asciz "lt"
.Ltir_gt: .asciz "gt"
.Ltir_le: .asciz "le"
.Ltir_ge: .asciz "ge"
.purgem TIR_OP
