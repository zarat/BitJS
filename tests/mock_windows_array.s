# Linux test doubles for Win64 heap and redirected output.
# All used entry points check the Win64 stack/argument conventions.
.text
.macro ARR_CHECK
    mov rax,rsp
    and eax,15
    cmp eax,8
    jne mock_arr_fail
.endm
mock_arr_alloc:
    ARR_CHECK
    test rcx,rcx
    jnz mock_arr_fail
    test rdx,rdx
    jz mock_arr_fail
    cmp r8d,0x3000
    jne mock_arr_fail
    cmp r9d,4
    jne mock_arr_fail
    push rdi
    push rsi
    lea rsi,[rdx+4096]
    xor edi,edi
    mov edx,3
    mov r10d,0x22
    mov r8,-1
    xor r9d,r9d
    mov eax,9
    syscall
    cmp rax,-4095
    jae mock_arr_fail
    mov [rax],rsi
    add rax,4096
    inc qword ptr [rip+mock_arr_live]
    pop rsi
    pop rdi
    ret
mock_arr_free:
    ARR_CHECK
    test rcx,rcx
    jz mock_arr_fail
    test rdx,rdx
    jnz mock_arr_fail
    cmp r8d,0x8000
    jne mock_arr_fail
    push rdi
    push rsi
    lea rdi,[rcx-4096]
    mov rsi,[rdi]
    mov eax,11
    syscall
    test rax,rax
    jnz mock_arr_fail
    dec qword ptr [rip+mock_arr_live]
    js mock_arr_fail
    pop rsi
    pop rdi
    mov eax,1
    ret
mock_arr_handle:
    ARR_CHECK
    cmp ecx,-11
    je .Larr_stdout
    cmp ecx,-12
    jne mock_arr_fail
    mov eax,2
    ret
.Larr_stdout:
    mov eax,1
    ret
mock_arr_mode:
    ARR_CHECK
    xor eax,eax
    ret
mock_arr_write:
    ARR_CHECK
    cmp qword ptr [rsp+40],0
    jne mock_arr_fail
    push rdi
    push rsi
    mov edi,ecx
    mov rsi,rdx
    mov rdx,r8
    mov eax,1
    syscall
    test rax,rax
    js mock_arr_fail
    mov [r9],eax
    mov eax,1
    pop rsi
    pop rdi
    ret
mock_arr_exit:
    ARR_CHECK
    test ecx,ecx
    jnz .Larr_exit_code
    cmp qword ptr [rip+mock_arr_live],0
    jne mock_arr_fail
.Larr_exit_code:
    mov edi,ecx
    mov eax,60
    syscall
mock_arr_fail:
    mov edi,99
    mov eax,60
    syscall
.data
.balign 8
__imp_VirtualAlloc: .quad mock_arr_alloc
__imp_VirtualFree: .quad mock_arr_free
__imp_GetStdHandle: .quad mock_arr_handle
__imp_GetConsoleMode: .quad mock_arr_mode
__imp_WriteFile: .quad mock_arr_write
__imp_ExitProcess: .quad mock_arr_exit
__imp_GetLastError: .quad mock_arr_fail
__imp_ReadFile: .quad mock_arr_fail
__imp_ReadConsoleW: .quad mock_arr_fail
__imp_MultiByteToWideChar: .quad mock_arr_fail
__imp_WideCharToMultiByte: .quad mock_arr_fail
__imp_WriteConsoleW: .quad mock_arr_fail
mock_arr_live: .quad 0
