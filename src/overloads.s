# Overload groups: the hash table indexes the first stable record per
# (canonical name, owner); F_NEXT links the remaining declarations.
# All resolution happens in the compiler, never at runtime.
function_group_insert:
    push r12
    mov r12,rdi
    mov rdi,[r12+F_NAME]
    mov rsi,[r12+F_NAME_LEN]
    mov r10,[r12+F_OWNER]
    call find_function_owner_raw
    test rax,rax
    jz .Lov_insert_first
    mov rcx,[rax+F_NEXT]
    mov [r12+F_NEXT],rcx
    mov [rax+F_NEXT],r12
    pop r12
    ret
.Lov_insert_first:
    lea rdi,[rip+function_index]
    mov rsi,r12
    mov rdx,[r12+F_OWNER]
    call sym_index_insert
    pop r12
    ret

# rax = group head, current token = declaration name. Find by source
# identity, not merely by name or signature (required for class pass 2).
function_at_header:
    mov rcx,[rip+tok_ptr]
.Lov_header:
    test rax,rax
    jz .Lov_header_done
    cmp [rax+F_HEADER],rcx
    je .Lov_header_done
    mov rax,[rax+F_NEXT]
    jmp .Lov_header
.Lov_header_done:
    ret

# r12=current function, signature complete. Reject same explicit parameter
# sequence regardless of result type/parameter names, plus mixed staticness.
validate_overload_signature:
    push r13
    push r14
    mov rdi,[r12+F_NAME]
    mov rsi,[r12+F_NAME_LEN]
    mov r10,[r12+F_OWNER]
    call find_function_owner_raw
    mov r13,rax
    cmp qword ptr [r13+F_NEXT],0
    je .Lov_sig_done
    cmp qword ptr [r12+F_OWNER],0
    jne .Lov_sig_loop
    mov rdi,[r12+F_NAME]
    mov rsi,[r12+F_NAME_LEN]
    call module_is_main
    test eax,eax
    jnz .Lov_main
.Lov_sig_loop:
    test r13,r13
    jz .Lov_sig_done
    cmp r13,r12
    je .Lov_sig_next
    mov rax,[r13+F_ID]
    cmp rax,[r12+F_ID]
    ja .Lov_sig_next
    cmp qword ptr [r13+F_READY],0
    je .Lov_sig_next
    mov eax,[r12+F_FLAGS]
    xor eax,[r13+F_FLAGS]
    test eax,MOD_STATIC
    jnz .Lov_dup
    mov rdi,r12
    mov rsi,r13
    call same_overload_params
    test eax,eax
    jnz .Lov_dup
.Lov_sig_next:
    mov r13,[r13+F_NEXT]
    jmp .Lov_sig_loop
.Lov_sig_done:
    pop r14
    pop r13
    ret
.Lov_dup: ERR "duplicate function name and parameter signature, or conflicting static/instance declarations"
.Lov_main: ERR "main cannot be overloaded"

# Signature comparison: skip hidden this for instance methods. Callers
# compare records from the same static/instance category.
same_overload_params:
    xor eax,eax
    mov rcx,[rdi+F_ARGC]
    cmp rcx,[rsi+F_ARGC]
    jne .Lov_params_ret
    xor edx,edx
    cmp qword ptr [rdi+F_OWNER],0
    je .Lov_params_start
    test dword ptr [rdi+F_FLAGS],MOD_STATIC
    jnz .Lov_params_start
    inc edx
.Lov_params_start:
    mov r8,[rdi+F_PARAMS]
    mov r9,[rsi+F_PARAMS]
.Lov_params_loop:
    cmp rdx,rcx
    jae .Lov_params_yes
    mov eax,[r8+rdx*4]
    cmp eax,[r9+rdx*4]
    jne .Lov_params_no
    inc rdx
    jmp .Lov_params_loop
.Lov_params_yes:
    mov eax,1
    ret
.Lov_params_no:
    xor eax,eax
.Lov_params_ret:
    ret

# rdi=group head, rsi=method signature to find. Search nearest first,
# matching explicit parameter types and instance/static category.
find_method_signature:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,rsi
.Lov_ms_group:
    test r12,r12
    jz .Lov_ms_none
    mov r14,r12
.Lov_ms_record:
    test r14,r14
    jz .Lov_ms_parent
    mov eax,[r14+F_FLAGS]
    xor eax,[r13+F_FLAGS]
    test eax,MOD_STATIC
    jnz .Lov_ms_next
    mov rdi,r14
    mov rsi,r13
    call same_overload_params
    test eax,eax
    jnz .Lov_ms_found
.Lov_ms_next:
    mov r14,[r14+F_NEXT]
    jmp .Lov_ms_record
.Lov_ms_parent:
    mov r12,[r12+F_BASE_GROUP]
    jmp .Lov_ms_group
.Lov_ms_none:
    xor eax,eax
    jmp .Lov_ms_return
.Lov_ms_found:
    mov rax,r14
.Lov_ms_return:
    pop r14
    pop r13
    pop r12
    ret

# rax=group head; ZF=1 iff no additional candidates.
# All callers use a group head (constructor pointer is the first record).
.macro OVERLOAD_SINGLE reg
    cmp qword ptr [\reg+F_NEXT],0
    jne 1f
    cmp qword ptr [\reg+F_BASE_GROUP],0
1:
.endm

# EAX actual, EDI formal. -1 incompatible, 0 exact, 1 lossless.
# Pure query: no code emission, no ownership effects, no parser changes.
overload_rank:
    cmp eax,edi
    je .Lov_rank_exact
    cmp eax,TARRAY
    jae .Lov_rank_array
    cmp eax,TCLASS
    jae .Lov_rank_class
    push r12
    push r13
    push r14
    mov r12d,edi
    call int_info
    mov r13d,eax
    mov r14d,edx
    mov eax,r12d
    call int_info
    test r13d,r13d
    jz .Lov_rank_int_no
    test eax,eax
    jz .Lov_rank_int_no
    cmp edx,r14d
    jne .Lov_rank_sign
    cmp eax,r13d
    jae .Lov_rank_int_yes
    jmp .Lov_rank_int_no
.Lov_rank_sign:
    test edx,edx
    jnz .Lov_rank_int_no
    cmp eax,r13d
    ja .Lov_rank_int_yes
.Lov_rank_int_no:
    mov eax,-1
    jmp .Lov_rank_int_ret
.Lov_rank_int_yes:
    mov eax,1
.Lov_rank_int_ret:
    pop r14
    pop r13
    pop r12
    ret
.Lov_rank_class:
    call class_subtype
    test eax,eax
    jz .Lov_rank_no
    mov eax,1
    ret
.Lov_rank_array:
    # Same recursive fixed->dynamic conversion as array_compatible.
    cmp eax,edi
    je .Lov_rank_one
    cmp eax,TARRAY
    jb .Lov_rank_no
    cmp edi,TARRAY
    jb .Lov_rank_no
    push rdi
    call array_type_info
    pop rdi
    push rax
    push rdx
    mov eax,edi
    call array_type_info
    mov edi,eax
    pop rcx
    pop rax
    test rdx,rdx
    jz .Lov_rank_array
    cmp rdx,rcx
    jne .Lov_rank_no
    jmp .Lov_rank_array
.Lov_rank_one:
    mov eax,1
    ret
.Lov_rank_no:
    mov eax,-1
    ret
.Lov_rank_exact:
    xor eax,eax
    ret

# EAX formal integer type, RSI signed unsuffixed literal value.
# Rank 2 for a representable context-dependent conversion, -1 otherwise.
overload_literal_rank:
    push rsi
    call int_info
    pop rsi
    test eax,eax
    jz .Lov_lr_no
    test edx,edx
    jnz .Lov_lr_unsigned
    cmp eax,64
    jae .Lov_lr_yes
    lea ecx,[rax-1]
    mov rax,1
    shl rax,cl
    neg rax
    cmp rsi,rax
    jl .Lov_lr_no
    not rax
    cmp rsi,rax
    jg .Lov_lr_no
    jmp .Lov_lr_yes
.Lov_lr_unsigned:
    test rsi,rsi
    js .Lov_lr_no
    cmp eax,64
    jae .Lov_lr_yes
    mov ecx,64
    sub ecx,eax
    mov rax,-1
    shr rax,cl
    cmp rsi,rax
    ja .Lov_lr_no
.Lov_lr_yes:
    mov eax,2
    ret
.Lov_lr_no:
    mov eax,-1
    ret

# RDI=head, ESI=number of already staged hidden args.
# Parse expressions once, in source order, recording static types and
# unsuffixed integer literal metadata in an invocation-local vector. Select
# unique lowest total conversion cost; ties are errors, never order-based.
# EAX actual function pointer (RAX), RDX total arity; ')' remains current.
parse_overload_arguments:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp,64
    # vector base/capacity, initial count, selected, score, tied, group, root
    xor eax,eax
    mov [rsp],rax
    mov [rsp+8],rax
    mov [rsp+16],rsi
    mov [rsp+24],rax
    mov qword ptr [rsp+32],-1
    mov [rsp+40],rax
    mov r12,rdi
    mov [rsp+48],r12
    mov [rsp+56],r12
    mov r13d,esi
    EXPECT 40
    cmp dword ptr [rip+tok],41
    je .Lov_select
.Lov_arg:
    cmp r13,MAX_FRAME/16
    jae compiler_capacity_error
    xor edi,edi
    call parse_expected_expr
    cmp eax,TVOID
    je .Lov_arg_type
    cmp eax,TEMPTYARRAY
    je .Lov_arg_type
    mov r14d,eax
    mov rdi,rsp
    lea rsi,[r13+1]
    shl rsi,4
    call vec_ensure
    mov rcx,r13
    shl rcx,4
    mov [rax+rcx],r14d
    mov edx,[rip+literal_valid]
    mov [rax+rcx+4],edx
    mov rdx,[rip+literal_value]
    mov [rax+rcx+8],rdx
    E "    push rdx\n    push rax\n"
    inc r13
    cmp dword ptr [rip+tok],44
    jne .Lov_select
    call next_token
    jmp .Lov_arg
.Lov_select:
    mov r14,r12
.Lov_candidate:
    test r14,r14
    jz .Lov_next_group
    mov rdi,[rsp+48]
    cmp rdi,[rsp+56]
    je .Lov_candidate_visible
    # Ancestor signatures overridden in a nearer class are invisible.
    mov rdi,[rsp+56]
    mov rsi,r14
    call find_method_signature
    cmp rax,r14
    jne .Lov_next_candidate
.Lov_candidate_visible:
    cmp qword ptr [r14+F_READY],0
    jne .Lov_ready
    mov rax,r14
    call resolve_function_signature
.Lov_ready:
    cmp r13,[r14+F_ARGC]
    jne .Lov_next_candidate
    mov r15,[rsp+16]
    xor ebx,ebx
.Lov_score:
    cmp r15,r13
    jae .Lov_compare
    mov rcx,[rsp]
    mov rdx,r15
    shl rdx,4
    mov eax,[rcx+rdx]
    mov rcx,[r14+F_PARAMS]
    mov edi,[rcx+r15*4]
    call overload_rank
    test eax,eax
    jns .Lov_score_add
    mov rcx,[rsp]
    mov rdx,r15
    shl rdx,4
    cmp dword ptr [rcx+rdx+4],1
    jne .Lov_next_candidate
    cmp dword ptr [rcx+rdx],TI32
    je .Lov_literal_eligible
    cmp dword ptr [rcx+rdx],TI64
    jne .Lov_next_candidate
.Lov_literal_eligible:
    mov rsi,[rcx+rdx+8]
    mov rcx,[r14+F_PARAMS]
    mov eax,[rcx+r15*4]
    call overload_literal_rank
    test eax,eax
    js .Lov_next_candidate
.Lov_score_add:
    add rbx,rax
    inc r15
    jmp .Lov_score
.Lov_compare:
    cmp rbx,[rsp+32]
    ja .Lov_next_candidate
    je .Lov_tie
    mov [rsp+32],rbx
    mov [rsp+24],r14
    mov qword ptr [rsp+40],0
    jmp .Lov_next_candidate
.Lov_tie:
    mov qword ptr [rsp+40],1
.Lov_next_candidate:
    mov r14,[r14+F_NEXT]
    jmp .Lov_candidate
.Lov_next_group:
    mov rax,[rsp+48]
    mov r14,[rax+F_BASE_GROUP]
    mov [rsp+48],r14
    test r14,r14
    jnz .Lov_candidate
.Lov_selected:
    mov r12,[rsp+24]
    test r12,r12
    jz .Lov_no_match
    cmp qword ptr [rsp+40],0
    jne .Lov_ambiguous
    # Validate selected member (not the arbitrary group head).
    mov rdi,[r12+F_OWNER]
    test rdi,rdi
    jz .Lov_convert_start
    mov esi,[r12+F_FLAGS]
    call check_member_access
.Lov_convert_start:
    # Widening <=64 -> 128 needs the high lane generated at the
    # already-staged cell. All other admitted conversions are representation
    # preserving (integer low lane, object handle, array handle).
    mov r15,[rsp+16]
.Lov_convert:
    cmp r15,r13
    jae .Lov_argument_abi
    mov rcx,[r12+F_PARAMS]
    mov eax,[rcx+r15*4]
    cmp eax,TI128
    je .Lov_wide
    cmp eax,TU128
    jne .Lov_convert_next
.Lov_wide:
    mov rcx,[rsp]
    mov rdx,r15
    shl rdx,4
    mov eax,[rcx+rdx]
    call int_info
    cmp eax,128
    je .Lov_convert_next
    mov r14d,edx
    mov rbx,r13
    sub rbx,r15
    dec rbx
    shl rbx,4
    test r14d,r14d
    jnz .Lov_wide_zero
    E "    mov rax,[rsp+"
    mov rdi,rbx
    call emit_num
    E "]\n    cqo\n"
    jmp .Lov_wide_store
.Lov_wide_zero:
    E "    xor edx,edx\n"
.Lov_wide_store:
    E "    mov [rsp+"
    lea rdi,[rbx+8]
    call emit_num
    E "],rdx\n"
.Lov_convert_next:
    inc r15
    jmp .Lov_convert
.Lov_argument_abi:
    mov rdi,r12
    call fast_single_arg
    test eax,eax
    jz .Lov_release
    E "    pop rax\n    pop rdx\n    mov r8,rax\n"
.Lov_release:
    mov rdi,[rsp]
    test rdi,rdi
    jz .Lov_return
    mov rsi,[rsp+8]
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Lov_return:
    mov rax,r12
    mov rdx,r13
    mov dword ptr [rip+literal_valid],0
    add rsp,64
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.Lov_arg_type: ERR "overloaded argument requires a concrete non-void type; use a typed binding for []"
.Lov_no_match: ERR "no matching overload for argument types"
.Lov_ambiguous: ERR "ambiguous overload; specify concrete parameter types with casts or typed variables"
