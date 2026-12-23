# Link the generated user section into the immutable target runtime template.
# Templates are built once with normal GNU tools when building the compiler;
# the native driver never executes them or uses external tools.
.text
.equ NB_ELF_USER,0x800000

# target 0 ELF, 1 PE; locate header records, entry and raw user section.
nb_prepare_image:
    cmp dword ptr [rip+native_target],0
    jne .Lni_pe
    lea r8,[rip+nb_elf_template]
    lea r9,[rip+nb_elf_end]
    mov [rip+nb_template],r8
    cmp dword ptr [r8],0x464c457f
    jne nb_bad
    mov r10,[r8+24] # entry VA
    mov rax,[r8+32]
    lea r11,[r8+rax]
    movzx ecx,word ptr [r8+56]
    cmp word ptr [r8+54],56
    jne nb_bad
    xor edx,edx # found entry
.Lni_elf_ph:
    test ecx,ecx
    jz .Lni_elf_check
    cmp dword ptr [r11],1
    jne .Lni_elf_next
    mov rax,[r11+16]
    cmp rax,NB_ELF_USER
    je .Lni_elf_user
    cmp r10,rax
    jb .Lni_elf_next
    add rax,[r11+32]
    cmp r10,rax
    jae .Lni_elf_next
    mov rax,r10
    sub rax,[r11+16]
    add rax,[r11+8]
    lea rax,[r8+rax+5] # _start + 5 = runtime exports
    mov [rip+nb_exports],rax
    mov rax,r10
    sub rax,NB_ELF_USER
    mov [rip+nb_runtime_delta],rax
    mov edx,1
    jmp .Lni_elf_next
.Lni_elf_user:
    mov rax,r11
    sub rax,r8
    mov [rip+nb_patch_record],rax
    mov rax,[r11+8]
    mov [rip+nb_prefix_size],rax
.Lni_elf_next:
    add r11,56
    dec ecx
    jmp .Lni_elf_ph
.Lni_elf_check:
    test edx,edx
    jz nb_bad
    jmp .Lni_copy

.Lni_pe:
    lea r8,[rip+nb_pe_template]
    lea r9,[rip+nb_pe_end]
    mov [rip+nb_template],r8
    cmp word ptr [r8],0x5a4d
    jne nb_bad
    mov eax,[r8+0x3c]
    lea r11,[r8+rax]
    lea rax,[r11+24+240]
    cmp rax,r9
    ja nb_bad
    cmp dword ptr [r11],0x4550
    jne nb_bad
    cmp word ptr [r11+4],0x8664
    jne nb_bad
    mov rax,r11
    sub rax,r8
    mov [rip+nb_pe_header],rax
    lea rsi,[r11+24] # optional header
    cmp word ptr [rsi],0x20b
    jne nb_bad
    cmp dword ptr [rsi+32],4096
    jne nb_bad
    cmp dword ptr [rsi+36],512
    jne nb_bad
    mov r10d,[rsi+16] # entry RVA
    # First section starts immediately after aligned image headers.
    mov r13d,[rsi+60] # last raw extent (initially SizeOfHeaders)
    test r13d,r13d
    jz nb_bad
    test r13d,511
    jnz nb_bad
    lea r12d,[r13d+4095]
    and r12d,-4096 # expected next virtual address
    movzx eax,word ptr [r11+20]
    cmp eax,240
    jb nb_bad
    add rsi,rax # section records
    movzx ecx,word ptr [r11+6]
    cmp ecx,2
    jb nb_bad
    cmp ecx,96
    ja nb_bad
    imul eax,ecx,40
    lea rax,[rsi+rax]
    cmp rax,r9
    ja nb_bad
    xor edx,edx # found entry
.Lni_pe_sec:
    test ecx,ecx
    jz .Lni_pe_check
    # The Windows PE spec requires ascending, adjacent, aligned image VAs.
    mov eax,[rsi+12]
    cmp eax,r12d
    jne nb_bad
    mov r14d,[rsi+8] # VirtualSize
    cmp r14d,[rsi+16]
    cmovb r14d,[rsi+16] # max(VirtualSize, SizeOfRawData)
    test r14d,r14d
    jz nb_bad
    add r14d,4095
    jc nb_bad
    and r14d,-4096
    add r12d,r14d
    jc nb_bad
    # Raw ranges may be empty (BSS); nonempty ranges are aligned,
    # ordered, nonoverlapping and entirely inside the embedded template.
    mov r14d,[rsi+16]
    test r14d,r14d
    jz .Lni_pe_name
    test r14d,511
    jnz nb_bad
    mov r15d,[rsi+20]
    test r15d,511
    jnz nb_bad
    cmp r15d,r13d
    jb nb_bad
    add r15d,r14d
    jc nb_bad
    lea rax,[r8+r15]
    cmp rax,r9
    ja nb_bad
    mov r13d,r15d
.Lni_pe_name:
    cmp dword ptr [rsi],0x736a622e # .bjs
    jne .Lni_pe_entry
    cmp dword ptr [rsi+4],0
    jne nb_bad
    cmp ecx,1 # expandable code must be the last mapped/raw section
    jne nb_bad
    cmp dword ptr [rsi+8],5
    jb nb_bad
    cmp dword ptr [rsi+16],512
    jb nb_bad
    mov eax,[rsi+36]
    and eax,0xe0000000
    cmp eax,0x60000000 # read+execute, not write
    jne nb_bad
    mov eax,[rsi+12]
    mov [rip+nb_pe_user_rva],eax
    mov rax,rsi
    sub rax,r8
    mov [rip+nb_patch_record],rax
    mov eax,[rsi+20]
    mov [rip+nb_prefix_size],rax
    jmp .Lni_pe_next
.Lni_pe_entry:
    mov eax,[rsi+12]
    cmp r10d,eax
    jb .Lni_pe_next
    add eax,[rsi+16]
    cmp r10d,eax
    jae .Lni_pe_next
    test dword ptr [rsi+36],0x20000000
    jz nb_bad
    mov eax,r10d
    sub eax,[rsi+12]
    add eax,[rsi+20]
    lea rax,[r8+rax+5]
    mov [rip+nb_exports],rax
    mov edx,1
.Lni_pe_next:
    add rsi,40
    dec ecx
    jmp .Lni_pe_sec
.Lni_pe_check:
    test edx,edx
    jz nb_bad
    cmp r12d,[r11+24+56] # template SizeOfImage
    jne nb_bad
    mov ecx,[rip+nb_pe_user_rva]
    test ecx,ecx
    jz nb_bad
    mov eax,r10d
    sub rax,rcx
    mov [rip+nb_runtime_delta],rax
.Lni_copy:
    mov rcx,[rip+nb_prefix_size]
    test rcx,rcx
    jz nb_bad
    mov rax,r9
    sub rax,r8
    cmp rcx,rax
    jae nb_bad
    push rcx
    push r8
    lea rdi,[rip+nb_image]
    lea rsi,[rcx+4096]
    call vec_ensure
    pop rsi
    pop rcx
    mov rdi,rax
    cld
    rep movsb
    mov [rip+nb_code_start],rdi
    ret

nb_finish_image:
    mov r8,[rip+nb_image]
    mov rax,[rip+nb_code_size]
    mov rcx,[rip+nb_patch_record]
    lea r9,[r8+rcx]
    cmp dword ptr [rip+native_target],0
    jne .Lnf_pe
    # ELF program header user segment; keep all regular runtime permissions.
    mov [r9+32],rax
    mov [r9+40],rax
    # No stale section/symbol table referring to the original template tail.
    mov qword ptr [r8+40],0
    mov word ptr [r8+58],0
    mov word ptr [r8+60],0
    mov word ptr [r8+62],0
    jmp .Lnf_size
.Lnf_pe:
    mov [r9+8],eax # VirtualSize
    lea edx,[eax+4095]
    and edx,-4096
    add edx,[rip+nb_pe_user_rva]
    mov rcx,[rip+nb_pe_header]
    lea r10,[r8+rcx]
    lea r11,[r10+24]
    mov [r11+56],edx # SizeOfImage
    # Strip original COFF symbol table and clear optional checksum.
    mov qword ptr [r10+12],0
    mov dword ptr [r11+64],0
    lea edx,[eax+511]
    and edx,-512
    mov ecx,[r9+16]
    sub [r11+4],ecx
    add [r11+4],edx
    mov [r9+16],edx
    # Zero trailing padding before publishing.
    mov rdi,[rip+nb_code_start]
    add rdi,rax
    mov ecx,edx
    sub ecx,eax
    xor eax,eax
    rep stosb
    mov eax,edx
.Lnf_size:
    add rax,[rip+nb_prefix_size]
    mov [rip+nb_image_size],rax
    ret

.include "src/runtime_linker.s"

# Runtime templates are immutable bytes in a read-only non-executable section.
.ifdef COFF_BOOTSTRAP
.section .rdata,"dr"
.include "runtime/native_templates.inc"
.else
.section .rodata,"a"
.balign 8
nb_elf_template:
    .incbin "build/native/linux-x86_64/runtime.bin"
nb_elf_end:
.balign 8
nb_pe_template:
    .incbin "build/native/windows-x86_64/runtime.bin"
nb_pe_end:
.include "build/native/linux-x86_64/runtime-meta.inc"
.include "build/native/windows-x86_64/runtime-meta.inc"
.endif

.bss
.balign 8
nb_template: .quad 0
nb_prefix_size: .quad 0
nb_exports: .quad 0
nb_runtime_delta: .quad 0
nb_patch_record: .quad 0
nb_pe_header: .quad 0
nb_pe_user_rva: .long 0
.balign 8
nb_code_start: .quad 0
nb_image_size: .quad 0
.balign 16
nb_image: .zero 16
