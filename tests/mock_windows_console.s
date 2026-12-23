# Linux executable test fixture for the actual Windows OS wrapper.
# Each substitute function follows the Microsoft x64 argument convention.
# This tests branches/argument placement/chunk boundaries, not Windows APIs.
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
    lea rdi,[rip+fixture_utf8]
    mov esi,fixture_utf8_end-fixture_utf8
    call write_out
    cmp dword ptr [rip+mock_chunk],FIXTURE_CHUNKS
    jne mock_fail
    mov byte ptr [rip+mock_console],0
    lea rdi,[rip+fixture_utf8]
    mov esi,fixture_utf8_end-fixture_utf8
    call write_out
    xor edi,edi
    jmp terminate

mock_handle:
    CHECK_ALIGN
    cmp ecx,-11
    jne mock_fail
    mov eax,1
    ret
mock_mode:
    CHECK_ALIGN
    cmp rcx,1
    jne mock_fail
    mov dword ptr [rdx],1
    movzx eax,byte ptr [rip+mock_console]
    ret
mock_convert:
    CHECK_ALIGN
    cmp byte ptr [rip+mock_console],1
    jne mock_fail
    cmp ecx,65001
    jne mock_fail
    cmp edx,8
    jne mock_fail
    cmp dword ptr [rsp+48],512
    jne mock_fail
    mov r10d,[rip+mock_chunk]
    cmp r10d,FIXTURE_CHUNKS
    jae mock_fail
    inc dword ptr [rip+mock_chunk]
    shl r10,4
    lea r11,[rip+fixture_chunks]
    add r11,r10
    lea rax,[rip+fixture_utf8]
    mov r10d,[r11]
    add rax,r10
    cmp rax,r8
    jne mock_fail
    cmp r9d,[r11+4]
    jne mock_fail
    mov rax,[rsp+40]  # UTF-16 destination
    push rdi
    push rsi
    mov rdi,rax
    lea rsi,[rip+fixture_utf16]
    mov r10d,[r11+8]
    add rsi,r10
    mov r10d,[r11+12] # UTF-16 code units
    lea rcx,[r10*2]
    rep movsb
    mov eax,r10d
    pop rsi
    pop rdi
    ret
mock_console_write:
    CHECK_ALIGN
    cmp byte ptr [rip+mock_console],1
    jne mock_fail
    cmp rcx,1
    jne mock_fail
    cmp qword ptr [rsp+40],0
    jne mock_fail
    mov r10d,r8d
    cmp r10d,19
    jbe 1f
    mov r10d,19 # intentionally simulate partial WriteConsoleW
1:  mov [r9],r10d
    lea r8,[r10*2]
    jmp mock_write_raw
mock_file_write:
    CHECK_ALIGN
    cmp byte ptr [rip+mock_console],0
    jne mock_fail
    cmp rcx,1
    jne mock_fail
    cmp qword ptr [rsp+40],0
    jne mock_fail
    mov r10d,r8d
    cmp r10d,31
    jbe 1f
    mov r10d,31 # intentionally simulate partial WriteFile
1:  mov [r9],r10d
    mov r8,r10
mock_write_raw:
    push rdi
    push rsi
    mov rsi,rdx
    mov rdx,r8
    mov edi,1
    mov eax,1
    syscall
    cmp rax,rdx
    jne mock_fail
    pop rsi
    pop rdi
    mov eax,1
    ret
mock_exit:
    CHECK_ALIGN
    mov edi,ecx
    mov eax,60
    syscall
mock_fail:
    mov edi,99
    mov eax,60
    syscall
.data
.balign 8
__imp_GetStdHandle: .quad mock_handle
__imp_GetConsoleMode: .quad mock_mode
__imp_MultiByteToWideChar: .quad mock_convert
__imp_WriteConsoleW: .quad mock_console_write
__imp_WriteFile: .quad mock_file_write
__imp_ExitProcess: .quad mock_exit
__imp_ReadFile: .quad mock_fail
__imp_GetLastError: .quad mock_fail
mock_chunk: .long 0
mock_console: .byte 0
