# Pratt/precedence-climbing parser. min precedence in edi, type in eax.
precedence:
    mov eax,[rip+tok]
    cmp eax,OP_OR
    je .Lp1
    cmp eax,OP_AND
    je .Lp2
    cmp eax,124
    je .Lp3
    cmp eax,94
    je .Lp4
    cmp eax,38
    je .Lp5
    cmp eax,OP_EQ
    je .Lp6
    cmp eax,OP_NE
    je .Lp6
    cmp eax,60
    je .Lp7
    cmp eax,62
    je .Lp7
    cmp eax,OP_LE
    je .Lp7
    cmp eax,OP_GE
    je .Lp7
    cmp eax,K_INSTANCEOF
    je .Lp7
    cmp eax,OP_SHL
    je .Lp8
    cmp eax,OP_SHR
    je .Lp8
    cmp eax,OP_USHR
    je .Lp8
    cmp eax,43
    je .Lp9
    cmp eax,45
    je .Lp9
    cmp eax,42
    je .Lp10
    cmp eax,47
    je .Lp10
    cmp eax,37
    je .Lp10
    cmp eax,OP_POWER
    je .Lp11
    xor eax,eax
    ret
.Lp1: mov eax,1; ret
.Lp2: mov eax,2; ret
.Lp3: mov eax,3; ret
.Lp4: mov eax,4; ret
.Lp5: mov eax,5; ret
.Lp6: mov eax,6; ret
.Lp7: mov eax,7; ret
.Lp8: mov eax,8; ret
.Lp9: mov eax,9; ret
.Lp10: mov eax,10; ret
.Lp11: mov eax,11; ret
# Parse an expression in an explicitly known destination context.
# Only the first literal (or parenthesized literal) consumes an array hint.
# Context does not leak into unrelated calls, index expressions or RHS operators.
# Scalar literal compatibility is checked after parsing.
parse_expected_expr:
    mov dword ptr [rip+array_literal_context],0
    cmp edi,TARRAY
    jb .Lexpected_start
    mov [rip+array_literal_context],edi
.Lexpected_start:
    mov edi,1
    call parse_expr
    mov dword ptr [rip+array_literal_context],0
    ret

parse_expr:
    push rbx
    push r12
    push r13
    push r14
    push r15
    inc qword ptr [rip+expr_depth]
    cmp qword ptr [rip+expr_depth],128
    ja .Lnesting
    mov r12d,edi
    call parse_unary
    mov r13d,eax
.Lexpr_loop:
    call precedence
    cmp eax,r12d
    jb .Lconditional_check
    lea r15d,[eax+1]
    mov r14d,[rip+tok]
    cmp r14d,OP_POWER
    jne .Lexpr_operator
    dec r15d # exponentiation is right-associative
.Lexpr_operator:
    mov rbx,[rip+tok_ptr]
    call next_token
    cmp r14d,OP_AND
    je .Lshortcircuit
    cmp r14d,OP_OR
    je .Lshortcircuit
    cmp r14d,K_INSTANCEOF
    je .Linstanceof
    mov eax,r13d
    mov rcx,rbx
    call ir_emit_push
    mov edi,r15d
    call parse_expr
    mov edx,eax
    mov esi,r13d
    mov edi,r14d
    mov rcx,rbx
    call binary_emit
    mov dword ptr [rip+literal_valid],0
    mov r13d,eax
    jmp .Lexpr_loop
.Linstanceof:
    cmp r13d,TCLASS
    jb .Linstanceof_error
    cmp r13d,TARRAY
    jae .Linstanceof_error
    call parse_type
    cmp eax,TCLASS
    jb .Linstanceof_error
    cmp eax,TARRAY
    jae .Linstanceof_error
    push rax
    E "    mov ecx,"
    pop rdi
    call emit_num
    E "\n    call bjs_type_is\n"
    mov r13d,TBOOL
    mov dword ptr [rip+literal_valid],0
    jmp .Lexpr_loop
.Linstanceof_error: ERR "instanceof requires a class or interface reference and a class or interface type"
.Lshortcircuit:
    cmp r13d,TBOOL
    jne .Llogical_type
    call new_label
    push rax
    E "    test rax,rax\n"
    cmp r14d,OP_OR
    je .Llogical_or
    E "    jz "
    jmp .Llogical_branch
.Llogical_or:
    E "    jnz "
.Llogical_branch:
    mov rdi,[rsp]
    call emit_label_ref
    E "\n"
    mov edi,r15d
    call parse_expr
    cmp eax,TBOOL
    jne .Llogical_type
    pop rdi
    call emit_label_def
    mov dword ptr [rip+literal_valid],0
    mov r13d,TBOOL
    jmp .Lexpr_loop
.Llogical_type:
    ERR "logical operators require bool operands"
.Lconditional_check:
    cmp r12d,1
    jne .Lexpr_done
    cmp dword ptr [rip+tok],63
    jne .Lexpr_done
    cmp r13d,TBOOL
    jne .Lconditional_type
    call new_label
    mov r14,rax
    call new_label
    mov r15,rax
    E "    test rax,rax\n    jz "
    LABELREF r14
    E "\n"
    call next_token
    mov edi,1
    call parse_expr
    mov r13d,eax
    cmp r13d,TVOID
    je .Lconditional_branch_type
    EXPECT 58
    E "    jmp "
    LABELREF r15
    E "\n"
    LABELDEF r14
    mov edi,1
    call parse_expr
    cmp eax,r13d
    jne .Lconditional_branch_type
    LABELDEF r15
    mov dword ptr [rip+literal_valid],0
    jmp .Lexpr_done
.Lconditional_type:
    ERR "conditional operator requires bool condition"
.Lconditional_branch_type:
    ERR "conditional branches must have the same non-void type"
.Lexpr_done:
    mov eax,r13d
    dec qword ptr [rip+expr_depth]
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
parse_unary:
    push r12
    push r13
    push r14
    inc qword ptr [rip+unary_depth]
    cmp qword ptr [rip+unary_depth],128
    ja .Lnesting
    mov r12d,[rip+tok]
    cmp r12d,OP_INC
    je .Lprefix_update
    cmp r12d,OP_DEC
    je .Lprefix_update
    cmp r12d,45
    je .Lunary
    cmp r12d,43
    je .Lunary
    cmp r12d,33
    je .Lunary
    cmp r12d,126
    je .Lunary
    call parse_primary
    jmp .Lunary_postfix
.Lprefix_update:
    mov dword ptr [rip+array_literal_context],0
    call parse_prefix_update
.Lunary_postfix:
    call parse_postfix
    mov r13d,eax
    jmp .Lunary_done
.Lunary:
    mov r14,[rip+tok_ptr]
    call next_token
    cmp dword ptr [rip+tok],INTMINLIT
    jne .Lunary_regular
    cmp r12d,45
    jne .Lunary_regular
    # The lexer admits the exact signed minimum magnitude ONLY here.
    # Materialize the negative value directly, including full 128-bit payload.
    mov dword ptr [rip+array_literal_context],0
    mov dword ptr [rip+literal_valid],0
    mov r13d,[rip+tok_numtype]
    test r13d,r13d
    jnz .Lmin_type
    mov r13d,TI64
    mov dword ptr [rip+literal_valid],1
    mov rax,[rip+tok_val]
    neg rax
    mov [rip+literal_value],rax
.Lmin_type:
    mov edi,r13d
    mov rsi,[rip+tok_val]
    neg rsi
    xor edx,edx
    cmp r13d,TI128
    jne .Lmin_const_ready
    mov rdx,[rip+tok_high]
    neg rdx
.Lmin_const_ready:
    mov rcx,[rip+tok_ptr]
    call ir_emit_const
.Lmin_advance:
    call next_token
    jmp .Lunary_done
.Lunary_regular:
    call parse_unary
    mov r13d,eax
    cmp r12d,33
    je .Llogical_not
    cmp r12d,126
    je .Lbit_not
    call int_info
    test eax,eax
    jnz .Lunary_int
    mov eax,r13d
    cmp eax,TF32
    je .Lunary_float
    cmp eax,TF64
    je .Lunary_float
    jmp .Lunary_err
.Lunary_int:
    cmp r12d,43
    je .Lunary_done
    cmp r13d,TI128
    je .Lunary_emit_typed
    cmp r13d,TU128
    je .Lunary_emit_typed
    cmp dword ptr [rip+literal_valid],1
    jne .Lunary_emit_typed
    neg qword ptr [rip+literal_value]
    jmp .Lunary_emit_typed
.Lbit_not:
    call int_info
    test eax,eax
    jz .Lunary_err
    mov dword ptr [rip+literal_valid],0
.Lunary_emit_typed:
    mov eax,r13d
    mov esi,r12d
    mov rcx,r14
    call ir_emit_unary
    jmp .Lunary_done
.Lunary_float:
    cmp r12d,43
    je .Lunary_done
    cmp r13d,TF32
    jne .Lunary_f64
    E "    xor eax,0x80000000\n"
    jmp .Lunary_done
.Lunary_f64:
    cmp dword ptr [rip+literal_valid],2
    jne .Lunary_f64_emit
    xor dword ptr [rip+float_literal_negative],1
.Lunary_f64_emit:
    E "    btc rax,63\n"
    jmp .Lunary_done
.Llogical_not:
    mov dword ptr [rip+literal_valid],0
    cmp eax,TBOOL
    jne .Lunary_err
    jmp .Lunary_emit_typed
.Lunary_err:
    ERR "invalid operand for unary operator"
.Lunary_done:
    mov eax,r13d
    dec qword ptr [rip+unary_depth]
    pop r14
    pop r13
    pop r12
    ret
# Continue field/index/method reads from an already evaluated owned value.
parse_postfix:
    push r13
.Lproperty:
    mov r13d,eax
    cmp dword ptr [rip+tok],91
    je .Lindex_access
    cmp dword ptr [rip+tok],46
    jne .Lpostfix_done
    cmp r13d,TARRAY
    jae .Larray_property
    cmp r13d,TSTRUCT
    jae .Lrecord_property
    cmp r13d,TENUM
    jae .Lproperty_error
    cmp r13d,TSTRING
    jne .Lvalue_method
    mov dword ptr [rip+literal_valid],0
    call next_token
    cmp dword ptr [rip+tok],K_LENGTH
    je .Lstrlen
    cmp dword ptr [rip+tok],K_BYTELENGTH
    je .Lbytelen
    call parse_string_method
    mov dword ptr [rip+literal_valid],0
    jmp .Lproperty
.Lrecord_property:
    mov eax,r13d
    call parse_record_property
    jmp .Lproperty
.Lvalue_method:
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lproperty_error
    cmp qword ptr [rip+tok_len],8
    jne .Lproperty_error
    mov rcx,[rip+tok_ptr]
    movabs rax,0x676e697274536f74
    cmp [rcx],rax
    jne .Lproperty_error
    call next_token
    EXPECT 40
    EXPECT 41
    mov eax,r13d
    call emit_value_to_string
    mov dword ptr [rip+literal_valid],0
    jmp .Lproperty
.Larray_property:
    call next_token
    cmp dword ptr [rip+tok],K_LENGTH
    jne .Lproperty_error
    E "    call bjs_array_length\n"
    mov dword ptr [rip+literal_valid],0
    jmp .Lproperty_end
.Lindex_access:
    cmp r13d,TARRAY
    jae .Larray_index
    cmp r13d,TSTRING
    jne .Lproperty_error
    call next_token
    E "    push rax\n"
    mov edi,1
    call parse_expr
    mov edi,TI64
    call compatible
    EXPECT 93
    E "    mov rcx,rax\n    pop rax\n    call bjs_string_index\n"
    mov dword ptr [rip+literal_valid],0
    mov eax,TCHAR
    jmp .Lproperty
.Larray_index:
    call next_token
    E "    push rax\n"
    mov edi,1
    call parse_expr
    mov edi,TI64
    call compatible
    EXPECT 93
    E "    mov rcx,rax\n    pop rax\n    call bjs_array_index\n"
    mov dword ptr [rip+literal_valid],0
    mov eax,r13d
    call array_type_info
    jmp .Lproperty
.Lproperty_error:
    ERR "unsupported member access (string, array length/index, scalar toString(); push/pop require named mutable T[])"
.Lstrlen:
    E "    call bjs_string_length\n"
    jmp .Lproperty_end
.Lbytelen:
    E "    call bjs_string_bytelen\n"
.Lproperty_end:
    call next_token
    mov eax,TI64
    jmp .Lproperty
.Lpostfix_done:
    mov eax,r13d
    pop r13
    ret
parse_primary:
    push r12
    push r13
    push r14
    push r15
    mov dword ptr [rip+literal_valid],0
    mov r15d,[rip+array_literal_context]
    mov dword ptr [rip+array_literal_context],0
    mov eax,[rip+tok]
    cmp eax,INTLIT
    je .Lprimary_int
    cmp eax,INTMINLIT
    je .Lprimary_min_error
    cmp eax,FLOATLIT
    je .Lprimary_float
    cmp eax,STRLIT
    je .Lprimary_string
    cmp eax,CHARLIT
    je .Lprimary_char
    cmp eax,TEMPLATE
    je .Lprimary_template
    cmp eax,K_TRUE
    je .Lprimary_true
    cmp eax,K_FALSE
    je .Lprimary_false
    cmp eax,ID
    je .Lprimary_id
    cmp eax,K_THIS
    je .Lprimary_this
    cmp eax,K_NEW
    je .Lprimary_new
    cmp eax,K_SUPER
    je .Lprimary_super
    cmp eax,91
    je .Lprimary_array
    cmp eax,40
    je .Lprimary_group
    cmp eax,K_CAST
    je .Lprimary_cast
    cmp eax,K_SIZEOF
    je .Lprimary_size
    cmp eax,K_ALIGNOF
    je .Lprimary_size
    cmp eax,K_READ
    jb .Lprimary_error
    cmp eax,K_EOF
    ja .Lprimary_error
    call parse_input_builtin
    jmp .Lprimary_done
.Lprimary_array:
    mov edi,r15d
    call parse_array_literal
    mov dword ptr [rip+literal_valid],0
    jmp .Lprimary_done
.Lprimary_min_error:
    cmp dword ptr [rip+tok_numtype],0
    jne .Lprimary_typed_min_error
    ERR "integer literal exceeds signed i64 without suffix; minimum magnitude requires unary minus"
.Lprimary_typed_min_error:
    ERR "integer literal out of range for explicit suffix; minimum magnitude requires unary minus"
.Lprimary_error:
    ERR "expected expression"
.Lprimary_int:
    mov r12,[rip+tok_val]
    mov r13d,[rip+tok_numtype]
    test r13d,r13d
    jnz .Lint_emit
    mov dword ptr [rip+literal_valid],1
    mov [rip+literal_value],r12
    mov r13d,TI32
    cmp r12,2147483647
    jbe .Lint_emit
    mov r13d,TI64
.Lint_emit:
    mov edi,r13d
    mov rsi,r12
    xor edx,edx
    cmp r13d,TI128
    je .Lint_high_emit
    cmp r13d,TU128
    jne .Lint_const_ready
.Lint_high_emit:
    mov rdx,[rip+tok_high]
.Lint_const_ready:
    mov rcx,[rip+tok_ptr]
    call ir_emit_const
.Lint_literal_done:
    call next_token
    mov eax,r13d
    jmp .Lprimary_done
.Lprimary_char:
    mov edi,TCHAR
    mov rsi,[rip+tok_val]
    xor edx,edx
    mov rcx,[rip+tok_ptr]
    call ir_emit_const
    call next_token
    mov eax,TCHAR
    jmp .Lprimary_done
.Lprimary_true:
    mov esi,1
    jmp .Lprimary_bool
.Lprimary_false:
    xor esi,esi
.Lprimary_bool:
    mov edi,TBOOL
    xor edx,edx
    mov rcx,[rip+tok_ptr]
    call ir_emit_const
    call next_token
    mov eax,TBOOL
    jmp .Lprimary_done
.Lprimary_float:
    mov r12,[rip+tok_val]
    cmp r12d,TF64
    jne .Lfloat_emit
    # Retain exact source spelling + output offset (not a movable pointer).
    # If this remains a lone literal, compatible() may re-emit it as f32,
    # avoiding a double-rounding through an intermediate f64 value.
    mov rax,[rip+tok_ptr]
    mov [rip+float_literal_ptr],rax
    mov rax,[rip+tok_len]
    mov [rip+float_literal_len],rax
    mov rax,[rip+out_ptr]
    sub rax,[rip+output]
    mov [rip+float_literal_offset],rax
    mov dword ptr [rip+float_literal_negative],0
.Lfloat_emit:
    mov rdi,[rip+tok_ptr]
    mov rsi,rdi
    add rsi,[rip+tok_len]
    mov edx,64
    cmp r12d,TF32
    jne .Lfloat_decimal
    dec rsi   # suffix 'f'
    mov edx,32
.Lfloat_decimal:
    call bjs_decimal_span
    mov edi,r12d
    mov rsi,rax
    xor edx,edx
    mov rcx,[rip+tok_ptr]
    call ir_emit_const
    call next_token
    cmp r12d,TF64
    jne .Lfloat_primary_done
    mov dword ptr [rip+literal_valid],2
.Lfloat_primary_done:
    mov eax,r12d
    jmp .Lprimary_done
.Lprimary_template:
    call parse_template
    mov dword ptr [rip+literal_valid],0
    jmp .Lprimary_done
.Lprimary_string:
    call emit_string
    call next_token
    mov eax,TSTRING
    jmp .Lprimary_done
.Lprimary_super:
    call parse_super_method
    mov dword ptr [rip+literal_valid],0
    jmp .Lprimary_done
.Lprimary_new:
    call parse_new
    jmp .Lprimary_done
.Lprimary_this:
    cmp qword ptr [rip+current_class],0
    je .Lthis_outside
    test dword ptr [rip+current_method_flags],MOD_STATIC
    jnz .Lthis_outside
    # use ordinary named local lookup; lexer reserves this.
.Lprimary_id:
    mov r12,[rip+tok_ptr]
    mov r13,[rip+tok_len]
    call next_token
    mov rdi,r12
    mov rsi,r13
    cmp dword ptr [rip+tok],40
    je .Lprimary_call
    call find_binding
    test rax,rax
    jz .Lprimary_nominal
.Lprimary_found_binding:
    mov r12d,[rax+16]
    mov esi,[rip+tok]
    cmp r12d,TSTRUCT
    jb .Lprimary_normal_local
    cmp esi,46
    je .Lprimary_aggregate_path
    cmp esi,91
    jne .Lprimary_normal_local
.Lprimary_aggregate_path:
    mov rdi,rax
    xor esi,esi
    call parse_aggregate_path
    jmp .Lprimary_done
.Lthis_outside: ERR "this is only available in a class constructor or method"
.Lprimary_nominal:
    mov rdi,r12
    mov rsi,r13
    call resolve_decl
    test rax,rax
    jz .Lunknown_local
    mov rdi,rax
    cmp dword ptr [rax+16],TCLASS
    jb .Lprimary_nominal_value
    call parse_static_member
    test rax,rax
    jnz .Lprimary_found_binding
    mov rdi,rdx
    xor esi,esi
    call parse_call_record
    mov dword ptr [rip+literal_valid],0
    jmp .Lprimary_done
.Lprimary_nominal_value:
    call parse_nominal_value
    jmp .Lprimary_done
.Lprimary_normal_local:
    cmp esi,OP_INC
    je .Lprimary_postfix
    cmp esi,OP_DEC
    je .Lprimary_postfix
    mov rdi,[rax+24]
    call load_slot
    cmp r12d,TARRAY
    jae .Lprimary_array_retain
    cmp r12d,TSTRUCT
    jae .Lprimary_record_retain
    cmp r12d,TSTRING
    jne .Lprimary_loaded
    E "    call bjs_string_retain\n"
    jmp .Lprimary_loaded
.Lprimary_record_retain:
    E "    call bjs_record_retain\n"
    jmp .Lprimary_loaded
.Lprimary_array_retain:
    E "    call bjs_array_retain\n"
.Lprimary_loaded:
    mov eax,r12d
    jmp .Lprimary_done
.Lprimary_postfix:
    mov rdi,rax
    mov edx,1
    call emit_update
    call next_token
    mov eax,r12d
    jmp .Lprimary_done
.Lprimary_call:
    call parse_call
    mov dword ptr [rip+literal_valid],0
    jmp .Lprimary_done
.Lprimary_group:
    call next_token
    mov edi,r15d
    call parse_expected_expr
    mov r12d,eax
    EXPECT 41
    mov eax,r12d
    jmp .Lprimary_done
.Lprimary_cast:
    call next_token
    EXPECT 60
    call parse_type
    mov r12d,eax
    EXPECT 62
    EXPECT 40
    mov edi,1
    call parse_expr
    mov r13d,eax
    EXPECT 41
    mov eax,r13d
    mov edi,r12d
    .Lcast_primary_emit:
    call cast_emit
    mov dword ptr [rip+literal_valid],0
    mov eax,r12d
    jmp .Lprimary_done
.Lprimary_size:
    mov r15d,eax
    call next_token
    EXPECT 40
    call parse_type
    cmp r15d,K_ALIGNOF
    jne .Lprimary_size_eval
    call type_align
    jmp .Lprimary_size_result
.Lprimary_size_eval:
    call type_size
.Lprimary_size_result:
    test rax,rax
    jz .Lsize_error
    mov r12,rax
    EXPECT 41
    E "    movabs rax,"
    mov rdi,r12
    call emit_num
    E "\n"
    mov eax,TU64
    jmp .Lprimary_done
.Lsize_error:
    ERR "sizeof/alignof require a value type"
.Lprimary_done:
    pop r15
    pop r14
    pop r13
    pop r12
    ret
# An unsuffixed, possibly negated/parenthesized F64 literal may be
# contextually typed as F32. Only a sole literal has literal_valid=2.
# Re-parse original decimal to binary32 bits, not rounded binary64.
emit_context_f32_literal:
    push r12
    push r13
    mov rax,[rip+output]
    add rax,[rip+float_literal_offset]
    mov rdi,rax
    call ir_rewind_float
    mov rax,[rip+output]
    add rax,[rip+float_literal_offset]
    mov [rip+out_ptr],rax
    mov byte ptr [rax],0
    mov dword ptr [rip+literal_valid],0
    mov r12,[rip+tok_ptr]
    mov rdi,[rip+float_literal_ptr]
    mov [rip+tok_ptr],rdi  # diagnose contextual overflow at source literal
    mov rsi,rdi
    add rsi,[rip+float_literal_len]
    mov edx,32
    call bjs_decimal_span
    mov [rip+tok_ptr],r12
    cmp dword ptr [rip+float_literal_negative],0
    je .Lcf_emit
    xor eax,0x80000000
.Lcf_emit:
    mov edi,TF32
    mov rsi,rax
    xor edx,edx
    mov rcx,[rip+float_literal_ptr]
    call ir_emit_const
    pop r13
    pop r12
    ret

# cast: actual eax, dest edi
cast_emit:
    # Explicit construction of dynamic T[] from same-type fixed literal
    # or untyped empty literal uses the normal compatibility path.
    cmp edi,TARRAY
    jb .Lcast_scalar
    jmp compatible
.Lcast_scalar:
    cmp eax,TVOID
    je .Lbad_cast
    cmp eax,edi
    je .Lcast_done
    cmp eax,TCLASS
    jb .Lcast_not_class
    cmp eax,TARRAY
    jae .Lbad_cast
    cmp edi,TCLASS
    jb .Lbad_cast
    cmp edi,TARRAY
    jae .Lbad_cast
    push r12
    push r13
    mov r12d,eax
    mov r13d,edi
    call class_subtype
    test eax,eax
    jnz .Lcast_pop
    mov eax,r12d
    mov edi,r13d
    call reference_overlap
    test eax,eax
    jz .Lbad_cast
    E "    mov ecx,"
    mov edi,r13d
    call emit_num
    E "\n    call bjs_type_cast\n"
    jmp .Lcast_pop
.Lcast_not_class:
    cmp eax,TENUM
    jb .Lcast_general
    cmp eax,TSTRUCT
    jae .Lbad_cast
    push rdi
    call decl_of
    mov eax,[rax+20]
    pop rdi
    cmp eax,edi
    je .Lcast_done
    jmp .Lbad_cast
.Lcast_general:
    push r12
    push r13
    mov r12d,eax
    mov r13d,edi
    cmp r13d,TI128
    je .Lcast_to_wide
    cmp r13d,TU128
    je .Lcast_to_wide
    cmp r13d,TCHAR
    je .Lcast_to_char
    mov eax,r13d
    call int_info
    test eax,eax
    jz .Lcast_not_int
    cmp r12d,TF32
    je .Lcast_float_int32
    cmp r12d,TF64
    je .Lcast_float_int64
    cmp r12d,TCHAR
    je .Lcast_integer_norm
    mov eax,r12d
    call int_info
    test eax,eax
    jz .Lbad_cast
    jmp .Lcast_integer_norm
.Lcast_to_wide:
    cmp r12d,TCHAR
    je .Lcast_wide_zero
    mov eax,r12d
    call int_info
    test eax,eax
    jz .Lbad_cast
    cmp eax,128
    je .Lcast_pop
    test edx,edx
    jnz .Lcast_wide_zero
    E "    cqo\n"
    jmp .Lcast_pop
.Lcast_wide_zero:
    E "    xor edx,edx\n"
    jmp .Lcast_pop
.Lcast_integer_norm:
    mov eax,r13d
    call normalize_integer
    jmp .Lcast_pop
.Lcast_to_char:
    mov eax,r12d
    call int_info
    test eax,eax
    jz .Lbad_cast
    cmp eax,128
    jne .Lcast_char_check
    E "    test rdx,rdx\n    jnz bjs_cast_error\n"
.Lcast_char_check:
    E "    call bjs_check_char\n"
    jmp .Lcast_pop
.Lcast_float_int32:
    E "    movd xmm0,eax\n    cvtss2sd xmm0,xmm0\n"
    jmp .Lcast_float_int
.Lcast_float_int64:
    E "    movq xmm0,rax\n"
.Lcast_float_int:
    mov eax,r13d
    call int_info
    push rdx
    push rax
    E "    mov ecx,"
    pop rdi
    call emit_num
    E "\n    mov edx,"
    pop rdi
    call emit_num
    E "\n    call bjs_float_to_int\n"
    jmp .Lcast_pop
.Lcast_not_int:
    cmp r13d,TF32
    je .Lcast_f32
    cmp r13d,TF64
    je .Lcast_f64
    jmp .Lbad_cast
.Lcast_f32:
    cmp r12d,TF64
    je .Lcast_sd_ss
    mov eax,r12d
    call int_info
    test eax,eax
    jz .Lbad_cast
    cmp eax,128
    je .Lbad_cast
    cmp r12d,TU64
    je .Lcast_u64_f32
    E "    cvtsi2ss xmm0,rax\n    movd eax,xmm0\n"
    jmp .Lcast_pop
.Lcast_sd_ss:
    E "    movq xmm0,rax\n    cvtsd2ss xmm0,xmm0\n    movd eax,xmm0\n"
    jmp .Lcast_pop
.Lcast_u64_f32:
    E "    test rax,rax\n    jns 1f\n    mov rcx,rax\n    and ecx,1\n    shr rax,1\n    or rax,rcx\n    cvtsi2ss xmm0,rax\n    addss xmm0,xmm0\n    jmp 2f\n1:  cvtsi2ss xmm0,rax\n2:  movd eax,xmm0\n"
    jmp .Lcast_pop
.Lcast_f64:
    cmp r12d,TF32
    je .Lcast_ss_sd
    mov eax,r12d
    call int_info
    test eax,eax
    jz .Lbad_cast
    cmp eax,128
    je .Lbad_cast
    cmp r12d,TU64
    je .Lcast_u64_f64
    E "    cvtsi2sd xmm0,rax\n    movq rax,xmm0\n"
    jmp .Lcast_pop
.Lcast_ss_sd:
    E "    movd xmm0,eax\n    cvtss2sd xmm0,xmm0\n    movq rax,xmm0\n"
    jmp .Lcast_pop
.Lcast_u64_f64:
    E "    test rax,rax\n    jns 1f\n    mov rcx,rax\n    and ecx,1\n    shr rax,1\n    or rax,rcx\n    cvtsi2sd xmm0,rax\n    addsd xmm0,xmm0\n    jmp 2f\n1:  cvtsi2sd xmm0,rax\n2:  movq rax,xmm0\n"
.Lcast_pop:
    pop r13
    pop r12
.Lcast_done:
    ret
.Lbad_cast:
    ERR "unsupported explicit conversion"
# String literal header: immutable sentinel refcount, byte count, UTF-8 bytes, NUL.
emit_string:
    mov rdi,[rip+tok_ptr]
    inc rdi
    mov rsi,[rip+tok_len]
    sub rsi,2
    jmp emit_string_span
# rdi start, rsi raw length
emit_string_span:
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov rbx,rdi
    lea rax,[rdi+rsi]
    push rax
    call new_label
    mov r12,rax
    call new_label
    mov r13,rax
    call new_label
    mov r14,rax
    call new_label
    mov r15,rax
    E "    jmp "
    LABELREF r12
    E "\n    .balign 8,0\n"
    LABELDEF r13
    E "    .quad -1\n    .quad "
    LABELREF r15
    E "-"
    LABELREF r14
    E "\n"
    LABELDEF r14
     .Lstr_byte:
    cmp rbx,[rsp]
    jae .Lstr_end
    movzx eax,byte ptr [rbx]
    cmp eax,92
    jne .Lstr_emit
    inc rbx
    movzx eax,byte ptr [rbx]
    cmp al,110
    je .Lstr_nl
    cmp al,114
    je .Lstr_cr
    cmp al,116
    je .Lstr_tab
    cmp al,48
    je .Lstr_zero
    cmp al,92
    je .Lstr_emit
    cmp al,34
    je .Lstr_emit
    cmp al,96
    je .Lstr_emit
    cmp al,36
    je .Lstr_emit
    ERR "unsupported string escape"
.Lstr_nl: mov eax,10; jmp .Lstr_emit
.Lstr_cr: mov eax,13; jmp .Lstr_emit
.Lstr_tab: mov eax,9; jmp .Lstr_emit
.Lstr_zero: xor eax,eax
.Lstr_emit:
    push rax
    E "    .byte "
    pop rdi
    call emit_num
    E "\n"
    inc rbx
    jmp .Lstr_byte
.Lstr_end:
    LABELDEF r15
    E "    .byte 0\n"
    LABELDEF r12
    E "    lea rax,[rip+"
    LABELREF r13
    E "]\n"
    add rsp,8
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret

# Scan one raw template segment without lexing the raw text as code.
# cursor initially after opening backtick or interpolation's closing brace.
# Returns rdi=start, rsi=length, eax=0 closing backtick / 1 interpolation.
scan_template_segment:
    mov rdi,[rip+cursor]
    mov [rip+tok_ptr],rdi
    mov rcx,rdi
.Ltmpl_scan:
    mov al,[rcx]
    test al,al
    jz .Ltmpl_unclosed
    cmp al,92
    je .Ltmpl_escape
    cmp al,96
    je .Ltmpl_close
    cmp al,36
    jne .Ltmpl_next
    cmp byte ptr [rcx+1],123
    je .Ltmpl_interpolate
.Ltmpl_next:
    inc rcx
    jmp .Ltmpl_scan
.Ltmpl_escape:
    inc rcx
    cmp byte ptr [rcx],0
    je .Ltmpl_unclosed
    jmp .Ltmpl_next
.Ltmpl_interpolate:
    lea rax,[rcx+2]
    mov [rip+cursor],rax
    mov rsi,rcx
    sub rsi,rdi
    mov eax,1
    ret
.Ltmpl_close:
    lea rax,[rcx+1]
    mov [rip+cursor],rax
    mov rsi,rcx
    sub rsi,rdi
    xor eax,eax
    ret
.Ltmpl_unclosed:
    ERR "unterminated template string"

parse_template:
    push r12
    call scan_template_segment
    mov r12d,eax
    call emit_string_span
.Ltmpl_loop:
    test r12d,r12d
    jz .Ltmpl_done
    E "    push rax\n"
    call next_token
    mov edi,1
    call parse_expr
    call emit_value_to_string
    cmp dword ptr [rip+tok],125
    jne .Ltmpl_brace
    E "    mov rcx,rax\n    pop rax\n    call bjs_string_concat\n"
    # The lexer has consumed '}', but must not lex the raw following text.
    E "    push rax\n"
    call scan_template_segment
    mov r12d,eax
    call emit_string_span
    E "    mov rcx,rax\n    pop rax\n    call bjs_string_concat\n"
    jmp .Ltmpl_loop
.Ltmpl_done:
    call next_token
    mov eax,TSTRING
    pop r12
    ret
.Ltmpl_brace:
    ERR "expected closing brace in template interpolation"

# Compile explicit toString() and template value conversion.
# Every successful result is an owned string.
emit_value_to_string:
    push r12
    mov r12d,eax
    call int_info
    test eax,eax
    jz .Lvts_nonint
    cmp eax,128
    je .Lvts_wide
    test edx,edx
    jnz .Lvts_uint
    E "    call bjs_string_from_int\n"
    jmp .Lvts_done
.Lvts_wide:
    test edx,edx
    jnz .Lvts_uwide
    E "    call bjs_string_from_i128\n"
    jmp .Lvts_done
.Lvts_uwide:
    E "    call bjs_string_from_u128\n"
    jmp .Lvts_done
.Lvts_uint:
    E "    call bjs_string_from_uint\n"
    jmp .Lvts_done
.Lvts_nonint:
    cmp r12d,TSTRING
    je .Lvts_done
    cmp r12d,TBOOL
    je .Lvts_bool
    cmp r12d,TCHAR
    je .Lvts_char
    cmp r12d,TF32
    je .Lvts_f32
    cmp r12d,TF64
    je .Lvts_f64
    ERR "value cannot be converted to string"
.Lvts_bool: E "    call bjs_string_from_bool\n"; jmp .Lvts_done
.Lvts_char: E "    call bjs_string_from_char\n"; jmp .Lvts_done
.Lvts_f32: E "    call bjs_string_from_f32\n"; jmp .Lvts_done
.Lvts_f64: E "    call bjs_string_from_f64\n"
.Lvts_done:
    mov eax,TSTRING
    pop r12
    ret


# Zero-argument native input expressions; token at builtin keyword.
parse_input_builtin:
    push r12
    mov r12d,[rip+tok]
    call next_token
    EXPECT 40
    EXPECT 41
    mov dword ptr [rip+literal_valid],0
    cmp r12d,K_READ
    je .Lib_read
    cmp r12d,K_READCHAR
    je .Lib_char
    cmp r12d,K_READINT
    je .Lib_int
    cmp r12d,K_READFLOAT
    je .Lib_float
    E "    call bjs_eof\n"
    mov eax,TBOOL
    jmp .Lib_done
.Lib_read:
    E "    call bjs_read_line\n"
    mov eax,TSTRING
    jmp .Lib_done
.Lib_char:
    E "    call bjs_read_char\n"
    mov eax,TCHAR
    jmp .Lib_done
.Lib_int:
    E "    call bjs_read_int\n"
    mov eax,TI64
    jmp .Lib_done
.Lib_float:
    E "    call bjs_read_float\n"
    mov eax,TF64
.Lib_done:
    pop r12
    ret
