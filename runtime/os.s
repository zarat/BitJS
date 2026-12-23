# Internal OS API; SysV-like private register convention.
# read_input(rdi=buffer,rsi=capacity): rax=count, negative on failure.
# write_out/err(rdi=bytes,rsi=count): all bytes or terminate with code 74.
# terminate(edi=exit code): noreturn.
.if WINDOWS
.ifdef RUNTIME_LINK_PARTS
    RT_PART read_input
.endif
read_input:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    push r15
    and rsp,-16
    sub rsp,48
    mov r12,rdi
    mov r13,rsi
    xor r14d,r14d
    mov ecx,-10
    call [rip+__imp_GetStdHandle]
    mov r15,rax
.Lwr_read:
    test r13,r13
    jz .Lwr_done
    mov rcx,r15
    lea rdx,[r12+r14]
    mov r8,r13
    lea r9,[rsp+40]
    mov qword ptr [rsp+32],0
    call [rip+__imp_ReadFile]
    test eax,eax
    jz .Lwr_error
    mov eax,[rsp+40]
    test eax,eax
    jz .Lwr_done
    add r14,rax
    sub r13,rax
    jmp .Lwr_read
.Lwr_error:
    call [rip+__imp_GetLastError]
    cmp eax,109
    je .Lwr_done
    cmp eax,38
    je .Lwr_done
    mov rax,-1
    jmp .Lwr_restore
.Lwr_done:
    mov rax,r14
.Lwr_restore:
    lea rsp,[rbp-32]
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART write_out
.endif
write_out:
    mov edx,-11
    jmp write_handle
write_err:
    mov edx,-12
write_handle:
    push rbp
    mov rbp,rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    and rsp,-16
    sub rsp,1120
    mov r12,rdi
    mov r13,rsi
    test r13,r13
    jz .Lww_done
    mov ecx,edx
    call [rip+__imp_GetStdHandle]
    mov r14,rax
    mov rcx,r14
    lea rdx,[rsp+64]
    call [rip+__imp_GetConsoleMode]
    test eax,eax
    jz .Lww
    # Console: convert complete UTF-8 scalar sequences to UTF-16.
.Lwc_chunk:
    test r13,r13
    jz .Lww_done
    mov r15,r13
    cmp r15,512
    jbe .Lwc_convert
    mov r15d,512
.Lwc_boundary:
    mov al,[r12+r15]
    and al,0xc0
    cmp al,0x80
    jne .Lwc_convert
    dec r15
    jnz .Lwc_boundary
    jmp .Lio_error
.Lwc_convert:
    mov ecx,65001
    mov edx,8
    mov r8,r12
    mov r9,r15
    lea rax,[rsp+96]
    mov [rsp+32],rax
    mov qword ptr [rsp+40],512
    call [rip+__imp_MultiByteToWideChar]
    test eax,eax
    jle .Lio_error
    mov ebx,eax
    lea rdi,[rsp+96]
.Lwc_write:
    mov rcx,r14
    mov rdx,rdi
    mov r8d,ebx
    lea r9,[rsp+64]
    mov qword ptr [rsp+32],0
    call [rip+__imp_WriteConsoleW]
    test eax,eax
    jz .Lio_error
    mov eax,[rsp+64]
    test eax,eax
    jz .Lio_error
    cmp eax,ebx
    ja .Lio_error
    lea rdi,[rdi+rax*2]
    sub ebx,eax
    jnz .Lwc_write
    add r12,r15
    sub r13,r15
    jmp .Lwc_chunk
    # Pipe or file: identical UTF-8 byte stream to Linux.
.Lww:
    test r13,r13
    jz .Lww_done
    mov rcx,r14
    mov rdx,r12
    mov r8,r13
    cmp r8,1048576
    jbe .Lww_chunk_ready
    mov r8d,1048576
.Lww_chunk_ready:
    lea r9,[rsp+64]
    mov qword ptr [rsp+32],0
    call [rip+__imp_WriteFile]
    test eax,eax
    jz .Lio_error
    mov eax,[rsp+64]
    test eax,eax
    jz .Lio_error
    add r12,rax
    sub r13,rax
    jmp .Lww
.Lww_done:
    lea rsp,[rbp-40]
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART terminate
.endif
terminate:
    and rsp,-16
    sub rsp,32
    mov ecx,edi
    call [rip+__imp_ExitProcess]
    ud2
.else
.ifdef RUNTIME_LINK_PARTS
    RT_PART read_input
.endif
read_input:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,rsi
    xor r14d,r14d
.Llr:
    test r13,r13
    jz .Llr_done
    xor eax,eax
    xor edi,edi
    lea rsi,[r12+r14]
    mov rdx,r13
    syscall
    cmp rax,-4
    je .Llr
    test rax,rax
    js .Llr_exit
    jz .Llr_done
    add r14,rax
    sub r13,rax
    jmp .Llr
.Llr_done:
    mov rax,r14
.Llr_exit:
    pop r14
    pop r13
    pop r12
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART write_out
.endif
write_out:
    mov edx,1
    jmp write_handle
write_err:
    mov edx,2
write_handle:
    mov r8,rdi
    mov r9,rsi
    mov rdi,rdx
.Llw:
    test r9,r9
    jz .Llw_done
    mov eax,1
    mov rsi,r8
    mov rdx,r9
    syscall
    cmp rax,-4
    je .Llw
    test rax,rax
    jle .Lio_error
    add r8,rax
    sub r9,rax
    jmp .Llw
.Llw_done:
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART terminate
.endif
terminate:
    mov eax,60
    syscall
    ud2
.endif
.Lio_error:
    mov edi,74
    jmp terminate
