# Linux test harness for runtime/input.s with WINDOWS=1.
# Mock Win32 input APIs assert Microsoft x64 ABI and verify real split
# UTF-16 buffers before returning Python-generated UTF-8 test data.
.intel_syntax noprefix
.text
.global _start
.macro CHECK_ALIGN
    mov rax,rsp
    and eax,15
    cmp eax,8
    jne mock_fail
.endm
_start:
    and rsp,-16
    mov byte ptr [rip+mock_console],1
    call mock_echo
    cmp dword ptr [rip+mock_read_index],FIXTURE_READS
    jne mock_fail
    cmp dword ptr [rip+mock_convert_index],FIXTURE_CONVERTS
    jne mock_fail
    mov byte ptr [rip+mock_console],0
    mov byte ptr [rip+input_eof],0
    mov qword ptr [rip+input_pos],0
    mov qword ptr [rip+input_len],0
    call mock_echo
    xor edi,edi
    jmp terminate
mock_echo:
    call input_scalar
    test rax,rax
    js .Lmock_done
    sub rsp,8
    mov rdi,rsp
    call input_encode
    mov edx,eax
    mov rsi,rsp
    mov edi,1
    mov eax,1
    syscall
    cmp rax,rdx
    jne mock_fail
    add rsp,8
    jmp mock_echo
.Lmock_done:
    ret

mock_handle:
    CHECK_ALIGN
    cmp ecx,-10
    jne mock_fail
    mov eax,1
    ret
mock_mode:
    CHECK_ALIGN
    cmp ecx,1
    jne mock_fail
    mov dword ptr [rdx],7
    movzx eax,byte ptr [rip+mock_console]
    ret
mock_read_console:
    CHECK_ALIGN
    cmp byte ptr [rip+mock_console],1
    jne mock_fail
    cmp ecx,1
    jne mock_fail
    cmp qword ptr [rsp+40],0
    jne mock_fail
    mov eax,[rip+input_pending]
    lea r10,[rip+input_wide_buffer]
    lea r10,[r10+rax*2]
    cmp rdx,r10
    jne mock_fail
    add eax,r8d
    cmp eax,512
    jne mock_fail
    mov r10d,[rip+mock_read_index]
    cmp r10d,FIXTURE_READS
    jae mock_fail
    inc dword ptr [rip+mock_read_index]
    lea r11,[rip+fixture_read_table]
    lea r11,[r11+r10*8]
    mov r10d,[r11+4]
    cmp r10d,r8d
    ja mock_fail
    mov [r9],r10d
    push rdi
    push rsi
    mov rdi,rdx
    lea rsi,[rip+fixture_console_data]
    mov eax,[r11]
    add rsi,rax
    lea rcx,[r10*2]
    cld
    rep movsb
    pop rsi
    pop rdi
    mov eax,1
    ret
mock_wide_to_utf8:
    CHECK_ALIGN
    cmp byte ptr [rip+mock_console],1
    jne mock_fail
    cmp ecx,65001
    jne mock_fail
    cmp edx,0x80
    jne mock_fail
    lea rax,[rip+input_wide_buffer]
    cmp r8,rax
    jne mock_fail
    lea rax,[rip+input_buffer]
    cmp [rsp+40],rax
    jne mock_fail
    cmp qword ptr [rsp+48],4096
    jne mock_fail
    cmp qword ptr [rsp+56],0
    jne mock_fail
    cmp qword ptr [rsp+64],0
    jne mock_fail
    mov r10d,[rip+mock_convert_index]
    cmp r10d,FIXTURE_CONVERTS
    jae mock_fail
    inc dword ptr [rip+mock_convert_index]
    shl r10,4
    lea r11,[rip+fixture_convert_table]
    add r11,r10
    cmp r9d,[r11+4]
    jne mock_fail
    push rdi
    push rsi
    mov rsi,r8
    lea rdi,[rip+fixture_console_data]
    mov eax,[r11]
    add rdi,rax
    lea rcx,[r9*2]
    cld
    repe cmpsb
    jne mock_fail
    lea rdi,[rip+input_buffer]
    lea rsi,[rip+fixture_utf8]
    mov eax,[r11+8]
    add rsi,rax
    mov r10d,[r11+12]
    mov ecx,r10d
    rep movsb
    mov eax,r10d
    pop rsi
    pop rdi
    ret
mock_read_file:
    CHECK_ALIGN
    cmp byte ptr [rip+mock_console],0
    jne mock_fail
    cmp ecx,1
    jne mock_fail
    cmp r8d,4096
    jne mock_fail
    cmp qword ptr [rsp+40],0
    jne mock_fail
    mov r10,[rip+mock_file_pos]
    mov r11,fixture_file_end-fixture_file
    sub r11,r10
    jz .Lmock_pipe_eof
    cmp r11,3
    jbe 1f
    mov r11d,3 # split UTF-8 scalars across mock ReadFile calls
1:  mov [r9],r11d
    add [rip+mock_file_pos],r11
    push rdi
    push rsi
    mov rdi,rdx
    lea rsi,[rip+fixture_file]
    add rsi,r10
    mov rcx,r11
    cld
    rep movsb
    pop rsi
    pop rdi
    mov eax,1
    ret
.Lmock_pipe_eof:
    xor eax,eax
    ret
mock_last_error:
    CHECK_ALIGN
    mov eax,109 # ERROR_BROKEN_PIPE
    ret
# fixture does not allocate strings; a call would fail test.
str_from_buffer:
    jmp mock_fail
write_err:
    mov rdx,rsi
    mov rsi,rdi
    mov edi,2
    mov eax,1
    syscall
    ret
terminate:
    mov eax,60
    syscall
mock_fail:
    mov edi,99
    jmp terminate
.data
.balign 8
__imp_GetStdHandle: .quad mock_handle
__imp_GetConsoleMode: .quad mock_mode
__imp_ReadConsoleW: .quad mock_read_console
__imp_WideCharToMultiByte: .quad mock_wide_to_utf8
__imp_ReadFile: .quad mock_read_file
__imp_GetLastError: .quad mock_last_error
mock_file_pos: .quad 0
mock_read_index: .long 0
mock_convert_index: .long 0
mock_console: .byte 0
