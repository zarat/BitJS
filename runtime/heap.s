# Private OS allocation backend, page-based, no libc.
# os_alloc(rdi=size): rax=RW allocation or zero; os_free(rdi=ptr,rsi=size):
# rax=0 success, nonzero failure. Never used with static string literals.
.if WINDOWS
.ifdef RUNTIME_LINK_PARTS
    RT_PART os_alloc
.endif
os_alloc:
    push rbp
    mov rbp,rsp
    and rsp,-16
    sub rsp,32
    mov rdx,rdi
    xor ecx,ecx
    mov r8d,0x3000              # MEM_RESERVE | MEM_COMMIT
    mov r9d,4                   # PAGE_READWRITE
    call [rip+__imp_VirtualAlloc]
    leave
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART os_free
.endif
os_free:
    push rbp
    mov rbp,rsp
    and rsp,-16
    sub rsp,32
    mov rcx,rdi
    xor edx,edx
    mov r8d,0x8000              # MEM_RELEASE (size must be zero)
    call [rip+__imp_VirtualFree]
    test eax,eax
    setz al
    movzx eax,al
    leave
    ret
.else
.ifdef RUNTIME_LINK_PARTS
    RT_PART os_alloc
.endif
os_alloc:
    mov rsi,rdi
    xor edi,edi
    mov edx,3                   # PROT_READ|PROT_WRITE
    mov r10d,0x22               # MAP_PRIVATE|MAP_ANONYMOUS
    mov r8,-1
    xor r9d,r9d
    mov eax,9
    syscall
    cmp rax,-4095
    jae .Lheap_alloc_fail
    ret
.Lheap_alloc_fail:
    xor eax,eax
    ret
.ifdef RUNTIME_LINK_PARTS
    RT_PART os_free
.endif
os_free:
    mov eax,11
    syscall
    ret
.endif

# Probe every stack guard page before a generated function reserves its frame.
# eax = aligned frame bytes; all arguments already live on the caller's stack.
# Keep the tiny, frequently called probe within a cache line independently
# of export-table size and cold runtime routine growth.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_stack_probe
.endif
.balign 64
bjs_stack_probe:
    test eax,eax
    jz .Lprobe_done
    lea rdx,[rsp+8]
    sub rdx,rax
    cmp eax,4096
    ja .Lprobe_large
    # For small frames only the endpoint can be on a new page. Same guard access,
    # no loop setup or taken branch on the common path.
    test byte ptr [rdx],0
    ret
.Lprobe_large:
    lea rcx,[rsp+8]
.Lprobe_page:
    sub rcx,4096
    cmp rcx,rdx
    jbe .Lprobe_last
    test byte ptr [rcx],0
    jmp .Lprobe_page
.Lprobe_last:
    test byte ptr [rdx],0
.Lprobe_done:
    ret
