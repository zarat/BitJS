# O1 physical register allocation for non-addressable local-frame low lanes.
# Closed frontend ABI: local slots are two qwords, addressed only through
# store_slot/load_slot; no language pointers/references to local storage.
# All helpers and generated callees preserve r12-r15. Keep the high lane,
# including wide values, exactly as emitted. A promoted low lane's former
# stack cell holds the incoming nonvolatile register until every LEAVE.
# Same frame size, stack alignment, argument offsets and ownership operations.
# Counts at most 32 candidate slots. Up to eight float-exclusive low lanes
# in XMM8..15 (full original 16-byte cell saves the incoming register),
# and four nonvolatile GPRs. The parser proves every occupant is float.
# Native runtime uses XMM0..5 only; Win64 imported functions preserve XMM8..15.
# Generated callees save/restore every XMM register they allocate.
# No register allocation in initializer helpers/data or in O0.
.equ RA_SLOTS,32
.equ RA_REGS,4
.equ RA_MIN_USES,5

# RDI=line start, RSI=end of line (including newline).
# Returns RAX=slot index (1..32), EDX=0 load RAX, 1 load RCX, 2 store RAX.
# Other lines and high lanes return zero. Match exact bounded forms.
ra_match:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,rsi
    xor r14d,r14d
    sub rsi,rdi
    cmp rsi,21
    jb .Lra_match_no
    movabs rax,0x20766f6d20202020 # "    mov "
    cmp [r12],rax
    jne .Lra_match_no
    lea rsi,[rip+.Lra_load_rax]
    call nb_prefix
    test rax,rax
    jnz .Lra_match_number
    inc r14d
    mov rdi,r12
    lea rsi,[rip+.Lra_load_rcx]
    call nb_prefix
    test rax,rax
    jnz .Lra_match_number
    inc r14d
    mov rdi,r12
    lea rsi,[rip+.Lra_store_rax]
    call nb_prefix
    test rax,rax
    jz .Lra_match_no
.Lra_match_number:
    cmp byte ptr [rax],'0'
    jb .Lra_match_no
    cmp byte ptr [rax],'9'
    ja .Lra_match_no
    mov rdi,rax
    call nb_uint
    test eax,15
    jnz .Lra_match_no
    shr rax,4
    cmp rax,RA_SLOTS
    ja .Lra_match_no
    test eax,eax
    jz .Lra_match_no
    cmp r14d,2
    je .Lra_match_store
    lea rcx,[rdx+2]
    cmp rcx,r13
    jne .Lra_match_no
    cmp word ptr [rdx],0x0a5d
    jne .Lra_match_no
    jmp .Lra_match_ok
.Lra_match_store:
    lea rcx,[rdx+6]
    cmp rcx,r13
    jne .Lra_match_no
    cmp dword ptr [rdx],0x61722c5d # ],ra
    jne .Lra_match_no
    cmp word ptr [rdx+4],0x0a78
    jne .Lra_match_no
.Lra_match_ok:
    mov edx,r14d
    jmp .Lra_match_ret
.Lra_match_no:
    xor eax,eax
.Lra_match_ret:
    pop r14
    pop r13
    pop r12
    ret

# rdi=start, rsi=end of complete immutable output. Return next line or end.
ra_next_line:
    mov rcx,rsi
    sub rcx,rdi
    jz .Lra_next_done
    mov al,10
    cld
    repne scasb
.Lra_next_done:
    mov rax,rdi
    ret

# Select most frequently accessed slots, tie-breaking by lower displacement.
ra_select:
    lea r8,[rip+ra_counts]
    lea r9,[rip+ra_selected]
    lea r10,[rip+ra_map]
    xor ecx,ecx
.Lra_select_reg:
    xor eax,eax
    mov edx,[rip+ra_threshold]
    dec edx
    mov esi,1
.Lra_select_slot:
    cmp [r8+rsi*4],edx
    jbe .Lra_select_skip
    mov edx,[r8+rsi*4]
    mov eax,esi
.Lra_select_skip:
    inc esi
    cmp esi,RA_SLOTS
    jbe .Lra_select_slot
    test eax,eax
    jz .Lra_select_done
    mov [r9+rcx*4],eax
    mov dword ptr [r8+rax*4],0
    lea edx,[rcx+1]
    mov [r10+rax*4],edx
    inc ecx
    cmp ecx,RA_REGS
    jb .Lra_select_reg
.Lra_select_done:
    mov [rip+ra_nregs],ecx
    ret

# RDI = verified function ID, choose XMM8..15 from float-only slots.
# The same frame cell is available in full because float high lanes are dead.
# The existing GPR selector ignores promoted slots (count set to zero).
ra_select_xmm:
    cmp rdi,[rip+function_count]
    jae ir_internal_error
    mov rax,[rip+functions]
    mov rax,[rax+rdi*8]
    mov r11d,[rax+F_OTHER_SLOTS]
    not r11d
    and r11d,[rax+F_FLOAT_SLOTS]
    lea r8,[rip+ra_counts]
    lea r9,[rip+ra_xselected]
    lea r10,[rip+ra_map]
    xor ecx,ecx
.Lra_xreg:
    xor eax,eax
    mov edx,[rip+ra_threshold]
    dec edx
    mov esi,1
.Lra_xslot:
    lea edi,[rsi-1]
    bt r11d,edi
    jnc .Lra_xskip
    cmp [r8+rsi*4],edx
    jbe .Lra_xskip
    mov edx,[r8+rsi*4]
    mov eax,esi
.Lra_xskip:
    inc esi
    cmp esi,RA_SLOTS
    jbe .Lra_xslot
    test eax,eax
    jz .Lra_xdone
    mov [r9+rcx*4],eax
    mov dword ptr [r8+rax*4],0
    lea edx,[rcx+8]
    mov [r10+rax*4],edx
    inc ecx
    cmp ecx,8
    jb .Lra_xreg
.Lra_xdone:
    mov [rip+ra_xnregs],ecx
    ret

# Emit xmm8..15 name. E uses volatile registers; keep ID on stack.
ra_xname:
    push rdi
    E "xmm"
    pop rdi
    jmp emit_num

# Save/restore complete 128-bit XMM bank, including upper lane, on
# all normal returns. No stack growth and no ABI/argument offset changes.
ra_xsave_restore:
    push r12
    push r13
    push r14
    mov r12d,edi
    xor r13d,r13d
    lea r14,[rip+ra_xselected]
.Lra_xsr:
    cmp r13d,[rip+ra_xnregs]
    jae .Lra_xsr_done
    test r12d,r12d
    jnz .Lra_xsr_restore
    E "    movdqu [rbp-"
    mov edi,[r14+r13*4]
    shl edi,4
    call emit_num
    E "],"
    lea edi,[r13+8]
    call ra_xname
    E "\n"
    jmp .Lra_xsr_next
.Lra_xsr_restore:
    E "    movdqu "
    lea edi,[r13+8]
    call ra_xname
    E ",[rbp-"
    mov edi,[r14+r13*4]
    shl edi,4
    call emit_num
    E "]\n"
.Lra_xsr_next:
    inc r13d
    jmp .Lra_xsr
.Lra_xsr_done:
    pop r14
    pop r13
    pop r12
    ret

# edi=1..4. Emit register name to new output.
ra_name:
    lea rax,[rip+.Lra_names]
    lea rdi,[rax+rdi*4-4]
    jmp emit
.Lra_names: .asciz "r12","r13","r14","r15"

# Emit save (edi=0) or restore (edi=1) for every selected register.
ra_save_restore:
    push r12
    push r13
    push r14
    mov r12d,edi
    xor r13d,r13d
    lea r14,[rip+ra_selected]
.Lra_sr_loop:
    cmp r13d,[rip+ra_nregs]
    jae .Lra_sr_done
    test r12d,r12d
    jnz .Lra_sr_restore
    E "    mov [rbp-"
    mov edi,[r14+r13*4]
    shl edi,4
    call emit_num
    E "],"
    lea edi,[r13+1]
    call ra_name
    E "\n"
    jmp .Lra_sr_next
.Lra_sr_restore:
    E "    mov "
    lea edi,[r13+1]
    call ra_name
    E ",[rbp-"
    mov edi,[r14+r13*4]
    shl edi,4
    call emit_num
    E "]\n"
.Lra_sr_next:
    inc r13d
    jmp .Lra_sr_loop
.Lra_sr_done:
    pop r14
    pop r13
    pop r12
    ret

# Rewrite complete function regions, copying untouched spans in bulk.
# The old output vector remains immutable, the new one can grow.
# r12 scan cursor, r13 end, r14 pending raw span, r15 line end, rbx func end.
native_allocate_registers:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12,[rip+output]
    mov r13,[rip+out_ptr]
    test r12,r12
    jz .Lra_exit
    push r12
    push qword ptr [rip+output+8]
    mov r14,r12
    mov qword ptr [rip+output],0
    mov qword ptr [rip+output+8],0
    mov qword ptr [rip+out_ptr],0
    lea rdi,[rip+output]
    mov rsi,r13
    sub rsi,r12
    inc rsi
    call vec_ensure
    mov [rip+out_ptr],rax
.Lra_outer:
    cmp r12,r13
    jae .Lra_all_done
    mov rdi,r12
    mov rsi,r13
    call ra_next_line
    mov r15,rax
    cmp word ptr [r12],0x4c2e # .L
    jne .Lra_outer_next
    cmp byte ptr [r12+2],'F'
    jne .Lra_outer_next
    # Require exact function prologue prefix on following lines.
    mov rdi,r15
    lea rsi,[rip+.Lra_prologue]
    call nb_prefix
    test rax,rax
    jz .Lra_outer_next
    # Clear counts and register map.
    lea rdi,[rip+ra_counts]
    xor eax,eax
    mov ecx,RA_SLOTS+1
    rep stosd
    lea rdi,[rip+ra_map]
    mov ecx,RA_SLOTS+1
    rep stosd
    mov dword ptr [rip+ra_threshold],RA_MIN_USES
    mov qword ptr [rip+ra_seen_label],-1
    mov rbx,r15
.Lra_count:
    cmp rbx,r13
    jae ir_internal_error
    mov rdi,rbx
    lea rsi,[rip+.Lra_end]
    call nb_prefix
    test rax,rax
    jnz .Lra_count_done
    mov rdi,rbx
    mov rsi,r13
    call ra_next_line
    push rax
    # Backedge hint only affects cost heuristic, never legality.
    mov rdi,rbx
    lea rsi,[rip+.Lra_loop_label]
    call nb_prefix
    test rax,rax
    jz .Lra_count_jump
    mov rdi,rax
    call nb_uint
    cmp byte ptr [rdx],':'
    jne .Lra_count_slot
    cmp qword ptr [rip+ra_seen_label],-1
    je .Lra_count_set_label
    cmp rax,[rip+ra_seen_label]
    jbe .Lra_count_slot
.Lra_count_set_label:
    mov [rip+ra_seen_label],rax
    jmp .Lra_count_slot
.Lra_count_jump:
    mov rdi,rbx
    lea rsi,[rip+.Lra_loop_jump]
    call nb_prefix
    test rax,rax
    jz .Lra_count_slot
    mov rdi,rax
    call nb_uint
    cmp byte ptr [rdx],10
    jne .Lra_count_slot
    cmp qword ptr [rip+ra_seen_label],-1
    je .Lra_count_slot
    cmp rax,[rip+ra_seen_label]
    ja .Lra_count_slot
    # Include less frequently referenced bindings in a likely loop function.
    # Rank by the original exact static use counts.
    mov dword ptr [rip+ra_threshold],2
.Lra_count_slot:
    mov rdi,rbx
    mov rsi,[rsp]
    call ra_match
    test eax,eax
    jz .Lra_count_next
    lea rcx,[rip+ra_counts]
    inc dword ptr [rcx+rax*4]
.Lra_count_next:
    pop rbx
    jmp .Lra_count
.Lra_count_done:
    # RAX points past ".set .Lframe". Decode verified generated frame size.
    mov rdi,rax
    call nb_uint
    mov [rip+ra_func_id],rax
    cmp byte ptr [rdx],','
    jne ir_internal_error
    lea rdi,[rdx+1]
    call nb_uint
    cmp byte ptr [rdx],10
    jne ir_internal_error
    cmp rax,MAX_FRAME
    ja ir_internal_error
    mov [rip+ra_frame_bytes],rax
    mov rdi,[rip+ra_func_id]
    call ra_select_xmm
    call ra_select
    cmp dword ptr [rip+ra_xnregs],0
    jne .Lra_start_rewrite
    cmp dword ptr [rip+ra_nregs],0
    jne .Lra_start_rewrite
    cmp qword ptr [rip+ra_frame_bytes],4096
    ja .Lra_skip_function
.Lra_start_rewrite:
    # Scan and replace low-lane accesses, inserting save after frame allocation
    # and restore on every epilogue. No cross-function or data rewrites.
    mov r12,r15
.Lra_rewrite:
    cmp r12,rbx
    jae .Lra_skip_function
    mov rdi,r12
    mov rsi,r13
    call ra_next_line
    mov r15,rax
    cmp qword ptr [rip+ra_frame_bytes],4096
    ja .Lra_rewrite_frame
    mov rdi,r12
    lea rsi,[rip+.Lra_probe]
    call nb_prefix
    test rax,rax
    jnz .Lra_inline_probe
.Lra_rewrite_frame:
    mov rdi,r12
    lea rsi,[rip+.Lra_sub_frame]
    call nb_prefix
    test rax,rax
    jnz .Lra_save
    mov rdi,r12
    lea rsi,[rip+.Lra_leave]
    call nb_prefix
    test rax,rax
    jnz .Lra_restore
    mov rdi,r12
    mov rsi,r15
    call ra_match
    test eax,eax
    jz .Lra_rewrite_next
    lea rcx,[rip+ra_map]
    mov eax,[rcx+rax*4]
    test eax,eax
    jz .Lra_rewrite_next
    push rax # physical register id
    push rdx # mode
    mov rdi,r14
    mov rsi,r12
    sub rsi,r14
    call emit_span
    pop rdx
    cmp qword ptr [rsp],8
    jae .Lra_xrewrite
    cmp edx,2
    je .Lra_rewrite_store
    cmp edx,1
    je .Lra_rewrite_rcx
    E "    mov rax,"
    jmp .Lra_rewrite_load
.Lra_rewrite_rcx:
    E "    mov rcx,"
.Lra_rewrite_load:
    pop rdi
    call ra_name
    E "\n"
    jmp .Lra_replaced
.Lra_rewrite_store:
    E "    mov "
    pop rdi
    call ra_name
    E ",rax\n"
    jmp .Lra_replaced
.Lra_xrewrite:
    cmp edx,2
    je .Lra_xstore
    cmp edx,1
    je .Lra_xrcx
    E "    movq rax,"
    jmp .Lra_xload
.Lra_xrcx:
    E "    movq rcx,"
.Lra_xload:
    pop rdi
    call ra_xname
    E "\n"
    jmp .Lra_replaced
.Lra_xstore:
    E "    movq "
    pop rdi
    call ra_xname
    E ",rax\n"
.Lra_replaced:
    mov r14,r15
    jmp .Lra_rewrite_next
.Lra_inline_probe:
    # The helper's small-frame path sets RDX to pre-allocation RSP-size,
    # reads exactly that guard address, and leaves RAX/RCX unchanged.
    # The following original SUB sets final flags. Zero size did nothing.
    mov rdi,r14
    mov rsi,r12
    sub rsi,r14
    call emit_span
    cmp qword ptr [rip+ra_frame_bytes],0
    je .Lra_replaced
    E "    lea rdx,[rsp-"
    mov rdi,[rip+ra_frame_bytes]
    call emit_num
    E "]\n    test byte ptr [rdx],0\n"
    jmp .Lra_replaced
.Lra_save:
    mov rdi,r14
    mov rsi,r15
    sub rsi,r14
    call emit_span
    xor edi,edi
    call ra_save_restore
    xor edi,edi
    call ra_xsave_restore
    mov r14,r15
    jmp .Lra_rewrite_next
.Lra_restore:
    mov rdi,r14
    mov rsi,r12
    sub rsi,r14
    call emit_span
    mov edi,1
    call ra_save_restore
    mov edi,1
    call ra_xsave_restore
    mov r14,r12 # copy original LEAVE later
.Lra_rewrite_next:
    mov r12,r15
    jmp .Lra_rewrite
.Lra_skip_function:
    mov r12,rbx
    jmp .Lra_outer
.Lra_outer_next:
    mov r12,r15
    jmp .Lra_outer
.Lra_all_done:
    mov rdi,r14
    mov rsi,r13
    sub rsi,r14
    call emit_span
    pop rsi
    pop rdi
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Lra_exit:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

.Lra_load_rax: .asciz "    mov rax,[rbp-"
.Lra_load_rcx: .asciz "    mov rcx,[rbp-"
.Lra_store_rax: .asciz "    mov [rbp-"
.Lra_prologue: .asciz "    push rbp\n    mov rbp,rsp\n    mov eax, OFFSET FLAT:.Lframe"
.Lra_sub_frame: .asciz "    sub rsp, OFFSET FLAT:.Lframe"
.Lra_leave: .asciz "    leave\n"
.Lra_end: .asciz ".set .Lframe"
.Lra_probe: .asciz "    call bjs_stack_probe\n"
.Lra_loop_label: .asciz ".LB"
.Lra_loop_jump: .asciz "    jmp .LB"

.bss
.balign 8
ra_counts: .zero 4*(RA_SLOTS+1)
ra_map: .zero 4*(RA_SLOTS+1)
ra_selected: .zero 4*RA_REGS
ra_nregs: .long 0
ra_xnregs: .long 0
ra_xselected: .zero 4*8
ra_func_id: .quad 0
ra_threshold: .long 0
ra_seen_label: .quad 0
ra_frame_bytes: .quad 0
.text
