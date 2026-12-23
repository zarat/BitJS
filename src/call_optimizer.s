# O1 conservative tiny-leaf inliner. Operates AFTER verified typed lowering
# and first peephole, BEFORE physical local register allocation. All
# candidates are closed, direct free functions with zero or one scalar
# integer/bool/char parameter and integer/bool/char result. The exact
# generated prologue/epilogue, frame size, and EVERY body instruction must
# match. No labels, branches, calls, stores, memory except immutable
# single parameter, flag-consuming arithmetic, stack temporaries, or
# managed/wide values. Body length cap avoids unbounded code growth.
# No source re-parsing and no optimization of unrecognized forms.
.equ CI_MAX_LINES,8
.equ CI_SKIP_LOAD,1
.equ CI_NEEDS_R8,2

# EAX type -> EAX boolean (narrow non-float primitive).
ci_integer_type:
    cmp eax,TI32
    jb .Lcallopt_no
    cmp eax,TBOOL
    jbe .Lcallopt_yes
    cmp eax,TI8
    jb .Lcallopt_no
    cmp eax,TCHAR
    jbe .Lcallopt_yes
.Lcallopt_no:
    xor eax,eax
    ret
.Lcallopt_yes:
    mov eax,1
    ret

# RDI = line, ESI = argument count. Return end of accepted line or 0.
ci_line:
    push r12
    push r13
    mov r12,rdi
    mov r13d,esi
    test r13d,r13d
    jz .Lcallopt_line_fixed
    lea rsi,[rip+.Lcallopt_arg_load]
    call nb_prefix
    test rax,rax
    jnz .Lcallopt_line_done
    mov rdi,r12
    lea rsi,[rip+.Lcallopt_arg_rhs]
    call nb_prefix
    test rax,rax
    jnz .Lcallopt_line_done
.Lcallopt_line_fixed:
    lea r13,[rip+.Lcallopt_fixed]
.Lcallopt_fixed_next:
    cmp byte ptr [r13],0
    je .Lcallopt_imms
    mov rdi,r12
    mov rsi,r13
    call nb_prefix
    test rax,rax
    jnz .Lcallopt_line_done
    mov rdi,r13
    call native_strlen
    lea r13,[r13+rax+1]
    jmp .Lcallopt_fixed_next
.Lcallopt_imms:
    lea r13,[rip+.Lcallopt_imm]
.Lcallopt_imm_next:
    cmp byte ptr [r13],0
    je .Lcallopt_line_no
    mov rdi,r12
    mov rsi,r13
    call nb_prefix
    test rax,rax
    jnz .Lcallopt_digits
    mov rdi,r13
    call native_strlen
    lea r13,[r13+rax+1]
    jmp .Lcallopt_imm_next
.Lcallopt_digits:
    cmp byte ptr [rax],'0'
    jb .Lcallopt_line_no
    cmp byte ptr [rax],'9'
    ja .Lcallopt_line_no
.Lcallopt_digits_next:
    inc rax
    cmp byte ptr [rax],'0'
    jb .Lcallopt_digits_end
    cmp byte ptr [rax],'9'
    jbe .Lcallopt_digits_next
.Lcallopt_digits_end:
    cmp byte ptr [rax],10
    jne .Lcallopt_line_no
    inc rax
    jmp .Lcallopt_line_done
.Lcallopt_line_no:
    xor eax,eax
.Lcallopt_line_done:
    pop r13
    pop r12
    ret

# RDI=function record, RSI=prologue start. On a fully verified match,
# publish the span into the stable function record. The original source
# buffer remains alive during both discovery and rewrite.
ci_candidate:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r13,rsi
    cmp qword ptr [r12+F_OWNER],0
    jne .Lcallopt_candidate_done
    mov rax,[r12+F_ID]
    cmp rax,[rip+main_id]
    je .Lcallopt_candidate_done
    mov eax,[r12+F_RETURN]
    call ci_integer_type
    test eax,eax
    jz .Lcallopt_candidate_done
    cmp qword ptr [r12+F_ARGC],0
    je .Lcallopt_prologue
    mov rdi,r12
    call fast_single_arg
    test eax,eax
    jz .Lcallopt_candidate_done
    mov rax,[r12+F_PARAMS]
    mov eax,[rax]
    call ci_integer_type
    test eax,eax
    jz .Lcallopt_candidate_done
.Lcallopt_prologue:
    mov rdi,r13
    lea rsi,[rip+.Lcallopt_prologue_text]
    call nb_prefix
    test rax,rax
    jz .Lcallopt_candidate_done
    mov rdi,rax
    call nb_uint
    cmp rax,[r12+F_ID]
    jne .Lcallopt_candidate_done
    mov rdi,rdx
    lea rsi,[rip+.Lcallopt_prologue_tail]
    call nb_prefix
    test rax,rax
    jz .Lcallopt_candidate_done
    mov rdi,rax
    call nb_uint
    cmp rax,[r12+F_ID]
    jne .Lcallopt_candidate_done
    cmp byte ptr [rdx],10
    jne .Lcallopt_candidate_done
    lea r13,[rdx+1]
    cmp qword ptr [r12+F_ARGC],0
    je .Lcallopt_body
    mov rdi,r13
    lea rsi,[rip+.Lcallopt_copy_arg]
    call nb_prefix
    test rax,rax
    jz .Lcallopt_candidate_done
    mov r13,rax
.Lcallopt_body:
    mov r14,r13 # beginning
    xor ebx,ebx
    xor r15d,r15d
.Lcallopt_body_next:
    mov rdi,r13
    lea rsi,[rip+.Lcallopt_footer]
    call nb_prefix
    test rax,rax
    jnz .Lcallopt_body_end
    cmp ebx,CI_MAX_LINES
    jae .Lcallopt_candidate_done
    # Record whether the first argument read is already in RAX at a
    # directly adjacent staging site, and whether later reads need R8.
    mov rdi,r13
    lea rsi,[rip+.Lcallopt_arg_load]
    call nb_prefix
    test rax,rax
    jz .Lcallopt_plan_rhs
    test ebx,ebx
    jnz .Lcallopt_plan_needs
    or r15d,CI_SKIP_LOAD
    jmp .Lcallopt_validate
.Lcallopt_plan_rhs:
    mov rdi,r13
    lea rsi,[rip+.Lcallopt_arg_rhs]
    call nb_prefix
    test rax,rax
    jz .Lcallopt_validate
.Lcallopt_plan_needs:
    or r15d,CI_NEEDS_R8
.Lcallopt_validate:
    mov rdi,r13
    mov esi,[r12+F_ARGC]
    call ci_line
    test rax,rax
    jz .Lcallopt_candidate_done
    mov r13,rax
    inc ebx
    jmp .Lcallopt_body_next
.Lcallopt_body_end:
    test ebx,ebx
    jz .Lcallopt_candidate_done
    mov rdi,rax
    call nb_uint
    cmp rax,[r12+F_ID]
    jne .Lcallopt_candidate_done
    cmp byte ptr [rdx],','
    jne .Lcallopt_candidate_done
    lea rdi,[rdx+1]
    call nb_uint
    cmp byte ptr [rdx],10
    jne .Lcallopt_candidate_done
    mov rcx,[r12+F_ARGC]
    shl rcx,4
    cmp rax,rcx
    jne .Lcallopt_candidate_done
    mov [r12+F_INLINE_BEGIN],r14
    mov [r12+F_INLINE_END],r13
    mov [r12+F_INLINE_FLAGS],r15d
.Lcallopt_candidate_done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

# RDI=record; emit verified body with its immutable argument loads replaced
# by reads of R8. All other lines are copied exactly. R8 never changed by
# accepted body; operand evaluation, sign/zero normalization stay unchanged.
ci_emit_body:
    push r12
    push r13
    push r14
    mov r12,[rdi+F_INLINE_BEGIN]
    mov r13,[rdi+F_INLINE_END]
    test esi,CI_SKIP_LOAD
    jz .Lcallopt_emit_loop
    add r12,.Lcallopt_arg_load_end-.Lcallopt_arg_load-1
.Lcallopt_emit_loop:
    cmp r12,r13
    jae .Lcallopt_emit_done
    mov rdi,r12
    mov rsi,r13
    call ra_next_line
    mov r14,rax
    mov rdi,r12
    lea rsi,[rip+.Lcallopt_arg_load]
    call nb_prefix
    test rax,rax
    jz .Lcallopt_emit_rhs
    E "    mov rax,r8\n"
    jmp .Lcallopt_emit_next
.Lcallopt_emit_rhs:
    mov rdi,r12
    lea rsi,[rip+.Lcallopt_arg_rhs]
    call nb_prefix
    test rax,rax
    jz .Lcallopt_emit_copy
    E "    mov rcx,r8\n"
    jmp .Lcallopt_emit_next
.Lcallopt_emit_copy:
    mov rdi,r12
    mov rsi,r14
    sub rsi,r12
    call emit_span
.Lcallopt_emit_next:
    mov r12,r14
    jmp .Lcallopt_emit_loop
.Lcallopt_emit_done:
    pop r14
    pop r13
    pop r12
    ret

native_inline_leaves:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,[rip+output]
    mov r13,[rip+out_ptr]
    test r12,r12
    jz .Lcallopt_done
    # Discover every function before changing any calls (forward calls
    # included). Function records are zero-initialized in compiler arena.
    xor ebx,ebx
.Lcallopt_discover:
    cmp r12,r13
    jae .Lcallopt_discover_done
    mov rdi,r12
    mov rsi,r13
    call ra_next_line
    mov r14,rax
    cmp word ptr [r12],0x4c2e # .L
    jne .Lcallopt_discover_next
    cmp byte ptr [r12+2],'F'
    jne .Lcallopt_discover_next
    lea rdi,[r12+3]
    call nb_uint
    cmp word ptr [rdx],0x0a3a
    jne .Lcallopt_discover_next
    cmp rax,[rip+function_count]
    jae ir_internal_error
    mov rcx,[rip+functions]
    mov r15,[rcx+rax*8]
    mov rdi,r15
    mov rsi,r14
    call ci_candidate
    cmp qword ptr [r15+F_INLINE_BEGIN],0
    je .Lcallopt_discover_next
    inc ebx
.Lcallopt_discover_next:
    mov r12,r14
    jmp .Lcallopt_discover
.Lcallopt_discover_done:
    test ebx,ebx
    jz .Lcallopt_done
    mov r12,[rip+output]
    mov r14,r12 # copy cursor
    # Leave buffer untouched until the first eligible call. Store original
    # allocation for release after all candidate spans have been consumed.
    xor ebx,ebx
.Lcallopt_rewrite:
    cmp r12,r13
    jae .Lcallopt_rewrite_done
    cmp byte ptr [r12],32
    jne .Lcallopt_rewrite_next
    mov rdi,r12
    lea rsi,[rip+.Lcallopt_call]
    call nb_prefix
    test rax,rax
    jz .Lcallopt_rewrite_next
    mov rdi,rax
    call nb_uint
    cmp byte ptr [rdx],10
    jne .Lcallopt_rewrite_next
    cmp rax,[rip+function_count]
    jae ir_internal_error
    mov rcx,[rip+functions]
    mov r15,[rcx+rax*8]
    cmp qword ptr [r15+F_INLINE_BEGIN],0
    je .Lcallopt_rewrite_next
    test rbx,rbx
    jnz .Lcallopt_replace
    mov rbx,[rip+output+8]
    mov [rip+ci_original],r14
    mov qword ptr [rip+output],0
    mov qword ptr [rip+output+8],0
    mov qword ptr [rip+out_ptr],0
    lea rdi,[rip+output]
    mov rsi,r13
    sub rsi,r14
    inc rsi
    call vec_ensure
    mov [rip+out_ptr],rax
.Lcallopt_replace:
    # When exact adjacent argument staging is still in the copy span,
    # first RAX load is redundant; stage is redundant if no later reads.
    xor edx,edx
    mov rsi,r12
    cmp qword ptr [r15+F_ARGC],1
    jne .Lcallopt_emit_call
    lea rdi,[r12-(.Lcallopt_stage_end-.Lcallopt_stage-1)]
    cmp rdi,r14
    jb .Lcallopt_emit_call
    lea rsi,[rip+.Lcallopt_stage]
    call nb_prefix
    xor edx,edx
    mov rsi,r12
    cmp rax,r12
    jne .Lcallopt_emit_call
    mov edx,[r15+F_INLINE_FLAGS]
    test edx,CI_NEEDS_R8
    jnz .Lcallopt_emit_call
    sub rsi,.Lcallopt_stage_end-.Lcallopt_stage-1
.Lcallopt_emit_call:
    push rdx
    mov rdi,r14
    sub rsi,r14
    call emit_span
    pop rsi
    mov rdi,r15
    call ci_emit_body
    mov rdi,r12
    mov rsi,r13
    call ra_next_line
    mov r12,rax
    mov r14,rax
    jmp .Lcallopt_rewrite
.Lcallopt_rewrite_next:
    mov rdi,r12
    mov rsi,r13
    call ra_next_line
    mov r12,rax
    jmp .Lcallopt_rewrite
.Lcallopt_rewrite_done:
    test rbx,rbx
    jz .Lcallopt_done
    mov rdi,r14
    mov rsi,r13
    sub rsi,r14
    call emit_span
    # Original base saved separately: recover from unchanged local below.
    mov rdi,[rip+ci_original]
    mov rsi,rbx
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Lcallopt_done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

.Lcallopt_prologue_text: .asciz "    push rbp\n    mov rbp,rsp\n    mov eax, OFFSET FLAT:.Lframe"
.Lcallopt_prologue_tail: .asciz "\n    call bjs_stack_probe\n    sub rsp, OFFSET FLAT:.Lframe"
.Lcallopt_copy_arg: .asciz "    mov rax,r8\n    mov [rbp-16],rax\n"
.Lcallopt_footer: .asciz "    leave\n    ret\n    xor eax,eax\n    leave\n    ret\n.set .Lframe"
.Lcallopt_call: .asciz "    call .LF"
.Lcallopt_stage: .asciz "    mov r8,rax\n"
.Lcallopt_stage_end:
.Lcallopt_arg_load: .asciz "    mov rax,[rbp-16]\n"
.Lcallopt_arg_load_end:
.Lcallopt_arg_rhs: .asciz "    mov rcx,[rbp-16]\n"
.Lcallopt_fixed:
    .asciz "    add rax,rcx\n"
    .asciz "    sub rax,rcx\n"
    .asciz "    imul rax,rcx\n"
    .asciz "    and rax,rcx\n"
    .asciz "    or rax,rcx\n"
    .asciz "    xor rax,rcx\n"
    .asciz "    inc rax\n"
    .asciz "    dec rax\n"
    .asciz "    neg rax\n"
    .asciz "    not rax\n"
    .asciz "    movsxd rax,eax\n"
    .asciz "    movsx rax,al\n"
    .asciz "    movsx rax,ax\n"
    .asciz "    movzx eax,al\n"
    .asciz "    movzx eax,ax\n"
    .asciz "    mov eax,eax\n"
    .asciz "    xor eax,eax\n"
    .byte 0
.Lcallopt_imm:
    .asciz "    mov eax,"
    .asciz "    mov ecx,"
    .asciz "    movabs rax,"
    .asciz "    movabs rcx,"
    .byte 0
.data
.balign 8
ci_original: .quad 0
.text
