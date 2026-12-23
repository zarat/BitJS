# Nominal record/enum declarations. Type IDs use separate ranges below TARRAY.
# D record: ptr/len, nominal type/enum underlying, count, logical size/align,
# first member, label, physical payload size/align, depth; class constructor ptr +88 and
# allocator label +96; static field vector +128/+136, count +144;
# base +152, virtual vector +160/+168, count +176; flags +184; interface closure +192/+200/+208; contracts +216/+224/+232. D_SIZE=240.
# M record: name ptr/len, static type, runtime storage tag, physical offset
# (record) or canonical value (enum); flags +32. Static fields use
# stable M records with a negative slot encoding at +24. Class members
# have an initializer label +40 and declaring class +48.
# rdi=name, rsi=len; return declaration or zero.
find_decl:
    cmp qword ptr [rip+m_enabled],0
    je find_decl_raw
    push rdi
    push rsi
    call module_resolve_name
    mov rdi,rax
    mov rsi,rdx
    call find_decl_raw
    pop rsi
    pop rdi
    ret
find_decl_raw:
    xor r10d,r10d
    lea r11,[rip+decl_index]
    jmp sym_index_lookup

# eax=nominal type -> declaration. IDs are declaration index plus kind.
decl_of:
    and eax,0x0fffffff
    mov rdx,[rip+decls]
    mov rax,[rdx+rax*8]
    ret

# rdi=decl, rsi=name ptr, rdx=len -> rax member ptr or zero, rcx index.
find_member:
    mov r8,[rdi+112]
    mov r9,[rdi+24]
    xor ecx,ecx
.Lfm_loop:
    cmp rcx,r9
    jae .Lfm_missing
    cmp rdx,[r8+8]
    jne .Lfm_next
    mov r10,[r8]
    xor eax,eax
.Lfm_cmp:
    cmp rax,rdx
    je .Lfm_found
    mov r11b,[rsi+rax]
    cmp r11b,[r10+rax]
    jne .Lfm_next
    inc rax
    jmp .Lfm_cmp
.Lfm_next:
    add r8,M_SIZE
    inc rcx
    jmp .Lfm_loop
.Lfm_found:
    mov rax,r8
    ret
.Lfm_missing:
    xor eax,eax
    ret

parse_decl_impl:
    push r12
    push r13
    push r14
    push r15
    xor r14d,r14d
.Ldecl_mod_loop:
    mov eax,[rip+tok]
    cmp eax,K_ABSTRACT
    je .Ldecl_mod_abstract
    cmp eax,K_FINAL
    je .Ldecl_mod_final
    jmp .Ldecl_mod_done
.Ldecl_mod_abstract:
    mov eax,DF_ABSTRACT
    jmp .Ldecl_mod_add
.Ldecl_mod_final:
    mov eax,DF_FINAL
.Ldecl_mod_add:
    test r14d,eax
    jnz .Ldecl_mod_error
    or r14d,eax
    call next_token
    jmp .Ldecl_mod_loop
.Ldecl_mod_done:
    mov r15d,eax
    test r14d,r14d
    jz .Ldecl_mod_kind
    cmp r15d,K_CLASS
    jne .Ldecl_mod_error
    cmp r14d,DF_ABSTRACT|DF_FINAL
    je .Ldecl_mod_error
.Ldecl_mod_kind:
    cmp r15d,K_INTERFACE
    jne .Ldecl_mod_ready
    or r14d,DF_INTERFACE
.Ldecl_mod_ready:
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Ldecl_name
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_decl
    test rax,rax
    jnz .Ldecl_duplicate
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call check_global_collision
    lea rdi,[rip+decls]
    mov rsi,[rip+decl_count]
    cmp rsi,0x10000000
    jae compiler_capacity_error
    inc rsi
    shl rsi,3
    call vec_ensure
    mov edi,D_SIZE
    call compiler_arena_alloc
    mov r12,rax
    mov [r12+184],r14d
    mov rcx,[rip+decl_count]
    mov rdx,[rip+decls]
    mov [rdx+rcx*8],r12
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call module_resolve_name
    mov [r12],rax
    mov [r12+8],rdx
    mov rax,[rip+decl_count]
    mov ecx,TSTRUCT
    cmp r15d,K_STRUCT
    je .Ldecl_kind
    cmp r15d,K_CLASS
    je .Ldecl_class_kind
    cmp r15d,K_INTERFACE
    jne .Ldecl_enum_kind
.Ldecl_class_kind:
    mov ecx,TCLASS
    jmp .Ldecl_kind
.Ldecl_enum_kind:
    mov ecx,TENUM
.Ldecl_kind:
    add ecx,eax
    mov [r12+16],ecx
    inc qword ptr [rip+decl_count]
    # Reserve declaration index, but expose only after complete declaration.
    mov qword ptr [r12+40],1   # logical alignment
    mov qword ptr [r12+72],1   # managed payload alignment
    mov dword ptr [r12+80],1   # aggregate depth
    call next_token
    cmp r15d,K_ENUM
    jne .Ldecl_open
    EXPECT 58
    call parse_type
    mov [r12+20],eax
    call int_info
    test eax,eax
    jz .Lenum_underlying
    cmp eax,64
    ja .Lenum_underlying
    shr eax,3
    mov [r12+32],rax
    mov [r12+40],rax
.Ldecl_open:
    cmp r15d,K_INTERFACE
    je .Ldecl_interface
    cmp r15d,K_CLASS
    jne .Ldecl_open_brace
    cmp dword ptr [rip+tok],K_EXTENDS
    jne .Ldecl_implements
    call parse_base_class
.Ldecl_implements:
    cmp dword ptr [rip+tok],K_IMPLEMENTS
    jne .Ldecl_open_brace
    call parse_interface_list
    jmp .Ldecl_open_brace
.Ldecl_interface:
    cmp dword ptr [rip+tok],K_EXTENDS
    jne .Linterface_open
    call parse_interface_list
.Linterface_open:
    EXPECT 123
    lea rdi,[rip+decl_index]
    mov rsi,r12
    xor edx,edx
    call sym_index_insert
    mov [rip+current_class],r12
    mov dword ptr [rip+class_pass],3
.Linterface_methods:
    cmp dword ptr [rip+tok],125
    je .Linterface_end
    call parse_function
    jmp .Linterface_methods
.Linterface_end:
    call validate_interface_inheritance
    jmp .Lclass_end
.Ldecl_open_brace:
    EXPECT 123
    cmp r15d,K_CLASS
    jne .Ldecl_member
    xor edi,edi
    call local_rewind
.Ldecl_member:
    cmp r15d,K_CLASS
    jne .Ldecl_member_name
    push qword ptr [rip+tok_ptr]
    call parse_class_modifiers
    mov [rip+class_flags],eax
    cmp dword ptr [rip+tok],125
    je .Lclass_fields_rewind
    cmp dword ptr [rip+tok],K_FUNCTION
    je .Lclass_fields_rewind
    cmp dword ptr [rip+tok],K_CONSTRUCTOR
    je .Lclass_fields_rewind
    # JS-style bare method names also allowed. Peek without changing lexer.
    cmp dword ptr [rip+tok],ID
    jne .Lclass_field_bad
    push qword ptr [rip+tok_ptr]
    call next_token
    mov r14d,[rip+tok]
    pop qword ptr [rip+cursor]
    call next_token
    cmp r14d,40
    je .Lclass_fields_rewind
    add rsp,8
    test dword ptr [rip+class_flags],MOD_VIRTUAL|MOD_OVERRIDE|MOD_ABSTRACT|MOD_FINAL
    jnz .Lfield_virtual
    # Disallow collisions with inherited methods, including static ones.
    mov r10,[r12+152]
    test r10,r10
    jz .Lfield_no_base
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_class_method
    test rax,rax
    jnz .Lmember_duplicate
.Lfield_no_base:
    test dword ptr [rip+class_flags],MOD_STATIC
    jnz .Lstatic_decl
    jmp .Ldecl_member_name
.Lclass_field_bad:
    add rsp,8
    jmp .Lmember_name
.Lclass_fields_rewind:
    pop qword ptr [rip+cursor]
    call next_token
    jmp .Lclass_fields_done
.Lstatic_decl:
    call parse_static_field
    jmp .Ldecl_member
.Ldecl_member_name:
    cmp dword ptr [rip+tok],ID
    jne .Lmember_name
    cmp qword ptr [r12+24],MAX_FRAME/16
    jae compiler_capacity_error
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_member
    test rax,rax
    jnz .Lmember_duplicate
    mov r13,rcx
    cmp r15d,K_CLASS
    jne .Lmember_alloc
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_static_member
    test rax,rax
    jnz .Lmember_duplicate
.Lmember_alloc:
    lea rdi,[r12+112]
    lea rsi,[r13+1]
    imul rsi,M_SIZE
    jo compiler_capacity_error
    call vec_ensure
    imul r13,M_SIZE
    add r13,rax
    mov rax,[rip+tok_ptr]
    mov [r13],rax
    mov rax,[rip+tok_len]
    mov [r13+8],rax
    cmp r15d,K_CLASS
    jne .Lmember_name_ready
    mov eax,[rip+class_flags]
    mov [r13+32],eax
    mov [r13+48],r12
.Lmember_name_ready:
    call next_token
    cmp r15d,K_ENUM
    je .Lenum_value
    EXPECT 58
    call parse_type
    cmp eax,TVOID
    je .Lfield_type
    mov [r13+16],eax
    call type_depth
    inc eax
    cmp eax,MAX_TYPE_DEPTH
    ja .Liat_depth
    cmp eax,[r12+80]
    jbe .Lfield_depth_ok
    mov [r12+80],eax
.Lfield_depth_ok:
    mov eax,[r13+16]
    call type_align
    mov r14d,eax
    mov eax,[r13+16]
    call type_size
    mov rcx,[r12+32]
    lea rdx,[r14-1]
    add rcx,rdx
    jo .Liat_size
    not rdx
    and rcx,rdx
    add rcx,rax
    jo .Liat_size
    mov [r12+32],rcx
    cmp r14,[r12+40]
    jbe .Lfield_logical_done
    mov [r12+40],r14
.Lfield_logical_done:
    mov eax,[r13+16]
    call storage_type
    mov [r13+20],eax
    call storage_size
    test eax,eax
    jz .Lfield_type
    mov r14d,eax
    mov rax,[r12+64]
    lea rcx,[r14-1]
    add rax,rcx
    jo .Liat_size
    not rcx
    and rax,rcx
    mov [r13+24],rax
    add rax,r14
    mov [r12+64],rax
    cmp r14,[r12+72]
    jbe .Lfield_done
    mov [r12+72],r14
.Lfield_done:
    cmp r15d,K_CLASS
    jne .Lfield_semicolon
    call new_label
    mov [r13+40],rax
    mov rdi,rax
    call emit_label_def
    mov eax,[r13+16]
    call parse_class_initializer
    E "    ret\n"
.Lfield_semicolon:
    EXPECT 59
    inc qword ptr [r12+24]
    cmp r15d,K_CLASS
    je .Ldecl_member
    cmp dword ptr [rip+tok],125
    jne .Ldecl_member
    jmp .Ldecl_finish
.Lenum_value:
    EXPECT 61
    # Explicit decimal/hex integer literal; optional unary minus.
    xor r14d,r14d
    cmp dword ptr [rip+tok],45
    jne .Lenum_integer
    mov r14d,1
    call next_token
.Lenum_integer:
    cmp dword ptr [rip+tok],INTLIT
    je .Lenum_magnitude
    cmp dword ptr [rip+tok],INTMINLIT
    jne .Lenum_literal
    test r14d,r14d
    jz .Lenum_range
.Lenum_magnitude:
    cmp qword ptr [rip+tok_high],0
    jne .Lenum_range
    mov eax,[r12+20]
    call int_info
    mov ecx,eax
    mov rax,[rip+tok_val]
    test edx,edx
    jz .Lenum_signed
    test r14d,r14d
    jnz .Lenum_range
    cmp ecx,64
    je .Lenum_store
    mov rdx,1
    shl rdx,cl
    cmp rax,rdx
    jae .Lenum_range
    jmp .Lenum_store
.Lenum_signed:
    dec ecx
    mov rdx,1
    shl rdx,cl
    test r14d,r14d
    jnz .Lenum_negative
    cmp rax,rdx
    jae .Lenum_range
    jmp .Lenum_store
.Lenum_negative:
    cmp rax,rdx
    ja .Lenum_range
    neg rax
.Lenum_store:
    mov [r13+24],rax
    # Aliases rejected: each variant has a distinct representation.
    mov rcx,[r12+24]
    mov rdx,[r12+112]
.Lenum_unique:
    test rcx,rcx
    jz .Lenum_next
    cmp rax,[rdx+24]
    je .Lenum_duplicate_value
    add rdx,M_SIZE
    dec rcx
    jmp .Lenum_unique
.Lenum_next:
    call next_token
    inc qword ptr [r12+24]
    cmp dword ptr [rip+tok],125
    je .Ldecl_finish
    EXPECT 44
    cmp dword ptr [rip+tok],125
    jne .Ldecl_member
.Ldecl_finish:
    EXPECT 125
    jmp .Ldecl_layout
.Lclass_fields_done:
    # Descriptor label is forward-referenced by allocator code.
    call new_label
    mov [r12+56],rax
    call new_label
    mov [r12+96],rax
    mov rdi,rax
    call emit_label_def
    xor r14d,r14d
.Lclass_push_fields:
    cmp r14,[r12+24]
    jae .Lclass_alloc_fields
    mov r13,[r12+112]
    mov rax,r14
    imul rax,M_SIZE
    add r13,rax
    E "    call "
    mov rdi,[r13+40]
    call emit_label_ref
    E "\n    push rdx\n    push rax\n"
    inc r14
    jmp .Lclass_push_fields
.Lclass_alloc_fields:
    E "    mov rcx,rsp\n    lea rax,[rip+"
    mov rdi,[r12+56]
    call emit_label_ref
    E "]\n    call bjs_record_new\n"
    cmp qword ptr [r12+24],0
    je .Lclass_init_return
    E "    add rsp,"
    mov rdi,[r12+24]
    shl rdi,4
    call emit_num
    E "\n"
.Lclass_init_return:
    E "    ret\n"
.Ldecl_layout:
    lea rdi,[rip+decl_index]
    mov rsi,r12
    xor edx,edx
    call sym_index_insert
    cmp r15d,K_ENUM
    je .Ldecl_done
    mov rcx,[r12+40]
    dec rcx
    mov rax,[r12+32]
    add rax,rcx
    jo .Liat_size
    not rcx
    and rax,rcx
    mov [r12+32],rax
    mov rcx,[r12+72]
    dec rcx
    mov rax,[r12+64]
    add rax,rcx
    jo .Liat_size
    not rcx
    and rax,rcx
    mov [r12+64],rax
    cmp r15d,K_CLASS
    jne .Ldesc_struct
    mov [rip+current_class],r12
    push qword ptr [rip+tok_ptr]
    mov dword ptr [rip+class_pass],1
.Lclass_signatures:
    cmp dword ptr [rip+tok],125
    je .Lclass_rewind
    call parse_function
    jmp .Lclass_signatures
.Lclass_rewind:
    # A class without a constructor inherits the nearest base constructor.
    cmp qword ptr [r12+88],0
    jne .Lclass_ctor_ready
    mov rax,[r12+152]
    test rax,rax
    jz .Lclass_ctor_ready
    mov rax,[rax+88]
    mov [r12+88],rax
.Lclass_ctor_ready:
    pop qword ptr [rip+cursor]
    call next_token
    mov dword ptr [rip+class_pass],2
    jmp .Ldesc_label_exists
.Ldesc_struct:
    # Emit immutable descriptor in generated code with jump around it.
    call new_label
    mov [r12+56],rax
.Ldesc_label_exists:
    call new_label
    mov r15,rax
    E "    jmp "
    LABELREF r15
    E "\n"
    mov rdi,[r12+56]
    call emit_label_def
    mov rdi,[r12+64]
    call emit_desc_quad
    mov rdi,[r12+24]
    call emit_desc_quad
    mov rdi,[r12+72]
    cmp dword ptr [r12+16],TCLASS
    jb .Ldesc_align
    or edi,128   # identity-bearing object, do not COW
.Ldesc_align:
    call emit_desc_quad
    mov r13,[r12+112]
    mov r14,[r12+24]
    test r14,r14
    jz .Ldesc_end
.Ldesc_member:
    mov rdi,[r13+24]
    call emit_desc_quad
    mov eax,[r13+20]
    call storage_size
    shl eax,8
    or eax,[r13+20]
    mov edi,eax
    call emit_desc_quad
    add r13,M_SIZE
    dec r14
    jnz .Ldesc_member
.Ldesc_end:
    cmp dword ptr [r12+16],TCLASS
    jb .Ldesc_complete
    # Class VTable: count followed by signed descriptor-relative code offsets.
    mov rdi,[r12+176]
    call emit_desc_quad
    xor r14d,r14d
.Ldesc_virtual:
    cmp r14,[r12+176]
    jae .Ldesc_metadata
    mov rax,[r12+160]
    mov r13,[rax+r14*8]
    test dword ptr [r13+88],MOD_ABSTRACT
    jz .Ldesc_virtual_concrete
    test dword ptr [r12+184],DF_ABSTRACT
    jz .Labstract_unimplemented
    xor edi,edi
    call emit_desc_quad
    jmp .Ldesc_virtual_next
.Ldesc_virtual_concrete:
    E "    .quad .LF"
    mov rdi,[r13+32]
    call emit_num
    E "-"
    mov rdi,[r12+56]
    call emit_label_ref
    E "\n"
.Ldesc_virtual_next:
    inc r14
    jmp .Ldesc_virtual
.Ldesc_metadata:
    call emit_class_metadata
.Ldesc_complete:
    LABELDEF r15
    cmp dword ptr [r12+16],TCLASS
    jb .Ldecl_done
.Lclass_methods:
    cmp dword ptr [rip+tok],125
    je .Lclass_end
    call parse_function
    jmp .Lclass_methods
.Lclass_end:
    EXPECT 125
    mov qword ptr [rip+current_class],0
    mov dword ptr [rip+class_pass],0
    mov dword ptr [rip+current_method_flags],0
.Ldecl_done:
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lfield_virtual: ERR "virtual and override require an instance method; abstract and final apply to methods or classes"
.Ldecl_mod_error: ERR "invalid or conflicting abstract/final class modifiers"
.Labstract_unimplemented: ERR "concrete class has unimplemented abstract method"
.Ldecl_name: ERR "expected struct, enum or class name"
.Ldecl_duplicate: ERR "duplicate type declaration"
.Lmember_name: ERR "expected member name (nonempty declaration)"
.Lmember_duplicate: ERR "duplicate member name"
.Lfield_type:
    cmp r15d,K_CLASS
    je .Lclass_field_type
    ERR "struct field requires a non-void value type"
.Lclass_field_type: ERR "class field requires a non-void value type"
.Lenum_underlying: ERR "enum underlying type must be an integer of 8..64 bits"
.Lenum_literal: ERR "enum variant requires an explicit integer literal"
.Lenum_range: ERR "enum variant value outside underlying integer range"
.Lenum_duplicate_value: ERR "duplicate enum variant value"

emit_desc_quad:
    push rdi
    E "    .quad "
    pop rdi
    call emit_num
    E "\n"
    ret

# ID already consumed, rdi=declaration. Struct literals list every field
# exactly once in declaration order. Enum constants use Type.Member.
parse_nominal_value:
    push r12
    push r13
    push r14
    mov r12,rdi
    cmp dword ptr [r12+16],TCLASS
    jae .Lclass_new_required
    cmp dword ptr [r12+16],TSTRUCT
    jb .Lnv_enum
    EXPECT 123
    mov r13,[r12+112]
    xor r14d,r14d
.Lnv_field:
    cmp dword ptr [rip+tok],ID
    jne .Lnv_order
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_member
    cmp rax,r13
    jne .Lnv_order
    call next_token
    EXPECT 58
    mov edi,[r13+16]
    call parse_expected_expr
    mov edi,[r13+16]
    call compatible
    E "    push rdx\n    push rax\n"
    inc r14d
    add r13,M_SIZE
    cmp r14,[r12+24]
    je .Lnv_construct
    EXPECT 44
    jmp .Lnv_field
.Lnv_construct:
    EXPECT 125
    E "    mov rcx,rsp\n    lea rax,[rip+"
    mov rdi,[r12+56]
    call emit_label_ref
    E "]\n    call bjs_record_new\n    add rsp,"
    mov edi,r14d
    shl edi,4
    call emit_num
    E "\n"
    jmp .Lnv_done
.Lnv_enum:
    EXPECT 46
    call parse_member_name
    mov r14,rax
    E "    movabs rax,"
    mov rdi,[r14+24]
    call emit_num
    E "\n"
.Lnv_done:
    mov eax,[r12+16]
    mov dword ptr [rip+literal_valid],0
    pop r14
    pop r13
    pop r12
    ret
.Lclass_new_required: ERR "class instances require new ClassName(...)"
.Lnv_order: ERR "struct initializer requires every field in declaration order"

# r12=declaration. Consume named member; return member and index.
parse_member_name:
    push r13
    push r14
    cmp dword ptr [rip+tok],ID
    jne .Lunknown_member
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_member
    test rax,rax
    jz .Lunknown_member
    mov r13,rax
    mov r14,rcx
    call next_token
    mov rax,r13
    mov rcx,r14
    pop r14
    pop r13
    ret
.Lunknown_member: ERR "unknown struct field or enum variant (or class member)"

# eax=struct type, owned handle in generated RAX; consume field read.
parse_record_property:
    push r12
    push r13
    call decl_of
    mov r12,rax
    EXPECT 46
    call parse_record_member
    test rax,rax
    jz .Lrec_method
    mov r13,[rax+16]
    push rcx
    E "    mov ecx,"
    pop rdi
    call emit_num
    E "\n    call bjs_record_get\n"
    mov eax,r13d
    jmp .Lrec_property_done
.Lrec_method:
    mov rdi,rdx
    call parse_method_call
.Lrec_property_done:
    mov dword ptr [rip+literal_valid],0
    pop r13
    pop r12
    ret

# eax=nominal type, returns byte size; align uses separate helper.
nominal_size:
    call decl_of
    mov rax,[rax+32]
    ret
nominal_align:
    call decl_of
    mov eax,[rax+40]
    ret

# Class and static field initializers share safe variable defaults.
parse_class_initializer:
    push r12
    mov r12d,eax
    cmp dword ptr [rip+tok],61
    je .Lci_explicit
    call emit_default_value
    jmp .Lci_done
.Lci_explicit:
    call next_token
    mov edi,r12d
    call parse_expected_expr
    mov edi,r12d
    call compatible
.Lci_done:
    pop r12
    ret

# r12=declaration. Return field in RAX, index RCX; otherwise method
# in RDX and zero RAX. The token after member name is left unconsumed.
parse_record_member:
    push r13
    push r14
    cmp dword ptr [rip+tok],ID
    jne .Lunknown_member
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_member
    test rax,rax
    jz .Lprm_method
    mov r13,rax
    mov r14,rcx
    mov rdi,[r13+48]
    mov esi,[r13+32]
    call check_member_access
    call next_token
    mov rax,r13
    mov rcx,r14
    xor edx,edx
    jmp .Lprm_done
.Lprm_method:
    cmp dword ptr [r12+16],TCLASS
    jb .Lunknown_member
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_static_member
    test rax,rax
    jnz .Lstatic_requires_class
    mov r10,r12
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_class_method
    test rax,rax
    jz .Lunknown_method
    mov r13,rax
    test dword ptr [r13+88],MOD_STATIC
    jnz .Lstatic_requires_class
    OVERLOAD_SINGLE r13
    jne 1f
    mov rdi,[r13+72]
    mov esi,[r13+88]
    call check_member_access
1:
    call next_token
    cmp dword ptr [rip+tok],40
    jne .Lunknown_method
    mov rdx,r13
    xor eax,eax
.Lprm_done:
    pop r14
    pop r13
    ret
.Lunknown_method: ERR "unknown class member or method"

# Receiver is already owned in generated RAX. Transfer to hidden this arg.
parse_method_call:
    push rdi
    E "    push rdx\n    push rax\n"
    pop rdi
    mov esi,1
    jmp parse_call_record

parse_new:
    push r12
    EXPECT K_NEW
    cmp dword ptr [rip+tok],ID
    jne .Lnew_type
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_decl
    test rax,rax
    jz .Lnew_type
    cmp dword ptr [rax+16],TCLASS
    jb .Lnew_type
    test dword ptr [rax+184],DF_INTERFACE|DF_ABSTRACT
    jnz .Lnew_abstract
    mov r12,rax
    call next_token
    E "    call "
    mov rdi,[r12+96]
    call emit_label_ref
    E "\n"
    cmp qword ptr [r12+88],0
    je .Lnew_implicit
    mov rax,[r12+88]
    OVERLOAD_SINGLE rax
    jne 1f
    mov rdi,[rax+72]
    mov esi,[rax+88]
    call check_member_access
1:
    # Preserve the result reference independently from constructor this.
    E "    push rax\n    call bjs_record_retain\n"
    mov rdi,[r12+88]
    call parse_method_call
    E "    pop rax\n    xor edx,edx\n"
    jmp .Lnew_done
.Lnew_implicit:
    EXPECT 40
    EXPECT 41
.Lnew_done:
    mov eax,[r12+16]
    mov dword ptr [rip+literal_valid],0
    pop r12
    ret
.Lnew_type: ERR "new requires a previously declared class"
.Lnew_abstract: ERR "cannot instantiate an interface or abstract class"

# Signature prepass skips whole lexical blocks, including nested template
# interpolations. The second pass performs full syntax and type checking.
skip_method_body:
    EXPECT 123
    call skip_braced_tokens
    jmp next_token

# Current token is first token after opening brace. Leave matching closing
# brace as current token (cursor points immediately after it).
skip_braced_tokens:
    push r12
    inc dword ptr [rip+class_scan_depth]
    cmp dword ptr [rip+class_scan_depth],128
    ja .Lnesting
    mov r12d,1
.Lskip_block:
    mov eax,[rip+tok]
    test eax,eax
    jz .Lblock_eof
    cmp eax,TEMPLATE
    je .Lskip_template
    cmp eax,123
    jne .Lskip_close
    inc r12d
    cmp r12d,128
    ja .Lnesting
    jmp .Lskip_next
.Lskip_close:
    cmp eax,125
    jne .Lskip_next
    dec r12d
    jz .Lskip_done
.Lskip_next:
    call next_token
    jmp .Lskip_block
.Lskip_template:
    call skip_template_tokens
    jmp .Lskip_block
.Lskip_done:
    dec dword ptr [rip+class_scan_depth]
    pop r12
    ret

skip_template_tokens:
    call scan_template_segment
    test eax,eax
    jz .Lskip_template_done
    call next_token
    call skip_braced_tokens
    jmp skip_template_tokens
.Lskip_template_done:
    jmp next_token

# Modifiers commute; one visibility, each other keyword at most once.
# Default zero = public. Explicit public uses its own bit for duplicate detection.
parse_class_modifiers:
    push r12
    xor r12d,r12d
.Lmods_loop:
    mov eax,[rip+tok]
    cmp eax,K_PUBLIC
    je .Lmods_public
    cmp eax,K_PRIVATE
    je .Lmods_private
    cmp eax,K_PROTECTED
    je .Lmods_protected
    cmp eax,K_STATIC
    je .Lmods_static
    cmp eax,K_VIRTUAL
    je .Lmods_virtual
    cmp eax,K_OVERRIDE
    je .Lmods_override
    cmp eax,K_READONLY
    je .Lmods_readonly
    cmp eax,K_ABSTRACT
    je .Lmods_abstract
    cmp eax,K_FINAL
    je .Lmods_final
    jmp .Lmods_done
.Lmods_abstract:
    mov eax,MOD_ABSTRACT
    jmp .Lmods_single
.Lmods_final:
    mov eax,MOD_FINAL
    jmp .Lmods_single
.Lmods_static:
    mov eax,MOD_STATIC
    jmp .Lmods_single
.Lmods_virtual:
    mov eax,MOD_VIRTUAL
    jmp .Lmods_single
.Lmods_override:
    mov eax,MOD_OVERRIDE
    jmp .Lmods_single
.Lmods_readonly:
    mov eax,MOD_READONLY
.Lmods_single:
    test r12d,eax
    jnz .Lmods_duplicate
    or r12d,eax
    jmp .Lmods_next
.Lmods_public:
    mov eax,MOD_PUBLIC
    jmp .Lmods_visibility
.Lmods_private:
    mov eax,MOD_PRIVATE
    jmp .Lmods_visibility
.Lmods_protected:
    mov eax,MOD_PROTECTED
.Lmods_visibility:
    test r12d,MOD_VIS
    jnz .Lmods_duplicate
    or r12d,eax
.Lmods_next:
    call next_token
    jmp .Lmods_loop
.Lmods_done:
    mov eax,r12d
    pop r12
    ret
.Lmods_duplicate:
    ERR "duplicate or conflicting class member modifiers"

# rdi=declaring class, esi=flags. Protected includes derived classes.
# Access depends on lexical class, not runtime identity.
check_member_access:
    test esi,MOD_PRIVATE|MOD_PROTECTED
    jz .Laccess_ok
    mov rax,[rip+current_class]
    cmp rdi,rax
    je .Laccess_ok
    test esi,MOD_PRIVATE
    jnz .Laccess_denied
.Laccess_base:
    test rax,rax
    jz .Laccess_denied
    mov rax,[rax+152]
    cmp rax,rdi
    jne .Laccess_base
.Laccess_ok:
    ret
.Laccess_denied:
    ERR "cannot access private or protected class member from outside its declaring class"

# rdi=decl, rsi=name ptr, rdx=len -> stable static field record or zero.
find_static_member:
    mov r8,[rdi+128]
    mov r9,[rdi+144]
.Lfsm_loop:
    test r9,r9
    jz .Lfsm_missing
    mov rcx,[r8]
    cmp rdx,[rcx+8]
    jne .Lfsm_next
    mov r10,[rcx]
    xor eax,eax
.Lfsm_cmp:
    cmp rax,rdx
    je .Lfsm_found
    mov r11b,[rsi+rax]
    cmp r11b,[r10+rax]
    jne .Lfsm_next
    inc rax
    jmp .Lfsm_cmp
.Lfsm_next:
    add r8,8
    dec r9
    jmp .Lfsm_loop
.Lfsm_found:
    mov rax,rcx
    ret
.Lfsm_missing:
    mov rdi,[rdi+152]
    test rdi,rdi
    jnz find_static_member
    xor eax,eax
    ret

# r12=class, current token field name. Static records are allocated
# individually from the compiler arena so pointers in both lists stay stable.
parse_static_field:
    push r13
    push r14
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_member
    test rax,rax
    jnz .Lmember_duplicate
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_static_member
    test rax,rax
    jnz .Lmember_duplicate
    mov edi,M_SIZE
    call compiler_arena_alloc
    mov r13,rax
    mov rax,[rip+tok_ptr]
    mov [r13],rax
    mov rax,[rip+tok_len]
    mov [r13+8],rax
    mov eax,[rip+class_flags]
    mov [r13+32],eax
    mov [r13+48],r12
    test eax,MOD_READONLY
    jz .Lstatic_not_readonly
    mov dword ptr [r13+20],1
.Lstatic_not_readonly:
    mov rax,[rip+static_count]
    inc rax
    imul rax,16
    jo compiler_capacity_error
    neg rax
    mov [r13+24],rax
    call next_token
    EXPECT 58
    call parse_type
    cmp eax,TVOID
    je .Lclass_field_type
    mov [r13+16],eax
    # Emit a callable static initializer, skipped on the instance path.
    call new_label
    mov [r13+40],rax
    call new_label
    mov r14,rax
    E "    jmp "
    LABELREF r14
    E "\n"
    mov rdi,[r13+40]
    call emit_label_def
    mov eax,[r13+16]
    call parse_class_initializer
    mov rdi,[r13+24]
    call store_initial_slot
    E "    ret\n"
    LABELDEF r14
    EXPECT 59
    # Publish in class namespace and source-order global initializer list.
    lea rdi,[r12+128]
    mov rsi,[r12+144]
    inc rsi
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    mov rcx,[r12+144]
    mov [rax+rcx*8],r13
    inc qword ptr [r12+144]
    lea rdi,[rip+static_fields]
    mov rsi,[rip+static_count]
    inc rsi
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    mov rcx,[rip+static_count]
    mov [rax+rcx*8],r13
    inc qword ptr [rip+static_count]
    pop r14
    pop r13
    ret

# rdi=class declaration; token '.'; return RAX static synthetic
# binding or RDX static function (RAX=0). Ordinary local-slot emitters
# handle the former using its negative slot encoding.
parse_static_member:
    push r12
    push r13
    mov r12,rdi
    cmp dword ptr [rip+tok],46
    jne .Lclass_new_required
    EXPECT 46
    cmp dword ptr [rip+tok],ID
    jne .Lunknown_method
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_static_member
    test rax,rax
    jz .Lpsm_method
    mov r13,rax
    mov rdi,[r13+48]
    mov esi,[r13+32]
    call check_member_access
    call next_token
    mov rax,r13
    xor edx,edx
    jmp .Lpsm_done
.Lpsm_method:
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call find_member
    test rax,rax
    jnz .Linstance_required
    mov r10,r12
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_class_method
    test rax,rax
    jz .Lunknown_method
    mov r13,rax
    test dword ptr [r13+88],MOD_STATIC
    jz .Linstance_required
    OVERLOAD_SINGLE r13
    jne 1f
    mov rdi,[r13+72]
    mov esi,[r13+88]
    call check_member_access
1:
    call next_token
    cmp dword ptr [rip+tok],40
    jne .Lunknown_method
    mov rdx,r13
    xor eax,eax
.Lpsm_done:
    pop r13
    pop r12
    ret
.Linstance_required:
    ERR "instance class member requires an object receiver"
.Lstatic_requires_class:
    ERR "static class member requires the class name, not an object receiver"

# Emit the program entry wrapper when process-lifetime slots exist.
# All slots are populated once before main; after main the owned values
# are released in reverse declaration order, then storage is unmapped.
emit_program_entry:
    push r12
    push r13
    push r14
    mov r13,[rip+static_count]
    test r13,r13
    jz .Lentry_plain
    call new_label
    mov r14,rax
    mov rdi,rax
    call emit_label_def
    E "    movabs rax,"
    mov rdi,r13
    shl rdi,4
    call emit_num
    E "\n    call bjs_static_alloc\n"
    xor r12d,r12d
.Lentry_init:
    cmp r12,r13
    jae .Lentry_main
    mov rax,[rip+static_fields]
    mov rax,[rax+r12*8]
    push qword ptr [rax+40]
    E "    call "
    pop rdi
    call emit_label_ref
    E "\n"
    inc r12
    jmp .Lentry_init
.Lentry_main:
    E "    call .LF"
    mov rdi,[rip+main_id]
    call emit_num
    E "\n    push rax\n"
.Lentry_drop:
    test r12,r12
    jz .Lentry_free
    dec r12
    mov rax,[rip+static_fields]
    mov r13,[rax+r12*8]
    mov eax,[r13+16]
    cmp eax,TSTRING
    je .Lentry_managed
    cmp eax,TSTRUCT
    jb .Lentry_drop
.Lentry_managed:
    mov rdi,[r13+24]
    call load_slot
    mov eax,[r13+16]
    call emit_drop_value
    jmp .Lentry_drop
.Lentry_free:
    E "    call bjs_static_free\n    pop rax\n    ret\n.set bjs_main, "
    LABELREF r14
    E "\n"
    jmp .Lentry_done
.Lentry_plain:
    E ".set bjs_main, .LF"
    mov rdi,[rip+main_id]
    call emit_num
    E "\n"
.Lentry_done:
    pop r14
    pop r13
    pop r12
    ret

# Declaring owner chain, closest first. r10=nonzero class; rdi/rsi=name.
find_class_method:
    test dword ptr [r10+184],DF_INTERFACE
    jnz find_interface_method
    call find_function_owner
    test rax,rax
    jnz .Lfind_class_done
    mov r10,[r10+152]
    test r10,r10
    jnz find_class_method
.Lfind_class_done:
    ret

# r12=new class, extends keyword current. Prior complete classes only,
# copy inherited field and virtual slot prefixes, preserving offsets/owners.
parse_base_class:
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lbase_error
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_decl
    test rax,rax
    jz .Lbase_error
    cmp dword ptr [rax+16],TCLASS
    jb .Lbase_error
    test dword ptr [rax+184],DF_INTERFACE
    jnz .Lbase_error
    test dword ptr [rax+184],DF_FINAL
    jnz .Lbase_final
    mov [r12+152],rax
    mov r13,rax
    mov rcx,[r13+88]
    test rcx,rcx
    jz .Lbase_ctor_access
    # A base overloaded constructor group must expose at least one
    # non-private constructor. Individual calls still check the selected one.
.Lov_base_ctor_access:
    test dword ptr [rcx+88],MOD_PRIVATE
    jz .Lbase_ctor_access
    mov rcx,[rcx+F_NEXT]
    test rcx,rcx
    jnz .Lov_base_ctor_access
    jmp .Lbase_private
.Lbase_ctor_access:
    mov rax,[r13+24]
    mov [r12+24],rax
    mov rax,[r13+32]
    mov [r12+32],rax
    mov rax,[r13+40]
    mov [r12+40],rax
    mov rax,[r13+64]
    mov [r12+64],rax
    mov rax,[r13+72]
    mov [r12+72],rax
    mov eax,[r13+80]
    mov [r12+80],eax
    mov rsi,[r13+24]
    imul rsi,M_SIZE
    test rsi,rsi
    jz .Lbase_vtable
    lea rdi,[r12+112]
    call vec_ensure
    mov rdi,rax
    mov rsi,[r13+112]
    mov rcx,[r13+24]
    imul rcx,M_SIZE/8
    cld
    rep movsq
.Lbase_vtable:
    mov rsi,[r13+176]
    mov [r12+176],rsi
    shl rsi,3
    jz .Lbase_done
    lea rdi,[r12+160]
    call vec_ensure
    mov rdi,rax
    mov rsi,[r13+160]
    mov rcx,[r13+176]
    cld
    rep movsq
.Lbase_done:
    mov rsi,[r13+208]
    mov [r12+208],rsi
    shl rsi,3
    jz .Lbase_interfaces_done
    lea rdi,[r12+192]
    call vec_ensure
    mov rdi,rax
    mov rsi,[r13+192]
    mov rcx,[r13+208]
    cld
    rep movsq
.Lbase_interfaces_done:
    jmp next_token
.Lbase_final: ERR "cannot extend final class"
.Lbase_error: ERR "extends requires a previously declared class"
.Lbase_private: ERR "cannot extend class with a private constructor"

# eax=actual class type, edi=expected class type. Return eax=1 when
# identical or derived, zero otherwise. No emitted runtime conversion.
class_subtype:
    cmp eax,TCLASS
    jb .Lsub_no
    cmp eax,TARRAY
    jae .Lsub_no
    cmp edi,TCLASS
    jb .Lsub_no
    cmp edi,TARRAY
    jae .Lsub_no
    call decl_of
    mov r8,[rax+192]
    mov rcx,[rax+208]
.Lsub_iface:
    test rcx,rcx
    jz .Lsub_next
    mov rdx,[r8]
    cmp [rdx+16],edi
    je .Lsub_yes
    add r8,8
    dec rcx
    jmp .Lsub_iface
.Lsub_next:
    cmp [rax+16],edi
    je .Lsub_yes
    mov rax,[rax+152]
    test rax,rax
    jnz .Lsub_next
.Lsub_no:
    xor eax,eax
    ret
.Lsub_yes:
    mov eax,1
    ret

# Validate class signature and set virtual slot during pass one only.
# r12=F. Override cannot change parameter/result types or reduce access.
register_virtual_method:
    push r13
    push r14
    mov r13,[r12+72]
    mov eax,[r12+88]
    test eax,MOD_READONLY
    jnz .Lmethod_readonly
    test eax,MOD_ABSTRACT|MOD_FINAL
    jz .Lvirt_modifier_ready
    test eax,MOD_STATIC|MOD_PRIVATE
    jnz .Lvirt_special_invalid
    cmp qword ptr [r12+80],0
    jne .Lvirt_special_invalid
    test eax,MOD_ABSTRACT
    jz .Lvirt_modifier_ready
    test eax,MOD_FINAL
    jnz .Lvirt_special_invalid
    test dword ptr [r13+184],DF_ABSTRACT
    jz .Lvirt_abstract_class
    test eax,MOD_OVERRIDE
    jnz .Lvirt_modifier_ready
    or eax,MOD_VIRTUAL
    mov [r12+88],eax
.Lvirt_modifier_ready:
    test eax,MOD_VIRTUAL|MOD_OVERRIDE
    jz .Lvirt_lookup
    test eax,MOD_STATIC|MOD_PRIVATE
    jnz .Lvirt_invalid
    cmp qword ptr [r12+80],0
    jne .Lvirt_invalid
    and eax,MOD_VIRTUAL|MOD_OVERRIDE
    cmp eax,MOD_VIRTUAL|MOD_OVERRIDE
    je .Lvirt_invalid
.Lvirt_lookup:
    cmp qword ptr [r12+80],0
    jne .Lvirt_done
    mov r10,[r13+152]
    test r10,r10
    jz .Lvirt_new
    mov rdi,[r12]
    mov rsi,[r12+8]
    call find_class_method
    test rax,rax
    jz .Lvirt_new
    mov r14,rax
    mov eax,[r14+F_FLAGS]
    xor eax,[r12+F_FLAGS]
    test eax,MOD_STATIC
    jnz .Lvirt_hiding
    # Link the own group to its inherited group when a distinct inherited
    # signature may be visible. An ordinary single override stays fast.
    mov rdi,r14
    mov rsi,r12
    call find_method_signature
    push rax
    test rax,rax
    jz .Lov_virt_link
    OVERLOAD_SINGLE r14
    je .Lov_virt_link_done
.Lov_virt_link:
    mov rdi,[r12+F_NAME]
    mov rsi,[r12+F_NAME_LEN]
    mov r10,[r12+F_OWNER]
    call find_function_owner_raw
    mov [rax+F_BASE_GROUP],r14
.Lov_virt_link_done:
    pop rax
    test rax,rax
    jnz .Lov_virt_match
    test dword ptr [r12+F_FLAGS],MOD_OVERRIDE
    jnz .Lvirt_signature
    jmp .Lvirt_new
.Lov_virt_match:
    mov r14,rax
    test dword ptr [r14+88],MOD_FINAL
    jnz .Lvirt_final_override
    test dword ptr [r12+88],MOD_OVERRIDE
    jz .Lvirt_hiding
    cmp qword ptr [r14+96],0
    je .Lvirt_missing
    mov eax,[r14+16]
    cmp eax,[r12+16]
    jne .Lvirt_signature
    mov rcx,[r14+24]
    cmp rcx,[r12+24]
    jne .Lvirt_signature
    mov rsi,[r14+40]
    mov rdi,[r12+40]
    mov rdx,1
.Lvirt_params:
    cmp rdx,rcx
    jae .Lvirt_access
    mov eax,[rsi+rdx*4]
    cmp eax,[rdi+rdx*4]
    jne .Lvirt_signature
    inc rdx
    jmp .Lvirt_params
.Lvirt_access:
    test dword ptr [r14+88],MOD_PROTECTED
    jnz .Lvirt_replace
    test dword ptr [r12+88],MOD_PROTECTED
    jnz .Lvirt_visibility
.Lvirt_replace:
    mov rax,[r14+96]
    mov [r12+96],rax
    mov rdx,[r13+160]
    mov [rdx+rax*8-8],r12
    jmp .Lvirt_done
.Lvirt_new:
    test dword ptr [r12+88],MOD_OVERRIDE
    jnz .Lvirt_missing
    test dword ptr [r12+88],MOD_VIRTUAL
    jz .Lvirt_done
    mov rsi,[r13+176]
    inc rsi
    shl rsi,3
    jo compiler_capacity_error
    lea rdi,[r13+160]
    call vec_ensure
    mov rcx,[r13+176]
    mov [rax+rcx*8],r12
    inc rcx
    mov [r13+176],rcx
    mov [r12+96],rcx
.Lvirt_done:
    pop r14
    pop r13
    ret
.Lmethod_readonly: ERR "readonly applies to fields only"
.Lvirt_special_invalid: ERR "abstract/final requires a non-private instance method, not a constructor; abstract final is invalid"
.Lvirt_abstract_class: ERR "abstract method requires an abstract class"
.Lvirt_final_override: ERR "cannot override final method"
.Lvirt_invalid: ERR "virtual/override requires a non-private instance method, not a constructor"
.Lvirt_hiding: ERR "inherited method name requires a valid override; method hiding is not supported"
.Lvirt_missing: ERR "override requires an inherited virtual method"
.Lvirt_signature: ERR "override parameter and return types must match"
.Lvirt_visibility: ERR "override cannot reduce visibility"

# Load and retain this from its known argument slot. Used only inside a method.
emit_super_this:
    mov edi,16
    call load_slot
    E "    call bjs_record_retain\n"
    ret

# super.method(...) always calls the nearest base implementation directly.
parse_super_method:
    push r12
    push r13
    call require_super
    mov r12,rax
    EXPECT K_SUPER
    EXPECT 46
    call parse_record_member
    test rax,rax
    jnz .Lsuper_field
    mov r13,rdx
    OVERLOAD_SINGLE r13
    jne 1f
    test dword ptr [r13+88],MOD_ABSTRACT
    jnz .Lsuper_abstract
1:
    call emit_super_this
    E "    push rdx\n    push rax\n"
    mov rdi,r13
    mov esi,1
    call parse_call_record_direct
    pop r13
    pop r12
    ret
.Lsuper_field: ERR "super accesses methods only; use this for inherited fields"
.Lsuper_abstract: ERR "cannot call abstract base method through super"

require_super:
    mov rax,[rip+current_class]
    test rax,rax
    jz .Lsuper_context
    test dword ptr [rip+current_method_flags],MOD_STATIC
    jnz .Lsuper_context
    mov rax,[rax+152]
    test rax,rax
    jz .Lsuper_context
    ret
.Lsuper_context: ERR "super requires a derived instance method or constructor"

# At the beginning of a derived constructor, call the inherited base
# constructor exactly once. Explicit super(args) or implicit super() when
# the base constructor takes no explicit args. Base fields already exist.
emit_base_constructor:
    push r12
    mov rax,[rip+current_class]
    mov rax,[rax+152]
    test rax,rax
    jz .Lbase_call_done
    mov r12,[rax+88]
    cmp dword ptr [rip+tok],K_SUPER
    jne .Lbase_implicit
    # Distinguish super.method() from super(...) before consuming.
    push qword ptr [rip+tok_ptr]
    call next_token
    cmp dword ptr [rip+tok],40
    pop qword ptr [rip+cursor]
    jne .Lbase_rewind_implicit
    call next_token
    EXPECT K_SUPER
    test r12,r12
    jz .Lbase_empty_explicit
    OVERLOAD_SINGLE r12
    jne 1f
    mov rdi,[r12+72]
    mov esi,[r12+88]
    call check_member_access
1:
    call emit_super_this
    mov rdi,r12
    call parse_method_call
    EXPECT 59
    jmp .Lbase_call_done
.Lbase_empty_explicit:
    EXPECT 40
    EXPECT 41
    EXPECT 59
    jmp .Lbase_call_done
.Lbase_rewind_implicit:
    call next_token
.Lbase_implicit:
    test r12,r12
    jz .Lbase_call_done
    # Select the actual zero-argument constructor, not the group head.
.Lov_base_zero:
    cmp qword ptr [r12+24],1
    je .Lov_base_zero_found
    mov r12,[r12+F_NEXT]
    test r12,r12
    jnz .Lov_base_zero
    jmp .Lbase_args
.Lov_base_zero_found:
    mov rdi,[r12+72]
    mov esi,[r12+88]
    call check_member_access
    call emit_super_this
    E "    push rdx\n    push rax\n    call .LF"
    mov rdi,[r12+32]
    call emit_num
    E "\n    add rsp,16\n"
.Lbase_call_done:
    pop r12
    ret
.Lbase_args: ERR "derived constructor must start with super(...) for base constructor arguments"

# Emit a default for a typed variable. Scalars are zero, enums use the
# first declared variant, dynamic arrays are empty, fixed arrays and
# structs recursively initialize every value. No uninitialized reference.
# No source tokens consumed. The caller retains its known static type.
emit_default_value:
    push r12
    push r13
    push r14
    push r15
    mov dword ptr [rip+literal_valid],0
    cmp eax,TSTRING
    je .Ldefault_string
    cmp eax,TARRAY
    jae .Ldefault_array
    cmp eax,TCLASS
    jae .Ldefault_class
    cmp eax,TSTRUCT
    jae .Ldefault_struct
    cmp eax,TENUM
    jae .Ldefault_enum
    cmp eax,TVOID
    je .Lvoid_binding
    E "    xor eax,eax\n    xor edx,edx\n"
    jmp .Ldefault_done
.Ldefault_string:
    mov rdi,[rip+tok_ptr]
    xor esi,esi
    call emit_string_span
    jmp .Ldefault_done
.Ldefault_enum:
    call decl_of
    mov rax,[rax+112]
    push qword ptr [rax+24]
    E "    movabs rax,"
    pop rdi
    call emit_num
    E "\n    xor edx,edx\n"
    jmp .Ldefault_done
.Ldefault_array:
    call array_type_info
    mov r12d,eax
    mov r13,rdx
    test r13,r13
    jz .Ldefault_dynamic
    mov eax,r12d
    call emit_default_value
    E "    push rdx\n    push rax\n    movabs rax,"
    mov rdi,r13
    call emit_num
    E "\n    mov ecx,"
    mov eax,r12d
    call storage_type
    mov edi,eax
    call emit_num
    E "\n    call bjs_array_fill\n    add rsp,16\n"
    jmp .Ldefault_done
.Ldefault_dynamic:
    E "    mov ecx,"
    mov eax,r12d
    call storage_type
    mov edi,eax
    call emit_num
    E "\n    call bjs_array_empty\n"
    jmp .Ldefault_done
.Ldefault_struct:
    call decl_of
    mov r12,rax
    # Compile a default constructor helper lazily, once per struct.
    # This avoids exponential emitted code for repeated nested types.
    cmp qword ptr [r12+104],0
    jne .Ldefault_struct_call
    call new_label
    lea rcx,[rax+1]
    mov [r12+104],rcx
    mov r15,rax
    call new_label
    mov r13,rax
    E "    jmp "
    LABELREF r13
    E "\n"
    LABELDEF r15
    xor r14d,r14d
.Ldefault_struct_loop:
    cmp r14,[r12+24]
    jae .Ldefault_struct_new
    mov rax,r14
    imul rax,M_SIZE
    add rax,[r12+112]
    mov eax,[rax+16]
    call emit_default_value
    E "    push rdx\n    push rax\n"
    inc r14
    jmp .Ldefault_struct_loop
.Ldefault_struct_new:
    E "    mov rcx,rsp\n    lea rax,[rip+"
    mov rdi,[r12+56]
    call emit_label_ref
    E "]\n    call bjs_record_new\n    add rsp,"
    mov rdi,[r12+24]
    shl rdi,4
    call emit_num
    E "\n    ret\n"
    LABELDEF r13
.Ldefault_struct_call:
    E "    call "
    mov rdi,[r12+104]
    dec rdi
    call emit_label_ref
    E "\n"
.Ldefault_done:
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Ldefault_class: ERR "class reference requires explicit initializer (no default null object)"

# Append a unique interface declaration to the current declaration's
# transitive closure. The stable vector contains declarations, not IDs.
# rdi=owner D, rsi=interface D.
append_interface:
    push r12
    push r13
    mov r12,rdi
    mov r13,rsi
    mov rcx,[r12+208]
    mov rdx,[r12+192]
    xor eax,eax
.Lai_find:
    cmp rax,rcx
    jae .Lai_append
    cmp [rdx+rax*8],r13
    je .Lai_done
    inc rax
    jmp .Lai_find
.Lai_append:
    lea rdi,[r12+192]
    lea rsi,[rcx+1]
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    mov rcx,[r12+208]
    mov [rax+rcx*8],r13
    inc qword ptr [r12+208]
.Lai_done:
    pop r13
    pop r12
    ret

# r12=current D. Parse comma-separated prior interfaces after
# implements/extends. Add each interface and all its ancestors once.
parse_interface_list:
    push r13
    push r14
    call next_token
.Lpil_next:
    cmp dword ptr [rip+tok],ID
    jne .Lpil_error
    mov rdi,[rip+tok_ptr]
    mov rsi,[rip+tok_len]
    call find_decl
    test rax,rax
    jz .Lpil_error
    test dword ptr [rax+184],DF_INTERFACE
    jz .Lpil_error
    mov r13,rax
    mov rdi,r12
    mov rsi,r13
    call append_interface
    xor r14d,r14d
.Lpil_ancestors:
    cmp r14,[r13+208]
    jae .Lpil_after
    mov rax,[r13+192]
    mov rsi,[rax+r14*8]
    mov rdi,r12
    call append_interface
    inc r14
    jmp .Lpil_ancestors
.Lpil_after:
    call next_token
    cmp dword ptr [rip+tok],44
    jne .Lpil_done
    call next_token
    jmp .Lpil_next
.Lpil_done:
    pop r14
    pop r13
    ret
.Lpil_error: ERR "implements or interface extends requires a previously declared interface"

# r10=interface, rdi/rsi=name. Search own signatures then flattened
# ancestor interfaces. Conflicting inherited signatures are diagnosed at
# interface declaration, so the first same-name match is sufficient.
find_interface_method:
    push r12
    push r13
    mov r12,r10
    call find_function_owner
    test rax,rax
    jnz .Lfim_done
    xor r13d,r13d
.Lfim_loop:
    cmp r13,[r12+208]
    jae .Lfim_missing
    mov rax,[r12+192]
    mov r10,[rax+r13*8]
    call find_function_owner
    test rax,rax
    jnz .Lfim_done
    inc r13
    jmp .Lfim_loop
.Lfim_missing:
    xor eax,eax
.Lfim_done:
    pop r13
    pop r12
    ret

# rdi/rsi=two instance method records; compare return and explicit
# parameter types, excluding the differently typed hidden this.
same_method_signature:
    mov eax,[rdi+16]
    cmp eax,[rsi+16]
    jne .Lsig_no
    mov rcx,[rdi+24]
    cmp rcx,[rsi+24]
    jne .Lsig_no
    mov r8,[rdi+40]
    mov r9,[rsi+40]
    mov rdx,1
.Lsig_next:
    cmp rdx,rcx
    jae .Lsig_yes
    mov eax,[r8+rdx*4]
    cmp eax,[r9+rdx*4]
    jne .Lsig_no
    inc rdx
    jmp .Lsig_next
.Lsig_yes:
    mov eax,1
    ret
.Lsig_no:
    xor eax,eax
    ret

# r12=F during interface signature pass. Own contracts have unique
# global function IDs (no emitted function bodies). Signatures public.
register_interface_method:
    push r13
    mov r13,[r12+72]
    cmp qword ptr [r12+80],0
    jne .Linterface_method_error
    mov eax,[r12+88]
    and eax,~MOD_PUBLIC
    jnz .Linterface_method_error
    lea rdi,[r13+216]
    mov rsi,[r13+232]
    inc rsi
    imul rsi,8
    jo compiler_capacity_error
    call vec_ensure
    mov rcx,[r13+232]
    mov [rax+rcx*8],r12
    inc qword ptr [r13+232]
    pop r13
    ret
.Linterface_method_error: ERR "interface may declare only public instance method signatures"

# r12=D interface. Validate all inherited signatures against the visible
# same-name signature, including conflicts between two parents.
validate_interface_inheritance:
    push r13
    push r14
    push r15
    xor r13d,r13d
.Lvii_parent:
    cmp r13,[r12+208]
    jae .Lvii_done
    mov rax,[r12+192]
    mov r14,[rax+r13*8]
    xor r15d,r15d
.Lvii_method:
    cmp r15,[r14+232]
    jae .Lvii_next_parent
    mov rax,[r14+216]
    mov rax,[rax+r15*8]
    push rax
    mov rdi,[rax]
    mov rsi,[rax+8]
    mov r10,r12
    call find_interface_method
    mov rdi,rax
    mov rsi,[rsp]
    call find_method_signature
    pop rdi
    test rax,rax
    jz .Lvii_conflict
    mov rsi,rax
    call same_method_signature
    test eax,eax
    jz .Lvii_conflict
    inc r15
    jmp .Lvii_method
.Lvii_next_parent:
    inc r13
    jmp .Lvii_parent
.Lvii_done:
    pop r15
    pop r14
    pop r13
    ret
.Lvii_conflict: ERR "conflicting inherited interface method signatures"

# Immutable metadata following VTable:
# u64 count, u64 nominal type IDs (class chain, interface closure),
# u64 interface dispatch count, repeated (contract F ID, code offset).
# r12=D class, all signatures have been registered.
emit_class_metadata:
    push r13
    push r14
    push r15
    mov r13,r12
    mov rdi,[r12+208]
.Lmeta_count:
    inc rdi
    mov r13,[r13+152]
    test r13,r13
    jnz .Lmeta_count
    call emit_desc_quad
    mov r13,r12
.Lmeta_ancestors:
    mov edi,[r13+16]
    call emit_desc_quad
    mov r13,[r13+152]
    test r13,r13
    jnz .Lmeta_ancestors
    xor r14d,r14d
    xor r15d,r15d
.Lmeta_ifaces:
    cmp r14,[r12+208]
    jae .Lmeta_itable_count
    mov rax,[r12+192]
    mov r13,[rax+r14*8]
    mov edi,[r13+16]
    call emit_desc_quad
    add r15,[r13+232]
    jo compiler_capacity_error
    inc r14
    jmp .Lmeta_ifaces
.Lmeta_itable_count:
    mov rdi,r15
    call emit_desc_quad
    xor r14d,r14d
.Lmeta_iface:
    cmp r14,[r12+208]
    jae .Lmeta_done
    mov rax,[r12+192]
    mov r13,[rax+r14*8]
    xor r15d,r15d
.Lmeta_contract:
    cmp r15,[r13+232]
    jae .Lmeta_next_iface
    mov rax,[r13+216]
    mov rax,[rax+r15*8]
    push rax
    mov rdi,[rax+32]
    call emit_desc_quad
    mov rax,[rsp]
    mov rdi,[rax]
    mov rsi,[rax+8]
    mov r10,r12
    call find_class_method
    test rax,rax
    jz .Lov_meta_no_method
    push rax
    mov rdi,rax
    mov rsi,[rsp+8]
    call find_method_signature
    pop rcx
    test rax,rax
    cmovz rax,rcx
    pop rdi
    jmp .Lov_meta_check
.Lov_meta_no_method:
    pop rdi
    jmp .Lmeta_missing
.Lov_meta_check:
    push rax
    test dword ptr [rax+88],MOD_STATIC|MOD_PRIVATE|MOD_PROTECTED
    jnz .Lmeta_access
    mov rsi,rax
    call same_method_signature
    test eax,eax
    jz .Lmeta_signature
    pop rax
    test dword ptr [rax+88],MOD_ABSTRACT
    jnz .Lmeta_missing
    push rax
    E "    .quad .LF"
    pop rax
    mov rdi,[rax+32]
    call emit_num
    E "-"
    mov rdi,[r12+56]
    call emit_label_ref
    E "\n"
    jmp .Lmeta_next_contract
.Lmeta_missing:
    test dword ptr [r12+184],DF_ABSTRACT
    jz .Lmeta_unimplemented
    xor edi,edi
    call emit_desc_quad
.Lmeta_next_contract:
    inc r15
    jmp .Lmeta_contract
.Lmeta_next_iface:
    inc r14
    jmp .Lmeta_iface
.Lmeta_done:
    pop r15
    pop r14
    pop r13
    ret
.Lmeta_signature: ERR "interface implementation parameter and return types must match"
.Lmeta_access: ERR "interface implementation must be a public instance method"
.Lmeta_unimplemented: ERR "concrete class has unimplemented interface method"

# eax and edi are reference type IDs. True for a statically plausible
# checked conversion/equality (related classes or at least one interface).
# Ordinary unrelated class types cannot share a dynamic identity.
reference_overlap:
    push r12
    push r13
    mov r12d,eax
    mov r13d,edi
    cmp eax,TCLASS
    jb .Loverlap_no
    cmp eax,TARRAY
    jae .Loverlap_no
    cmp edi,TCLASS
    jb .Loverlap_no
    cmp edi,TARRAY
    jae .Loverlap_no
    call class_subtype
    test eax,eax
    jnz .Loverlap_yes
    mov eax,r13d
    mov edi,r12d
    call class_subtype
    test eax,eax
    jnz .Loverlap_yes
    mov eax,r12d
    call decl_of
    test dword ptr [rax+184],DF_INTERFACE
    jnz .Loverlap_yes
    mov eax,r13d
    call decl_of
    test dword ptr [rax+184],DF_INTERFACE
    jnz .Loverlap_yes
.Loverlap_no:
    xor eax,eax
    jmp .Loverlap_done
.Loverlap_yes:
    mov eax,1
.Loverlap_done:
    pop r13
    pop r12
    ret
