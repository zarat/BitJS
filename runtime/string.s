# Immutable UTF-8 strings. Ownership contract:
# rax is an owned handle; rcx/rdx are owned arguments (if string).
# String-building routines return one owned handle, consuming input handles.
# Static objects have rc=-1. Dynamic rc is positive; no threads in the seed.
# Header: rc (i64), byte_len (u64), bytes[byte_len], trailing NUL.
# Max allocated payload 64 MiB (explicit seed resource limit).
.equ STR_MAX,67108864
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_retain
.endif
bjs_string_retain:
    cmp qword ptr [rax],-1
    je .Lretain_end
    cmp qword ptr [rax],0
    jle bjs_ownership_error
    add qword ptr [rax],1
    jo bjs_ownership_error
.Lretain_end:
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_release
.endif
bjs_string_release:
    cmp qword ptr [rax],-1
    je .Lrelease_end
    cmp qword ptr [rax],0
    jle bjs_ownership_error
    dec qword ptr [rax]
    jnz .Lrelease_end
    mov rdi,rax
    mov rsi,[rax+8]
    add rsi,17
    call os_free
    test rax,rax
    jnz bjs_ownership_error
    cmp qword ptr [rip+live_strings],0
    je bjs_ownership_error
    dec qword ptr [rip+live_strings]
.Lrelease_end:
    ret

# rdi=byte count; new object.
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_new
.endif
str_new:
    cmp rdi,STR_MAX
    ja bjs_string_size_error
    push r12
    mov r12,rdi
    add rdi,17
    call os_alloc
    test rax,rax
    jz bjs_string_alloc_error
    mov qword ptr [rax],1
    mov [rax+8],r12
    mov byte ptr [rax+r12+16],0
    inc qword ptr [rip+live_strings]
    pop r12
    ret

# rax=owned, rcx=owned; result owned
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_concat
.endif
bjs_string_concat:
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13,rcx
    mov rdi,[rax+8]
    add rdi,[rcx+8]
    jc bjs_string_size_error
    call str_new
    mov r14,rax
    lea rdi,[rax+16]
    lea rsi,[r12+16]
    mov rcx,[r12+8]
    cld
    rep movsb
    lea rsi,[r13+16]
    mov rcx,[r13+8]
    rep movsb
    mov rax,r12
    call bjs_string_release
    mov rax,r13
    call bjs_string_release
    mov rax,r14
    pop r14
    pop r13
    pop r12
    ret

# rax=owned, rcx=owned; content equality; consume both even when aliasing
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_eq
.endif
bjs_string_eq:
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13,rcx
    xor r14d,r14d
    mov rdx,[rax+8]
    cmp rdx,[rcx+8]
    jne .Leq_drop
    lea rsi,[rax+16]
    lea rdi,[rcx+16]
    mov rcx,rdx
    cld
    repe cmpsb
    setz r14b
.Leq_drop:
    mov rax,r12
    call bjs_string_release
    mov rax,r13
    call bjs_string_release
    mov eax,r14d
    pop r14
    pop r13
    pop r12
    ret

# Count UTF-8 scalar values; borrowed handle in rax.
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_count
.endif
str_count:
    mov rcx,[rax+8]
    lea rdx,[rax+16]
    xor eax,eax
.Lsc_count:
    test rcx,rcx
    jz .Lsc_done
    movzx edi,byte ptr [rdx]
    and edi,0xc0
    cmp edi,0x80
    je .Lsc_cont
    inc rax
.Lsc_cont:
    inc rdx
    dec rcx
    jmp .Lsc_count
.Lsc_done:
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_length
.endif
bjs_string_length:
    push r12
    push r13
    mov r12,rax
    call str_count
    mov r13,rax
    mov rax,r12
    call bjs_string_release
    mov rax,r13
    pop r13
    pop r12
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_bytelen
.endif
bjs_string_bytelen:
    push r12
    mov r12,[rax+8]
    call bjs_string_release
    mov rax,r12
    pop r12
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_size_error
.endif
bjs_string_size_error:
    lea rdi,[rip+.Lst_size]
    mov esi,.Lst_size_end-.Lst_size
    jmp .Lst_error
bjs_string_alloc_error:
    lea rdi,[rip+.Lst_alloc]
    mov esi,.Lst_alloc_end-.Lst_alloc
    jmp .Lst_error
bjs_string_bounds_error:
    lea rdi,[rip+.Lst_bounds]
    mov esi,.Lst_bounds_end-.Lst_bounds
    jmp .Lst_error
bjs_ownership_error:
    lea rdi,[rip+.Lst_own]
    mov esi,.Lst_own_end-.Lst_own
    call write_err
    mov edi,71
    jmp terminate
.Lst_error:
    call write_err
    mov edi,72
    jmp terminate
.Lst_size: .ascii "BitJS runtime error: string size exceeds 64 MiB\n"
.Lst_size_end:
.Lst_alloc: .ascii "BitJS runtime error: string allocation failed\n"
.Lst_alloc_end:
.Lst_bounds: .ascii "BitJS runtime error: string index or range out of bounds\n"
.Lst_bounds_end:
.Lst_own: .ascii "BitJS runtime error: string ownership invariant violated\n"
.Lst_own_end:

# String-to-string is identity, consumes and transfers the single reference.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_identity
.endif
bjs_string_identity:
    ret

# rax=borrowed handle, rcx=nonnegative codepoint index; result byte offset.
# Index == length returns byteLength (valid range end).
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_index_offset
.endif
str_index_offset:
    test rcx,rcx
    js bjs_string_bounds_error
    mov rdx,[rax+8]
    lea rsi,[rax+16]
    xor eax,eax
.Lsio_loop:
    test rcx,rcx
    jz .Lsio_done
    cmp rax,rdx
    jae bjs_string_bounds_error
    movzx edi,byte ptr [rsi+rax]
    inc rax
    cmp edi,0x80
    jb .Lsio_next
    inc rax
    cmp edi,0xe0
    jb .Lsio_next
    inc rax
    cmp edi,0xf0
    jb .Lsio_next
    inc rax
.Lsio_next:
    dec rcx
    jmp .Lsio_loop
.Lsio_done:
    cmp rax,rdx
    ja bjs_ownership_error
    ret

# rax=owned, rcx=start byte, rdx=end byte; result new owned string.
# Caller has checked valid UTF-8 boundaries.
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_copy_span
.endif
str_copy_span:
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov r13,rcx
    mov r14,rdx
    sub r14,r13
    mov rdi,r14
    call str_new
    mov r15,rax
    lea rdi,[rax+16]
    lea rsi,[r12+r13+16]
    mov rcx,r14
    cld
    rep movsb
    mov rax,r12
    call bjs_string_release
    mov rax,r15
    pop r15
    pop r14
    pop r13
    pop r12
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_charat
.endif
bjs_string_charat:
    mov rdx,rcx
    inc rdx
    jo bjs_string_bounds_error
    jmp bjs_string_substring
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_substring
.endif
bjs_string_substring:
    cmp rcx,rdx
    jg bjs_string_bounds_error
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13,rdx
    call str_index_offset
    mov r14,rax
    mov rcx,r13
    mov rax,r12
    call str_index_offset
    mov rdx,rax
    mov rcx,r14
    mov rax,r12
    call str_copy_span
    pop r14
    pop r13
    pop r12
    ret

# Search byte sequences only from codepoint boundaries.
# rax=borrowed haystack, rcx=borrowed needle, edx mode:
# 0 first / 1 last / 2 starts / 3 ends. Result codepoint index or -1.
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_find
.endif
str_find:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r11d,edx
    mov r12,rax
    mov r13,rcx
    xor r14d,r14d             # current byte offset
    xor r15d,r15d             # current codepoint index
    mov rbx,-1
    mov r10,[r12+8]
    sub r10,[r13+8]           # max starting byte offset
    jc .Lsf_exit
.Lsf_loop:
    cmp r14,r10
    ja .Lsf_exit
    cmp r11d,3
    jne .Lsf_cmp
    cmp r14,r10
    jne .Lsf_next
.Lsf_cmp:
    lea rsi,[r12+r14+16]
    lea rdi,[r13+16]
    mov rcx,[r13+8]
    test rcx,rcx
    jz .Lsf_match
    cld
    repe cmpsb
    jne .Lsf_no_match
.Lsf_match:
    mov rbx,r15
    cmp r11d,1
    jne .Lsf_exit
.Lsf_no_match:
    cmp r11d,2
    je .Lsf_exit
.Lsf_next:
    cmp r14,[r12+8]
    jae .Lsf_exit
    movzx eax,byte ptr [r12+r14+16]
    inc r14
    cmp eax,0x80
    jb .Lsf_next_cp
    inc r14
    cmp eax,0xe0
    jb .Lsf_next_cp
    inc r14
    cmp eax,0xf0
    jb .Lsf_next_cp
    inc r14
.Lsf_next_cp:
    inc r15
    jmp .Lsf_loop
.Lsf_exit:
    mov rax,rbx
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_find_consume
.endif
str_find_consume:
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13,rcx
    call str_find
    mov r14,rax
    mov rax,r12
    call bjs_string_release
    mov rax,r13
    call bjs_string_release
    mov rax,r14
    pop r14
    pop r13
    pop r12
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_indexof
.endif
bjs_string_indexof:
    xor edx,edx
    jmp str_find_consume
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_lastindexof
.endif
bjs_string_lastindexof:
    mov edx,1
    jmp str_find_consume
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_includes
.endif
bjs_string_includes:
    xor edx,edx
    jmp .Lfind_bool
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_startswith
.endif
bjs_string_startswith:
    mov edx,2
    jmp .Lfind_bool
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_endswith
.endif
bjs_string_endswith:
    mov edx,3
.Lfind_bool:
    call str_find_consume
    test rax,rax
    setns al
    movzx eax,al
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_repeat
.endif
bjs_string_repeat:
    test rcx,rcx
    js bjs_string_bounds_error
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13,rcx
    mov rax,[rax+8]
    test rax,rax
    jnz .Lrepeat_size
    xor r13d,r13d
.Lrepeat_size:
    mul r13
    test rdx,rdx
    jnz bjs_string_size_error
    mov rdi,rax
    call str_new
    mov r14,rax
    lea rdi,[rax+16]
    cld
.Lrepeat_loop:
    test r13,r13
    jz .Lrepeat_done
    lea rsi,[r12+16]
    mov rcx,[r12+8]
    rep movsb
    dec r13
    jmp .Lrepeat_loop
.Lrepeat_done:
    mov rax,r12
    call bjs_string_release
    mov rax,r14
    pop r14
    pop r13
    pop r12
    ret

# Decode one already-valid UTF-8 sequence at rdi.
# eax=Unicode scalar, edx=number of bytes. No external input in this runtime.
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_decode
.endif
str_decode:
    movzx eax,byte ptr [rdi]
    mov edx,1
    cmp eax,0x80
    jb .Ldec_done
    cmp eax,0xe0
    jae .Ldec_three
    and eax,0x1f
    mov edx,2
    jmp .Ldec_second
.Ldec_three:
    cmp eax,0xf0
    jae .Ldec_four
    and eax,0x0f
    mov edx,3
    jmp .Ldec_second
.Ldec_four:
    and eax,7
    mov edx,4
.Ldec_second:
    shl eax,6
    movzx ecx,byte ptr [rdi+1]
    and ecx,63
    or eax,ecx
    cmp edx,2
    je .Ldec_done
    shl eax,6
    movzx ecx,byte ptr [rdi+2]
    and ecx,63
    or eax,ecx
    cmp edx,3
    je .Ldec_done
    shl eax,6
    movzx ecx,byte ptr [rdi+3]
    and ecx,63
    or eax,ecx
.Ldec_done:
    ret

# Unicode White_Space property (stable set, not just ASCII).
# eax=scalar; eax=boolean, preserve edx (UTF-8 sequence width).
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_is_space
.endif
str_is_space:
    cmp eax,9
    jb .Lspace_no
    cmp eax,13
    jbe .Lspace_yes
    cmp eax,0x20
    je .Lspace_yes
    cmp eax,0x85
    je .Lspace_yes
    cmp eax,0xa0
    je .Lspace_yes
    cmp eax,0x1680
    je .Lspace_yes
    cmp eax,0x2000
    jb .Lspace_no
    cmp eax,0x200a
    jbe .Lspace_yes
    cmp eax,0x2028
    je .Lspace_yes
    cmp eax,0x2029
    je .Lspace_yes
    cmp eax,0x202f
    je .Lspace_yes
    cmp eax,0x205f
    je .Lspace_yes
    cmp eax,0x3000
    je .Lspace_yes
.Lspace_no:
    xor eax,eax
    ret
.Lspace_yes:
    mov eax,1
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_trim
.endif
bjs_string_trim:
    mov ecx,3
    jmp .Ltrim
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_trimstart
.endif
bjs_string_trimstart:
    mov ecx,1
    jmp .Ltrim
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_trimend
.endif
bjs_string_trimend:
    mov ecx,2
.Ltrim:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,rax
    mov ebx,ecx               # mode bits: start=1, end=2
    mov r13,[rax+8]           # first non-space byte or len
    xor r14d,r14d             # last non-space end
    xor r15d,r15d             # current offset
.Ltrim_loop:
    cmp r15,[r12+8]
    jae .Ltrim_done
    lea rdi,[r12+r15+16]
    call str_decode
    call str_is_space
    test eax,eax
    jnz .Ltrim_next
    cmp r13,[r12+8]
    jne .Ltrim_last
    mov r13,r15
.Ltrim_last:
    lea r14,[r15+rdx]
.Ltrim_next:
    add r15,rdx
    jmp .Ltrim_loop
.Ltrim_done:
    test ebx,1
    jnz .Ltrim_end_flag
    xor r13d,r13d
.Ltrim_end_flag:
    test ebx,2
    jnz .Ltrim_empty
    mov r14,[r12+8]
.Ltrim_empty:
    cmp r14,r13
    cmovb r14,r13
    mov rax,r12
    mov rcx,r13
    mov rdx,r14
    call str_copy_span
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

# String indexed by scalar index produces a char; consumes receiver.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_index
.endif
bjs_string_index:
    push r12
    push r13
    mov r12,rax
    call str_index_offset
    cmp rax,[r12+8]
    jae bjs_string_bounds_error
    lea rdi,[r12+rax+16]
    call str_decode
    mov r13d,eax
    mov rax,r12
    call bjs_string_release
    mov eax,r13d
    pop r13
    pop r12
    ret

# Borrowed match_at: rax=haystack, rcx=needle, rdx=byte offset.
# rax=bool. Valid nonempty needle begins at a scalar boundary if it matches.
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_match_at
.endif
str_match_at:
    mov r8,[rax+8]
    sub r8,rdx
    jc .Lmatch_no
    cmp r8,[rcx+8]
    jb .Lmatch_no
    lea rsi,[rax+rdx+16]
    lea rdi,[rcx+16]
    mov rcx,[rcx+8]
    test rcx,rcx
    jz .Lmatch_yes
    cld
    repe cmpsb
    setz al
    movzx eax,al
    ret
.Lmatch_yes:
    mov eax,1
    ret
.Lmatch_no:
    xor eax,eax
    ret

# rax=owned source, rcx=owned needle, rdx=owned replacement.
# Two-pass non-overlapping literal replacement, not regex.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_replace
.endif
bjs_string_replace:
    xor r8d,r8d
    jmp .Lreplace
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_replaceall
.endif
bjs_string_replaceall:
    mov r8d,1
.Lreplace:
    push rbp
    mov rbp,rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp,32
    mov r12,rax
    mov r13,rcx
    mov r14,rdx
    mov r15d,r8d
    xor ebx,ebx
    mov qword ptr [rbp-48],0  # remaining occurrence count
    cmp qword ptr [r13+8],0
    jne .Lreplace_count
    mov eax,1
    test r15d,r15d
    jz .Lreplace_empty_count
    mov rax,r12
    call str_count
    inc rax
.Lreplace_empty_count:
    mov [rbp-48],rax
    jmp .Lreplace_size
.Lreplace_count:
    mov rax,[r12+8]
    sub rax,[r13+8]
    jc .Lreplace_size
    cmp rbx,rax
    ja .Lreplace_size
    mov rax,r12
    mov rcx,r13
    mov rdx,rbx
    call str_match_at
    test eax,eax
    jz .Lreplace_count_next
    inc qword ptr [rbp-48]
    test r15d,r15d
    jz .Lreplace_size
    add rbx,[r13+8]
    jmp .Lreplace_count
.Lreplace_count_next:
    inc rbx
    jmp .Lreplace_count
.Lreplace_size:
    cmp qword ptr [rbp-48],0
    je .Lreplace_identity
    mov rax,[rbp-48]
    mul qword ptr [r13+8]
    test rdx,rdx
    jnz bjs_string_size_error
    mov rbx,[r12+8]
    sub rbx,rax
    jc bjs_ownership_error
    mov rax,[rbp-48]
    mul qword ptr [r14+8]
    test rdx,rdx
    jnz bjs_string_size_error
    add rax,rbx
    jc bjs_string_size_error
    mov rdi,rax
    call str_new
    mov [rbp-56],rax         # result handle
    lea rax,[rax+16]
    mov [rbp-64],rax         # output cursor
    xor ebx,ebx
    cmp qword ptr [r13+8],0
    je .Lreplace_empty_copy
.Lreplace_copy:
    cmp qword ptr [rbp-48],0
    je .Lreplace_tail
    mov rax,r12
    mov rcx,r13
    mov rdx,rbx
    call str_match_at
    test eax,eax
    jnz .Lreplace_copy_match
    cmp rbx,[r12+8]
    jae bjs_ownership_error
    mov rdi,[rbp-64]
    mov al,[r12+rbx+16]
    mov [rdi],al
    inc rdi
    mov [rbp-64],rdi
    inc rbx
    jmp .Lreplace_copy
.Lreplace_copy_match:
    call .Lrep_copy_replacement
    add rbx,[r13+8]
    jmp .Lreplace_copy
.Lreplace_empty_copy:
    call .Lrep_copy_replacement
    cmp qword ptr [rbp-48],0
    je .Lreplace_tail
    cmp rbx,[r12+8]
    jae bjs_ownership_error
    lea rdi,[r12+rbx+16]
    call str_decode
    mov ecx,edx
    lea rsi,[r12+rbx+16]
    add rbx,rdx
    mov rdi,[rbp-64]
    cld
    rep movsb
    mov [rbp-64],rdi
    jmp .Lreplace_empty_copy
.Lreplace_tail:
    mov rdi,[rbp-64]
    lea rsi,[r12+rbx+16]
    mov rcx,[r12+8]
    sub rcx,rbx
    cld
    rep movsb
    mov rax,[rbp-56]
    lea rdx,[rax+16]
    add rdx,[rax+8]
    cmp rdi,rdx
    jne bjs_ownership_error
    mov rax,r12
    call bjs_string_release
    jmp .Lreplace_drop_args
.Lreplace_identity:
    mov [rbp-56],r12         # move original reference
.Lreplace_drop_args:
    mov rax,r13
    call bjs_string_release
    mov rax,r14
    call bjs_string_release
    mov rax,[rbp-56]
    lea rsp,[rbp-40]
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
.Lrep_copy_replacement:
    mov rdi,[rbp-64]
    lea rsi,[r14+16]
    mov rcx,[r14+8]
    cld
    rep movsb
    mov [rbp-64],rdi
    dec qword ptr [rbp-48]
    ret

# padStart/End(target scalar count, pad string): never truncate receiver.
# Repeat complete pad strings, then a prefix ending on a scalar boundary.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_padstart
.endif
bjs_string_padstart:
    mov r8d,1
    jmp .Lpad
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_padend
.endif
bjs_string_padend:
    xor r8d,r8d
.Lpad:
    test rcx,rcx
    js bjs_string_bounds_error
    push rbp
    mov rbp,rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp,16
    mov r12,rax
    mov r13,rdx
    mov r14,rcx
    mov r15d,r8d
    call str_count
    sub r14,rax
    jbe .Lpad_identity
    mov rax,r13
    call str_count
    test rax,rax
    jz .Lpad_identity
    mov rcx,rax
    mov rax,r14
    xor edx,edx
    div rcx
    mov rbx,rax               # full repeats
    mov rax,r13
    mov rcx,rdx
    call str_index_offset
    mov r14,rax               # extra prefix bytes
    mov rax,[r13+8]
    mul rbx
    test rdx,rdx
    jnz bjs_string_size_error
    add rax,r14
    jc bjs_string_size_error
    add rax,[r12+8]
    jc bjs_string_size_error
    mov rdi,rax
    call str_new
    mov [rbp-48],rax
    lea rdi,[rax+16]
    cmp r15d,1
    je .Lpad_first
    call .Lpad_copy_receiver
    call .Lpad_copy_fill
    jmp .Lpad_complete
.Lpad_first:
    call .Lpad_copy_fill
    call .Lpad_copy_receiver
.Lpad_complete:
    mov rax,[rbp-48]
    lea rdx,[rax+16]
    add rdx,[rax+8]
    cmp rdi,rdx
    jne bjs_ownership_error
    mov rax,r12
    call bjs_string_release
    jmp .Lpad_drop_arg
.Lpad_identity:
    mov [rbp-48],r12
.Lpad_drop_arg:
    mov rax,r13
    call bjs_string_release
    mov rax,[rbp-48]
    lea rsp,[rbp-40]
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
.Lpad_copy_receiver:
    lea rsi,[r12+16]
    mov rcx,[r12+8]
    cld
    rep movsb
    ret
.Lpad_copy_fill:
    cld
.Lpad_full_loop:
    test rbx,rbx
    jz .Lpad_prefix
    lea rsi,[r13+16]
    mov rcx,[r13+8]
    rep movsb
    dec rbx
    jmp .Lpad_full_loop
.Lpad_prefix:
    lea rsi,[r13+16]
    mov rcx,r14
    rep movsb
    ret

# Unicode 15.0.0 default, locale-neutral full casing.
# Lookup mapping by codepoint; eax=scalar,rdi=table,ecx=record count.
# rax=address or zero for unchanged, edx=mapped byte count.
.ifdef RUNTIME_LINK_PARTS
    RT_PART case_lookup
.endif
case_lookup:
    xor r8d,r8d
    mov r9d,ecx
.Lcl_loop:
    cmp r8d,r9d
    jae .Lcl_none
    lea r10d,[r8d+r9d]
    shr r10d,1
    imul r11d,r10d,12
    cmp eax,[rdi+r11]
    jb .Lcl_lower
    ja .Lcl_higher
    movsxd rax,dword ptr [rdi+r11+4]
    mov edx,[rdi+r11+8]
    add rax,rdi
    ret
.Lcl_lower:
    mov r9d,r10d
    jmp .Lcl_loop
.Lcl_higher:
    lea r8d,[r10d+1]
    jmp .Lcl_loop
.Lcl_none:
    xor eax,eax
    xor edx,edx
    ret

# eax=scalar -> flags (bit0 Cased, bit1 Case_Ignorable).
.ifdef RUNTIME_LINK_PARTS
    RT_PART case_props
.endif
case_props:
    lea rdi,[rip+unicode_props_table]
    mov r9d,OFFSET FLAT:unicode_props_count
    xor r8d,r8d
.Lcp_loop:
    cmp r8d,r9d
    jae .Lcp_none
    lea r10d,[r8d+r9d]
    shr r10d,1
    imul r11d,r10d,12
    cmp eax,[rdi+r11]
    jb .Lcp_lower
    cmp eax,[rdi+r11+4]
    ja .Lcp_higher
    mov eax,[rdi+r11+8]
    ret
.Lcp_lower:
    mov r9d,r10d
    jmp .Lcp_loop
.Lcp_higher:
    lea r8d,[r10d+1]
    jmp .Lcp_loop
.Lcp_none:
    xor eax,eax
    ret

# Unicode Final_Sigma following context at rdi..rsi (exclusive).
# Return 1 when no following non-ignorable cased scalar.
.ifdef RUNTIME_LINK_PARTS
    RT_PART case_final_sigma
.endif
case_final_sigma:
    push r12
    push r13
    mov r12,rdi
    mov r13,rsi
.Lcfs_loop:
    cmp r12,r13
    jae .Lcfs_yes
    mov rdi,r12
    call str_decode
    add r12,rdx
    call case_props
    test eax,2
    jnz .Lcfs_loop
    and eax,1
    xor eax,1
    jmp .Lcfs_ret
.Lcfs_yes:
    mov eax,1
.Lcfs_ret:
    pop r13
    pop r12
    ret

# rax=borrowed string, ecx=mode 0 lower/1 upper, rdx=output byte pointer
# (zero for size-only). Returns exact output length and checks 64 MiB cap.
.ifdef RUNTIME_LINK_PARTS
    RT_PART case_pass
.endif
case_pass:
    push rbp
    mov rbp,rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp,32
    mov r12,rax
    mov r13,rdx
    xor r14d,r14d
    xor r15d,r15d
    mov ebx,ecx
    mov qword ptr [rbp-48],0  # preceding non-ignorable cased
.Lcase_iter:
    cmp r14,[r12+8]
    jae .Lcase_end
    lea rdi,[r12+r14+16]
    call str_decode
    mov [rbp-56],rax
    mov [rbp-64],rdx
    test ebx,ebx
    jnz .Lcase_upper
    cmp eax,0x3a3
    jne .Lcase_lower
    cmp qword ptr [rbp-48],1
    jne .Lcase_lower
    lea rdi,[r12+r14+16]
    add rdi,rdx
    lea rsi,[r12+16]
    add rsi,[r12+8]
    call case_final_sigma
    test eax,eax
    jz .Lcase_lower
    lea rax,[rip+.Lfinal_sigma_bytes]
    mov edx,2
    jmp .Lcase_mapped
.Lcase_lower:
    mov eax,[rbp-56]
    lea rdi,[rip+unicode_lower_table]
    mov ecx,OFFSET FLAT:unicode_lower_count
    jmp .Lcase_lookup
.Lcase_upper:
    mov eax,[rbp-56]
    lea rdi,[rip+unicode_upper_table]
    mov ecx,OFFSET FLAT:unicode_upper_count
.Lcase_lookup:
    call case_lookup
    test rax,rax
    jnz .Lcase_mapped
    lea rax,[r12+r14+16]
    mov rdx,[rbp-64]
.Lcase_mapped:
    lea rcx,[r15+rdx]
    cmp rcx,STR_MAX
    ja bjs_string_size_error
    test r13,r13
    jz .Lcase_acc
    lea rdi,[r13+r15]
    mov rsi,rax
    mov rcx,rdx
    cld
    rep movsb
.Lcase_acc:
    add r15,rdx
    add r14,[rbp-64]
    test ebx,ebx
    jnz .Lcase_iter
    mov eax,[rbp-56]
    call case_props
    test eax,2
    jnz .Lcase_iter
    and eax,1
    mov [rbp-48],rax
    jmp .Lcase_iter
.Lcase_end:
    mov rax,r15
    lea rsp,[rbp-40]
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
.Lfinal_sigma_bytes: .byte 0xcf,0x82

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_lower
.endif
bjs_string_lower:
    xor ecx,ecx
    jmp .Lcase_apply
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_upper
.endif
bjs_string_upper:
    mov ecx,1
.Lcase_apply:
    push r12
    push r13
    push r14
    mov r12,rax
    mov r13d,ecx
    xor edx,edx
    call case_pass
    mov rdi,rax
    call str_new
    mov r14,rax
    lea rdx,[rax+16]
    mov rax,r12
    mov ecx,r13d
    call case_pass
    cmp rax,[r14+8]
    jne bjs_ownership_error
    mov rax,r12
    call bjs_string_release
    mov rax,r14
    pop r14
    pop r13
    pop r12
    ret

# rdi=borrowed raw buffer, rsi=length -> new string with copied bytes.
.ifdef RUNTIME_LINK_PARTS
    RT_PART str_from_buffer
.endif
str_from_buffer:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,rsi
    mov rdi,rsi
    call str_new
    mov r14,rax
    lea rdi,[rax+16]
    mov rsi,r12
    mov rcx,r13
    cld
    rep movsb
    mov rax,r14
    pop r14
    pop r13
    pop r12
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_from_int
.endif
bjs_string_from_int:
    xor r8d,r8d
    test rax,rax
    jns .Lfrom_int
    neg rax
    mov r8d,1
    jmp .Lfrom_int
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_from_uint
.endif
bjs_string_from_uint:
    xor r8d,r8d
.Lfrom_int:
    push rbp
    mov rbp,rsp
    sub rsp,32
    mov ecx,10
    lea rdi,[rbp]
.Lfrom_digit:
    xor edx,edx
    div rcx
    add dl,48
    dec rdi
    mov [rdi],dl
    test rax,rax
    jnz .Lfrom_digit
    test r8d,r8d
    jz .Lfrom_int_copy
    dec rdi
    mov byte ptr [rdi],45
.Lfrom_int_copy:
    mov rsi,rbp
    sub rsi,rdi
    call str_from_buffer
    leave
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_from_bool
.endif
bjs_string_from_bool:
    test rax,rax
    jz .Lfrom_false
    lea rax,[rip+.Lst_true]
    ret
.Lfrom_false:
    lea rax,[rip+.Lst_false]
    ret

# Ordinary range retains the Seed six-place fixed formatter. Nonzero tiny
# values and large finite values use exact, rounded scientific notation.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_from_f32
.endif
bjs_string_from_f32:
    mov r9d,9
    movd xmm0,eax
    cvtss2sd xmm0,xmm0
    jmp .Lfrom_float
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_string_from_f64
.endif
bjs_string_from_f64:
    mov r9d,17
    movq xmm0,rax
.Lfrom_float:
    ucomisd xmm0,xmm0
    jp .Lfrom_nan
    movq rax,xmm0
    mov r8,rax
    btr rax,63
    movq xmm0,rax
    test rax,rax
    jz .Lfrom_fixed_check
    movabs rdx,0x3eb0c6f7a0b5ed8d # 1e-6
    cmp rax,rdx
    jb .Lfrom_range
.Lfrom_fixed_check:
    movabs rdx,0x426d1a94a2000000
    movq xmm1,rdx
    ucomisd xmm0,xmm1
    jae .Lfrom_large
    push rbp
    mov rbp,rsp
    sub rsp,40
    mov [rbp-8],r8
    cvttsd2si rax,xmm0
    mov [rbp-16],rax
    cvtsi2sd xmm1,rax
    subsd xmm0,xmm1
    mov eax,1000000
    cvtsi2sd xmm1,eax
    mulsd xmm0,xmm1
    cvttsd2si rax,xmm0
    mov edx,999999
    cmp rax,rdx
    cmova rax,rdx
    lea rdi,[rbp-16]
    mov r8d,6
    mov ecx,10
.Lfrom_frac:
    xor edx,edx
    div rcx
    add dl,48
    dec rdi
    mov [rdi],dl
    dec r8d
    jnz .Lfrom_frac
    dec rdi
    mov byte ptr [rdi],46
    mov rax,[rbp-16]
.Lfrom_whole:
    xor edx,edx
    div rcx
    add dl,48
    dec rdi
    mov [rdi],dl
    test rax,rax
    jnz .Lfrom_whole
    cmp qword ptr [rbp-8],0
    jns .Lfrom_float_copy
    dec rdi
    mov byte ptr [rdi],45
.Lfrom_float_copy:
    lea rsi,[rbp-16]
    sub rsi,rdi
    call str_from_buffer
    leave
    ret
.Lfrom_nan:
    lea rax,[rip+.Lst_nan]
    ret
.Lfrom_large:
    movabs rdx,0x7ff0000000000000
    cmp rax,rdx
    jne .Lfrom_range
    test r8,r8
    js .Lfrom_ninf
    lea rax,[rip+.Lst_inf]
    ret
.Lfrom_ninf:
    lea rax,[rip+.Lst_ninf]
    ret
.Lfrom_range:
    jmp float_scientific_string

# Exact scientific notation for finite nonzero magnitudes, using the same
# 4096-bit unsigned limb operations as decimal parsing (but private stack
# storage, no mutation of the parser's globals). Input RAX=abs f64 bits;
# R8=original signed bits; R9D=significant digit count (9 or 17).
# Normalize rational N/D to [1,10), extract decimal digits by repeated
# subtraction, then round ties-to-even. Strip redundant trailing zeros.
# 17 digits round-trip a binary64, 9 round-trip a binary32.
.ifdef RUNTIME_LINK_PARTS
    RT_PART float_scientific_string
.endif
float_scientific_string:
    push rbp
    mov rbp,rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp,1152
    mov [rbp-48],r8
    mov [rbp-56],r9
    mov [rbp-72],rax
    lea r12,[rbp-592]     # numerator (64 limbs)
    lea r13,[rbp-1104]    # denominator (64 limbs)
    mov rdi,r13
    xor eax,eax
    mov ecx,FLOAT_BIG_WORDS*2
    cld
    rep stosq
    mov qword ptr [r13],1
    mov rax,[rbp-72]
    mov rcx,rax
    shr rcx,52
    movabs rdx,0xfffffffffffff
    and rax,rdx
    test ecx,ecx
    jz .Lfs_subnormal
    bts rax,52
    sub ecx,1075
    jmp .Lfs_ratio
.Lfs_subnormal:
    mov ecx,-1074
.Lfs_ratio:
    mov [r12],rax
    mov esi,ecx
    mov rdi,r12
    test esi,esi
    jns .Lfs_shift
    neg esi
    mov rdi,r13
.Lfs_shift:
    call input_big_shift
    xor r14d,r14d        # base-10 exponent
    mov rdi,r12
    mov rsi,r13
    call input_big_cmp
    test eax,eax
    js .Lfs_scale_small
.Lfs_scale_large:
    mov rdi,r13
    xor esi,esi
    call input_big_mul10_add
    inc r14d
    mov rdi,r12
    mov rsi,r13
    call input_big_cmp
    test eax,eax
    jns .Lfs_scale_large
    # Undo the final exact *10 (N < D); divide D by 10 limbwise.
    mov ecx,FLOAT_BIG_WORDS
    mov r8d,10
    xor edx,edx
.Lfs_div_den:
    mov rax,[r13+rcx*8-8]
    div r8
    mov [r13+rcx*8-8],rax
    dec ecx
    jnz .Lfs_div_den
    dec r14d
    jmp .Lfs_digits
.Lfs_scale_small:
    mov rdi,r12
    xor esi,esi
    call input_big_mul10_add
    dec r14d
    mov rdi,r12
    mov rsi,r13
    call input_big_cmp
    test eax,eax
    js .Lfs_scale_small
.Lfs_digits:
    mov ebx,[rbp-56]
    xor r15d,r15d
.Lfs_digit_start:
    mov qword ptr [rbp-64],0
.Lfs_digit_sub:
    mov rdi,r12
    mov rsi,r13
    call input_big_cmp
    test eax,eax
    js .Lfs_digit_done
    mov rdi,r12
    mov rsi,r13
    call input_big_sub
    inc qword ptr [rbp-64]
    jmp .Lfs_digit_sub
.Lfs_digit_done:
    imul r15,r15,10
    add r15,[rbp-64]
    dec ebx
    jz .Lfs_round
    mov rdi,r12
    xor esi,esi
    call input_big_mul10_add
    jmp .Lfs_digit_start
.Lfs_round:
    mov rdi,r12
    mov esi,1
    call input_big_shift
    mov rdi,r12
    mov rsi,r13
    call input_big_cmp
    test eax,eax
    js .Lfs_trim
    jnz .Lfs_round_up
    test r15b,1
    jz .Lfs_trim
.Lfs_round_up:
    inc r15
    movabs rax,100000000000000000
    cmp dword ptr [rbp-56],17
    je .Lfs_check_carry
    mov eax,1000000000
.Lfs_check_carry:
    cmp r15,rax
    jne .Lfs_trim
    mov rax,r15
    xor edx,edx
    mov ecx,10
    div rcx
    mov r15,rax
    inc r14d
.Lfs_trim:
    mov ebx,[rbp-56]
    mov ecx,10
.Lfs_trim_loop:
    cmp ebx,1
    jbe .Lfs_render
    mov rax,r15
    xor edx,edx
    div rcx
    test rdx,rdx
    jnz .Lfs_render
    mov r15,rax
    dec ebx
    jmp .Lfs_trim_loop
.Lfs_render:
    # Render precision digits into a scratch span, then copy with a point.
    lea rsi,[rbp-1121]
    mov rax,r15
    mov r10d,ebx
    mov ecx,10
.Lfs_write_digits:
    xor edx,edx
    div rcx
    add dl,48
    dec rsi
    mov [rsi],dl
    dec r10d
    jnz .Lfs_write_digits
    lea rdi,[rbp-1184]
    cmp qword ptr [rbp-48],0
    jns .Lfs_first
    mov byte ptr [rdi],45
    inc rdi
.Lfs_first:
    mov al,[rsi]
    mov [rdi],al
    inc rsi
    inc rdi
    dec ebx
    jz .Lfs_exp
    mov byte ptr [rdi],46
    inc rdi
    mov ecx,ebx
    cld
    rep movsb
.Lfs_exp:
    mov byte ptr [rdi],101    # e
    inc rdi
    mov eax,r14d
    test eax,eax
    js .Lfs_exp_negative
    mov byte ptr [rdi],43
    jmp .Lfs_exp_sign
.Lfs_exp_negative:
    mov byte ptr [rdi],45
    neg eax
.Lfs_exp_sign:
    inc rdi
    lea rsi,[rbp-1121]
    mov ecx,10
.Lfs_exp_digits:
    xor edx,edx
    div rcx
    add dl,48
    dec rsi
    mov [rsi],dl
    test rax,rax
    jnz .Lfs_exp_digits
    lea rcx,[rbp-1121]
    sub rcx,rsi
    cld
    rep movsb
    lea rsi,[rbp-1184]
    sub rdi,rsi
    xchg rdi,rsi
    call str_from_buffer
    add rsp,1152
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
.balign 8
.Lst_true: .quad -1,4; .asciz "true"
.balign 8
.Lst_false: .quad -1,5; .asciz "false"
.balign 8
.Lst_nan: .quad -1,3; .asciz "nan"
.balign 8
.Lst_inf: .quad -1,3; .asciz "inf"
.balign 8
.Lst_ninf: .quad -1,4; .asciz "-inf"

