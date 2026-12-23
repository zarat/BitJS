# Declaration discovery over module/generic-lowered source. Function IDs
# are reserved before code emission; type headers retain their source spans.
.equ H_KIND,16
.equ H_START,24
.equ H_END,32
.equ H_STATE,40
.equ TYPE_HEADER_SIZE,48
declaration_discover:
    push r12
    push r13
    push r14
    push r15
    mov rax,[rip+source]
    mov [rip+cursor],rax
    call next_token
.Ldiscovery_top:
    mov r13,[rip+tok_ptr]
    mov eax,[rip+tok]
    test eax,eax
    jz .Ldiscovery_done
    cmp eax,ID
    jne .Ldiscovery_regular
    cmp qword ptr [rip+g_lowered],0
    je .Ldiscovery_done
    cmp qword ptr [rip+tok_len],13
    jne .Ldiscovery_done
    mov rdi,[rip+tok_ptr]
    mov esi,13
    lea rdx,[rip+.Lg_check_name]
    mov ecx,13
    call g_equal
    test eax,eax
    jnz .Ldiscovery_binding
    jmp .Ldiscovery_done
.Ldiscovery_regular:
    cmp eax,K_CONST
    je .Ldiscovery_binding
    cmp eax,K_LET
    je .Ldiscovery_binding
    cmp eax,K_FUNCTION
    je .Ldiscovery_func
.Ldiscovery_mod:
    cmp eax,K_FINAL
    je .Ldiscovery_modifier
    cmp eax,K_ABSTRACT
    jne .Ldiscovery_kind
.Ldiscovery_modifier:
    call next_token
    mov eax,[rip+tok]
    jmp .Ldiscovery_mod
.Ldiscovery_kind:
    cmp eax,K_STRUCT
    je .Ldiscovery_type
    cmp eax,K_ENUM
    je .Ldiscovery_type
    cmp eax,K_CLASS
    je .Ldiscovery_type
    cmp eax,K_INTERFACE
    jne .Ldiscovery_done
.Ldiscovery_type:
    mov r14d,eax
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Ldiscovery_done
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call module_resolve_name
    mov r15,rax
    mov r12,rdx
    mov rdi,rax
    mov rsi,rdx
    xor r10d,r10d
    lea r11,[rip+type_headers]
    call sym_index_lookup
    test rax,rax
    jnz .Ldecl_duplicate
    mov edi,TYPE_HEADER_SIZE
    call compiler_arena_alloc
    mov [rax],r15
    mov [rax+8],r12
    mov [rax+H_KIND],r14
    mov [rax+H_START],r13
    mov r12,rax
    lea rdi,[rip+type_headers]
    mov rsi,r12
    xor edx,edx
    call sym_index_insert
    call .Ldiscovery_skip_body
    test eax,eax
    jz .Ldiscovery_done
    mov rax,[rip+cursor]
    mov [r12+H_END],rax
    jmp .Ldiscovery_next
.Ldiscovery_func:
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Ldiscovery_done
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call module_resolve_name
    mov r14,rax
    mov r15,rdx
    lea rdi,[rip+functions]
    mov rsi,[rip+function_count]
    inc rsi
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    mov edi,F_SIZE
    call compiler_arena_alloc
    mov r12,rax
    mov [r12+F_NAME],r14
    mov [r12+F_NAME_LEN],r15
    mov rax,[rip+tok_ptr]
    mov [r12+F_HEADER],rax
    mov rax,[rip+function_count]
    mov [r12+F_ID],rax
    mov rcx,[rip+functions]
    mov [rcx+rax*8],r12
    inc qword ptr [rip+function_count]
    mov rdi,r12
    call function_group_insert
    call .Ldiscovery_skip_body
    test eax,eax
    jz .Ldiscovery_done
    jmp .Ldiscovery_next
.Ldiscovery_binding:
    # Global initializers may contain nested literals and interpolation.
    call g_binding_end
.Ldiscovery_next:
    call next_token
    jmp .Ldiscovery_top
.Ldiscovery_done:
    mov rax,[rip+source]
    mov [rip+cursor],rax
    pop r15
    pop r14
    pop r13
    pop r12
    ret
# Seek first body brace; malformed headers are diagnosed by real parser.
.Ldiscovery_skip_body:
    mov eax,[rip+tok]
    test eax,eax
    jz .Ldiscovery_bad_body
    cmp eax,59
    je .Ldiscovery_bad_body
    cmp eax,123
    je .Ldiscovery_open
    call next_token
    jmp .Ldiscovery_skip_body
.Ldiscovery_open:
    call next_token
    call skip_braced_tokens
    mov eax,1
    ret
.Ldiscovery_bad_body:
    xor eax,eax
    ret

# rax=reserved function. Resolve only signature, not body or locals.
# Lexer resumes at the call's opening parenthesis (or caller's token).
resolve_function_signature:
    push r12
    push r13
    push qword ptr [rip+tok_ptr]
    mov r12,rax
    mov rax,[r12+F_HEADER]
    mov [rip+cursor],rax
    call next_token
    call next_token
    EXPECT 40
    xor r13d,r13d
    cmp dword ptr [rip+tok],41
    je .Lsignature_end
.Lsignature_param:
    cmp dword ptr [rip+tok],ID
    jne .Lparam_name
    call next_token
    EXPECT 58
    call parse_type
    cmp eax,TVOID
    je .Lvoid_binding
    call function_param_type
    inc r13
    cmp dword ptr [rip+tok],44
    jne .Lsignature_end
    call next_token
    jmp .Lsignature_param
.Lsignature_end:
    mov [r12+F_ARGC],r13
    EXPECT 41
    EXPECT 58
    call parse_type
    mov [r12+F_RETURN],eax
    mov qword ptr [r12+F_READY],1
    pop qword ptr [rip+cursor]
    call next_token
    mov rax,r12
    pop r13
    pop r12
    ret

# Look up a type; pure structs/enums can be materialized before their
# declaration, with cycle rejection. Classes/interfaces retain ordered
# initialization and inheritance semantics.
resolve_decl:
    push r12
    push r13
    push r14
    call module_resolve_name
    mov r12,rax
    mov r13,rdx
    mov rdi,r12
    mov rsi,r13
    call find_decl_raw
    test rax,rax
    jnz .Lresolve_decl_return
    mov rdi,r12
    mov rsi,r13
    xor r10d,r10d
    lea r11,[rip+type_headers]
    call sym_index_lookup
    test rax,rax
    jz .Lresolve_decl_return
    cmp qword ptr [rax+H_KIND],K_STRUCT
    je .Lresolve_pure
    cmp qword ptr [rax+H_KIND],K_ENUM
    je .Lresolve_pure
    xor eax,eax
    jmp .Lresolve_decl_return
.Lresolve_pure:
    mov r14,rax
    cmp qword ptr [rax+H_END],0
    je .Lresolve_decl_missing
    cmp qword ptr [rax+H_STATE],1
    je .Lcyclic_type
    inc qword ptr [rip+decl_resolution_depth]
    cmp qword ptr [rip+decl_resolution_depth],128
    ja .Lnesting
    push qword ptr [rip+tok_ptr]
    # Pure type resolution must not perturb class/local state.
    mov rax,[r14+H_START]
    mov [rip+cursor],rax
    call next_token
    call parse_decl
    pop qword ptr [rip+cursor]
    call next_token
    dec qword ptr [rip+decl_resolution_depth]
    mov rdi,r12
    mov rsi,r13
    call find_decl_raw
    jmp .Lresolve_decl_return
.Lresolve_decl_missing:
    xor eax,eax
.Lresolve_decl_return:
    pop r14
    pop r13
    pop r12
    ret
.Lcyclic_type:
    ERR "expected supported type: cyclic struct/enum layout"

# Wrap pure declaration parsing; skip source position if already emitted.
parse_decl:
    mov eax,[rip+tok]
    cmp eax,K_STRUCT
    je .Lpure_decl
    cmp eax,K_ENUM
    jne parse_decl_impl
.Lpure_decl:
    push r12
    push r13
    mov r13,[rip+tok_ptr]
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lpure_fallback
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call module_resolve_name
    mov rdi,rax
    mov rsi,rdx
    xor r10d,r10d
    lea r11,[rip+type_headers]
    call sym_index_lookup
    test rax,rax
    jz .Lpure_fallback
    mov r12,rax
    cmp qword ptr [r12+H_STATE],2
    je .Lpure_skip
    cmp qword ptr [r12+H_STATE],1
    je .Lcyclic_type
    mov qword ptr [r12+H_STATE],1
    mov [rip+cursor],r13
    call next_token
    call parse_decl_impl
    mov qword ptr [r12+H_STATE],2
    jmp .Lpure_return
.Lpure_skip:
    mov rax,[r12+H_END]
    mov [rip+cursor],rax
    call next_token
    jmp .Lpure_return
.Lpure_fallback:
    mov [rip+cursor],r13
    call next_token
    call parse_decl_impl
.Lpure_return:
    pop r13
    pop r12
    ret
