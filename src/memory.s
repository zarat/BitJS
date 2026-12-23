# Compiler-owned storage, private SysV-like ABI on both hosts.
# Vectors: pointer and allocated byte capacity. Growth doubles from one
# page, copies existing bytes and releases old mappings. No executable
# buffers. The OS reclaims live compiler memory on exit (also diagnostics).
compiler_alloc:
    test rdi,rdi
    jz compiler_capacity_error
    test rdi,rdi
    js compiler_capacity_error
    call os_alloc
    test rax,rax
    jz compiler_memory_error
    ret

# rdi=vector header, rsi=required bytes; rax=base.
vec_ensure:
    cmp rsi,[rdi+8]
    ja .Lvec_grow
    mov rax,[rdi]
    ret
.Lvec_grow:
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r13,rsi
    test r13,r13
    js compiler_capacity_error
    mov r14,[r12+8]
    test r14,r14
    jnz .Lvec_double
    mov r14d,4096
.Lvec_double:
    cmp r14,r13
    jae .Lvec_alloc
    add r14,r14
    jno .Lvec_double
    mov r14,r13          # near signed address-space boundary: exact size
.Lvec_alloc:
    mov rdi,r14
    call compiler_alloc
    mov r15,rax
    mov rcx,[r12+8]
    test rcx,rcx
    jz .Lvec_replace
    mov rsi,[r12]
    mov rdi,r15
    cld
    rep movsb
    mov rdi,[r12]
    mov rsi,[r12+8]
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Lvec_replace:
    mov [r12],r15
    mov [r12+8],r14
    mov rax,r15
    pop r15
    pop r14
    pop r13
    pop r12
    ret

# Stable records: monotonic arena, 16-byte aligned, 64 KiB allocation
# granularity (not a limit). No record relocates while references exist.
compiler_arena_alloc:
    push r12
    mov r12,rdi
    add r12,15
    jo compiler_capacity_error
    and r12,-16
    test r12,r12
    jle compiler_capacity_error
    mov rax,[rip+arena_next]
    mov rcx,[rip+arena_end]
    sub rcx,rax
    cmp rcx,r12
    jae .Lar_take
    mov edi,65536
    cmp r12,rdi
    cmova rdi,r12
    push rdi
    call compiler_alloc
    pop rcx
    add rcx,rax
    mov [rip+arena_end],rcx
.Lar_take:
    lea rcx,[rax+r12]
    mov [rip+arena_next],rcx
    pop r12
    ret

# rdi=number of source bytes already read; reserve next 64 KiB + lexer
# sentinel padding. Returns base. Source stops moving before lexing starts.
source_room:
    lea rsi,[rdi+65536+16]
    cmp rsi,rdi
    jb compiler_capacity_error
    lea rdi,[rip+source]
    jmp vec_ensure

compiler_memory_error:
    lea rdi,[rip+.Lcm_oom]
    jmp .Lcm_fail
compiler_capacity_error:
    lea rdi,[rip+.Lcm_capacity]
.Lcm_fail:
    call err_cstr
    mov edi,1
    jmp terminate
.Lcm_oom: .asciz "bitjs: error: compiler memory allocation or release failed\n"
.Lcm_capacity: .asciz "bitjs: error: size exceeds representable compiler or target address range\n"
