# Aggregate path operations. The path consists of canonical signed indices
# (field numbers or array indices), staged once from left to right on stack.
# All index expressions evaluate against an already retained root snapshot
# for reading; for writing, the *current* root slot is transferred after RHS.
# Runtime traversal verifies each array bound. Each owning parent is detached
# before descending (only for value containers, not classes). Returned child handle
# is moved back into its parent cell.
#
# Get: ecx=path count, edx=root tag | optional 0x10000 peek flag,
# stack [last index..first index, root]. Peek retains snapshot separately.
# Consumes root snapshot. Result RDX:RAX. Caller removes stack args.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_path_get
.endif
bjs_path_get:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    mov r12d,ecx
    mov r13d,edx
    lea r14,[rbp+16+rcx*8]
    mov rax,[r14]
    test r13d,0x10000
    jz .Lpath_get_start
    # Compound/update peek: original stack snapshot remains owned.
    movzx r13d,r13b
    mov esi,r13d
    call managed_retain
.Lpath_get_start:
    xor edx,edx
.Lpath_get_loop:
    test r12d,r12d
    jz .Lpath_get_done
    sub r14,8
    mov rcx,[r14]
    cmp r13d,OWN_ARRAY
    je .Lpath_get_array
    cmp r13d,OWN_RECORD
    jne bjs_record_error
    # Capture child tag before consuming record.
    push rcx
    call record_cell
    movzx r13d,byte ptr [rdx+8]
    pop rcx
    call bjs_record_get
    jmp .Lpath_get_next
.Lpath_get_array:
    mov r13d,[rax+16]
    call bjs_array_index
.Lpath_get_next:
    dec r12d
    jmp .Lpath_get_loop
.Lpath_get_done:
    pop r14
    pop r13
    pop r12
    leave
    ret

# Update: rax=current owned root, ecx=count, edx=kind | mode<<8
# | snapshot<<16 | RHS-storage-tag<<24. Stack [RHS low, RHS high, last index..., first index,
# optional retained root snapshot]. Mode 0=set,1=push,2=pop.
# Return RAX=new root, RCX:RDX=optional resize result (low:high).
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_path_update
.endif
bjs_path_update:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r13d,ecx
    mov r14d,edx
    lea r15,[rbp+32+rcx*8]
    test r14d,0x10000
    jz .Lpath_update_ready
    mov rax,[r15]
    movzx esi,r14b
    call managed_release
.Lpath_update_ready:
    mov rax,r12
    mov ecx,r13d
    movzx edx,r14b
    lea rdi,[r15-8]
    lea rsi,[rbp+16]
    mov r8d,r14d
    shr r8d,8
    and r8d,0xff00ff   # mode in low byte, RHS tag in bits 16..23
    call path_update_inner
    pop r15
    pop r14
    pop r13
    pop r12
    leave
    ret

# rax=owned container; ecx=count, edx=tag, rdi=current index pointer,
# rsi=RHS pointer, r8d=mode. Preserve saved regs recursively.
.ifdef RUNTIME_LINK_PARTS
    RT_PART path_update_inner
.endif
path_update_inner:
    push rbp
    mov rbp,rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp,24
    mov r12,rax
    mov r13,rdi
    mov r14d,ecx
    mov r15,rsi
    mov [rbp-48],r8d
    mov [rbp-56],edx
    # A COW-only value path cannot form a cycle. Every class encountered
    # on the owning path must not be reachable from an aggregate RHS.
    cmp edx,OWN_RECORD
    jne .Lpath_cycle_checked
    mov rax,[r12+8]
    test byte ptr [rax+16],128
    jz .Lpath_cycle_checked
    mov esi,r8d
    shr esi,16
    cmp esi,OWN_RECORD
    je .Lpath_cycle_check
    cmp esi,OWN_ARRAY
    jne .Lpath_cycle_checked
.Lpath_cycle_check:
    mov rax,[r15]
    mov rdi,r12
    call ownership_check_cycle
.Lpath_cycle_checked:
    mov rax,r12
    mov edx,[rbp-56]
    mov r8d,[rbp-48]
    and r8d,255
    test r14d,r14d
    jnz .Lpath_enter
    # Resize at selected owned array.
    cmp edx,OWN_ARRAY
    jne bjs_record_error
    cmp r8d,1
    je .Lpath_push
    cmp r8d,2
    jne bjs_record_error
    call bjs_array_pop
    jmp .Lpath_return
.Lpath_push:
    push qword ptr [r15+8]
    push qword ptr [r15]
    call bjs_array_push
    add rsp,16
    mov rcx,rdx
    xor edx,edx
    jmp .Lpath_return
.Lpath_enter:
    cmp edx,OWN_RECORD
    je .Lpath_record
    cmp edx,OWN_ARRAY
    jne bjs_record_error
    # Check before detaching, to avoid needless cloning on bad index.
    mov rcx,[r13]
    cmp rcx,[rax+8]
    jae bjs_array_bounds_error
    call array_unique
    mov r12,rax
    mov rcx,[r13]
    call array_cell
    jmp .Lpath_cell
.Lpath_record:
    call record_unique
    mov r12,rax
    mov rcx,[r13]
    call record_cell
    movzx esi,byte ptr [rdx+8]
    movzx ecx,byte ptr [rdx+9]
.Lpath_cell:
    mov rbx,rdi
    mov [rbp-56],ecx
    mov [rbp-64],esi
    cmp r14d,1
    jne .Lpath_descend
    cmp byte ptr [rbp-48],0
    jne .Lpath_descend
    # Final simple assignment. Release previous owned element then move RHS.
    call storage_owned
    jz .Lpath_write
    mov rax,[rbx]
    call managed_release
.Lpath_write:
    mov rdi,rbx
    mov ecx,[rbp-56]
    mov rax,[r15]
    mov rdx,[r15+8]
    call array_write_cell
    xor ecx,ecx
    xor edx,edx
    mov rax,r12
    jmp .Lpath_return
.Lpath_descend:
    mov edx,[rbp-64]
    cmp edx,OWN_RECORD
    je .Lpath_child
    cmp edx,OWN_ARRAY
    jne bjs_record_error
.Lpath_child:
    mov rax,[rbx]
    lea ecx,[r14-1]
    lea rdi,[r13-8]
    mov rsi,r15
    mov r8d,[rbp-48]
    call path_update_inner
    # Child reference already consumed; replace stale handle without release.
    mov [rbx],rax
    mov rax,r12
.Lpath_return:
    add rsp,24
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret
