# Value structs and reference classes: rc + immutable descriptor, then payload.
# Descriptor: u64 size, u64 count, u64 alignment/identity flags; each field:
# u64 offset, u64 packed tag and width (bits 0..7, 8..15). Structs contain
# primitive/enum/aggregate fields; managed handles own references. No arbitrary pointers.
# Private ABI preserves rbp/rbx/r12-r15.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_record_retain
.endif
bjs_record_retain:
    cmp qword ptr [rax],0
    jle bjs_record_error
    add qword ptr [rax],1
    jo bjs_record_error
    ret

# rax=descriptor; return new owned record with zeroed payload from OS.
.ifdef RUNTIME_LINK_PARTS
    RT_PART record_alloc
.endif
record_alloc:
    push r12
    mov r12,rax
    mov rdi,[rax]
    add rdi,16
    jo bjs_record_error
    call os_alloc
    test rax,rax
    jz bjs_record_error
    mov qword ptr [rax],1
    mov [rax+8],r12
    inc qword ptr [rip+live_records]
    pop r12
    ret

# rax=descriptor, rcx=address of reversed 16-byte stack value cells.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_record_new
.endif
bjs_record_new:
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r13,rcx
    call record_alloc
    mov r14,rax
    mov r15,[r12+8]
    test r15,r15
    jz .Lrec_new_done
    mov rax,r15
    dec rax
    shl rax,4
    add r13,rax
    add r12,24
.Lrec_new_field:
    mov rdi,[r12]
    lea rdi,[r14+rdi+16]
    movzx ecx,byte ptr [r12+9]
    mov rax,[r13]
    mov rdx,[r13+8]
    call array_write_cell
    sub r13,16
    add r12,16
    dec r15
    jnz .Lrec_new_field
.Lrec_new_done:
    mov rax,r14
    xor edx,edx
    pop r15
    pop r14
    pop r13
    pop r12
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_record_release
.endif
bjs_record_release:
    cmp qword ptr [rax],0
    jle bjs_record_error
    dec qword ptr [rax]
    jnz .Lrec_release_return
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13,[rax+8]
    mov r14,[r13+8]
    add r13,24
    test r14,r14
    jz .Lrec_free
.Lrec_drop_field:
    movzx esi,byte ptr [r13+8]
    call storage_owned
    jz .Lrec_drop_next
    mov rax,[r13]
    mov rax,[r12+rax+16]
    call managed_release
.Lrec_drop_next:
    add r13,16
    dec r14
    jnz .Lrec_drop_field
.Lrec_free:
    mov rdi,r12
    mov rax,[r12+8]
    mov rsi,[rax]
    add rsi,16
    call os_free
    test rax,rax
    jnz bjs_record_error
    cmp qword ptr [rip+live_records],0
    je bjs_record_error
    dec qword ptr [rip+live_records]
    pop r14
    pop r13
    pop r12
.Lrec_release_return:
    ret

# rax=record, ecx=field index -> descriptor entry rdx and cell address rdi.
.ifdef RUNTIME_LINK_PARTS
    RT_PART record_cell
.endif
record_cell:
    mov rdx,[rax+8]
    mov edi,ecx
    cmp rdi,[rdx+8]
    jae bjs_record_error
    shl rdi,4
    lea rdx,[rdx+rdi+24]
    mov rdi,[rdx]
    lea rdi,[rax+rdi+16]
    ret

# Consumes owned handle. Retain managed field before dropping owner.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_record_get
.endif
bjs_record_get:
    push r12
    push r13
    push r14
    mov r12,rax
    call record_cell
    movzx esi,byte ptr [rdx+8]
    movzx ecx,byte ptr [rdx+9]
    mov r13d,esi
    call array_read_cell
    mov esi,r13d
    call managed_retain
.Lrec_get_saved:
    mov r13,rax
    mov r14,rdx
    mov rax,r12
    call bjs_record_release
    mov rax,r13
    mov rdx,r14
    pop r14
    pop r13
    pop r12
    ret

# Clone value structs only if shared; classes preserve identity. Copy payload then retain each managed field, then drop
# incoming reference. This operation transfers the slot's ownership.
.ifdef RUNTIME_LINK_PARTS
    RT_PART record_unique
.endif
record_unique:
    cmp qword ptr [rax],1
    je .Lrec_unique_return
    cmp qword ptr [rax],1
    jl bjs_record_error
    mov rcx,[rax+8]
    test byte ptr [rcx+16],128
    jnz .Lrec_unique_return  # classes preserve identity on field writes
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r13,[rax+8]
    mov rax,r13
    call record_alloc
    mov r14,rax
    lea rsi,[r12+16]
    lea rdi,[r14+16]
    mov rcx,[r13]
    cld
    rep movsb
    mov r15,[r13+8]
    add r13,24
    test r15,r15
    jz .Lrec_clone_done
.Lrec_clone_field:
    movzx esi,byte ptr [r13+8]
    call storage_owned
    jz .Lrec_clone_next
    mov rax,[r13]
    mov rax,[r14+rax+16]
    call managed_retain
.Lrec_clone_next:
    add r13,16
    dec r15
    jnz .Lrec_clone_field
.Lrec_clone_done:
    mov rax,r12
    call bjs_record_release
    mov rax,r14
    pop r15
    pop r14
    pop r13
    pop r12
.Lrec_unique_return:
    ret

# rax=owned slot handle, ecx=field index, stack args low/high. RHS
# already evaluated; replace old owned string after detaching if shared.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_record_set
.endif
bjs_record_set:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    push r15
    mov r13d,ecx
    call record_unique
    mov r12,rax
    mov ecx,r13d
    call record_cell
    mov r14,rdi
    movzx r15d,byte ptr [rdx+9]
    movzx esi,byte ptr [rdx+8]
    call storage_owned
    jz .Lrec_set_write
    mov rax,[r14]
    call managed_release
.Lrec_set_write:
    mov rdi,r14
    mov ecx,r15d
    mov rax,[rbp+16]
    mov rdx,[rbp+24]
    call array_write_cell
    mov rax,r12
    xor edx,edx
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_record_error
.endif
bjs_record_error:
    lea rdi,[rip+.Lrec_error]
    mov esi,.Lrec_error_end-.Lrec_error
    call write_err
    mov edi,81
    jmp terminate
.Lrec_error: .ascii "BitJS runtime error: struct allocation or ownership invariant violated\n"
.Lrec_error_end:

# rax/rcx = owned class references, compare identity, release both.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_record_eq
.endif
bjs_record_eq:
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13,rcx
    xor r14d,r14d
    cmp rax,rcx
    sete r14b
    call bjs_record_release
    mov rax,r13
    call bjs_record_release
    mov eax,r14d
    pop r14
    pop r13
    pop r12
    ret

# rcx = virtual slot (zero based), rdx = total staged argument cells.
# Tail jump preserves the original language return address and arguments.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_virtual_call
.endif
bjs_virtual_call:
    mov rax,rdx
    dec rax
    shl rax,4
    mov rax,[rsp+rax+8]
    mov rax,[rax+8]
    mov rdx,[rax+8]
    shl rdx,4
    lea rdx,[rax+rdx+24]
    cmp rcx,[rdx]
    jae bjs_record_error
    mov rdx,[rdx+rcx*8+8]
    test rdx,rdx
    jz bjs_record_error
    add rax,rdx
    jmp rax

# Reject new strong reference cycles before mutation. rax=RHS aggregate,
# esi=tag, rdi=destination class ancestor. Single-threaded runtime: mark
# visited records/arrays temporarily using the unused RC sign bit, then
# clear marks in a second graph traversal. Each reachable node is visited
# at most once per pass even in a heavily shared DAG. No allocator, retain,
# release, or user code runs while marks are active.
.ifdef RUNTIME_LINK_PARTS
    RT_PART ownership_check_cycle
.endif
ownership_check_cycle:
    push rax
    push rsi
    push rdi
    xor edx,edx
    call ownership_walk
    pop rdi
    pop rsi
    pop rax
    mov edx,1
    jmp ownership_walk

.ifdef RUNTIME_LINK_PARTS
    RT_PART ownership_walk
.endif
ownership_walk:
    cmp esi,OWN_RECORD
    je .Lwalk_aggregate
    cmp esi,OWN_ARRAY
    jne .Lwalk_done
.Lwalk_aggregate:
    test edx,edx
    jnz .Lwalk_clear
    cmp rax,rdi
    je .Lcycle_error
    bts qword ptr [rax],63
    jc .Lwalk_done
    jmp .Lwalk_enter
.Lwalk_clear:
    btr qword ptr [rax],63
    jnc .Lwalk_done
.Lwalk_enter:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r15,rdi
    mov ebx,edx
    cmp esi,OWN_ARRAY
    je .Lwalk_array
    mov r14,[r12+8]
    mov r13,[r14+8]
    add r14,24
.Lwalk_record_loop:
    test r13,r13
    jz .Lwalk_leave
    movzx esi,byte ptr [r14+8]
    cmp esi,OWN_RECORD
    je .Lwalk_record_child
    cmp esi,OWN_ARRAY
    jne .Lwalk_record_next
.Lwalk_record_child:
    mov rax,[r14]
    mov rax,[r12+rax+16]
    mov rdi,r15
    mov edx,ebx
    call ownership_walk
.Lwalk_record_next:
    add r14,16
    dec r13
    jmp .Lwalk_record_loop
.Lwalk_array:
    mov esi,[r12+16]
    cmp esi,OWN_RECORD
    je .Lwalk_array_enter
    cmp esi,OWN_ARRAY
    jne .Lwalk_leave
.Lwalk_array_enter:
    mov r13,[r12+8]
    lea r14,[r12+48]
.Lwalk_array_loop:
    test r13,r13
    jz .Lwalk_leave
    mov rax,[r14]
    mov esi,[r12+16]
    mov rdi,r15
    mov edx,ebx
    call ownership_walk
    add r14,8
    dec r13
    jmp .Lwalk_array_loop
.Lwalk_leave:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
.Lwalk_done:
    ret
.Lcycle_error:
    lea rdi,[rip+.Lcycle_msg]
    mov esi,.Lcycle_msg_end-.Lcycle_msg
    call write_err
    mov edi,81
    jmp terminate
.Lcycle_msg: .ascii "BitJS runtime error: cyclic class ownership is not supported\n"
.Lcycle_msg_end:

# rax=class descriptor -> rdx=membership table (after fields/VTable)
.ifdef RUNTIME_LINK_PARTS
    RT_PART record_type_table
.endif
record_type_table:
    mov rdx,[rax+8]
    shl rdx,4
    lea rdx,[rax+rdx+24]
    mov r8,[rdx]
    lea rdx,[rdx+r8*8+8]
    ret

# rcx=contract function id, rdx=argument count; tail-dispatch using
# actual object's interface map, preserving staged receiver and args.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_interface_call
.endif
bjs_interface_call:
    mov rax,rdx
    dec rax
    shl rax,4
    mov rax,[rsp+rax+8]
    mov rax,[rax+8]
    call record_type_table
    mov r8,[rdx]
    lea rdx,[rdx+r8*8+8]
    mov r8,[rdx]
    add rdx,8
.Liface_dispatch:
    test r8,r8
    jz bjs_record_error
    cmp rcx,[rdx]
    je .Liface_target
    add rdx,16
    dec r8
    jmp .Liface_dispatch
.Liface_target:
    mov rdx,[rdx+8]
    test rdx,rdx
    jz bjs_record_error
    add rax,rdx
    jmp rax

# rax=owned object, rcx=requested nominal type id. Non-consuming check
# returns edx=bool, preserves rax. Both class and interface IDs are in
# the dynamic descriptor's membership table.
.ifdef RUNTIME_LINK_PARTS
    RT_PART record_type_contains
.endif
record_type_contains:
    push rax
    mov rax,[rax+8]
    call record_type_table
    mov r8,[rdx]
    add rdx,8
.Ltype_contains:
    test r8,r8
    jz .Ltype_absent
    cmp [rdx],rcx
    je .Ltype_present
    add rdx,8
    dec r8
    jmp .Ltype_contains
.Ltype_absent:
    xor edx,edx
    pop rax
    ret
.Ltype_present:
    mov edx,1
    pop rax
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_type_is
.endif
bjs_type_is:
    call record_type_contains
    push rdx
    call bjs_record_release
    pop rax
    xor edx,edx
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_type_cast
.endif
bjs_type_cast:
    call record_type_contains
    test edx,edx
    jz .Ltype_cast_error
    xor edx,edx
    ret
.Ltype_cast_error:
    lea rdi,[rip+.Ltype_cast_msg]
    mov esi,.Ltype_cast_msg_end-.Ltype_cast_msg
    call write_err
    mov edi,82
    jmp terminate
.Ltype_cast_msg: .ascii "BitJS runtime error: invalid checked reference cast\n"
.Ltype_cast_msg_end:
