# Open-addressed name index. Stable records start with name/length.
# Table: base, byte capacity, count. Slot: hash, record, owner, padding.
.equ H_SIZE,32
# rdi=name, rsi=len, r10=owner; preserves all three inputs.
sym_hash:
    movabs rax,0xcbf29ce484222325
    xor rax,r10
    movabs r8,0x100000001b3
    xor ecx,ecx
.Lhash_byte:
    cmp rcx,rsi
    jae .Lhash_done
    movzx edx,byte ptr [rdi+rcx]
    xor rax,rdx
    imul rax,r8
    inc rcx
    jmp .Lhash_byte
.Lhash_done:
    ret

# r11=table, rdi/rsi=name/len, r10=owner. Preserve inputs.
sym_index_lookup:
    cmp qword ptr [r11+8],0
    je .Lhash_missing
    push rbx
    call sym_hash
    mov rbx,rax
    mov r9,[r11+8]
    sub r9,H_SIZE
    shl rax,5
    and rax,r9
.Lhash_probe:
    mov rdx,[r11]
    add rdx,rax
    cmp qword ptr [rdx+8],0
    je .Lhash_empty
    cmp [rdx],rbx
    jne .Lhash_next
    cmp [rdx+16],r10
    jne .Lhash_next
    mov r8,[rdx+8]
    cmp [r8+8],rsi
    jne .Lhash_next
    mov rcx,[r8]
    xor edx,edx
.Lhash_compare:
    cmp rdx,rsi
    je .Lhash_found
    push rax
    mov al,[rcx+rdx]
    cmp al,[rdi+rdx]
    pop rax
    jne .Lhash_next
    inc rdx
    jmp .Lhash_compare
.Lhash_next:
    add rax,H_SIZE
    and rax,r9
    jmp .Lhash_probe
.Lhash_found:
    mov rax,r8
    pop rbx
    ret
.Lhash_empty:
    pop rbx
.Lhash_missing:
    xor eax,eax
    ret

# rdi=table, rsi=record, rdx=owner. Keep load <= 1/2.
sym_index_insert:
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov r12,rdi
    mov r13,rsi
    mov r14,rdx
    mov rax,[r12+16]
    inc rax
    shl rax,6
    cmp rax,[r12+8]
    jbe .Lhash_add
    mov r15,[r12+8]
    mov rbx,[r12]
    lea rdi,[r15*2]
    test rdi,rdi
    js compiler_capacity_error
    jnz .Lhash_allocate
    mov edi,4096
.Lhash_allocate:
    mov [r12+8],rdi
    call compiler_alloc
    mov [r12],rax
    test r15,r15
    jz .Lhash_add
    push rbx
    push r15
    add r15,rbx
.Lhash_rehash:
    cmp rbx,r15
    jae .Lhash_free
    mov rsi,[rbx+8]
    test rsi,rsi
    jz .Lhash_rehash_next
    mov rax,[rbx]
    mov rdx,[rbx+16]
    call .Lhash_put
.Lhash_rehash_next:
    add rbx,H_SIZE
    jmp .Lhash_rehash
.Lhash_free:
    pop rsi
    pop rdi
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Lhash_add:
    mov rdi,[r13]
    mov rsi,[r13+8]
    mov r10,r14
    call sym_hash
    mov rsi,r13
    mov rdx,r14
    call .Lhash_put
    inc qword ptr [r12+16]
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
# r12 table, rax hash, rsi record, rdx owner.
.Lhash_put:
    mov rcx,[r12+8]
    sub rcx,H_SIZE
    mov r8,rax
    shl r8,5
    and r8,rcx
    mov r9,[r12]
.Lhash_put_probe:
    cmp qword ptr [r9+r8+8],0
    je .Lhash_put_slot
    add r8,H_SIZE
    and r8,rcx
    jmp .Lhash_put_probe
.Lhash_put_slot:
    add r9,r8
    mov [r9],rax
    mov [r9+8],rsi
    mov [r9+16],rdx
    ret

# Locals use chains of vector indices (+1), not pointers: vector growth
# cannot invalidate them. Each record saves the prior bucket head.
find_local:
    cmp qword ptr [rip+local_count],0
    je .Lhash_missing
    xor r10d,r10d
    call sym_hash
    mov r11,rax
    mov r9,[rip+local_buckets+8]
    shr r9,3
    dec r9
    and rax,r9
    mov r9,[rip+local_buckets]
    mov r8,[r9+rax*8]
.Llocal_lookup:
    test r8,r8
    jz .Lhash_missing
    lea rdx,[r8-1]
    imul rdx,L_SIZE
    add rdx,[rip+locals]
    cmp [rdx+L_HASH],r11
    jne .Llocal_chain
    cmp [rdx+L_NAME_LEN],rsi
    jne .Llocal_chain
    mov rcx,[rdx+L_NAME]
    xor eax,eax
.Llocal_compare:
    cmp rax,rsi
    je .Llocal_found
    mov r9b,[rcx+rax]
    cmp r9b,[rdi+rax]
    jne .Llocal_chain
    inc rax
    jmp .Llocal_compare
.Llocal_chain:
    mov r8,[rdx+L_LINK]
    jmp .Llocal_lookup
.Llocal_found:
    mov rax,rdx
    ret

# Called after local_count was incremented and record populated.
local_index_add:
    push r12
    push r13
    push r14
    mov r12,[rip+local_count]
    lea r13,[r12-1]
    imul r14,r13,L_SIZE
    add r14,[rip+locals]
    mov rdi,[r14+L_NAME]
    mov rsi,[r14+L_NAME_LEN]
    xor r10d,r10d
    call sym_hash
    mov [r14+L_HASH],rax
    lea rax,[r12*8]
    cmp rax,[rip+local_buckets+8]
    jbe .Llocal_add_one
    # Fresh zero-filled buckets, rehash the active records.
    mov rdi,[rip+local_buckets]
    mov rsi,[rip+local_buckets+8]
    test rsi,rsi
    jz .Llocal_allocate
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Llocal_allocate:
    mov rdi,[rip+local_buckets+8]
    add rdi,rdi
    jnz .Llocal_alloc_size
    mov edi,4096
.Llocal_alloc_size:
    mov [rip+local_buckets+8],rdi
    call compiler_alloc
    mov [rip+local_buckets],rax
    xor r13d,r13d
    mov r14,[rip+locals]
.Llocal_rehash:
    call .Llocal_link
    inc r13
    add r14,L_SIZE
    cmp r13,r12
    jb .Llocal_rehash
    jmp .Llocal_add_done
.Llocal_add_one:
    call .Llocal_link
.Llocal_add_done:
    pop r14
    pop r13
    pop r12
    ret
.Llocal_link:
    mov rax,[rip+local_buckets+8]
    shr rax,3
    dec rax
    and rax,[r14+L_HASH]
    mov rcx,[rip+local_buckets]
    lea rcx,[rcx+rax*8]
    mov rdx,[rcx]
    mov [r14+L_LINK],rdx
    lea rdx,[r13+1]
    mov [rcx],rdx
    ret

# rdi=target active count. Remove in reverse order, restoring shadows.
local_rewind:
    mov rcx,[rip+local_count]
    mov [rip+local_count],rdi
    # O1 uses contiguous live-local slots; cleanup was emitted by caller.
    # Keep frame_peak for the prologue; O0/legacy retain monotonically assigned offsets.
    cmp dword ptr [rip+opt_level],1
    jne .Llocal_rewind_no_reuse
    mov [rip+next_slot],rdi
.Llocal_rewind_no_reuse:
    cmp rcx,rdi
    jbe .Llocal_rewind_done
    mov r8,[rip+local_buckets+8]
    shr r8,3
    dec r8
    mov r9,[rip+local_buckets]
    mov rdx,rcx
    imul rdx,L_SIZE
    add rdx,[rip+locals]
.Llocal_unlink:
    dec rcx
    sub rdx,L_SIZE
    mov rax,[rdx+L_HASH]
    and rax,r8
    mov rsi,[rdx+L_LINK]
    mov [r9+rax*8],rsi
    cmp rcx,rdi
    ja .Llocal_unlink
.Llocal_rewind_done:
    ret
