# Store a parameter type in the stable function's growing vector.
function_param_type:
    push rax
    lea rdi,[r12+F_PARAMS]
    lea rsi,[r13*4+4]
    call vec_ensure
    mov rcx,rax
    pop rax
    mov [rcx+r13*4],eax
    ret

# Free function IDs are predeclared; class methods register signatures first.
.include "src/declarations.s"
.include "src/overloads.s"
# Free-function register ABI: exactly one primitive scalar argument <=64 bits.
# Only native O1 uses it. No language pointers to free functions; methods,
# virtual/interface dispatch, constructors, wide/managed params stay stack ABI.
# The shared signature rule is valid even for a forward declaration.
# RDI=function record, EAX=1 eligible; no nonvolatile register writes.
fast_single_arg:
    xor eax,eax
    cmp dword ptr [rip+opt_level],1
    jne .Lfsa_done
    cmp qword ptr [rdi+F_OWNER],0
    jne .Lfsa_done
    cmp qword ptr [rdi+F_ARGC],1
    jne .Lfsa_done
    mov rcx,[rdi+F_PARAMS]
    mov ecx,[rcx]
    cmp ecx,TI32
    jb .Lfsa_done
    cmp ecx,TF64
    jbe .Lfsa_yes
    cmp ecx,TI8
    jb .Lfsa_done
    cmp ecx,TCHAR
    ja .Lfsa_done
.Lfsa_yes:
    mov eax,1
.Lfsa_done:
    ret

parse_function:
    push r12
    push r13
    push r14
    push r15
    # Classes accept constructor(...) and methods with optional function keyword.
    mov dword ptr [rip+class_flags],0
    mov rax,[rip+current_class]
    test rax,rax
    jz .Lglobal_func
    call parse_class_modifiers
    mov [rip+class_flags],eax
    cmp dword ptr [rip+tok],K_CONSTRUCTOR
    je .Lfunc_name_ok
    cmp dword ptr [rip+tok],ID
    je .Lfunc_name_ok
    cmp dword ptr [rip+tok],K_FUNCTION
    jne .Lfunction_name
.Lglobal_func:
    EXPECT K_FUNCTION
    cmp dword ptr [rip+tok],ID
    jne .Lfunction_name
.Lfunc_name_ok:
    cmp dword ptr [rip+tok],K_CONSTRUCTOR
    jne .Lfunc_name_ready
    test dword ptr [rip+class_flags],MOD_STATIC
    jnz .Lstatic_constructor
.Lfunc_name_ready:
    mov r14,[rip+tok_ptr]
    mov r15,[rip+tok_len]
    cmp qword ptr [rip+current_class],0
    jne .Lfunc_scoped_name
    mov rdi,r14
    mov rsi,r15
    call module_resolve_name
    mov r14,rax
    mov r15,rdx
.Lfunc_scoped_name:
    mov rdi,r14
    mov rsi,r15
    mov r10,[rip+current_class]
    call find_function_owner
    cmp dword ptr [rip+class_pass],2
    je .Lfunc_reuse
    cmp qword ptr [rip+current_class],0
    jne .Lfunc_not_reserved
    call function_at_header
    test rax,rax
    jz .Lfunc_not_reserved
    mov r12,rax
    mov rdi,r14
    mov rsi,r15
    call check_global_collision
    jmp .Lfunc_reset
.Lfunc_not_reserved:
    mov rdi,[rip+current_class]
    test rdi,rdi
    jnz .Lfunc_member_names
    mov rdi,r14
    mov rsi,r15
    call check_global_collision
    jmp .Lfunc_new
.Lfunc_member_names:
    mov rsi,r14
    mov rdx,r15
    call find_member
    test rax,rax
    jnz .Ldup_func
    mov rdi,[rip+current_class]
    mov rsi,r14
    mov rdx,r15
    call find_static_member
    test rax,rax
    jnz .Ldup_func
.Lfunc_new:
    lea rdi,[rip+functions]
    mov rsi,[rip+function_count]
    inc rsi
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    mov edi,F_SIZE
    call compiler_arena_alloc
    mov r12,rax
    mov rax,[rip+function_count]
    mov rcx,[rip+functions]
    mov [rcx+rax*8],r12
    mov [r12+F_NAME],r14
    mov [r12+F_NAME_LEN],r15
    mov [r12+F_ID],rax
    mov rcx,[rip+tok_ptr]
    mov [r12+F_HEADER],rcx
    mov rax,[rip+current_class]
    mov [r12+F_OWNER],rax
    mov ecx,[rip+class_flags]
    mov [r12+F_FLAGS],ecx
    test rax,rax
    jz .Lfunc_reserved
    cmp dword ptr [rip+tok],K_CONSTRUCTOR
    jne .Lfunc_reserved
    mov qword ptr [r12+F_CTOR],1
    cmp qword ptr [rax+88],0
    jne .Lfunc_reserved
    mov [rax+88],r12
.Lfunc_reserved:
    inc qword ptr [rip+function_count]
    mov rdi,r12
    call function_group_insert
    jmp .Lfunc_reset
.Lfunc_reuse:
    call function_at_header
    test rax,rax
    jz .Lfunction_name
    mov r12,rax
.Lfunc_reset:
    mov eax,[r12+F_FLAGS]
    mov [rip+current_method_flags],eax
    mov [rip+current_function],r12
    xor edi,edi
    call local_rewind
    mov qword ptr [rip+next_slot],0
    mov qword ptr [rip+frame_peak],0
    mov dword ptr [r12+F_FLOAT_SLOTS],0
    mov dword ptr [r12+F_OTHER_SLOTS],0
    mov qword ptr [rip+scope_depth],1
    call next_token
    EXPECT 40
    xor r13d,r13d
    cmp qword ptr [r12+F_OWNER],0
    je .Lparam_first
    test dword ptr [r12+F_FLAGS],MOD_STATIC
    jnz .Lparam_first
    # this occupies argument zero and cannot be rebound.
    mov rax,[r12+F_OWNER]
    mov eax,[rax+16]
    call function_param_type
    mov edx,eax
    lea rdi,[rip+.Lthis_name]
    mov esi,4
    mov ecx,1
    call add_local
    inc r13d
.Lparam_first:
    cmp dword ptr [rip+tok],41
    je .Lparams_done
.Lparam:
    cmp dword ptr [rip+tok],ID
    jne .Lparam_name
    mov r14,[rip+tok_ptr]
    mov r15,[rip+tok_len]
    call next_token
    EXPECT 58
    call parse_type
    cmp eax,TVOID
    je .Lvoid_binding
    call function_param_type
    mov edx,eax
    xor ecx,ecx
    mov rdi,r14
    mov rsi,r15
    call add_local
    inc r13
    cmp dword ptr [rip+tok],44
    jne .Lparams_done
    call next_token
    jmp .Lparam
.Lparams_done:
    mov [r12+F_ARGC],r13
    EXPECT 41
    cmp qword ptr [r12+F_CTOR],0
    jne .Lconstructor_result
    EXPECT 58
    call parse_type
    jmp .Lfunc_result
.Lconstructor_result:
    mov eax,TVOID
.Lfunc_result:
    mov [r12+F_RETURN],eax
    mov qword ptr [r12+F_READY],1
    mov [rip+return_type],eax
    cmp dword ptr [rip+class_pass],2
    je .Lov_validated
    call validate_overload_signature
.Lov_validated:
    mov eax,[r12+F_RETURN]
    cmp dword ptr [rip+class_pass],3
    je .Lfunc_interface
    cmp dword ptr [rip+class_pass],1
    jne .Lfunc_second
    call register_virtual_method
    test dword ptr [r12+F_FLAGS],MOD_ABSTRACT
    jnz .Lfunc_signature_only
    call skip_method_body
    jmp .Lfunc_return
.Lfunc_interface:
    call register_interface_method
    jmp .Lfunc_signature_only
.Lfunc_second:
    test dword ptr [r12+F_FLAGS],MOD_ABSTRACT
    jnz .Lfunc_signature_only
    jmp .Lfunc_check_main
.Lfunc_signature_only:
    EXPECT 59
    jmp .Lfunc_return
.Lfunc_check_main:
    cmp qword ptr [r12+F_OWNER],0
    jne .Lfunc_emit
    push rax
    mov rdi,[r12+F_NAME]
    mov rsi,[r12+F_NAME_LEN]
    call module_is_main
    test eax,eax
    pop rax
    jz .Lfunc_emit
    test r13,r13
    jnz .Lmain_sig
    cmp eax,TI32
    je .Lvalid_main
    cmp eax,TI64
    je .Lvalid_main
    cmp eax,TVOID
    jne .Lmain_sig
.Lvalid_main:
    mov rax,[r12+F_ID]
    mov [rip+main_id],rax
.Lfunc_emit:
    E ".LF"
    mov rdi,[r12+F_ID]
    call emit_num
    E ":\n    push rbp\n    mov rbp,rsp\n    mov eax, OFFSET FLAT:.Lframe"
    mov rdi,[r12+F_ID]
    call emit_num
    E "\n    call bjs_stack_probe\n    sub rsp, OFFSET FLAT:.Lframe"
    mov rdi,[r12+F_ID]
    call emit_num
    E "\n"
    mov rdi,r12
    call fast_single_arg
    test eax,eax
    jz .Lcopy_args_start
    # Stack probe uses RAX/RDX/RCX but never R8. Incoming R8 is
    # transferred only after frame allocation (including large frames).
    E "    mov rax,r8\n"
    mov edi,16
    call store_slot
    jmp .Lfunc_body
.Lcopy_args_start:
    xor r14d,r14d
.Lcopy_args:
    cmp r14,r13
    jae .Lfunc_body
    E "    mov rax,[rbp+"
    mov rdi,r13
    sub rdi,r14
    shl rdi,4
    call emit_num
    E "]\n"
    lea rdi,[r14+1]
    shl rdi,4
    call local_narrow_slot
    test eax,eax
    jnz .Lcopy_arg_store
    E "    mov rdx,[rbp+"
    mov rdi,r13
    sub rdi,r14
    shl rdi,4
    add rdi,8
    call emit_num
    E "]\n"
.Lcopy_arg_store:
    lea rdi,[r14+1]
    shl rdi,4
    call store_slot
    inc r14
    jmp .Lcopy_args
.Lfunc_body:
    call parse_block
    cmp dword ptr [rip+return_type],TVOID
    je .Lfunc_end
    test eax,eax
    jz .Lmissing_return
.Lfunc_end:
    xor edi,edi
    call drop_locals
    E "    xor eax,eax\n    leave\n    ret\n.set .Lframe"
    mov rdi,[r12+F_ID]
    call emit_num
    E ","
    mov rdi,[rip+frame_peak]
    shl rdi,4
    add rdi,15
    and rdi,-16
    call emit_num
    E "\n"
.Lfunc_return:
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lthis_name: .ascii "this"
.Lfunction_name:
    ERR "expected function name"
.Lstatic_constructor:
    ERR "constructor cannot be static"
.Lparam_name:
    ERR "expected parameter name"
.Ldup_func:
    ERR "duplicate function name"
.Lmain_sig:
    ERR "main requires no parameters and returns i32, i64 or void"
.Lmissing_return:
    ERR "non-void function must return on all syntactically proven paths"
.Lvoid_binding:
    ERR "void is not a value type"

# parse_block returns 1 when unconditional return proven.
parse_block:
    push r12
    push r13
    mov r12,[rip+local_count]
    xor r13d,r13d
    inc qword ptr [rip+scope_depth]
    cmp qword ptr [rip+scope_depth],128
    ja .Lnesting
    EXPECT 123
    cmp qword ptr [rip+scope_depth],2
    jne .Lblock_loop
    mov rax,[rip+current_function]
    cmp qword ptr [rax+80],0
    je .Lblock_loop
    call emit_base_constructor
.Lblock_loop:
    cmp dword ptr [rip+tok],125
    je .Lblock_done
    cmp dword ptr [rip+tok],0
    je .Lblock_eof
    call parse_statement
    or r13d,eax
    jmp .Lblock_loop
.Lblock_done:
    call next_token
    mov rdi,r12
    call drop_locals
    mov rdi,r12
    call local_rewind
    dec qword ptr [rip+scope_depth]
    mov eax,r13d
    pop r13
    pop r12
    ret
.Lblock_eof:
    ERR "unclosed block"
.Lnesting:
    ERR "nesting limit exceeded (128)"
parse_statement:
    inc qword ptr [rip+statement_depth]
    cmp qword ptr [rip+statement_depth],128
    ja .Lnesting
    push r12
    push r13
    push r14
    push r15
    mov eax,[rip+tok]
    cmp eax,K_LET
    je .Lbinding
    cmp eax,K_CONST
    je .Lbinding
    cmp eax,K_RETURN
    je .Lreturn
    cmp eax,K_IF
    je .Lif
    cmp eax,K_WHILE
    je .Lwhile
    cmp eax,K_FOR
    je .Lfor
    cmp eax,K_DO
    je .Ldo
    cmp eax,K_BREAK
    je .Lbreak
    cmp eax,K_CONTINUE
    je .Lcontinue
    cmp eax,K_PRINT
    je .Lprint
    cmp eax,K_WRITE
    je .Lwrite
    cmp eax,K_READ
    jb .Lstmt_other
    cmp eax,K_EOF
    jbe .Linput_stmt
.Lstmt_other:
    cmp eax,OP_INC
    je .Lprefix_stmt
    cmp eax,OP_DEC
    je .Lprefix_stmt
    cmp eax,ID
    je .Lid_stmt
    cmp eax,K_THIS
    je .Lid_stmt
    cmp eax,K_NEW
    je .Lnew_stmt
    cmp eax,K_SUPER
    je .Lnew_stmt
    cmp eax,123
    je .Lblock_stmt
    ERR "expected statement"
.Lbinding:
    xor r15d,r15d
    cmp eax,K_CONST
    sete r15b
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lbinding_name
    mov r12,[rip+tok_ptr]
    mov r13,[rip+tok_len]
    call next_token
    call parse_binding_value
    EXPECT 59
    mov rdi,r12
    mov rsi,r13
    mov edx,r14d
    mov ecx,r15d
    call add_local
    mov rdi,rax
    call store_slot
    jmp .Lstmt_zero
.Lbinding_name:
    ERR "expected binding name"
.Lreturn:
    call next_token
    cmp dword ptr [rip+return_type],TVOID
    jne .Lreturn_value
    E "    xor eax,eax\n"
    jmp .Lret_emit
.Lreturn_value:
    mov edi,[rip+return_type]
    call parse_expected_expr
    mov edi,[rip+return_type]
    call compatible
.Lret_emit:
    EXPECT 59
    E "    push rdx\n    push rax\n"
    xor edi,edi
    call drop_locals
    E "    pop rax\n    pop rdx\n    leave\n    ret\n"
    mov eax,1
    jmp .Lstmt_end
.Lif:
    call next_token
    EXPECT 40
    mov edi,1
    call parse_expr
    cmp eax,TBOOL
    jne .Lcondition_type
    EXPECT 41
    call new_label
    mov r12,rax
    call new_label
    mov r13,rax
    mov rdi,r12
    xor esi,esi
    mov rcx,[rip+tok_ptr]
    call ir_emit_branch
    call parse_block
    mov r14d,eax
    E "    jmp "
    LABELREF r13
    E "\n"
    LABELDEF r12
    xor r15d,r15d
    cmp dword ptr [rip+tok],K_ELSE
    jne .Lif_end
    call next_token
    cmp dword ptr [rip+tok],K_IF
    jne .Lelse_block
    call parse_statement
    jmp .Lelse_ret
.Lelse_block:
    call parse_block
.Lelse_ret:
    mov r15d,eax
.Lif_end:
    LABELDEF r13
    mov eax,r14d
    and eax,r15d
    jmp .Lstmt_end
.Lwhile:
    call next_token
    call new_label
    inc rax
    # loop labels stored encoded as id+1 (zero = outside loop).
    mov r12,rax
    call new_label
    inc rax
    mov r13,rax
    mov r14,[rip+loop_start]
    mov r15,[rip+loop_end]
    push qword ptr [rip+loop_limit]
    mov rax,[rip+local_count]
    mov [rip+loop_limit],rax
    mov [rip+loop_start],r12
    mov [rip+loop_end],r13
    lea rdi,[r12-1]
    call emit_label_def
    EXPECT 40
    mov edi,1
    call parse_expr
    cmp eax,TBOOL
    jne .Lcondition_type
    EXPECT 41
    lea rdi,[r13-1]
    xor esi,esi
    mov rcx,[rip+tok_ptr]
    call ir_emit_branch
    call parse_block
    E "    jmp "
    lea rdi,[r12-1]
    call emit_label_ref
    E "\n"
    lea rdi,[r13-1]
    call emit_label_def
    mov [rip+loop_start],r14
    mov [rip+loop_end],r15
    pop qword ptr [rip+loop_limit]
    jmp .Lstmt_zero
.Lfor:
    call next_token
    EXPECT 40
    push qword ptr [rip+local_count]
    push qword ptr [rip+loop_start]
    push qword ptr [rip+loop_end]
    push qword ptr [rip+loop_limit]
    inc qword ptr [rip+scope_depth]
    cmp qword ptr [rip+scope_depth],128
    ja .Lnesting
    cmp dword ptr [rip+tok],59
    je .Lfor_empty_init
    mov eax,[rip+tok]
    cmp eax,K_LET
    je .Lfor_init
    cmp eax,K_CONST
    je .Lfor_init
    cmp eax,OP_INC
    je .Lfor_init
    cmp eax,OP_DEC
    je .Lfor_init
    cmp eax,K_THIS
    je .Lfor_init
    cmp eax,ID
    jne .Lfor_init_error
.Lfor_init:
    call parse_statement
    jmp .Lfor_labels
.Lfor_empty_init:
    call next_token
.Lfor_labels:
    mov rax,[rip+local_count]
    mov [rip+loop_limit],rax
    call new_label
    mov r12,rax
    call new_label
    mov r13,rax
    call new_label
    mov r14,rax
    call new_label
    mov r15,rax
    lea rax,[r13+1]
    mov [rip+loop_start],rax
    lea rax,[r15+1]
    mov [rip+loop_end],rax
    LABELDEF r12
    cmp dword ptr [rip+tok],59
    je .Lfor_condition_empty
    mov edi,1
    call parse_expr
    cmp eax,TBOOL
    jne .Lcondition_type
    mov rdi,r15
    xor esi,esi
    mov rcx,[rip+tok_ptr]
    call ir_emit_branch
.Lfor_condition_empty:
    EXPECT 59
    E "    jmp "
    LABELREF r14
    E "\n"
    LABELDEF r13
    cmp dword ptr [rip+tok],41
    je .Lfor_update_done
    cmp dword ptr [rip+tok],OP_INC
    je .Lfor_prefix
    cmp dword ptr [rip+tok],OP_DEC
    je .Lfor_prefix
    cmp dword ptr [rip+tok],K_THIS
    je .Lfor_update_id
    cmp dword ptr [rip+tok],ID
    jne .Lfor_update_error
.Lfor_update_id:
    call check_this_statement
    push qword ptr [rip+tok_ptr]
    push qword ptr [rip+tok_len]
    call next_token
    pop rsi
    pop rdi
    call parse_named_action
    jmp .Lfor_update_done
.Lfor_prefix:
    call parse_prefix_update
.Lfor_update_done:
    EXPECT 41
    E "    jmp "
    LABELREF r12
    E "\n"
    LABELDEF r14
    call parse_block
    E "    jmp "
    LABELREF r13
    E "\n"
    LABELDEF r15
    mov rdi,[rsp+24]
    call drop_locals
    pop qword ptr [rip+loop_limit]
    pop qword ptr [rip+loop_end]
    pop qword ptr [rip+loop_start]
    pop rdi
    call local_rewind
    dec qword ptr [rip+scope_depth]
    jmp .Lstmt_zero
.Lfor_init_error:
    ERR "for initializer must be a binding, assignment, call or empty"
.Lfor_update_error:
    ERR "for update must be an assignment or empty"
.Ldo:
    call next_token
    push qword ptr [rip+loop_start]
    push qword ptr [rip+loop_end]
    push qword ptr [rip+loop_limit]
    mov rax,[rip+local_count]
    mov [rip+loop_limit],rax
    call new_label
    mov r12,rax
    call new_label
    mov r13,rax
    call new_label
    mov r14,rax
    lea rax,[r13+1]
    mov [rip+loop_start],rax
    lea rax,[r14+1]
    mov [rip+loop_end],rax
    LABELDEF r12
    call parse_block
    EXPECT K_WHILE
    EXPECT 40
    LABELDEF r13
    mov edi,1
    call parse_expr
    cmp eax,TBOOL
    jne .Lcondition_type
    EXPECT 41
    EXPECT 59
    mov rdi,r12
    mov esi,1
    mov rcx,[rip+tok_ptr]
    call ir_emit_branch
    LABELDEF r14
    pop qword ptr [rip+loop_limit]
    pop qword ptr [rip+loop_end]
    pop qword ptr [rip+loop_start]
    jmp .Lstmt_zero
.Lbreak:
    mov r12,[rip+loop_end]
    jmp .Lloop_control
.Lcontinue:
    mov r12,[rip+loop_start]
.Lloop_control:
    test r12,r12
    jz .Loutside_loop
    call next_token
    EXPECT 59
    mov rdi,[rip+loop_limit]
    call drop_locals
    E "    jmp "
    lea rdi,[r12-1]
    call emit_label_ref
    E "\n"
    jmp .Lstmt_zero
.Loutside_loop:
    ERR "break/continue outside loop"
.Lcondition_type:
    ERR "condition must be bool"
.Linput_stmt:
    call parse_input_builtin
    mov r12d,eax
    EXPECT 59
    cmp r12d,TSTRING
    jne .Lstmt_zero
    E "    call bjs_string_release\n"
    jmp .Lstmt_zero
.Lwrite:
    call next_token
    EXPECT 40
    mov edi,1
    call parse_expr
    cmp eax,TVOID
    je .Lwrite_void
    call emit_value_to_string
    EXPECT 41
    EXPECT 59
    E "    call bjs_write_string\n"
    jmp .Lstmt_zero
.Lwrite_void:
    ERR "cannot write void"
.Lprint:
    call next_token
    EXPECT 40
    mov edi,1
    call parse_expr
    mov r12d,eax
    EXPECT 41
    EXPECT 59
    mov eax,r12d
    call int_info
    test eax,eax
    jz .Lprint_not_int
    cmp eax,128
    je .Lprint_wide
    test edx,edx
    jnz .Lprint_uint
    jmp .Lprint_int
.Lprint_not_int:
    cmp r12d,TBOOL
    je .Lprint_bool
    cmp r12d,TCHAR
    je .Lprint_char
    cmp r12d,TSTRING
    je .Lprint_string
    cmp r12d,TF32
    je .Lprint_f32
    cmp r12d,TF64
    je .Lprint_f64
    cmp r12d,TARRAY
    jae .Lprint_array_error
    cmp r12d,TEMPTYARRAY
    je .Lprint_array_error
    cmp r12d,TENUM
    jae .Lprint_nominal_error
    ERR "cannot print void"
.Lprint_nominal_error:
    ERR "cannot print struct or enum directly (nor class); print fields or cast enum to underlying integer"
.Lprint_array_error:
    ERR "cannot print entire array; print elements instead"
.Lprint_wide:
    test edx,edx
    jnz .Lprint_uwide
    E "    call bjs_print_i128\n"
    jmp .Lstmt_zero
.Lprint_uwide:
    E "    call bjs_print_u128\n"
    jmp .Lstmt_zero
.Lprint_int:
    E "    call bjs_print_int\n"
    jmp .Lstmt_zero
.Lprint_uint:
    E "    call bjs_print_uint\n"
    jmp .Lstmt_zero
.Lprint_char:
    E "    call bjs_print_char\n"
    jmp .Lstmt_zero
.Lprint_bool:
    E "    call bjs_print_bool\n"
    jmp .Lstmt_zero
.Lprint_string:
    E "    call bjs_print_string\n"
    jmp .Lstmt_zero
.Lprint_f32:
    E "    call bjs_print_f32\n"
    jmp .Lstmt_zero
.Lprint_f64:
    E "    call bjs_print_f64\n"
    jmp .Lstmt_zero
.Lid_stmt:
    call check_this_statement
    mov r12,[rip+tok_ptr]
    mov r13,[rip+tok_len]
    call next_token
    cmp dword ptr [rip+tok],40
    je .Lcall_stmt
    mov rdi,r12
    mov rsi,r13
    call parse_named_action
    EXPECT 59
    jmp .Lstmt_zero
.Lprefix_stmt:
    call parse_prefix_update
    EXPECT 59
    jmp .Lstmt_zero
.Lnew_stmt:
    mov edi,1
    call parse_expr
    mov r12d,eax
    EXPECT 59
    mov eax,r12d
    call emit_drop_value
    jmp .Lstmt_zero
.Lcall_stmt:
    cmp dword ptr [rip+tok],40
    jne .Linvalid_stmt
    mov rdi,r12
    mov rsi,r13
    call parse_call
    call parse_postfix
    mov r12d,eax
    EXPECT 59
    cmp r12d,TARRAY
    jae .Lcall_discard_array
    cmp r12d,TSTRUCT
    jae .Lcall_discard_record
    cmp r12d,TSTRING
    jne .Lstmt_zero
    E "    call bjs_string_release\n"
    jmp .Lstmt_zero
.Lcall_discard_record:
    E "    call bjs_record_release\n"
    jmp .Lstmt_zero
.Lcall_discard_array:
    E "    call bjs_array_release\n"
    jmp .Lstmt_zero
.Linvalid_stmt:
    ERR "expected assignment or function call"
.Lunknown_local:
    ERR "unknown local or global variable (declare before first use)"
.Lconst_assign:
    ERR "cannot assign to const binding"
.Lblock_stmt:
    call parse_block
    jmp .Lstmt_end
.Lstmt_zero:
    xor eax,eax
.Lstmt_end:
    dec qword ptr [rip+statement_depth]
    pop r15
    pop r14
    pop r13
    pop r12
    ret
# rdi=name, rsi=len; current token '('; returns function type.
parse_call:
    call find_function
    test rax,rax
    jz .Lunknown_func
    cmp qword ptr [rax+F_READY],0
    jne .Lcall_ready
    call resolve_function_signature
.Lcall_ready:
    mov rdi,rax
    xor esi,esi
# rdi=function record, esi=already staged argument count (1 for this).
parse_call_record:
    xor edx,edx
    jmp .Lcall_record_entry
parse_call_record_direct:
    mov edx,1
.Lcall_record_entry:
    push r12
    push r13
    push r14
    mov r14d,edx
    mov r12,rdi
    mov r13d,esi
    OVERLOAD_SINGLE r12
    je .Lov_single_call
    call parse_overload_arguments
    mov r12,rax
    mov r13,rdx
    test r14d,r14d
    jz .Lcall_done
    test dword ptr [r12+F_FLAGS],MOD_ABSTRACT
    jnz .Lsuper_abstract
    jmp .Lcall_done
.Lov_single_call:
    EXPECT 40
    cmp dword ptr [rip+tok],41
    je .Lcall_done
.Larg:
    cmp r13,[r12+F_ARGC]
    jae .Largc
    mov rcx,[r12+F_PARAMS]
    mov edi,[rcx+r13*4]
    call parse_expected_expr
    mov rcx,[r12+F_PARAMS]
    mov edi,[rcx+r13*4]
    call compatible
    mov rdi,r12
    call fast_single_arg
    test eax,eax
    jz .Larg_stack
    E "    mov r8,rax\n"
    jmp .Larg_staged
.Larg_stack:
    E "    push rdx\n    push rax\n"
.Larg_staged:
    inc r13
    cmp dword ptr [rip+tok],44
    jne .Lcall_done
    call next_token
    jmp .Larg
.Lcall_done:
    cmp r13,[r12+F_ARGC]
    jne .Largc
    EXPECT 41
    test r14d,r14d
    jnz .Lcall_direct
    mov rax,[r12+F_OWNER]
    test rax,rax
    jz .Lcall_virtual_check
    test dword ptr [rax+184],DF_INTERFACE
    jnz .Lcall_interface
.Lcall_virtual_check:
    cmp qword ptr [r12+F_VSLOT],0
    je .Lcall_direct
    E "    movabs rcx,"
    mov rdi,[r12+F_VSLOT]
    dec rdi
    call emit_num
    E "\n    movabs rdx,"
    mov rdi,r13
    call emit_num
    E "\n    call bjs_virtual_call\n"
    jmp .Lcall_cleanup
.Lcall_interface:
    E "    movabs rcx,"
    mov rdi,[r12+F_ID]
    call emit_num
    E "\n    movabs rdx,"
    mov rdi,r13
    call emit_num
    E "\n    call bjs_interface_call\n"
    jmp .Lcall_cleanup
.Lcall_direct:
    E "    call .LF"
    mov rdi,[r12+F_ID]
    call emit_num
    E "\n"
.Lcall_cleanup:
    test r13,r13
    jz .Lcall_type
    mov rdi,r12
    call fast_single_arg
    test eax,eax
    jnz .Lcall_type
    E "    add rsp,"
    mov rdi,r13
    shl rdi,4
    call emit_num
    E "\n"
.Lcall_type:
    mov eax,[r12+F_RETURN]
    pop r14
    pop r13
    pop r12
    ret
.Lunknown_func:
    ERR "unknown function (no declaration in visible namespace)"
.Largc:
    ERR "incorrect number of function arguments"


# this may not be used by a static method or global function.
check_this_statement:
    cmp dword ptr [rip+tok],K_THIS
    jne .Lthis_stmt_ok
    cmp qword ptr [rip+current_class],0
    je .Lthis_stmt_bad
    test dword ptr [rip+current_method_flags],MOD_STATIC
    jnz .Lthis_stmt_bad
.Lthis_stmt_ok:
    ret
.Lthis_stmt_bad:
    ERR "this is only available in a class constructor or instance method"

# rdi=name, rsi=length, token following name already current.
# Locals shadow class names, consistent with primary expression resolution.
parse_named_action:
    push r12
    push r13
    mov r12,rdi
    mov r13,rsi
    call find_binding
    test rax,rax
    jnz .Lnamed_action_binding
    mov rdi,r12
    mov rsi,r13
    call find_decl
    test rax,rax
    jz .Lunknown_local
    cmp dword ptr [rax+16],TCLASS
    jb .Lunknown_local
    mov rdi,rax
    call parse_static_member
    test rax,rax
    jnz .Lnamed_action_binding
    mov rdi,rdx
    xor esi,esi
    call parse_call_record
    call parse_postfix
    call emit_drop_value
    jmp .Lnamed_action_done
.Lnamed_action_binding:
    mov rdi,rax
    call parse_assignment
.Lnamed_action_done:
    pop r13
    pop r12
    ret

# Named mutable binding, current token is assignment or postfix update.
parse_assignment:
    push r12
    push r13
    mov r12,rdi
    mov r13d,[rip+tok]
    cmp r13d,91
    je .Lassign_index
    cmp r13d,46
    je .Lassign_array_method
    cmp dword ptr [r12+20],0
    jne .Lconst_assign
    cmp r13d,61
    je .Lassign_plain
    cmp r13d,OP_INC
    je .Lassign_update
    cmp r13d,OP_DEC
    je .Lassign_update
    cmp r13d,OP_ASSIGN_OFFSET
    jb .Linvalid_stmt
    sub r13d,OP_ASSIGN_OFFSET
    mov rdi,[r12+24]
    call load_slot
    cmp dword ptr [r12+16],TSTRING
    jne .Lassign_saved
    E "    call bjs_string_retain\n"
.Lassign_saved:
    mov eax,[r12+16]
    call emit_push_lhs
    push qword ptr [rip+tok_ptr]
    call next_token
    mov edi,1
    call parse_expr
    mov edx,eax
    mov esi,[r12+16]
    mov edi,r13d
    pop rcx
    call binary_emit
    mov dword ptr [rip+literal_valid],0
    jmp .Lassign_compat
.Lassign_array_method:
.Lassign_index:
    mov rdi,r12
    mov esi,1
    call parse_aggregate_path
    jmp .Lassignment_end
.Lassign_plain:
    call next_token
    mov edi,[r12+16]
    call parse_expected_expr
.Lassign_compat:
    mov edi,[r12+16]
    call compatible
    mov rdi,r12
    call assign_slot
    jmp .Lassignment_end
.Lassign_update:
    mov rdi,r12
    mov esi,r13d
    xor edx,edx
    call emit_update
    call next_token
.Lassignment_end:
    pop r13
    pop r12
    ret

# Prefix ++/-- on a named mutable integer local.
parse_prefix_update:
    push r12
    push r13
    mov r12d,[rip+tok]
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lupdate_name
    push qword ptr [rip+tok_ptr]
    push qword ptr [rip+tok_len]
    call next_token
    pop rsi
    pop rdi
    push rdi
    push rsi
    call find_binding
    pop rsi
    pop rdi
    test rax,rax
    jnz .Lprefix_binding
    call find_decl
    test rax,rax
    jz .Lunknown_local
    cmp dword ptr [rax+16],TCLASS
    jb .Lunknown_local
    mov rdi,rax
    call parse_static_member
    test rax,rax
    jz .Lupdate_name
.Lprefix_binding:
    mov r13d,[rax+16]
    mov rdi,rax
    mov esi,r12d
    xor edx,edx
    call emit_update
    mov eax,r13d
    pop r13
    pop r12
    ret
.Lupdate_name:
    ERR "increment/decrement requires a named integer binding"

# rdi=local record, esi=OP_INC/OP_DEC, edx=postfix flag
emit_update:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13d,esi
    mov r14d,edx
    cmp dword ptr [r12+20],0
    jne .Lconst_assign
    mov eax,[r12+16]
    call int_info
    test eax,eax
    jz .Lupdate_name
    mov rdi,[r12+24]
    call load_slot
    test r14d,r14d
    jz .Lupdate_math
    mov eax,[r12+16]
    call emit_push_lhs
.Lupdate_math:
    cmp dword ptr [r12+16],TI128
    je .Lupdate_wide
    cmp dword ptr [r12+16],TU128
    je .Lupdate_wide
    cmp r13d,OP_INC
    jne .Lupdate_dec
    E "    inc rax\n"
    jmp .Lupdate_normalize
.Lupdate_dec:
    E "    dec rax\n"
    jmp .Lupdate_normalize
.Lupdate_wide:
    cmp r13d,OP_INC
    jne .Lupdate_wide_dec
    E "    add rax,1\n    adc rdx,0\n"
    jmp .Lupdate_normalize
.Lupdate_wide_dec:
    E "    sub rax,1\n    sbb rdx,0\n"
.Lupdate_normalize:
    mov eax,[r12+16]
    call normalize_integer
    mov rdi,[r12+24]
    call store_slot
    test r14d,r14d
    jz .Lupdate_end
    E "    pop rax\n"
    cmp dword ptr [r12+16],TI128
    je .Lupdate_pop_high
    cmp dword ptr [r12+16],TU128
    jne .Lupdate_end
.Lupdate_pop_high:
    E "    pop rdx\n"
.Lupdate_end:
    mov dword ptr [rip+literal_valid],0
    pop r14
    pop r13
    pop r12
    ret

# Common binding initializer: token after identifier; r15d=const flag.
# Return declared/inferred type in r14d; generated value owned in RDX:RAX.
parse_binding_value:
    xor r14d,r14d
    cmp dword ptr [rip+tok],58
    jne .Lbv_init
    call next_token
    call parse_type
    cmp eax,TVOID
    je .Lvoid_binding
    mov r14d,eax
.Lbv_init:
    cmp dword ptr [rip+tok],59
    jne .Lbv_explicit
    test r15d,r15d
    jnz .Lbv_const
    test r14d,r14d
    jz .Lbv_untyped
    mov eax,r14d
    call emit_default_value
    ret
.Lbv_explicit:
    EXPECT 61
    mov edi,r14d
    call parse_expected_expr
    cmp eax,TVOID
    je .Lvoid_binding
    test r14d,r14d
    jnz .Lbv_compat
    mov r14d,eax
.Lbv_compat:
    mov edi,r14d
    call compatible
    ret
.Lbv_const: ERR "const binding requires an explicit initializer"
.Lbv_untyped: ERR "binding without initializer requires an explicit type"

# File-scope let/const use the same negative process-slot encoding as
# static fields. Initializers are compiled in source order; no local,
# own or future binding may be observed while it is being initialized.
parse_global_binding:
    push r12
    push r13
    push r14
    push r15
    xor r15d,r15d
    cmp dword ptr [rip+tok],K_CONST
    sete r15b
    xor edi,edi
    call local_rewind
    mov qword ptr [rip+current_function],0
    mov dword ptr [rip+current_method_flags],0
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lbinding_name
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call check_global_collision
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_decl
    test rax,rax
    jnz .Lglobal_collision
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_function
    test rax,rax
    jnz .Lglobal_collision
    mov edi,M_SIZE
    call compiler_arena_alloc
    mov r12,rax
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call module_resolve_name
    mov [r12],rax
    mov [r12+8],rdx
    mov [r12+20],r15d
    mov rax,[rip+static_count]
    inc rax
    imul rax,16
    jo compiler_capacity_error
    neg rax
    mov [r12+24],rax
    call next_token
    call new_label
    mov [r12+40],rax
    mov rdi,rax
    call emit_label_def
    call parse_binding_value
    mov [r12+16],r14d
    EXPECT 59
    mov rdi,[r12+24]
    call store_initial_slot
    E "    ret\n"
    # Publish only after the initializer has been checked and emitted.
    lea rdi,[rip+globals]
    mov rsi,[rip+global_count]
    inc rsi
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    mov rcx,[rip+global_count]
    mov [rax+rcx*8],r12
    inc qword ptr [rip+global_count]
    lea rdi,[rip+global_index]
    mov rsi,r12
    xor edx,edx
    call sym_index_insert
    lea rdi,[rip+static_fields]
    mov rsi,[rip+static_count]
    inc rsi
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    mov rcx,[rip+static_count]
    mov [rax+rcx*8],r12
    inc qword ptr [rip+static_count]
    pop r15
    pop r14
    pop r13
    pop r12
    ret
