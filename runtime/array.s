# Fixed and dynamic value arrays: RC-managed, copy-on-write storage.
# Header (48 B): rc, length, canonical storage tag, element byte width,
# capacity, reserved. Payload at +48, naturally aligned (16 bytes).
# Canonical tags 17 and 18 are owned record and array handles (8 bytes).
# Payload: naturally aligned, packed elements (1/2/4/8/16 bytes each).
# String, record and array cells own one reference. All array expression results own one
# array reference; runtime consumers drop exactly one unless transferred.
# Private ABI: preserve rbp/rbx/r12-r15; otherwise caller-saved.
.equ ARR_STRING,6
.equ OWN_RECORD,17
.equ OWN_ARRAY,18
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_retain
.endif
bjs_array_retain:
    cmp qword ptr [rax],0
    jle bjs_array_ownership_error
    add qword ptr [rax],1
    jo bjs_array_ownership_error
    ret

# rdi=count, esi=canonical storage tag; exact initial capacity.
.ifdef RUNTIME_LINK_PARTS
    RT_PART array_new
.endif
array_new:
    mov rcx,rdi
# rdi=count, esi=type, rcx=capacity; caller initializes active cells.
array_new_capacity:
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r13d,esi
    mov r15,rcx
    cmp rdi,rcx
    ja bjs_array_alloc_error
    test rcx,rcx
    js bjs_array_alloc_error
    cmp esi,OWN_ARRAY
    ja bjs_array_alloc_error
    lea rax,[rip+.Larr_widths]
    movzx r14d,byte ptr [rax+rsi]
    test r14d,r14d
    jz bjs_array_alloc_error
    mov rdi,r15
    imul rdi,r14
    jo bjs_array_alloc_error
    add rdi,48
    jo bjs_array_alloc_error
    call os_alloc
    test rax,rax
    jz bjs_array_alloc_error
    mov qword ptr [rax],1
    mov [rax+8],r12
    mov [rax+16],r13
    mov [rax+24],r14
    mov [rax+32],r15
    mov qword ptr [rax+40],0
    inc qword ptr [rip+live_arrays]
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Larr_widths: .byte 0,4,8,1,4,8,8,0,1,2,1,2,4,8,4,16,16,8,8

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_release
.endif
bjs_array_release:
    cmp qword ptr [rax],0
    jle bjs_array_ownership_error
    dec qword ptr [rax]
    jnz .Lar_release_done
    push r12
    push r13
    push r14
    mov r12,rax
    mov esi,[rax+16]
    call storage_owned
    jz .Lar_free
    mov r13,[rax+8]
    test r13,r13
    jz .Lar_free
    lea r14,[rax+48]
.Lar_drop_string:
    mov rax,[r14]
    mov esi,[r12+16]
    call managed_release
    add r14,8
    dec r13
    jnz .Lar_drop_string
.Lar_free:
    mov rdi,r12
    mov rsi,[r12+32]
    imul rsi,[r12+24]
    add rsi,48
    call os_free
    test rax,rax
    jnz bjs_array_ownership_error
    cmp qword ptr [rip+live_arrays],0
    je bjs_array_ownership_error
    dec qword ptr [rip+live_arrays]
    pop r14
    pop r13
    pop r12
.Lar_release_done:
    ret

# Write a canonical value to packed storage.
# rdi=cell, rcx=width, rax=low, rdx=high.
.ifdef RUNTIME_LINK_PARTS
    RT_PART array_write_cell
.endif
array_write_cell:
    cmp ecx,8
    ja .Lar_write_16
    je .Lar_write_8
    cmp ecx,4
    je .Lar_write_4
    cmp ecx,2
    je .Lar_write_2
    mov [rdi],al
    ret
.Lar_write_2: mov [rdi],ax; ret
.Lar_write_4: mov [rdi],eax; ret
.Lar_write_8: mov [rdi],rax; ret
.Lar_write_16:
    mov [rdi],rax
    mov [rdi+8],rdx
    ret

# Read a canonical value. Sign-extend narrow signed types; all other
# narrow values are zero-extended. rdi=cell, rcx=width, esi=type.
.ifdef RUNTIME_LINK_PARTS
    RT_PART array_read_cell
.endif
array_read_cell:
    xor edx,edx
    cmp ecx,8
    ja .Lar_read_16
    je .Lar_read_8
    cmp ecx,4
    je .Lar_read_4
    cmp ecx,2
    je .Lar_read_2
    cmp esi,8                   # i8
    je .Lar_read_i8
    movzx eax,byte ptr [rdi]
    ret
.Lar_read_i8: movsx rax,byte ptr [rdi]; ret
.Lar_read_2:
    cmp esi,9                   # i16
    je .Lar_read_i16
    movzx eax,word ptr [rdi]
    ret
.Lar_read_i16: movsx rax,word ptr [rdi]; ret
.Lar_read_4:
    cmp esi,1                   # i32
    je .Lar_read_i32
    mov eax,[rdi]
    ret
.Lar_read_i32: movsxd rax,dword ptr [rdi]; ret
.Lar_read_8: mov rax,[rdi]; ret
.Lar_read_16:
    mov rax,[rdi]
    mov rdx,[rdi+8]
    ret

# rax=stack data (last element first), ecx=count, edx=type.
# Transfers ownership from each source stack cell to newly allocated array.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_literal
.endif
bjs_array_literal:
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r13d,ecx
    mov edi,ecx
    mov esi,edx
    call array_new
    mov r14,rax
    mov r15,[rax+24]
    mov rax,r13
    shl rax,4
    lea r12,[r12+rax-16]
    lea rdi,[r14+48]
.Lar_literal_loop:
    mov rax,[r12]
    mov rdx,[r12+8]
    mov rcx,r15
    call array_write_cell
    sub r12,16
    add rdi,r15
    dec r13
    jnz .Lar_literal_loop
    mov rax,r14
    xor edx,edx
    pop r15
    pop r14
    pop r13
    pop r12
    ret

# rax=owned array, rcx=signed index. Unsigned compare rejects negatives.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_index
.endif
bjs_array_index:
    cmp rcx,[rax+8]
    jae bjs_array_bounds_error
    push r12
    push r13
    push r14
    mov r12,rax
    mov rdi,rcx
    imul rdi,[rax+24]
    lea rdi,[rax+rdi+48]
    mov rcx,[rax+24]
    mov esi,[rax+16]
    call array_read_cell
    mov r13,rax
    mov r14,rdx
    mov esi,[r12+16]
    call managed_retain
.Lar_index_drop:
    mov rax,r12
    call bjs_array_release
    mov rax,r13
    mov rdx,r14
    pop r14
    pop r13
    pop r12
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_length
.endif
bjs_array_length:
    push r12
    mov r12,[rax+8]
    call bjs_array_release
    mov rax,r12
    xor edx,edx
    pop r12
    ret

# Clone one shared array, retaining each managed handle in the copied cells.
# rax=borrowed array, returns one owned clone, original not consumed.
.ifdef RUNTIME_LINK_PARTS
    RT_PART array_clone
.endif
array_clone:
    mov rcx,[rax+32]
# rax=borrowed array, rcx=new capacity >= length.
array_clone_capacity:
    push r12
    push r13
    push r14
    mov r12,rax
    mov rdi,[rax+8]
    mov esi,[rax+16]
    call array_new_capacity
    mov r13,rax
    lea rdi,[rax+48]
    lea rsi,[r12+48]
    mov rcx,[r12+8]
    imul rcx,[r12+24]
    cld
    rep movsb
    mov esi,[r12+16]
    call storage_owned
    jz .Lar_clone_done
    cmp qword ptr [r13+8],0
    je .Lar_clone_done
    xor r14d,r14d
.Lar_clone_retain:
    mov rax,[r13+r14*8+48]
    mov esi,[r13+16]
    call managed_retain
    inc r14
    cmp r14,[r13+8]
    jb .Lar_clone_retain
.Lar_clone_done:
    mov rax,r13
    pop r14
    pop r13
    pop r12
    ret

# rax=owned old array, stack arguments (low,high,index). A new array
# handle is returned, consuming the old ownership and incoming element.
# Caller removes args. If uniquely owned, mutate in place; otherwise COW.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_set
.endif
bjs_array_set:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13,[rbp+32]
    cmp r13,[r12+8]
    jae bjs_array_bounds_error
    cmp qword ptr [r12],1
    je .Lar_set_unique
    call array_clone
    mov r14,rax
    mov rax,r12
    call bjs_array_release
    mov r12,r14
.Lar_set_unique:
    imul r13,[r12+24]
    lea r14,[r12+r13+48]
    mov esi,[r12+16]
    call storage_owned
    jz .Lar_set_write
    mov rax,[r14]
    call managed_release
.Lar_set_write:
    mov rdi,r14
    mov rcx,[r12+24]
    mov rax,[rbp+16]
    mov rdx,[rbp+24]
    call array_write_cell
    mov rax,r12
    xor edx,edx
    pop r14
    pop r13
    pop r12
    leave
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_bounds_error
.endif
bjs_array_bounds_error:
    lea rdi,[rip+.Lar_bounds]
    mov esi,.Lar_bounds_end-.Lar_bounds
    jmp .Lar_trap
bjs_array_alloc_error:
    lea rdi,[rip+.Lar_alloc]
    mov esi,.Lar_alloc_end-.Lar_alloc
.Lar_trap:
    call write_err
    mov edi,80
    jmp terminate
.Lar_bounds: .ascii "BitJS runtime error: array index out of bounds\n"
.Lar_bounds_end:
.Lar_alloc: .ascii "BitJS runtime error: array allocation failed\n"
.Lar_alloc_end:

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_ownership_error
.endif
bjs_array_ownership_error:
    lea rdi,[rip+.Lar_own]
    mov esi,.Lar_own_end-.Lar_own
    call write_err
    mov edi,71
    jmp terminate
.Lar_own: .ascii "BitJS runtime error: array ownership invariant violated\n"
.Lar_own_end:


# ecx=storage tag, returns owned empty dynamic array. The compiler calls
# this only when [] obtains its type from a dynamic T[] context.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_empty
.endif
bjs_array_empty:
    mov esi,ecx
    xor edi,edi
    call array_new
    xor edx,edx
    ret

# rax=owned array; stack: value low, high. Transfer RHS into last cell.
# Return owned (possibly new) array in rax, new length in rdx.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_push
.endif
bjs_array_push:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    mov r12,rax
    mov rcx,[rax+8]
    mov rdx,0x7fffffffffffffff
    cmp rcx,rdx
    jae bjs_array_length_error
    cmp rcx,[rax+32]
    jae .Lar_push_grow
    cmp qword ptr [rax],1
    je .Lar_push_unique
    mov rcx,[rax+32]
    jmp .Lar_push_clone
.Lar_push_grow:
    mov rcx,[rax+32]
    add rcx,rcx
    jo .Lar_push_exact
    cmp rcx,4
    jae .Lar_push_clamp
    mov ecx,4
.Lar_push_clamp:
    mov rdx,rcx
    imul rdx,[rax+24]
    jo .Lar_push_exact
    add rdx,48
    jno .Lar_push_clone
.Lar_push_exact:
    mov rcx,[rax+8]
    inc rcx
.Lar_push_clone:
    call array_clone_capacity
    mov r13,rax
    mov rax,r12
    call bjs_array_release
    mov r12,r13
.Lar_push_unique:
    mov rdi,[r12+8]
    mov rcx,[r12+24]
    imul rdi,rcx
    lea rdi,[r12+rdi+48]
    mov rax,[rbp+16]
    mov rdx,[rbp+24]
    call array_write_cell
    inc qword ptr [r12+8]
    mov rdx,[r12+8]
    mov rax,r12
    pop r13
    pop r12
    leave
    ret

# rax=owned array. Return owned updated array in rax, popped value in
# rcx:rdx (low:high). Transfer, not release, the removed element ownership.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_pop
.endif
bjs_array_pop:
    cmp qword ptr [rax+8],0
    je bjs_array_empty_error
    push r12
    push r13
    mov r12,rax
    cmp qword ptr [r12],1
    je .Lar_pop_unique
    call array_clone
    mov r13,rax
    mov rax,r12
    call bjs_array_release
    mov r12,r13
.Lar_pop_unique:
    dec qword ptr [r12+8]
    mov rdi,[r12+8]
    mov rcx,[r12+24]
    imul rdi,rcx
    lea rdi,[r12+rdi+48]
    mov esi,[r12+16]
    call array_read_cell
    mov rcx,rax
    mov rax,r12
    pop r13
    pop r12
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_length_error
.endif
bjs_array_length_error:
    lea rdi,[rip+.Lar_length]
    mov esi,.Lar_length_end-.Lar_length
    jmp .Lar_trap
bjs_array_empty_error:
    lea rdi,[rip+.Lar_empty]
    mov esi,.Lar_empty_end-.Lar_empty
    jmp .Lar_trap
.Lar_length: .ascii "BitJS runtime error: array length exceeds representable size\n"
.Lar_length_end:
.Lar_empty: .ascii "BitJS runtime error: pop from empty array\n"
.Lar_empty_end:

# rax=owned UTF-8 source, rcx=owned literal separator.
# Split on non-overlapping byte-exact matches at scalar boundaries.
# Empty separator splits Unicode scalars (empty source -> []); otherwise
# preserve all empty fields. Array builder grows geometrically.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_split
.endif
bjs_string_split:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r13,rcx
    xor edi,edi
    mov esi,ARR_STRING
    call array_new
    mov r14,rax
    xor ebx,ebx                  # field begin byte
    xor r15d,r15d                # current byte offset
    cmp qword ptr [r13+8],0
    je .Lsplit_scalars
.Lsplit_search:
    cmp r15,[r12+8]
    jae .Lsplit_tail
    mov rax,r12
    mov rcx,r13
    mov rdx,r15
    call str_match_at
    test eax,eax
    jnz .Lsplit_match
    lea rdi,[r12+r15+16]
    call str_decode
    add r15,rdx
    jmp .Lsplit_search
.Lsplit_match:
    call .Lsplit_append
    add r15,[r13+8]
    mov rbx,r15
    jmp .Lsplit_search
.Lsplit_tail:
    call .Lsplit_append
    jmp .Lsplit_done
.Lsplit_scalars:
    cmp r15,[r12+8]
    jae .Lsplit_done
    lea rdi,[r12+r15+16]
    call str_decode
    add r15,rdx
    call .Lsplit_append
    mov rbx,r15
    jmp .Lsplit_scalars
.Lsplit_done:
    mov rax,r12
    call bjs_string_release
    mov rax,r13
    call bjs_string_release
    mov rax,r14
    xor edx,edx
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
# Append owned copy [rbx,r15) of source. Uses the same growth and
# ownership contract as language-level push.
.Lsplit_append:
    mov rax,r12
    call bjs_string_retain
    mov rcx,rbx
    mov rdx,r15
    call str_copy_span
    push 0
    push rax
    mov rax,r14
    call bjs_array_push
    add rsp,16
    mov r14,rax
    ret


# Canonical runtime storage tag -> nonzero ZF complement for owned handles.
# Does not change RAX/RDX or the tag.
.ifdef RUNTIME_LINK_PARTS
    RT_PART storage_owned
.endif
storage_owned:
    cmp esi,ARR_STRING
    je .Lowned_yes
    cmp esi,OWN_RECORD
    je .Lowned_yes
    cmp esi,OWN_ARRAY
    je .Lowned_yes
    cmp esi,esi
    ret
.Lowned_yes:
    test esi,esi
    ret

# rax=canonical value, esi=storage tag. No-op for unowned scalar.
.ifdef RUNTIME_LINK_PARTS
    RT_PART managed_retain
.endif
managed_retain:
    cmp esi,ARR_STRING
    je bjs_string_retain
    cmp esi,OWN_RECORD
    je bjs_record_retain
    cmp esi,OWN_ARRAY
    je bjs_array_retain
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART managed_release
.endif
managed_release:
    cmp esi,ARR_STRING
    je bjs_string_release
    cmp esi,OWN_RECORD
    je bjs_record_release
    cmp esi,OWN_ARRAY
    je bjs_array_release
    ret

# rax=owned array. Detach if shared, transfer exactly one owned handle.
.ifdef RUNTIME_LINK_PARTS
    RT_PART array_unique
.endif
array_unique:
    cmp qword ptr [rax],1
    je .Larray_unique_done
    cmp qword ptr [rax],1
    jl bjs_array_ownership_error
    push r12
    push r13
    mov r12,rax
    call array_clone
    mov r13,rax
    mov rax,r12
    call bjs_array_release
    mov rax,r13
    pop r13
    pop r12
.Larray_unique_done:
    ret

# rax=array, rcx=signed index -> rdi=cell, esi=tag, ecx=width.
.ifdef RUNTIME_LINK_PARTS
    RT_PART array_cell
.endif
array_cell:
    cmp rcx,[rax+8]
    jae bjs_array_bounds_error
    mov rdi,rcx
    imul rdi,[rax+24]
    lea rdi,[rax+rdi+48]
    mov esi,[rax+16]
    mov rcx,[rax+24]
    ret

# Construct a fixed-length initialized array, without staging one value
# per element on the caller's stack. RAX=count, ECX=canonical element tag;
# stack [owned prototype low, high]. COW aggregates share their immutable
# prototype until a write detaches them. Managed references are balanced.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_array_fill
.endif
bjs_array_fill:
    push rbp
    mov rbp,rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r13d,ecx
    mov rdi,rax
    mov esi,ecx
    call array_new
    mov r14,rax
    mov rbx,[r14+24]
    lea r15,[r14+48]
    mov rax,[rbp+16]
    or rax,[rbp+24]
    jz .Lfill_drop  # OS allocation is zero-filled, so no scalar writes needed.
.Lfill_loop:
    test r12,r12
    jz .Lfill_drop
    mov rax,[rbp+16]
    mov esi,r13d
    call managed_retain
    mov rax,[rbp+16]
    mov rdx,[rbp+24]
    mov rdi,r15
    mov rcx,rbx
    call array_write_cell
    add r15,rbx
    dec r12
    jmp .Lfill_loop
.Lfill_drop:
    mov rax,[rbp+16]
    mov esi,r13d
    call managed_release
    mov rax,r14
    xor edx,edx
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret
