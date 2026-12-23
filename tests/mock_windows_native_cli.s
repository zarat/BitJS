# Linux-only test fixture for Windows CLI ABI plumbing. These are mocks, NOT
# a PE loader, Wine or Windows. Paths and command line in the fixture are ASCII.
.text
.ifndef MOCK_MOVE_FAILURES
.equ MOCK_MOVE_FAILURES,0
.endif
.ifndef MOCK_MOVE_ERROR
.equ MOCK_MOVE_ERROR,32
.endif
.ifndef MOCK_EXPECT_MOVES
.equ MOCK_EXPECT_MOVES,-1
.endif
.ifndef MOCK_EXPECT_SLEEPS
.equ MOCK_EXPECT_SLEEPS,-1
.endif
.macro MOCK name
mock_\name:
    mov rax,rsp
    and eax,15
    cmp eax,8
    jne mock_fail
.endm
mock_fail:
    mov edi,99
    mov eax,60
    syscall
    ud2
MOCK GetCommandLineW
    lea rax,[rip+mock_cmdline]
    ret
MOCK GetStdHandle
    xor eax,eax
    cmp ecx,-10
    je 1f
    mov eax,1
    cmp ecx,-11
    je 1f
    mov eax,2
1:  ret
MOCK GetConsoleMode
    xor eax,eax
    ret
MOCK GetLastError
    mov eax,[rip+mock_last_error]
    ret
MOCK ExitProcess
.if MOCK_EXPECT_MOVES >= 0
    cmp dword ptr [rip+mock_moves],MOCK_EXPECT_MOVES
    jne mock_fail
.endif
.if MOCK_EXPECT_SLEEPS >= 0
    cmp dword ptr [rip+mock_sleeps],MOCK_EXPECT_SLEEPS
    jne mock_fail
.endif
    mov edi,ecx
    mov eax,60
    syscall
    ud2
MOCK GetCurrentProcessId
    push rdi
    push rsi
    mov eax,39
    syscall
    pop rsi
    pop rdi
    ret
MOCK CloseHandle
    push rdi
    push rsi
    mov edi,ecx
    mov eax,3
    syscall
    test eax,eax
    setz al
    movzx eax,al
    pop rsi
    pop rdi
    ret
MOCK WideCharToMultiByte
    cmp ecx,65001
    jne mock_fail
    cmp r9d,-1
    jne mock_fail
    mov r10,[rsp+40]
    mov r11,[rsp+48]
    xor eax,eax
1:  cmp rax,r11
    jae mock_fail
    movzx ecx,word ptr [r8+rax*2]
    cmp ecx,127
    ja mock_fail
    mov [r10+rax],cl
    inc eax
    test ecx,ecx
    jnz 1b
    ret
MOCK MultiByteToWideChar
    cmp ecx,65001
    jne mock_fail
    cmp r9d,-1
    jne mock_fail
    mov r10,[rsp+40]
    mov r11,[rsp+48]
    xor eax,eax
1:  cmp rax,r11
    jae mock_fail
    movzx ecx,byte ptr [r8+rax]
    cmp ecx,127
    ja mock_fail
    mov [r10+rax*2],cx
    inc eax
    test ecx,ecx
    jnz 1b
    ret
MOCK CreateFileW
    mov eax,edx
    mov r10d,[rsp+40] # creation disposition
    push rdi
    push rsi
    mov r8,rcx
    lea r9,[rip+mock_path1]
    xor ecx,ecx
1:  movzx edx,word ptr [r8+rcx*2]
    cmp edx,127
    ja mock_fail
    mov [r9+rcx],dl
    inc ecx
    test edx,edx
    jnz 1b
    mov rdi,r9
    xor esi,esi
    cmp r10d,3 # OPEN_EXISTING
    je 2f
    cmp r10d,1 # CREATE_NEW
    jne mock_fail
    cmp eax,0x40000000
    jne mock_fail
    mov esi,0xc1
2:  mov edx,0755
    mov eax,2
    syscall
    test rax,rax
    jns 3f
    mov dword ptr [rip+mock_last_error],3 # missing path
    cmp rax,-17 # EEXIST
    jne 4f
    mov dword ptr [rip+mock_last_error],80 # ERROR_FILE_EXISTS
4:  mov rax,-1
3:  pop rsi
    pop rdi
    ret
MOCK GetFileInformationByHandle
    push rdi
    push rsi
    mov r8,rdx
    mov rdi,rcx
    lea rsi,[rip+mock_stat]
    mov eax,5
    syscall
    test rax,rax
    js 1f
    mov dword ptr [r8],0x80
    mov eax,[rip+mock_stat]
    mov [r8+28],eax
    mov rax,[rip+mock_stat+8]
    mov [r8+44],rax
    mov eax,1
    pop rsi
    pop rdi
    ret
1:  xor eax,eax
    pop rsi
    pop rdi
    ret
MOCK ReadFile
    push rdi
    push rsi
    mov r10,r9
    mov rdi,rcx
    mov rsi,rdx
    mov rdx,r8
    xor eax,eax
    syscall
    test rax,rax
    js 1f
    mov [r10],eax
    mov eax,1
    pop rsi
    pop rdi
    ret
1:  xor eax,eax
    pop rsi
    pop rdi
    ret
MOCK WriteFile
    push rdi
    push rsi
    mov r10,r9
    mov rdi,rcx
    mov rsi,rdx
    mov rdx,r8
    mov eax,1
    syscall
    test rax,rax
    js 1f
    mov [r10],eax
    mov eax,1
    pop rsi
    pop rdi
    ret
1:  xor eax,eax
    pop rsi
    pop rdi
    ret
MOCK WriteConsoleW
    jmp mock_fail # no real console in this fixture
MOCK Sleep
    # No actual waiting in the fixture. Verify exact bounded backoff.
    mov eax,50
    mov edx,ecx
    mov ecx,[rip+mock_sleeps]
    shl eax,cl
    cmp eax,edx
    jne mock_fail
    inc dword ptr [rip+mock_sleeps]
    ret
MOCK MoveFileExW
    inc dword ptr [rip+mock_moves]
.if MOCK_MOVE_FAILURES > 0
    cmp dword ptr [rip+mock_moves],MOCK_MOVE_FAILURES
    ja 9f
    mov dword ptr [rip+mock_last_error],MOCK_MOVE_ERROR
    xor eax,eax
    ret
9:
.endif
    push rdi
    push rsi
    cmp r8d,9
    jne mock_fail
    lea r8,[rip+mock_path1]
    lea r9,[rip+mock_path2]
    xor eax,eax
1:  movzx r10d,word ptr [rcx+rax*2]
    cmp r10d,127
    ja mock_fail
    mov [r8+rax],r10b
    inc eax
    test r10d,r10d
    jnz 1b
    xor eax,eax
2:  movzx r10d,word ptr [rdx+rax*2]
    cmp r10d,127
    ja mock_fail
    mov [r9+rax],r10b
    inc eax
    test r10d,r10d
    jnz 2b
    mov rdi,r8
    mov rsi,r9
    mov eax,82
    syscall
    test eax,eax
    setz al
    movzx eax,al
    pop rsi
    pop rdi
    ret
MOCK DeleteFileW
    push rdi
    push rsi
    lea r8,[rip+mock_path1]
    xor eax,eax
1:  movzx edx,word ptr [rcx+rax*2]
    cmp edx,127
    ja mock_fail
    mov [r8+rax],dl
    inc eax
    test edx,edx
    jnz 1b
    mov rdi,r8
    mov eax,87
    syscall
    mov dword ptr [rip+mock_last_error],999 # deliberately clobber last error
    test eax,eax
    setz al
    movzx eax,al
    pop rsi
    pop rdi
    ret
MOCK VirtualAlloc
    test rcx,rcx
    jnz mock_fail
    test rdx,rdx
    jz mock_fail
    cmp r8d,0x3000
    jne mock_fail
    cmp r9d,4
    jne mock_fail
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
    jae mock_fail
    mov [rax],rsi
    add rax,4096
    pop rsi
    pop rdi
    ret
MOCK VirtualFree
    test rcx,rcx
    jz mock_fail
    test rdx,rdx
    jnz mock_fail
    cmp r8d,0x8000
    jne mock_fail
    push rdi
    push rsi
    lea rdi,[rcx-4096]
    mov rsi,[rdi]
    mov eax,11
    syscall
    test rax,rax
    jnz mock_fail
    pop rsi
    pop rdi
    mov eax,1
    ret
.data
.balign 8
.macro MOCK_IMPORT name
__imp_\name: .quad mock_\name
.endm
MOCK_IMPORT VirtualAlloc
MOCK_IMPORT VirtualFree
MOCK_IMPORT GetCommandLineW
MOCK_IMPORT GetStdHandle
MOCK_IMPORT GetConsoleMode
MOCK_IMPORT GetLastError
MOCK_IMPORT ExitProcess
MOCK_IMPORT GetCurrentProcessId
MOCK_IMPORT CloseHandle
MOCK_IMPORT WideCharToMultiByte
MOCK_IMPORT MultiByteToWideChar
MOCK_IMPORT CreateFileW
MOCK_IMPORT GetFileInformationByHandle
MOCK_IMPORT ReadFile
MOCK_IMPORT WriteFile
MOCK_IMPORT WriteConsoleW
MOCK_IMPORT MoveFileExW
MOCK_IMPORT Sleep
MOCK_IMPORT DeleteFileW
mock_last_error: .long 109
.bss
mock_moves: .zero 4
mock_sleeps: .zero 4
.balign 8
mock_stat: .zero 256
mock_path1: .zero 4096
mock_path2: .zero 4096
