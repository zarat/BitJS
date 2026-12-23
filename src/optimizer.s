# Native -O1 peephole pass. Input is complete frontend assembly body, with
# symbolic labels; compact in place. All rewrites are strictly line-local
# or exact adjacent instruction sequences, preserving registers and flags.
# Code/data directives and labels are copied unchanged; no cross-block motion.
# This is a deliberately small, closed-world optimizer, not a typed IR.

native_peephole:
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov r12,[rip+output]       # read cursor
    mov r13,r12                # write cursor <= read cursor
    mov r14,[rip+out_ptr]
    cld
.Lopt_loop:
    cmp r12,r14
    jae .Lopt_done
    cmp byte ptr [r12],32
    jne .Lopt_copy_line
    mov rdi,r12
    lea rsi,[rip+.Lopt_restore_pair]
    call nb_prefix
    test rax,rax
    jnz .Lopt_skip
    mov rdi,r12
    lea rsi,[rip+.Lopt_restore_low]
    call nb_prefix
    test rax,rax
    jnz .Lopt_skip
    # Binary LHS save + immediate RHS + register shuffle:
    # push rax; movabs rax,N; mov rcx,rax; pop rax => mov[abs] rcx,N.
    mov rdi,r12
    lea rsi,[rip+.Lopt_rhs_imm]
    call nb_prefix
    test rax,rax
    jz .Lopt_frame_rhs
    mov r15,rax
    mov rdi,rax
    call nb_uint
    mov rbx,rax
    push rdx
    mov rdi,rdx
    lea rsi,[rip+.Lopt_rhs_suffix]
    call nb_prefix
    pop rdx
    test rax,rax
    jz .Lopt_single_imm
    mov r12,rax
    lea rsi,[rip+.Lopt_imm_rcx64]
    mov ecx,.Lopt_imm_rcx64_end-.Lopt_imm_rcx64
    mov eax,ebx
    cmp rax,rbx
    jne .Lopt_write_imm
    lea rsi,[rip+.Lopt_imm_rcx32]
    mov ecx,.Lopt_imm_rcx32_end-.Lopt_imm_rcx32
    jmp .Lopt_write_imm
# Direct frame RHS: preserve RAX (left operand), load the RHS directly
# into RCX and preserve the high lane in RDX. No flags or other registers
# change, and the balanced temporary stack pair is removed.
.Lopt_frame_rhs:
    mov rdi,r12
    lea rsi,[rip+.Lopt_rhs_frame]
    call nb_prefix
    test rax,rax
    jz .Lopt_single_imm
    mov r15,rax
    mov rdi,rax
    call nb_uint
    push rdx
    mov rdi,rdx
    lea rsi,[rip+.Lopt_frame_suffix]
    call nb_prefix
    pop rdx
    test rax,rax
    jnz .Lopt_frame_emit
    mov rdi,rdx
    lea rsi,[rip+.Lopt_frame_high]
    call nb_prefix
    test rax,rax
    jz .Lopt_single_imm
    mov rdi,rax
    call nb_uint
    push rdx
    mov rdi,rdx
    lea rsi,[rip+.Lopt_frame_suffix]
    call nb_prefix
    pop rdx
    test rax,rax
    jz .Lopt_single_imm
.Lopt_frame_emit:
    mov r12,rax
    mov rdi,r13
    lea rsi,[rip+.Lopt_frame_rcx]
    mov ecx,.Lopt_frame_rcx_end-.Lopt_frame_rcx
    rep movsb
    mov rsi,r15
    lea rcx,[rdx+2]
    sub rcx,rsi
    rep movsb
    mov r13,rdi
    jmp .Lopt_loop
.Lopt_single_imm:
    # A zero-extending r32 immediate is exactly equivalent for [0,2^32).
    # MOV (not XOR) preserves condition flags.
    mov rdi,r12
    lea rsi,[rip+.Lopt_imm_rax64]
    call nb_prefix
    test rax,rax
    jz .Lopt_copy_line
    mov r15,rax
    mov rdi,rax
    call nb_uint
    cmp byte ptr [rdx],10
    jne .Lopt_copy_line
    mov ecx,eax
    cmp rax,rcx
    jne .Lopt_copy_line
    lea r12,[rdx+1]
    lea rsi,[rip+.Lopt_imm_rax32]
    mov ecx,.Lopt_imm_rax32_end-.Lopt_imm_rax32
.Lopt_write_imm:
    # Replacements never grow. In-place copy leaves unread bytes untouched.
    mov rdi,r13
    rep movsb
    mov rsi,r15
    mov rcx,rdx
    sub rcx,rsi
    rep movsb
    mov al,10
    stosb
    mov r13,rdi
    jmp .Lopt_loop
.Lopt_skip:
    mov r12,rax
    jmp .Lopt_loop
.Lopt_copy_line:
    mov rsi,r12
.Lopt_find_eol:
    cmp r12,r14
    jae .Lopt_copy_span
    mov al,[r12]
    inc r12
    cmp al,10
    jne .Lopt_find_eol
.Lopt_copy_span:
    mov rcx,r12
    sub rcx,rsi
    xor r15d,r15d
    # Match exactly "    jmp .LB<digits>\n". No indirect/relative
    # jumps, calls, conditional jumps, or assembler directives.
    cmp rcx,13
    jb .Lopt_copy_regular
    movabs rax,0x20706d6a20202020
    cmp [rsi],rax
    jne .Lopt_copy_regular
    cmp word ptr [rsi+8],0x4c2e
    jne .Lopt_copy_regular
    cmp byte ptr [rsi+10],'B'
    jne .Lopt_copy_regular
    lea rdx,[rsi+11]
.Lopt_jump_digits:
    mov al,[rdx]
    cmp al,'0'
    jb .Lopt_jump_end
    cmp al,'9'
    ja .Lopt_copy_regular
    inc rdx
    cmp rdx,r12
    jae .Lopt_copy_regular
    jmp .Lopt_jump_digits
.Lopt_jump_end:
    cmp al,10
    jne .Lopt_copy_regular
    lea rax,[r12-1]
    cmp rdx,rax
    jne .Lopt_copy_regular
    cmp byte ptr [rsi+11],10
    je .Lopt_copy_regular
    mov r15d,1
.Lopt_copy_regular:
    mov rdi,r13
    rep movsb
    mov r13,rdi
    test r15d,r15d
    jz .Lopt_loop
    # Following instructions are unreachable until any entry label.
    # Only skip indented lowercase-mnemonic lines without any colon.
    # Stop on data directives, labels, comments or unknown layout.
.Lopt_dead_next:
    mov rax,r14
    sub rax,r12
    cmp rax,5
    jb .Lopt_loop
    cmp dword ptr [r12],0x20202020
    jne .Lopt_loop
    mov al,[r12+4]
    cmp al,'a'
    jb .Lopt_loop
    cmp al,'z'
    ja .Lopt_loop
    lea rdx,[r12+5]
.Lopt_dead_eol:
    cmp rdx,r14
    jae .Lopt_loop
    mov al,[rdx]
    cmp al,':'
    je .Lopt_loop
    inc rdx
    cmp al,10
    jne .Lopt_dead_eol
    mov r12,rdx
    jmp .Lopt_dead_next
.Lopt_done:
    mov byte ptr [r13],0
    mov [rip+out_ptr],r13
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret

.Lopt_restore_pair: .asciz "    push rdx\n    push rax\n    pop rax\n    pop rdx\n"
.Lopt_restore_low: .asciz "    push rax\n    pop rax\n"
.Lopt_rhs_imm: .asciz "    push rax\n    movabs rax,"
.Lopt_rhs_suffix: .asciz "\n    mov rcx,rax\n    pop rax\n"
.Lopt_imm_rax64: .asciz "    movabs rax,"
.Lopt_imm_rax32: .ascii "    mov eax,"
.Lopt_imm_rax32_end:
.Lopt_imm_rcx32: .ascii "    mov ecx,"
.Lopt_imm_rcx32_end:
.Lopt_imm_rcx64: .ascii "    movabs rcx,"
.Lopt_imm_rcx64_end:

.Lopt_rhs_frame: .asciz "    push rax\n    mov rax,[rbp-"
.Lopt_frame_high: .asciz "]\n    mov rdx,[rbp-"
.Lopt_frame_suffix: .asciz "]\n    mov rcx,rax\n    pop rax\n"
.Lopt_frame_rcx: .ascii "    mov rcx,[rbp-"
.Lopt_frame_rcx_end:
