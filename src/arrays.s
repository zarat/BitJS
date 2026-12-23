# Interned array types: TARRAY + index, element/count/logical size/align/depth.
# No encoded truncation of nominal or nested type IDs.
array_type_ptr:
    sub eax,TARRAY
    shl rax,5
    mov rdx,[rip+array_types]
    add rax,rdx
    ret
array_type_info:
    call array_type_ptr
    mov rdx,[rax+8]
    mov eax,[rax]
    ret
array_type_size:
    call array_type_ptr
    mov rax,[rax+16]
    ret
array_type_align:
    call array_type_ptr
    mov rax,[rax+24]
    ret
array_type_depth:
    call array_type_ptr
    mov eax,[rax+4]
    ret

# eax=element, edi=count (0 dynamic). Intern identical types exactly.
intern_array_type:
    push r12
    push r13
    push r14
    push r15
    mov r12d,eax
    mov r13,rdi
    mov r14,[rip+array_types]
    xor r15d,r15d
.Liat_find:
    cmp r15,[rip+array_type_count]
    jae .Liat_new
    cmp [r14],r12d
    jne .Liat_next
    cmp [r14+8],r13
    je .Liat_done
.Liat_next:
    add r14,A_SIZE
    inc r15d
    jmp .Liat_find
.Liat_new:
    cmp r15,0x40000000
    jae compiler_capacity_error
    lea rdi,[rip+array_types]
    lea rsi,[r15+1]
    shl rsi,5
    call vec_ensure
    mov r14,r15
    shl r14,5
    add r14,rax
    mov [r14],r12d
    mov [r14+8],r13
    mov eax,r12d
    call type_depth
    inc eax
    cmp eax,MAX_TYPE_DEPTH
    ja .Liat_depth
    mov [r14+4],eax
    test r13,r13
    jz .Liat_dynamic
    mov eax,r12d
    call type_size
    mul r13
    test rdx,rdx
    jnz .Liat_size
    test rax,rax
    js .Liat_size
    mov [r14+16],rax
    mov eax,r12d
    call type_align
    mov [r14+24],rax
    jmp .Liat_add
.Liat_dynamic:
    mov qword ptr [r14+16],8
    mov qword ptr [r14+24],8
.Liat_add:
    inc qword ptr [rip+array_type_count]
.Liat_done:
    lea eax,[r15+TARRAY]
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Liat_depth: ERR "aggregate type depth exceeds 64"
.Liat_size: ERR "logical aggregate size exceeds signed 64-bit address range"

parse_array_type:
    push r12
    push r13
    mov r12d,eax
    cmp r12d,TVOID
    je .Lat_bad
.Lat_suffix:
    EXPECT 91
    cmp dword ptr [rip+tok],93
    je .Lat_dynamic
    cmp dword ptr [rip+tok],INTLIT
    jne .Lat_bad
    cmp dword ptr [rip+tok_numtype],0
    jne .Lat_bad
    mov r13,[rip+tok_val]
    test r13,r13
    jle .Lat_bad
    cmp qword ptr [rip+tok_high],0
    jne .Lat_bad
    call next_token
    EXPECT 93
    jmp .Lat_return
.Lat_dynamic:
    call next_token
    xor r13d,r13d
.Lat_return:
    mov eax,r12d
    mov rdi,r13
    call intern_array_type
    mov r12d,eax
    cmp dword ptr [rip+tok],91
    je .Lat_suffix
    pop r13
    pop r12
    ret
.Lat_bad:
    ERR "array type requires a non-void value type and positive unsuffixed length within signed 64-bit range"

# Literal: EDI=expected array type or zero. With known element context,
# each element undergoes ordinary scalar/aggregate assignment compatibility;
# without context all elements must have one identical concrete type.
parse_array_literal:
    push r12
    push r13
    push r14
    xor r12d,r12d
    xor r13d,r13d
    xor r14d,r14d
    cmp edi,TARRAY
    jb .Lal_start
    mov eax,edi
    call array_type_info
    mov r14d,eax
    mov r12d,eax
.Lal_start:
    EXPECT 91
    cmp dword ptr [rip+tok],93
    je .Lal_empty
.Lal_element:
    cmp r13d,MAX_FRAME/16
    jae .Lal_count
    mov edi,r14d
    call parse_expected_expr
    cmp eax,TVOID
    je .Lal_type
    test r14d,r14d
    jz .Lal_infer
    mov edi,r14d
    call compatible
    jmp .Lal_push
.Lal_infer:
    cmp eax,TEMPTYARRAY
    je .Lal_type
    test r13d,r13d
    jnz .Lal_compare
    mov r12d,eax
.Lal_compare:
    cmp eax,r12d
    jne .Lal_type
.Lal_push:
    E "    push rdx\n    push rax\n"
    inc r13d
    cmp dword ptr [rip+tok],44
    jne .Lal_finish
    call next_token
    jmp .Lal_element
.Lal_finish:
    EXPECT 93
    E "    mov rax,rsp\n    mov ecx,"
    mov edi,r13d
    call emit_num
    E "\n    mov edx,"
    mov eax,r12d
    call storage_type
    mov edi,eax
    call emit_num
    E "\n    call bjs_array_literal\n    add rsp,"
    mov edi,r13d
    shl edi,4
    call emit_num
    E "\n"
    mov eax,r12d
    mov rdi,r13
    call intern_array_type
    pop r14
    pop r13
    pop r12
    ret
.Lal_empty:
    call next_token
    mov eax,TEMPTYARRAY
    pop r14
    pop r13
    pop r12
    ret
.Lal_count:
    ERR "array literal exceeds target stack operand range"
.Lal_type:
    ERR "array literal elements must have one identical concrete type"


# rdi=named local symbol; esi=0 expression/read or 1 statement/update.
# Collect aggregate path exactly once. Reads retain the root snapshot before
# index expressions. Mutations load the current root after index and RHS
# evaluation; all update snapshots are released by path_update.
parse_aggregate_path:
    push rbx
    push r12
    push r13
    push r14
    push r15
    # Per-path optimizer state (offsets into the movable emitted body).
    # Readonly flag remains at [rsp] for check_path_mutable.
    sub rsp,40
    xor eax,eax
    mov [rsp],rax
    mov [rsp+8],rax
    mov [rsp+16],rax
    mov [rsp+24],rax
    mov [rsp+32],rax
    mov r12,rdi
    mov r13d,esi
    mov r14d,[r12+16]
    xor r15d,r15d
    xor ebx,ebx   # mode: 0 set/read, 1 push, 2 pop, 3 length
    cmp r14d,TSTRUCT
    jb .Lpath_compile_bad_root
    # Only a one-dimensional named array of unmanaged cells can use the
    # specialized path. All other paths retain their original semantics.
    cmp dword ptr [rip+opt_level],1
    jne .Lpath_snapshot_start
    cmp r14d,TARRAY
    jb .Lpath_snapshot_start
    cmp dword ptr [rip+tok],91
    jne .Lpath_snapshot_start
    mov eax,r14d
    call array_type_info
    call storage_type
    # Valid primitive storage tags 1..16 except string/void.
    cmp eax,1
    jb .Lpath_snapshot_start
    cmp eax,TU128
    ja .Lpath_snapshot_start
    cmp eax,TSTRING
    je .Lpath_snapshot_start
    cmp eax,TVOID
    je .Lpath_snapshot_start
    mov [rsp+8],rax
    mov rax,[rip+out_ptr]
    sub rax,[rip+output]
    mov [rsp+16],rax
.Lpath_snapshot_start:
    # Snapshot all named paths (including statements that invoke methods).
    # Updates release the snapshot before transferring the current root.
    mov rdi,[r12+24]
    call load_slot
    cmp r14d,TARRAY
    jae .Lpath_compile_array_snapshot
    E "    call bjs_record_retain\n"
    jmp .Lpath_compile_snapshot
.Lpath_compile_array_snapshot:
    E "    call bjs_array_retain\n"
.Lpath_compile_snapshot:
    E "    push rax\n"
    mov rax,[rip+out_ptr]
    sub rax,[rip+output]
    mov [rsp+24],rax
.Lpath_compile_loop:
    cmp r14d,TARRAY
    jae .Lpath_compile_array
    cmp r14d,TSTRUCT
    jb .Lpath_compile_finish
    cmp dword ptr [rip+tok],46
    jne .Lpath_compile_finish
    # Following a reference into an object doesn't rebind that reference.
    cmp r14d,TCLASS
    jb .Lpath_readonly_keep
    mov qword ptr [rsp],0
.Lpath_readonly_keep:
    # parse_member_name expects declaration in r12.
    push r12
    mov eax,r14d
    call decl_of
    mov r12,rax
    EXPECT 46
    call parse_record_member
    pop r12
    test rax,rax
    jz .Lpath_compile_method
    test dword ptr [rax+32],MOD_READONLY
    jz .Lpath_field_writable
    # Only the declaring constructor may assign its own readonly field,
    # directly through this and using plain '=' (no aliases or resize).
    test r15d,r15d
    jnz .Lpath_field_readonly
    cmp qword ptr [r12+24],16
    jne .Lpath_field_readonly
    cmp dword ptr [rip+tok],61
    jne .Lpath_field_readonly
    mov rdx,[rip+current_function]
    cmp qword ptr [rdx+80],0
    je .Lpath_field_readonly
    mov rdx,[rax+48]
    cmp rdx,[rip+current_class]
    je .Lpath_field_writable
.Lpath_field_readonly:
    mov qword ptr [rsp],1
.Lpath_field_writable:
    mov r14d,[rax+16]
    push rcx
    E "    mov eax,"
    pop rdi
    call emit_num
    E "\n    push rax\n"
    inc r15d
    jmp .Lpath_compile_loop
.Lpath_compile_array:
    cmp dword ptr [rip+tok],91
    je .Lpath_compile_index
    cmp dword ptr [rip+tok],46
    jne .Lpath_compile_finish
    call next_token
    cmp dword ptr [rip+tok],K_LENGTH
    je .Lpath_compile_length
    cmp dword ptr [rip+tok],ID
    jne .Lpath_compile_member_error
    mov rcx,[rip+tok_ptr]
    cmp qword ptr [rip+tok_len],4
    jne .Lpath_compile_pop_check
    cmp dword ptr [rcx],0x68737570  # push
    jne .Lpath_compile_member_error
    mov ebx,1
    jmp .Lpath_compile_resize
.Lpath_compile_pop_check:
    cmp qword ptr [rip+tok_len],3
    jne .Lpath_compile_member_error
    cmp word ptr [rcx],0x6f70
    jne .Lpath_compile_member_error
    cmp byte ptr [rcx+2],112
    jne .Lpath_compile_member_error
    mov ebx,2
    jmp .Lpath_compile_resize
.Lpath_compile_index:
    EXPECT 91
    mov edi,1
    call parse_expr
    mov edi,TI64
    call compatible
    EXPECT 93
    E "    push rax\n"
    inc r15d
    mov eax,r14d
    call array_type_info
    mov r14d,eax
    jmp .Lpath_compile_loop
.Lpath_compile_length:
    test r13d,r13d
    jnz .Lpath_compile_member_error
    call next_token
    mov ebx,3
    jmp .Lpath_compile_read
.Lpath_compile_method:
    push rdx
    call emit_path_read
    pop rdi
    call parse_method_call
    mov r14d,eax
    test r13d,r13d
    jz .Lpath_compile_done
    call parse_postfix
    mov r14d,eax
    call emit_drop_value
    jmp .Lpath_compile_done
.Lpath_compile_finish:
    test r13d,r13d
    jz .Lpath_compile_read
    test r15d,r15d
    jz .Lpath_compile_member_error
    call check_path_mutable
    mov eax,[rip+tok]
    cmp eax,61
    je .Lpath_plain_assign
    cmp eax,OP_INC
    je .Lpath_increment
    cmp eax,OP_DEC
    je .Lpath_increment
    cmp eax,OP_ASSIGN_OFFSET
    jb .Lpath_assignment_error
    sub eax,OP_ASSIGN_OFFSET
    push qword ptr [rip+tok_ptr]
    push rax
    call emit_path_peek
    mov eax,r14d
    call emit_push_lhs
    call next_token
    mov edi,1
    call parse_expr
    mov edx,eax
    mov esi,r14d
    pop rdi
    pop rcx
    call binary_emit
    mov dword ptr [rip+literal_valid],0
    jmp .Lpath_compat
.Lpath_increment:
    push rax
    mov eax,r14d
    call int_info
    test eax,eax
    jz .Lpath_update_type
    call emit_path_peek
    pop rax
    cmp eax,OP_DEC
    je .Lpath_dec
    cmp r14d,TI128
    je .Lpath_inc_wide
    cmp r14d,TU128
    je .Lpath_inc_wide
    E "    inc rax\n"
    jmp .Lpath_inc_store
.Lpath_inc_wide:
    E "    add rax,1\n    adc rdx,0\n"
    jmp .Lpath_inc_store
.Lpath_dec:
    cmp r14d,TI128
    je .Lpath_dec_wide
    cmp r14d,TU128
    je .Lpath_dec_wide
    E "    dec rax\n"
    jmp .Lpath_inc_store
.Lpath_dec_wide:
    E "    sub rax,1\n    sbb rdx,0\n"
.Lpath_inc_store:
    mov eax,r14d
    call normalize_integer
    call next_token
    jmp .Lpath_compile_update
.Lpath_plain_assign:
    mov qword ptr [rsp+32],1
    EXPECT 61
    mov edi,r14d
    call parse_expected_expr
.Lpath_compat:
    mov edi,r14d
    call compatible
    jmp .Lpath_compile_update
.Lpath_assignment_error: ERR "expected assignment or method call"
.Lpath_update_type: ERR "increment/decrement requires integer field or element"
.Lpath_compile_resize:
    call check_path_mutable
    mov eax,r14d
    call array_type_info
    test rdx,rdx
    jnz .Lpath_compile_fixed
    mov r14d,eax
    call next_token
    EXPECT 40
    cmp ebx,1
    jne .Lpath_compile_pop
    mov edi,r14d
    call parse_expected_expr
    mov edi,r14d
    call compatible
    EXPECT 41
    jmp .Lpath_compile_update
.Lpath_compile_pop:
    EXPECT 41
    E "    xor eax,eax\n    xor edx,edx\n"
.Lpath_compile_update:
    # For plain scalar writes the root can be borrowed if neither the
    # index nor RHS contains any potentially mutating call. If the proof
    # fails the emitted snapshot and general path are left untouched.
    cmp qword ptr [rsp+32],1
    jne .Lpath_update_general
    cmp r15d,1
    jne .Lpath_update_general
    cmp qword ptr [rsp+8],0
    je .Lpath_update_general
    mov rdi,[rsp+16]
    mov rsi,[rsp+24]
    call try_remove_array_snapshot
    test eax,eax
    jz .Lpath_update_general
    mov edi,[rsp+8]
    call emit_flat_array_store
    jmp .Lpath_compile_done
.Lpath_update_general:
    E "    push rdx\n    push rax\n"
    mov rdi,[r12+24]
    call load_slot
    E "    mov ecx,"
    mov edi,r15d
    call emit_num
    E "\n    mov edx,"
    mov eax,[r12+16]
    call storage_type
    mov edi,ebx
    shl edi,8
    or edi,eax
    or edi,0x10000
    # Propagate aggregate RHS tag to the runtime cycle guard (pop has no RHS).
    cmp ebx,2
    je .Lpath_flags_ready
    push rdi
    mov eax,r14d
    call storage_type
    pop rdi
    shl eax,24
    or edi,eax
.Lpath_flags_ready:
    call emit_num
    E "\n    call bjs_path_update\n    add rsp,"
    lea edi,[r15*8+24]
    call emit_num
    E "\n"
    test ebx,ebx
    jz .Lpath_compile_store
    E "    push rdx\n    push rcx\n    xor edx,edx\n"
    mov rdi,[r12+24]
    call store_slot
    E "    pop rax\n    pop rdx\n"
    cmp ebx,1
    jne .Lpath_compile_pop_result
    mov r14d,TI64
.Lpath_compile_pop_result:
    test r13d,r13d
    jz .Lpath_compile_done
    mov eax,r14d
    call emit_drop_value
    jmp .Lpath_compile_done
.Lpath_compile_store:
    mov rdi,[r12+24]
    call store_slot
    jmp .Lpath_compile_done
.Lpath_compile_read:
    test ebx,ebx
    jnz .Lpath_read_general
    cmp r15d,1
    jne .Lpath_read_general
    cmp qword ptr [rsp+8],0
    je .Lpath_read_general
    mov rdi,[rsp+16]
    mov rsi,[rsp+24]
    call try_remove_array_snapshot
    test eax,eax
    jz .Lpath_read_general
    mov rdi,[r12+24]
    call load_slot
    E "    pop rcx\n    cmp rcx,[rax+8]\n    jae bjs_array_bounds_error\n"
    mov edi,[rsp+8]
    call emit_flat_array_load
    jmp .Lpath_compile_done
.Lpath_read_general:
    call emit_path_read
    cmp ebx,3
    jne .Lpath_compile_done
    E "    call bjs_array_length\n"
    mov r14d,TI64
.Lpath_compile_done:
    mov eax,r14d
    mov dword ptr [rip+literal_valid],0
    add rsp,40
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

# Read path from stacked root snapshot and indices, yielding owned value.
emit_path_peek:
    mov edi,0x10000   # runtime retains snapshot before traversing
    jmp emit_path_get
emit_path_read:
    xor edi,edi
emit_path_get:
    push rdi
    E "    mov ecx,"
    mov edi,r15d
    call emit_num
    E "\n    mov edx,"
    mov eax,[r12+16]
    call storage_type
    pop rdi
    push rdi
    or edi,eax
    call emit_num
    E "\n    call bjs_path_get\n"
    pop rdi
    test edi,edi
    jnz .Lpath_peek_done
    E "    add rsp,"
    lea edi,[r15*8+8]
    call emit_num
    E "\n"
.Lpath_peek_done:
    ret

check_path_mutable:
    cmp qword ptr [rsp+8],0
    jne .Lpath_readonly_error
    cmp dword ptr [r12+20],0
    je .Lpath_mutable
    mov eax,[r12+16]
    cmp eax,TCLASS
    jb .Lpath_compile_const
    cmp eax,TARRAY
    jae .Lpath_compile_const
.Lpath_mutable:
    ret
.Lpath_readonly_error:
    ERR "cannot mutate readonly field"
.Lpath_compile_bad_root:
    ERR "indexed assignment requires a mutable array or struct binding"
.Lpath_compile_const:
    ERR "cannot mutate const binding (array or struct)"
.Lpath_compile_fixed:
    ERR "push/pop require a dynamic T[] array; fixed T[N] cannot resize"
.Lpath_compile_member_error:
    ERR "unsupported member access (array length, or push/pop on mutable named T[])"

# RDI/RSI are byte offsets delimiting the staged root snapshot.
# Conservative effect check on the generated fragment, not on source text:
# all calls except static_load are potentially effectful. User code is only
# entered through calls; assignment expressions cannot rebind array slots.
# Unknown calls, resize, managed paths, and allocation retain the old path.
# Plain integer scalar updates may write scalar slots but cannot alias an
# array slot (typed bindings, no pointers or reference parameters).
# If proven safe, remove just the snapshot prefix, moving the fragment
# forward to its final position. Labels are symbolic and offset independent.
try_remove_array_snapshot:
    mov r8,[rip+output]
    lea r9,[r8+rsi]
    mov r10,[rip+out_ptr]
    mov rax,r9
.Lfa_scan:
    cmp rax,r10
    jae .Lfa_remove
    cmp byte ptr [rax],IR_ANCHOR
    je .Lfa_typed
    cmp byte ptr [rax],'c'
    jne .Lfa_next
    # Need 5 bytes available before matching "call ".
    lea rdx,[rax+5]
    cmp rdx,r10
    ja .Lfa_remove
    cmp dword ptr [rax],0x6c6c6163
    jne .Lfa_next
    cmp byte ptr [rax+4],32
    jne .Lfa_next
    # Exact safe helper, including newline. No user/indirect call is allowed.
    lea rdx,[rax+21]
    cmp rdx,r10
    ja .Lfa_effectful
    movabs rdx,0x736a62206c6c6163 # "call bjs"
    cmp [rax],rdx
    jne .Lfa_effectful
    # Match the entire helper name using smaller exact fields.
    cmp dword ptr [rax+8],0x6174735f # "_sta"
    jne .Lfa_effectful
    cmp dword ptr [rax+12],0x5f636974 # "tic_"
    jne .Lfa_effectful
    cmp dword ptr [rax+16],0x64616f6c # "load"
    jne .Lfa_effectful
    cmp byte ptr [rax+20],10
    jne .Lfa_effectful
    add rax,21
    jmp .Lfa_scan
# Typed scalar anchors describe runtime effects explicitly. Skip their
# binary ID bytes, which are not assembly text. Keep the prior conservative
# behavior for anything containing a runtime call (even pure wide helpers).
.Lfa_typed:
    lea rdx,[rax+IR_ANCHOR_SIZE]
    cmp rdx,r10
    ja .Lfa_effectful
    mov rcx,[rax+1]
    cmp rcx,[rip+ir_count]
    jae .Lfa_effectful
    shl rcx,IR_SHIFT
    mov r11,[rip+ir_records]
    test dword ptr [r11+rcx+IR_FLAGS],IRF_CALL
    jnz .Lfa_effectful
    add rax,IR_ANCHOR_SIZE
    jmp .Lfa_scan
.Lfa_next:
    inc rax
    jmp .Lfa_scan
.Lfa_remove:
    add rdi,r8
    mov rsi,r9
    mov rcx,r10
    sub rcx,rsi
    cld
    rep movsb
    mov [rip+out_ptr],rdi
    mov byte ptr [rdi],0
    mov eax,1
    ret
.Lfa_effectful:
    xor eax,eax
    ret

# EDI canonical primitive tag. RAX root, RCX checked index. RDX is zero
# for <=64 bits and high result for 128 bits, as in array_read_cell.
emit_flat_array_load:
    cmp edi,TI8
    je .Lfa_load_i8
    cmp edi,TI16
    je .Lfa_load_i16
    cmp edi,TI32
    je .Lfa_load_i32
    cmp edi,TBOOL
    je .Lfa_load_u8
    cmp edi,TU8
    je .Lfa_load_u8
    cmp edi,TU16
    je .Lfa_load_u16
    cmp edi,TF32
    je .Lfa_load_u32
    cmp edi,TU32
    je .Lfa_load_u32
    cmp edi,TCHAR
    je .Lfa_load_u32
    cmp edi,TI128
    jae .Lfa_load_128
    E "    mov rax,[rax+rcx*8+48]\n"
    jmp .Lfa_load_narrow_done
.Lfa_load_i8:
    E "    movsx rax,byte ptr [rax+rcx+48]\n"
    jmp .Lfa_load_narrow_done
.Lfa_load_u8:
    E "    movzx eax,byte ptr [rax+rcx+48]\n"
    jmp .Lfa_load_narrow_done
.Lfa_load_i16:
    E "    movsx rax,word ptr [rax+rcx*2+48]\n"
    jmp .Lfa_load_narrow_done
.Lfa_load_u16:
    E "    movzx eax,word ptr [rax+rcx*2+48]\n"
    jmp .Lfa_load_narrow_done
.Lfa_load_i32:
    E "    movsxd rax,dword ptr [rax+rcx*4+48]\n"
    jmp .Lfa_load_narrow_done
.Lfa_load_u32:
    E "    mov eax,[rax+rcx*4+48]\n"
.Lfa_load_narrow_done:
    E "    xor edx,edx\n"
    ret
.Lfa_load_128:
    E "    shl rcx,4\n    mov rdx,[rax+rcx+56]\n    mov rax,[rax+rcx+48]\n"
    ret

# EDI canonical primitive tag; compiler R12 binding. Generated stack has
# checked-type index, RHS in RDX:RAX. Load current root after RHS. Direct
# stores are valid only when RC=1; shared/invalid RC uses runtime COW.
# The unsigned bounds comparison also rejects all negative indices.
emit_flat_array_store:
    push r13
    push r14
    push r15
    mov r13d,edi
    call new_label
    mov r14,rax
    call new_label
    mov r15,rax
    E "    push rdx\n    push rax\n"
    mov rdi,[r12+24]
    call load_slot
    E "    mov rcx,[rsp+16]\n    cmp rcx,[rax+8]\n    jae bjs_array_bounds_error\n    cmp qword ptr [rax],1\n    jne "
    mov rdi,r14
    call emit_label_ref
    E "\n    mov rdx,[rsp]\n"
    cmp r13d,TI8
    je .Lfa_store_8
    cmp r13d,TU8
    je .Lfa_store_8
    cmp r13d,TBOOL
    je .Lfa_store_8
    cmp r13d,TI16
    je .Lfa_store_16
    cmp r13d,TU16
    je .Lfa_store_16
    cmp r13d,TI32
    je .Lfa_store_32
    cmp r13d,TU32
    je .Lfa_store_32
    cmp r13d,TF32
    je .Lfa_store_32
    cmp r13d,TCHAR
    je .Lfa_store_32
    cmp r13d,TI128
    jae .Lfa_store_128
    E "    mov [rax+rcx*8+48],rdx\n"
    jmp .Lfa_store_done
.Lfa_store_8:
    E "    mov [rax+rcx+48],dl\n"
    jmp .Lfa_store_done
.Lfa_store_16:
    E "    mov [rax+rcx*2+48],dx\n"
    jmp .Lfa_store_done
.Lfa_store_32:
    E "    mov [rax+rcx*4+48],edx\n"
    jmp .Lfa_store_done
.Lfa_store_128:
    E "    shl rcx,4\n    mov [rax+rcx+48],rdx\n    mov rdx,[rsp+8]\n    mov [rax+rcx+56],rdx\n"
.Lfa_store_done:
    E "    add rsp,24\n    jmp "
    mov rdi,r15
    call emit_label_ref
    E "\n"
    mov rdi,r14
    call emit_label_def
    E "    call bjs_array_set\n    add rsp,24\n"
    mov rdi,[r12+24]
    call store_slot
    mov rdi,r15
    call emit_label_def
    pop r15
    pop r14
    pop r13
    ret
