# Program stdin, separate from the compiler's whole-source read_input.
# All input state is process-private and single-threaded.
.equ INPUT_LINE_MAX,1048576
.equ INPUT_BUFFER_SIZE,4096

# Return next raw byte 0..255, or -1 at EOF, without consuming it.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_peek
.endif
input_peek:
    mov rcx,[rip+input_pos]
    cmp rcx,[rip+input_len]
    jb .Lip_available
    cmp byte ptr [rip+input_eof],0
    jne .Lip_end
    call input_fill
    test rax,rax
    js bjs_input_io_error
    jz .Lip_mark_end
    mov [rip+input_len],rax
    mov qword ptr [rip+input_pos],0
    xor ecx,ecx
.Lip_available:
    lea rax,[rip+input_buffer]
    movzx eax,byte ptr [rax+rcx]
    ret
.Lip_mark_end:
    mov byte ptr [rip+input_eof],1
    mov qword ptr [rip+input_len],0
    mov qword ptr [rip+input_pos],0
.Lip_end:
    mov rax,-1
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART input_take
.endif
input_take:
    call input_peek
    test rax,rax
    js .Lit_eof
    inc qword ptr [rip+input_pos]
.Lit_eof:
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_eof
.endif
bjs_eof:
    call input_peek
    test rax,rax
    sets al
    movzx eax,al
    ret

# Read a block, not until EOF. UTF-8 bytes returned in input_buffer.
.if WINDOWS
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_fill
.endif
input_fill:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    and rsp,-16
    sub rsp,80
    mov ecx,-10
    call [rip+__imp_GetStdHandle]
    mov r14,rax
    test r14,r14
    jz .Lif_error
    cmp r14,-1
    je .Lif_error
    mov rcx,r14
    lea rdx,[rsp+64]
    call [rip+__imp_GetConsoleMode]
    test eax,eax
    jz .Lif_file
    # True console: read UTF-16, retain a trailing high surrogate
    # for the next ReadConsoleW call. Convert complete pairs only.
.Lif_console:
    mov r12d,[rip+input_pending]
    mov rcx,r14
    lea rdx,[rip+input_wide_buffer]
    lea rdx,[rdx+r12*2]
    mov r8d,512
    sub r8d,r12d
    lea r9,[rsp+64]
    mov qword ptr [rsp+32],0
    call [rip+__imp_ReadConsoleW]
    test eax,eax
    jz .Lif_read_error
    mov eax,[rsp+64]
    test eax,eax
    jz .Lif_console_end
    add eax,r12d
    cmp eax,512
    ja .Lif_error
    mov r13d,eax
    lea rdx,[rip+input_wide_buffer]
    # Ctrl+Z at the start of a console read is a conventional EOF marker.
    test r12d,r12d
    jnz .Lif_tail
    cmp word ptr [rdx],26
    je .Lif_zero
.Lif_tail:
    movzx eax,word ptr [rdx+r13*2-2]
    mov dword ptr [rip+input_pending],0
    cmp eax,0xd800
    jb .Lif_convert
    cmp eax,0xdbff
    ja .Lif_convert
    mov dword ptr [rip+input_pending],1
    dec r13d
    jnz .Lif_convert
    # Single high surrogate: already in slot zero, fetch its pair.
    jmp .Lif_console
.Lif_convert:
    mov ecx,65001
    mov edx,0x80  # WC_ERR_INVALID_CHARS
    lea r8,[rip+input_wide_buffer]
    mov r9d,r13d
    lea rax,[rip+input_buffer]
    mov [rsp+32],rax
    mov qword ptr [rsp+40],INPUT_BUFFER_SIZE
    mov qword ptr [rsp+48],0
    mov qword ptr [rsp+56],0
    call [rip+__imp_WideCharToMultiByte]
    test eax,eax
    jle bjs_input_utf8_error
    cmp eax,INPUT_BUFFER_SIZE
    ja .Lif_error
    cmp dword ptr [rip+input_pending],0
    je .Lif_restore
    lea rdx,[rip+input_wide_buffer]
    mov cx,[rdx+r13*2]
    mov [rdx],cx
    jmp .Lif_restore
.Lif_console_end:
    cmp dword ptr [rip+input_pending],0
    jne bjs_input_utf8_error
    jmp .Lif_zero
.Lif_file:
    mov rcx,r14
    lea rdx,[rip+input_buffer]
    mov r8d,INPUT_BUFFER_SIZE
    lea r9,[rsp+64]
    mov qword ptr [rsp+32],0
    call [rip+__imp_ReadFile]
    test eax,eax
    jz .Lif_read_error
    mov eax,[rsp+64]
    cmp eax,INPUT_BUFFER_SIZE
    ja .Lif_error
    jmp .Lif_restore
.Lif_read_error:
    call [rip+__imp_GetLastError]
    cmp eax,109    # ERROR_BROKEN_PIPE
    je .Lif_console_end
    cmp eax,38     # ERROR_HANDLE_EOF
    je .Lif_console_end
.Lif_error:
    mov rax,-1
    jmp .Lif_restore
.Lif_zero:
    xor eax,eax
.Lif_restore:
    lea rsp,[rbp-24]
    pop r14
    pop r13
    pop r12
    pop rbp
    ret
.else
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_fill
.endif
input_fill:
    xor eax,eax
    xor edi,edi
    lea rsi,[rip+input_buffer]
    mov edx,INPUT_BUFFER_SIZE
    syscall
    cmp rax,-4
    je input_fill
    ret
.endif

# Decode one strict UTF-8 scalar, -1 if clean EOF before any byte.
# Reject overlongs, invalid continuation, surrogate range, >U+10FFFF.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_scalar
.endif
input_scalar:
    push r12
    push r13
    push r14
    call input_take
    test rax,rax
    js .Lis_done
    cmp eax,0x80
    jb .Lis_done
    cmp eax,0xc2
    jb bjs_input_utf8_error
    cmp eax,0xdf
    jbe .Lis_two
    cmp eax,0xef
    jbe .Lis_three
    cmp eax,0xf4
    ja bjs_input_utf8_error
    and eax,7
    mov r13d,3
    mov r14d,0x10000
    jmp .Lis_cont
.Lis_two:
    and eax,31
    mov r13d,1
    mov r14d,0x80
    jmp .Lis_cont
.Lis_three:
    and eax,15
    mov r13d,2
    mov r14d,0x800
.Lis_cont:
    mov r12d,eax
.Lis_loop:
    call input_take
    cmp eax,0x80
    jb bjs_input_utf8_error
    cmp eax,0xbf
    ja bjs_input_utf8_error
    and eax,63
    shl r12d,6
    or r12d,eax
    dec r13d
    jnz .Lis_loop
    mov eax,r12d
    cmp eax,r14d
    jb bjs_input_utf8_error
    cmp eax,0x10ffff
    ja bjs_input_utf8_error
    cmp eax,0xd800
    jb .Lis_done
    cmp eax,0xdfff
    jbe bjs_input_utf8_error
.Lis_done:
    pop r14
    pop r13
    pop r12
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_read_char
.endif
bjs_read_char:
    call input_scalar
    test rax,rax
    js bjs_input_eof_error
    ret

# Encode validated EAX scalar at RDI. EAX = byte count.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_encode
.endif
input_encode:
    mov edx,eax
    cmp eax,0x80
    jb .Lie_one
    cmp eax,0x800
    jb .Lie_two
    cmp eax,0x10000
    jb .Lie_three
    and edx,63
    or edx,0x80
    mov [rdi+3],dl
    shr eax,6
    mov edx,eax
    and edx,63
    or edx,0x80
    mov [rdi+2],dl
    shr eax,6
    mov edx,eax
    and edx,63
    or edx,0x80
    mov [rdi+1],dl
    shr eax,6
    or eax,0xf0
    mov [rdi],al
    mov eax,4
    ret
.Lie_three:
    and edx,63
    or edx,0x80
    mov [rdi+2],dl
    shr eax,6
    mov edx,eax
    and edx,63
    or edx,0x80
    mov [rdi+1],dl
    shr eax,6
    or eax,0xe0
    mov [rdi],al
    mov eax,3
    ret
.Lie_two:
    and edx,63
    or edx,0x80
    mov [rdi+1],dl
    shr eax,6
    or eax,0xc0
    mov [rdi],al
    mov eax,2
    ret
.Lie_one:
    mov [rdi],al
    mov eax,1
    ret

# Return borrowed validated UTF-8 line (RDI=start, RSI=byte length).
# LF removed; strip one preceding CR only when LF was present.
# Empty line is valid, EOF before any data is an error.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_line_span
.endif
input_line_span:
    push r12
    push r13
    xor r12d,r12d
    lea r13,[rip+input_line_buffer]
.Lil_next:
    call input_scalar
    test rax,rax
    js .Lil_eof
    cmp eax,10
    je .Lil_lf
    lea rdi,[r13+r12]
    call input_encode
    add r12,rax
    cmp r12,INPUT_LINE_MAX
    ja bjs_input_line_error
    jmp .Lil_next
.Lil_lf:
    test r12,r12
    jz .Lil_done
    cmp byte ptr [r13+r12-1],13
    jne .Lil_done
    dec r12
    jmp .Lil_done
.Lil_eof:
    test r12,r12
    jz bjs_input_eof_error
.Lil_done:
    mov rdi,r13
    mov rsi,r12
    pop r13
    pop r12
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_read_line
.endif
bjs_read_line:
    call input_line_span
    jmp str_from_buffer

# Read a line and trim ASCII whitespace from both ends.
# RDI=start, RSI=end (exclusive). Empty -> numeric error.
.ifdef RUNTIME_LINK_PARTS
    RT_PART input_numeric_span
.endif
input_numeric_span:
    call input_line_span
    add rsi,rdi
.Lins_lead:
    cmp rdi,rsi
    jae bjs_input_number_error
    movzx eax,byte ptr [rdi]
    cmp eax,32
    je .Lins_skip_lead
    sub eax,9
    cmp eax,4
    ja .Lins_tail
.Lins_skip_lead:
    inc rdi
    jmp .Lins_lead
.Lins_tail:
    movzx eax,byte ptr [rsi-1]
    cmp eax,32
    je .Lins_skip_tail
    sub eax,9
    cmp eax,4
    ja .Lins_done
.Lins_skip_tail:
    dec rsi
    jmp .Lins_tail
.Lins_done:
    ret

# Decimal signed i64, optional +/-; exact overflow detection.
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_read_int
.endif
bjs_read_int:
    call input_numeric_span
    xor r9d,r9d
    movabs r8,0x7fffffffffffffff
    cmp byte ptr [rdi],45
    jne .Lri_plus
    mov r9d,1
    inc r8
    inc rdi
    jmp .Lri_start
.Lri_plus:
    cmp byte ptr [rdi],43
    jne .Lri_start
    inc rdi
.Lri_start:
    cmp rdi,rsi
    jae bjs_input_number_error
    xor eax,eax
    mov r10d,10
.Lri_digit:
    movzx r11d,byte ptr [rdi]
    sub r11d,48
    cmp r11d,9
    ja bjs_input_number_error
    mul r10
    test rdx,rdx
    jnz bjs_input_number_error
    add rax,r11
    jc bjs_input_number_error
    cmp rax,r8
    ja bjs_input_number_error
    inc rdi
    cmp rdi,rsi
    jb .Lri_digit
    test r9d,r9d
    jz .Lri_done
    neg rax
.Lri_done:
    ret

.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_input_eof_error
.endif
bjs_input_eof_error:
    lea rdi,[rip+.Lieof_msg]
    mov esi,.Lieof_end-.Lieof_msg
    mov edx,76
    jmp .Linput_error
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_input_number_error
.endif
bjs_input_number_error:
    lea rdi,[rip+.Linum_msg]
    mov esi,.Linum_end-.Linum_msg
    mov edx,77
    jmp .Linput_error
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_input_utf8_error
.endif
bjs_input_utf8_error:
    lea rdi,[rip+.Liutf_msg]
    mov esi,.Liutf_end-.Liutf_msg
    mov edx,78
    jmp .Linput_error
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_input_line_error
.endif
bjs_input_line_error:
    lea rdi,[rip+.Liline_msg]
    mov esi,.Liline_end-.Liline_msg
    mov edx,79
    jmp .Linput_error
.ifdef RUNTIME_LINK_PARTS
    RT_PART bjs_input_io_error
.endif
bjs_input_io_error:
    lea rdi,[rip+.Liio_msg]
    mov esi,.Liio_end-.Liio_msg
    mov edx,74
.Linput_error:
    push rdx
    call write_err
    pop rdi
    jmp terminate
.Lieof_msg: .ascii "BitJS runtime error: end of input\n"
.Lieof_end:
.Linum_msg: .ascii "BitJS runtime error: invalid or out-of-range numeric input\n"
.Linum_end:
.Liutf_msg: .ascii "BitJS runtime error: invalid Unicode input\n"
.Liutf_end:
.Liline_msg: .ascii "BitJS runtime error: input line exceeds 1 MiB\n"
.Liline_end:
.Liio_msg: .ascii "BitJS runtime error: input I/O failed\n"
.Liio_end:
