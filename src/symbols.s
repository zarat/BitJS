# Parse a supported type.
parse_type:
    mov eax,[rip+tok]
    cmp eax,ID
    je .Lparse_nominal_type
    cmp eax,K_CHAR
    je .Lparse_char_type
    cmp eax,K_I128
    je .Lparse_i128
    cmp eax,K_U128
    je .Lparse_u128
    cmp eax,K_I8
    jb .Lold_type
    sub eax,K_I8
    cmp eax,5
    ja .Ltype_error
    add eax,TI8
    jmp .Lparsed_type
.Lold_type:
    sub eax,K_I32
    cmp eax,6
    ja .Ltype_error
    inc eax
.Lparsed_type:
    push rax
    call next_token
    pop rax
    cmp dword ptr [rip+tok],91
    je parse_array_type
    ret
.Lparse_nominal_type:
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call resolve_decl
    test rax,rax
    jz .Ltype_error
    mov eax,[rax+16]
    jmp .Lparsed_type
.Lparse_i128: mov eax,TI128; jmp .Lparsed_type
.Lparse_u128: mov eax,TU128; jmp .Lparsed_type
.Lparse_char_type:
    mov eax,TCHAR
    jmp .Lparsed_type
.Ltype_error:
    ERR "expected supported type (i8/i16/i32/i64/i128, u8/u16/u32/u64/u128, bool, char, f32/f64, string, void)"
# lookup name: rdi=ptr, rsi=len; rax=record or 0
find_function:
    xor r10d,r10d
# r10 = defining class declaration or zero (global function).
find_function_owner:
    test r10,r10
    jnz find_function_owner_raw
    cmp qword ptr [rip+m_enabled],0
    je find_function_owner_raw
    push rdi
    push rsi
    call module_resolve_name
    mov rdi,rax
    mov rsi,rdx
    xor r10d,r10d
    call find_function_owner_raw
    pop rsi
    pop rdi
    ret
find_function_owner_raw:
    lea r11,[rip+function_index]
    jmp sym_index_lookup
.include "src/hash.s"
# add local: rdi=name, rsi=len, edx=type, ecx=const. slot offset returned in rax.
add_local:
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r13,rsi
    mov r14d,edx
    mov r15d,ecx
    call find_local
    test rax,rax
    jz .Llocal_new
    mov rcx,[rip+scope_depth]
    cmp [rax+L_SCOPE],rcx
    je .Ldup_local
.Llocal_new:
    lea rdi,[rip+locals]
    mov rsi,[rip+local_count]
    inc rsi
    imul rsi,L_SIZE
    jo compiler_capacity_error
    call vec_ensure
    mov rax,[rip+next_slot]
    cmp rax,MAX_FRAME/16
    jae .Ltoo_many_locals
    inc rax
    mov [rip+next_slot],rax
    cmp rax,[rip+frame_peak]
    jbe .Llocal_peak_ready
    mov [rip+frame_peak],rax
.Llocal_peak_ready:
    # Remember ALL occupants of the physical slot, including later reuse.
    # Only float-exclusive slots may use both qwords to save an XMM register.
    # No extra code in O0 or the legacy emitter.
    cmp dword ptr [rip+opt_level],1
    jne .Llocal_type_done
    cmp rax,32
    ja .Llocal_type_done
    mov rcx,[rip+current_function]
    test rcx,rcx
    jz .Llocal_type_done
    lea edx,[rax-1]
    cmp r14d,TF32
    je .Llocal_type_float
    cmp r14d,TF64
    je .Llocal_type_float
    bts dword ptr [rcx+F_OTHER_SLOTS],edx
    jmp .Llocal_type_done
.Llocal_type_float:
    bts dword ptr [rcx+F_FLOAT_SLOTS],edx
.Llocal_type_done:
    shl rax,4
    mov rdx,[rip+local_count]
    inc qword ptr [rip+local_count]
    imul rdx,rdx,L_SIZE
    mov rcx,[rip+locals]
    add rdx,rcx
    mov [rdx+L_NAME],r12
    mov [rdx+L_NAME_LEN],r13
    mov [rdx+L_TYPE],r14d
    mov [rdx+L_CONST],r15d
    mov [rdx+L_SLOT],rax
    mov rcx,[rip+scope_depth]
    mov [rdx+L_SCOPE],rcx
    push rax
    call local_index_add
    pop rax
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Ldup_local:
    ERR "duplicate local declaration in this scope"
.Ltoo_many_locals:
    ERR "function stack frame exceeds x86-64 displacement range"
# O1 only: an active lexical slot is indexed by offset/16-1 (see add_local
# and local_rewind). A primitive <=64-bit value has no observable high lane:
# widening to 128-bit explicitly derives that lane from the low value.
# Retain the full slot representation for managed/nominal/wide values,
# nonlocals, invalid/unmapped offsets and O0/legacy. EAX=1 for narrow slot.
# Preserves RDI (offset); no target code is emitted.
local_narrow_slot:
    xor eax,eax
    cmp dword ptr [rip+opt_level],1
    jne .Llocal_narrow_done
    test rdi,rdi
    jle .Llocal_narrow_done
    test edi,15
    jnz .Llocal_narrow_done
    mov rcx,rdi
    shr rcx,4
    cmp rcx,[rip+local_count]
    ja .Llocal_narrow_done
    dec rcx
    imul rcx,L_SIZE
    add rcx,[rip+locals]
    cmp [rcx+L_SLOT],rdi
    jne .Llocal_narrow_done
    mov ecx,[rcx+L_TYPE]
    # TI32..TF64 (1..5) and TI8..TCHAR (8..14).
    cmp ecx,TI32
    jb .Llocal_narrow_done
    cmp ecx,TF64
    jbe .Llocal_narrow_yes
    cmp ecx,TI8
    jb .Llocal_narrow_done
    cmp ecx,TCHAR
    ja .Llocal_narrow_done
.Llocal_narrow_yes:
    mov eax,1
.Llocal_narrow_done:
    ret

# emit store/load at frame offset rdi
store_slot:
    test rdi,rdi
    js .Lstore_static
    push r12
    mov r12,rdi
    E "    mov [rbp-"
    mov rdi,r12
    call emit_num
    E "],rax\n"
    mov rdi,r12
    call local_narrow_slot
    test eax,eax
    jnz .Lstore_slot_done
    E "    mov [rbp-"
    lea rdi,[r12-8]
    call emit_num
    E "],rdx\n"
.Lstore_slot_done:
    pop r12
    ret
# Negative compiler slot = -(offset+16), never a local-frame offset.
.Lstore_static:
    push rdi
    E "    movabs rcx,"
    pop rdi
    neg rdi
    sub rdi,16
    call emit_num
    E "\n    call bjs_static_store\n"
    ret
# Init-only publication: runtime advances the source-order watermark.
store_initial_slot:
    push rdi
    E "    movabs rcx,"
    pop rdi
    neg rdi
    sub rdi,16
    call emit_num
    E "\n    call bjs_static_init_store\n"
    ret
load_slot:
    test rdi,rdi
    js .Lload_static
    push r12
    mov r12,rdi
    E "    mov rax,[rbp-"
    mov rdi,r12
    call emit_num
    E "]\n"
    mov rdi,r12
    call local_narrow_slot
    test eax,eax
    jnz .Lload_slot_done
    E "    mov rdx,[rbp-"
    lea rdi,[r12-8]
    call emit_num
    E "]\n"
.Lload_slot_done:
    pop r12
    ret

.Lload_static:
    push rdi
    E "    movabs rcx,"
    pop rdi
    neg rdi
    sub rdi,16
    call emit_num
    E "\n    call bjs_static_load\n"
    ret

# eax=type. Push a binary left operand (wide high first, then low).
emit_push_lhs:
    cmp eax,TI128
    je .Lpush_lhs_wide
    cmp eax,TU128
    jne .Lpush_lhs_low
.Lpush_lhs_wide:
    E "    push rdx\n"
.Lpush_lhs_low:
    E "    push rax\n"
    ret
# assignment compatibility: eax actual, edi expected
compatible:
    cmp eax,TF64
    jne .Lcompat_normal
    cmp edi,TF32
    jne .Lcompat_normal
    cmp dword ptr [rip+literal_valid],2
    je emit_context_f32_literal
    ERR "type mismatch: f64 to f32 requires explicit cast<f32> (only unsuffixed literals are contextually typed)"
.Lcompat_normal:
    cmp eax,TEMPTYARRAY
    je .Lcompat_empty_array
    cmp eax,edi
    je .Lcompat
    # Recursive, lossless fixed → dynamic array conversion. At each
    # dimension the target may keep the same fixed length or become
    # dynamic; exact primitive/nominal leaf types only.
    cmp edi,TARRAY
    jb .Lcompat_scalar
    jmp array_compatible
.Lcompat_empty_array:
    cmp edi,TARRAY
    jb .Lcompat_empty_error
    mov eax,edi
    call array_type_info
    test rdx,rdx
    jnz .Lcompat_empty_error
    call storage_type
    push rax
    E "    mov ecx,"
    pop rdi
    call emit_num
    E "\n    call bjs_array_empty\n"
    ret
.Lcompat_empty_error:
    ERR "empty array literal requires an explicitly typed dynamic T[] context"
.Lcompat_scalar:
    cmp eax,TCLASS
    jb .Lcompat_numeric
    call class_subtype
    test eax,eax
    jnz .Lcompat
    ERR "type mismatch (class reference requires an upcast)"
.Lcompat_numeric:
    push r12
    push r13
    push r14
    push r15
    mov r12d,edi
    call int_info
    test eax,eax
    jz .Ltype_mismatch
    mov r13d,eax
    mov r14d,edx
    mov eax,r12d
    call int_info
    test eax,eax
    jz .Ltype_mismatch
    # General lossless integer conversions: same-sign widening,
    # and unsigned to strictly wider signed.
    cmp edx,r14d
    jne .Ldiff_sign
    cmp eax,r13d
    jae .Lcompat_pop
    jmp .Lcompat_literal
.Ldiff_sign:
    test edx,edx
    jnz .Lcompat_literal
    cmp eax,r13d
    ja .Lcompat_pop
.Lcompat_literal:
    cmp dword ptr [rip+literal_valid],1
    jne .Ltype_mismatch
    # Unsuffixed literal can be contextually bound if representable.
    mov r15,[rip+literal_value]
    test edx,edx
    jnz .Lcompat_unsigned
    cmp eax,128
    je .Lcompat_pop
    mov ecx,eax
    dec ecx
    mov rax,1
    shl rax,cl
    neg rax
    cmp r15,rax
    jl .Ltype_mismatch
    not rax
    cmp r15,rax
    jg .Ltype_mismatch
    jmp .Lcompat_pop
.Lcompat_unsigned:
    test r15,r15
    js .Ltype_mismatch
    cmp eax,128
    je .Lcompat_pop
    mov ecx,64
    sub ecx,eax
    mov rax,-1
    shr rax,cl
    cmp r15,rax
    ja .Ltype_mismatch
.Lcompat_pop:
    cmp r12d,TI128
    je .Lcompat_wide
    cmp r12d,TU128
    jne .Lcompat_restore
.Lcompat_wide:
    cmp r13d,128
    je .Lcompat_restore
    test r14d,r14d
    jnz .Lcompat_zero
    E "    cqo\n"
    jmp .Lcompat_restore
.Lcompat_zero:
    E "    xor edx,edx\n"
.Lcompat_restore:
    pop r15
    pop r14
    pop r13
    pop r12
.Lcompat:
    ret
.Ltype_mismatch:
    ERR "type mismatch (only lossless integer conversions or in-range unsuffixed integer literals are implicit)"
# eax=type; eax=width in bits (0 = non-integer), edx=unsigned flag.
int_info:
    cmp eax,TU128
    ja .Lint_info_none
    lea rdx,[rip+integer_type_info]
    movzx ecx,byte ptr [rdx+rax*2]
    movzx edx,byte ptr [rdx+rax*2+1]
    mov eax,ecx
    ret
.Lint_info_none:
    xor eax,eax
    xor edx,edx
    ret
integer_type_info:
    .byte 0,0,32,0,64,0,0,0,0,0,0,0,0,0,0,0
    .byte 8,0,16,0,8,1,16,1,32,1,64,1,0,0,128,0,128,1

# Normalize RAX value to the exact requested integer type.
normalize_integer:
    cmp eax,TI8
    je .Lnorm_i8
    cmp eax,TI16
    je .Lnorm_i16
    cmp eax,TI32
    je .Lnorm_i32
    cmp eax,TU8
    je .Lnorm_u8
    cmp eax,TU16
    je .Lnorm_u16
    cmp eax,TU32
    je .Lnorm_u32
    ret
.Lnorm_i8: E "    movsx rax,al\n"; ret
.Lnorm_i16: E "    movsx rax,ax\n"; ret
.Lnorm_i32: E "    movsxd rax,eax\n"; ret
.Lnorm_u8: E "    movzx eax,al\n"; ret
.Lnorm_u16: E "    movzx eax,ax\n"; ret
.Lnorm_u32: E "    mov eax,eax\n"; ret

# eax=type; eax=logical storage width in bytes, zero for void.
type_size:
    cmp eax,TARRAY
    jae array_type_size
    cmp eax,TCLASS
    jae .Lsize_class
    cmp eax,TENUM
    jae nominal_size
    push r12
    mov r12d,eax
    call int_info
    test eax,eax
    jz .Lsize_nonint
    shr eax,3
    pop r12
    ret
.Lsize_nonint:
    xor eax,eax
    cmp r12d,TBOOL
    je .Lsize_bool
    cmp r12d,TF32
    je .Lsize_four
    cmp r12d,TCHAR
    je .Lsize_four
    cmp r12d,TF64
    je .Lsize_eight
    cmp r12d,TSTRING
    je .Lsize_eight
    pop r12
    ret
.Lsize_class: mov eax,8; ret
.Lsize_bool: mov eax,1; pop r12; ret
.Lsize_four: mov eax,4; pop r12; ret
.Lsize_eight: mov eax,8; pop r12; ret
# rdi=first local to drop. The active symbol table is unchanged;
# this emits a cleanup edge, e.g. block fallthrough, break or return.
drop_locals:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,[rip+local_count]
    mov r14,[rip+locals]
    imul rax,r13,L_SIZE
    add r14,rax
.Ldrop_next:
    cmp r13,r12
    jbe .Ldrop_end
    dec r13
    sub r14,L_SIZE
    mov eax,[r14+16]
    cmp eax,TSTRING
    je .Ldrop_string
    cmp eax,TARRAY
    jae .Ldrop_array
    cmp eax,TSTRUCT
    jb .Ldrop_next
    mov rdi,[r14+24]
    call load_slot
    E "    call bjs_record_release\n"
    jmp .Ldrop_next
.Ldrop_array:
    mov rdi,[r14+24]
    call load_slot
    E "    call bjs_array_release\n"
    jmp .Ldrop_next
.Ldrop_string:
    mov rdi,[r14+24]
    call load_slot
    E "    call bjs_string_release\n"
    jmp .Ldrop_next
.Ldrop_end:
    pop r14
    pop r13
    pop r12
    ret
# rdi=symbol record. RHS value has already been computed; move ownership
# after releasing old value. Even self-assignment retains RHS first.
assign_slot:
    push r12
    mov r12,[rdi+24]
    cmp dword ptr [rdi+16],TARRAY
    jae .Lassign_array
    cmp dword ptr [rdi+16],TSTRUCT
    jae .Lassign_record
    cmp dword ptr [rdi+16],TSTRING
    jne .Lassign_store
    E "    push rax\n"
    mov rdi,r12
    call load_slot
    E "    call bjs_string_release\n    pop rax\n"
    jmp .Lassign_store
.Lassign_record:
    E "    push rax\n"
    mov rdi,r12
    call load_slot
    E "    call bjs_record_release\n    pop rax\n"
    jmp .Lassign_store
.Lassign_array:
    E "    push rax\n"
    mov rdi,r12
    call load_slot
    E "    call bjs_array_release\n    pop rax\n"
.Lassign_store:
    mov rdi,r12
    call store_slot
    pop r12
    ret

# Natural logical alignment, independent of actual managed-handle storage.
type_align:
    cmp eax,TARRAY
    jae array_type_align
    cmp eax,TCLASS
    jae type_size
    cmp eax,TENUM
    jae nominal_align
    jmp type_size

type_depth:
    cmp eax,TARRAY
    jae array_type_depth
    cmp eax,TSTRUCT
    jb .Ltd_scalar
    call decl_of
    mov eax,[rax+80]
    ret
.Ltd_scalar:
    xor eax,eax
    ret

# Canonical runtime storage tag. Array/record values are owned handles;
# enum fields and array cells use the underlying canonical integer.
storage_type:
    cmp eax,TARRAY
    jae .Lstorage_array
    cmp eax,TSTRUCT
    jae .Lstorage_record
    cmp eax,TENUM
    jb .Lstorage_done
    call decl_of
    mov eax,[rax+20]
.Lstorage_done:
    ret
.Lstorage_record:
    mov eax,S_RECORD
    ret
.Lstorage_array:
    mov eax,S_ARRAY
    ret
storage_size:
    cmp eax,S_RECORD
    je .Lstorage_handle
    cmp eax,S_ARRAY
    je .Lstorage_handle
    jmp type_size
.Lstorage_handle:
    mov eax,8
    ret

# eax=type. Release owned value if managed.
emit_drop_value:
    cmp eax,TARRAY
    jae .Lev_drop_array
    cmp eax,TSTRUCT
    jae .Lev_drop_record
    cmp eax,TSTRING
    jne .Lev_drop_done
    E "    call bjs_string_release\n"
    ret
.Lev_drop_record:
    E "    call bjs_record_release\n"
    ret
.Lev_drop_array:
    E "    call bjs_array_release\n"
.Lev_drop_done:
    ret

# eax actual, edi expected (array types). No runtime conversion: both
# versions share the same packed canonical cells and managed handles.
array_compatible:
.Lac_loop:
    cmp eax,edi
    je .Lac_done
    cmp eax,TARRAY
    jb .Ltype_mismatch
    cmp edi,TARRAY
    jb .Ltype_mismatch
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
    jz .Lac_loop
    cmp rdx,rcx
    jne .Ltype_mismatch
    jmp .Lac_loop
.Lac_done:
    ret

# rdi=name, rsi=len; stable global binding record, or zero.
find_global:
    cmp qword ptr [rip+m_enabled],0
    je find_global_raw
    push rdi
    push rsi
    call module_resolve_name
    mov rdi,rax
    mov rsi,rdx
    call find_global_raw
    pop rsi
    pop rdi
    ret
find_global_raw:
    xor r10d,r10d
    lea r11,[rip+global_index]
    jmp sym_index_lookup

# Local lexical binding shadows a file-scope binding.
find_binding:
    call find_local
    test rax,rax
    jnz .Lfb_found
    jmp find_global
.Lfb_found:
    ret

# Reject a file-scope binding collision with a free function or type.
# Both declaration orders are checked by callers.
check_global_collision:
    call find_global
    test rax,rax
    jnz .Lglobal_collision
    ret
.Lglobal_collision: ERR "duplicate or conflicting global binding name"
