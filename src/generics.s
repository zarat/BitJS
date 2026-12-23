# Native generic monomorphization. Original source stays immutable.
# G template record: next, name ptr/len, decl start, body suffix start/end,
# parameter vector ptr/cap/count, kind. G specialization: next, template,
# concrete argument pairs, generated name ptr/len, state (1 active, 2 done).
# G buffer: byte vector ptr/cap/length, source-map vector ptr/cap/count.
# Map record: output offset, length, original anchor, linear flag.
.equ GT_SIZE,96
.equ GS_SIZE,48
.equ GB_SIZE,48
.equ GM_SIZE,32

# Equal byte slices (rdi/rsi and rdx/rcx).
g_equal:
    xor eax,eax
    cmp rsi,rcx
    jne .Lge_ret
    xor r8d,r8d
.Lge_loop:
    cmp r8,rsi
    je .Lge_yes
    mov r9b,[rdi+r8]
    cmp r9b,[rdx+r8]
    jne .Lge_ret
    inc r8
    jmp .Lge_loop
.Lge_yes:
    mov eax,1
.Lge_ret:
    ret

# Non-diagnostic raw lookahead: only enable lowering when a declaration
# keyword is followed by identifier and '<'. Comments count as whitespace.
# Existing non-generic programs go straight to the original parser.
g_ident_char:
    cmp al,48
    jb is_ident_start
    cmp al,57
    ja is_ident_start
    mov eax,1
    ret

g_raw_trivia:
    mov rax,rdi
.Lgrt:
    mov cl,[rax]
    cmp cl,32
    je .Lgrt_one
    cmp cl,9
    je .Lgrt_one
    cmp cl,10
    je .Lgrt_one
    cmp cl,13
    je .Lgrt_one
    cmp cl,47
    jne .Lgrt_done
    cmp byte ptr [rax+1],47
    je .Lgrt_line
    cmp byte ptr [rax+1],42
    jne .Lgrt_done
    add rax,2
.Lgrt_block:
    cmp byte ptr [rax],0
    je .Lgrt_done
    cmp byte ptr [rax],42
    jne .Lgrt_block_next
    cmp byte ptr [rax+1],47
    jne .Lgrt_block_next
    add rax,2
    jmp .Lgrt
.Lgrt_block_next:
    inc rax
    jmp .Lgrt_block
.Lgrt_line:
    inc rax
    cmp byte ptr [rax],0
    je .Lgrt_done
    cmp byte ptr [rax],10
    jne .Lgrt_line
.Lgrt_one:
    inc rax
    jmp .Lgrt
.Lgrt_done:
    ret

g_has_template:
    push r12
    push r13
    mov r12,[rip+source]
.Lght_next:
    mov al,[r12]
    test al,al
    jz .Lght_no
    call is_ident_start
    test eax,eax
    jz .Lght_one
    mov r13,r12
.Lght_word:
    inc r12
    mov al,[r12]
    call g_ident_char
    test eax,eax
    jnz .Lght_word
    mov rax,r12
    sub rax,r13
    cmp rax,4
    je .Lght_enum
    cmp rax,5
    je .Lght_class
    cmp rax,6
    je .Lght_struct
    cmp rax,8
    je .Lght_function
    cmp rax,9
    jne .Lght_next
    movabs rax,0x6361667265746e69 # interfac
    cmp [r13],rax
    jne .Lght_next
    cmp byte ptr [r13+8],101
    jne .Lght_next
    jmp .Lght_candidate
.Lght_enum:
    cmp dword ptr [r13],0x6d756e65
    jne .Lght_next
    jmp .Lght_candidate
.Lght_class:
    cmp dword ptr [r13],0x73616c63 # clas
    jne .Lght_next
    cmp byte ptr [r13+4],115
    jne .Lght_next
    jmp .Lght_candidate
.Lght_struct:
    cmp dword ptr [r13],0x75727473 # stru
    jne .Lght_next
    cmp word ptr [r13+4],0x7463
    jne .Lght_next
    jmp .Lght_candidate
.Lght_function:
    movabs rax,0x6e6f6974636e7566
    cmp [r13],rax
    jne .Lght_next
.Lght_candidate:
    mov rdi,r12
    call g_raw_trivia
    mov r13,rax
    mov al,[r13]
    call is_ident_start
    test eax,eax
    jz .Lght_next
.Lght_name:
    inc r13
    mov al,[r13]
    call g_ident_char
    test eax,eax
    jnz .Lght_name
    mov rdi,r13
    call g_raw_trivia
    cmp byte ptr [rax],60
    jne .Lght_next
    mov eax,1
    jmp .Lght_done
.Lght_one:
    inc r12
    jmp .Lght_next
.Lght_no:
    xor eax,eax
.Lght_done:
    pop r13
    pop r12
    ret

# Append immutable text span to a private buffer; rdi=GB, rsi=bytes,
# rdx=len, rcx=original anchor, r8=linear (0 synthetic, 1 exact).
g_append:
    test rdx,rdx
    jz .Lga_empty
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov r12,rdi
    mov r13,rsi
    mov r14,rdx
    mov r15,rcx
    mov rbx,r8
    mov rsi,[r12+16]
    add rsi,r14
    jo compiler_capacity_error
    inc rsi
    jo compiler_capacity_error
    call vec_ensure
    mov rdi,[r12+16]
    add rdi,rax
    mov rsi,r13
    mov rcx,r14
    cld
    rep movsb
    mov byte ptr [rdi],0
    lea rdi,[r12+24]
    mov rsi,[r12+40]
    inc rsi
    imul rsi,GM_SIZE
    jo compiler_capacity_error
    call vec_ensure
    mov rcx,[r12+40]
    shl rcx,5
    add rax,rcx
    mov rcx,[r12+16]
    mov [rax],rcx
    mov [rax+8],r14
    mov [rax+16],r15
    mov [rax+24],rbx
    add [r12+16],r14
    inc qword ptr [r12+40]
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
.Lga_empty:
    ret

# rdi=GB, rsi=original start, rdx=original end.
g_raw:
    sub rdx,rsi
    js compiler_capacity_error
    mov rcx,rsi
    mov r8d,1
    jmp g_append

# rdi=GB, rsi=NUL text, rcx=diagnostic anchor.
g_text:
    xor edx,edx
.Lgt_len:
    cmp byte ptr [rsi+rdx],0
    je .Lgt_done
    inc rdx
    jmp .Lgt_len
.Lgt_done:
    xor r8d,r8d
    jmp g_append

# Drop a consumed temporary buffer (arena header may stay).
g_drop:
    push r12
    mov r12,rdi
    mov rdi,[r12]
    test rdi,rdi
    jz .Lgd_map
    mov rsi,[r12+8]
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Lgd_map:
    mov rdi,[r12+24]
    test rdi,rdi
    jz .Lgd_done
    mov rsi,[r12+32]
    call os_free
    test rax,rax
    jnz compiler_memory_error
.Lgd_done:
    pop r12
    ret

# Append a fully lowered chunk with its original source-map spans.
# rdi=temporary buffer; consume buffer; global result is not movable input.
g_commit:
    push r12
    push r13
    mov r12,rdi
    xor r13d,r13d
.Lgc_span:
    cmp r13,[r12+40]
    jae .Lgc_done
    mov rax,r13
    shl rax,5
    add rax,[r12+24]
    mov rsi,[r12]
    add rsi,[rax]
    mov rdx,[rax+8]
    mov rcx,[rax+16]
    mov r8,[rax+24]
    lea rdi,[rip+g_result]
    call g_append
    inc r13
    jmp .Lgc_span
.Lgc_done:
    lea rdi,[rip+g_result]
    lea rsi,[rip+.Lg_newline]
    mov rcx,[rip+tok_ptr]
    call g_text
    mov rdi,r12
    call g_drop
    pop r13
    pop r12
    ret

# rdi=GB: freeze canonical type bytes in the compiler arena.
# rax=ptr, rdx=len. Does not include terminating NUL.
g_freeze:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,[r12+16]
    lea rdi,[r13+1]
    call compiler_arena_alloc
    mov r14,rax
    mov rdi,rax
    mov rsi,[r12]
    mov rcx,r13
    cld
    rep movsb
    mov byte ptr [rdi],0
    mov rdi,r12
    call g_drop
    mov rax,r14
    mov rdx,r13
    pop r14
    pop r13
    pop r12
    ret

# rdi=GB, rsi=unsigned number; append canonical decimal.
g_decimal:
    sub rsp,32
    mov rax,rsi
    lea rsi,[rsp+31]
    mov byte ptr [rsi],0
    mov ecx,10
.Lgdec:
    xor edx,edx
    div rcx
    dec rsi
    add dl,48
    mov [rsi],dl
    test rax,rax
    jnz .Lgdec
    mov rcx,[rip+tok_ptr]
    call g_text
    add rsp,32
    ret

# rdi/rsi=name, template or zero.
g_find_template:
    push r12
    push r13
    push r14
    mov r12,[rip+g_templates]
    call module_resolve_name
    mov r13,rax
    mov r14,rdx
.Lgft_loop:
    test r12,r12
    jz .Lgft_done
    mov rdi,r13
    mov rsi,r14
    mov rdx,[r12+80]
    mov rcx,[r12+88]
    call g_equal
    test eax,eax
    jnz .Lgft_done
    mov r12,[r12]
    jmp .Lgft_loop
.Lgft_done:
    mov rax,r12
    pop r14
    pop r13
    pop r12
    ret

# rdi=spec environment (or 0), rsi/rdx=original name slice.
# rax/rdx=concrete canonical type bytes (rax 0 if no parameter).
g_parameter:
    test rdi,rdi
    jz .Lgp_no
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov r12,rdi
    mov r13,rsi
    mov r14,rdx
    mov r15,[r12+8]
    xor ebx,ebx
.Lgp_loop:
    cmp rbx,[r15+64]
    jae .Lgp_missing
    mov rax,rbx
    shl rax,4
    add rax,[r15+48]
    mov rdx,[rax]
    mov rcx,[rax+8]
    mov rdi,r13
    mov rsi,r14
    call g_equal
    test eax,eax
    jnz .Lgp_found
    inc rbx
    jmp .Lgp_loop
.Lgp_found:
    shl rbx,4
    add rbx,[r12+16]
    mov rax,[rbx]
    mov rdx,[rbx+8]
    jmp .Lgp_done
.Lgp_missing:
    xor eax,eax
.Lgp_done:
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lgp_no:
    xor eax,eax
    ret

# No user identifier may collide with the private generated namespace
# when the lowering pass is active. The original source is scanned only.
g_check_reserved:
    cmp dword ptr [rip+tok],ID
    jne .Lgcr_ret
    cmp qword ptr [rip+tok_len],8
    jb .Lgcr_ret
    mov rax,[rip+tok_ptr]
    movabs rdx,0x5f675f736a625f5f # __bjs_g_
    cmp [rax],rdx
    je .Lg_reserved
.Lgcr_ret:
    ret
.Lg_reserved: ERR "identifier prefix __bjs_g_ is reserved for generic specialization"

# Type argument grammar is deliberately type-only (no const arguments).
# Split >, >>, >>>, >=, >>= etc. one character at a time in this context.
g_gt:
    mov rax,[rip+tok_ptr]
    cmp byte ptr [rax],62
    jne .Lg_arg_close
    inc rax
    push rax
    mov [rip+cursor],rax
    call next_token
    pop rax
    ret
.Lg_arg_close: ERR "expected closing > in generic argument list"

# rdi=environment. Parse canonical concrete type; return arena ptr/len.
# Current token is the first type token; leave next token current.
g_type_argument:
    push r12
    push r13
    push r14
    push r15
    sub rsp,GB_SIZE
    mov r12,rdi
    mov r13,rsp
    mov rdi,r13
    xor eax,eax
    mov ecx,GB_SIZE/8
    rep stosq
    inc qword ptr [rip+g_type_depth]
    cmp qword ptr [rip+g_type_depth],128
    ja .Lg_type_depth
    mov eax,[rip+tok]
    cmp eax,ID
    je .Lgta_id
    cmp eax,K_I32
    jb .Lg_type_invalid
    cmp eax,K_STRING
    jbe .Lgta_primitive
    cmp eax,K_I8
    jb .Lgta_wide
    cmp eax,K_U64
    jbe .Lgta_primitive
.Lgta_wide:
    cmp eax,K_CHAR
    je .Lgta_primitive
    cmp eax,K_I128
    je .Lgta_primitive
    cmp eax,K_U128
    jne .Lg_type_invalid
.Lgta_primitive:
    # First spelling for a primitive token is its canonical spelling.
    mov r14d,eax
    lea r15,[rip+keyword_table]
.Lgta_kw:
    cmp [r15],r14d
    je .Lgta_kw_found
    cmp dword ptr [r15],0
    je .Lg_type_invalid
    add r15,4
.Lgta_kw_skip:
    cmp byte ptr [r15],0
    je .Lgta_kw_next
    inc r15
    jmp .Lgta_kw_skip
.Lgta_kw_next:
    inc r15
    jmp .Lgta_kw
.Lgta_kw_found:
    lea rsi,[r15+4]
    mov rdi,r13
    mov rcx,[rip+tok_ptr]
    call g_text
    call next_token
    jmp .Lgta_array
.Lgta_id:
    call g_check_reserved
    mov r14,[rip+tok_ptr]
    mov r15,[rip+tok_len]
    mov rdi,r12
    mov rsi,r14
    mov rdx,r15
    call g_parameter
    test rax,rax
    jz .Lgta_template
    mov rdi,r13
    mov rsi,rax
    mov rcx,r14
    xor r8d,r8d
    call g_append
    call next_token
    jmp .Lgta_array
.Lgta_template:
    mov rdi,r14
    mov rsi,r15
    call g_find_template
    test rax,rax
    jz .Lgta_nominal
    mov r15,rax
    call next_token
    cmp dword ptr [rip+tok],60
    jne .Lg_type_bare
    mov rdi,r15
    mov rsi,r12
    call g_arguments
    mov rdi,r13
    mov rsi,[rax+24]
    mov rdx,[rax+32]
    mov rcx,r14
    xor r8d,r8d
    call g_append
    jmp .Lgta_array
.Lgta_nominal:
    mov rdi,r14
    mov rsi,r15
    call module_resolve_name
    cmp qword ptr [rip+m_enabled],0
    je .Lgta_nominal_append
    test ecx,ecx
    jz .Lg_nominal_scope
.Lgta_nominal_append:
    mov rdi,r13
    mov rsi,rax
    mov rcx,r14
    xor r8d,r8d
    call g_append
    call next_token
.Lgta_array:
    cmp dword ptr [rip+tok],91
    jne .Lgta_done
    mov rdi,r13
    lea rsi,[rip+.Lg_lbracket]
    mov rcx,[rip+tok_ptr]
    call g_text
    call next_token
    cmp dword ptr [rip+tok],93
    je .Lgta_rbracket
    cmp dword ptr [rip+tok],INTLIT
    jne .Lg_type_invalid
    cmp dword ptr [rip+tok_numtype],0
    jne .Lg_type_invalid
    cmp qword ptr [rip+tok_high],0
    jne .Lg_type_invalid
    mov rsi,[rip+tok_val]
    test rsi,rsi
    jle .Lg_type_invalid
    mov rdi,r13
    call g_decimal
    call next_token
.Lgta_rbracket:
    cmp dword ptr [rip+tok],93
    jne .Lg_type_invalid
    mov rdi,r13
    lea rsi,[rip+.Lg_rbracket]
    mov rcx,[rip+tok_ptr]
    call g_text
    call next_token
    jmp .Lgta_array
.Lgta_done:
    dec qword ptr [rip+g_type_depth]
    mov rdi,r13
    call g_freeze
    add rsp,GB_SIZE
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lg_nominal_scope: ERR "generic argument type is not visible in this module"
.Lg_type_invalid: ERR "generic argument must be a concrete non-void value type"
.Lg_type_bare: ERR "generic type requires explicit type arguments"
.Lg_type_depth: ERR "generic type nesting exceeds 128"

# rdi=template, rsi=environment; current '<'.
# Return specialization in rax and source pointer after closing '>' in rdx.
g_arguments:
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov r12,rdi
    mov r13,rsi
    mov r15,[rip+tok_ptr]
    mov rdi,[r12+64]
    shl rdi,4
    jo compiler_capacity_error
    call compiler_arena_alloc
    mov r14,rax
    xor ebx,ebx
    call next_token
.Lgarg_next:
    cmp rbx,[r12+64]
    jae .Lg_arity
    mov rax,[rip+tok_ptr]
    cmp byte ptr [rax],62
    je .Lg_arity
    mov rdi,r13
    call g_type_argument
    mov rcx,rbx
    shl rcx,4
    mov [r14+rcx],rax
    mov [r14+rcx+8],rdx
    inc rbx
    cmp dword ptr [rip+tok],44
    jne .Lgarg_end
    call next_token
    jmp .Lgarg_next
.Lgarg_end:
    cmp rbx,[r12+64]
    jne .Lg_arity
    call g_gt
    push rax
    mov rdi,r12
    mov rsi,r14
    mov rdx,r15
    call g_specialize
    pop rdx
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lg_arity: ERR "wrong number of generic type arguments"

# rdi=template, rsi=canonical argument pairs, rdx=use-site anchor.
# Memoization keyed by template identity and canonical type bytes.
# Complete dependencies before the current declaration; direct recursion
# with the same argument tuple shares the active generated symbol.
g_specialize:
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov r12,rdi
    mov r13,rsi
    mov r15,rdx
    mov r14,[rip+g_specs]
.Lgs_find:
    test r14,r14
    jz .Lgs_new
    cmp [r14+8],r12
    jne .Lgs_next
    xor ebx,ebx
.Lgs_compare:
    cmp rbx,[r12+64]
    jae .Lgs_found
    mov rax,rbx
    shl rax,4
    mov rdi,[r13+rax]
    mov rsi,[r13+rax+8]
    add rax,[r14+16]
    mov rdx,[rax]
    mov rcx,[rax+8]
    call g_equal
    test eax,eax
    jz .Lgs_next
    inc rbx
    jmp .Lgs_compare
.Lgs_next:
    mov r14,[r14]
    jmp .Lgs_find
.Lgs_found:
    # A direct self reference is fine; a cross-template active dependency
    # would require forward declarations in the core parser.
    cmp qword ptr [r14+40],1
    jne .Lgs_done
    cmp r14,[rip+g_active]
    jne .Lg_generic_cycle
    jmp .Lgs_done
.Lgs_new:
    inc qword ptr [rip+g_expansion_depth]
    cmp qword ptr [rip+g_expansion_depth],64
    ja .Lg_expansion_depth
    # Save the calling lexer position and current active specialization.
    push qword ptr [rip+tok_ptr]
    push qword ptr [rip+g_active]
    mov edi,GS_SIZE
    call compiler_arena_alloc
    mov r14,rax
    mov rax,[rip+g_specs]
    mov [r14],rax
    mov [rip+g_specs],r14
    mov [r14+8],r12
    mov [r14+16],r13
    mov qword ptr [r14+40],1
    mov [rip+g_active],r14
    sub rsp,GB_SIZE
    mov rbx,rsp
    mov rdi,rbx
    xor eax,eax
    mov ecx,GB_SIZE/8
    rep stosq
    mov rdi,rbx
    lea rsi,[rip+.Lg_prefix]
    mov rcx,r15
    call g_text
    mov rdi,rbx
    mov rsi,[rip+g_serial]
    inc qword ptr [rip+g_serial]
    jz compiler_capacity_error
    call g_decimal
    mov rdi,rbx
    call g_freeze
    mov [r14+24],rax
    mov [r14+32],rdx
    # Build specialized declaration in temporary buffer; dependencies
    # encountered during lowering are committed separately first.
    mov rdi,rbx
    xor eax,eax
    mov ecx,GB_SIZE/8
    rep stosq
    mov rdi,rbx
    mov rsi,[r12+24]
    mov rdx,[r12+8]
    call g_raw
    mov rdi,rbx
    mov rsi,[r14+24]
    mov rdx,[r14+32]
    mov rcx,[r12+8]
    xor r8d,r8d
    call g_append
    # separator is essential when suffix starts at an identifier, e.g.
    # class A<T>extends Base.
    mov rdi,rbx
    lea rsi,[rip+.Lg_space]
    mov rcx,[r12+8]
    call g_text
    mov rdi,[r12+32]
    mov rsi,[r12+40]
    mov rdx,r14
    mov rcx,rbx
    call g_lower_range
    # Validate all concrete arguments even when the template does not
    # use them. Internal directive goes through the real type parser.
    xor ebx,ebx
.Lgs_check_arg:
    cmp rbx,[r12+64]
    jae .Lgs_commit
    lea rdi,[rip+g_result]
    lea rsi,[rip+.Lg_check]
    mov rcx,r15
    call g_text
    mov rax,rbx
    shl rax,4
    lea rdi,[rip+g_result]
    mov rsi,[r13+rax]
    mov rdx,[r13+rax+8]
    mov rcx,r15
    xor r8d,r8d
    call g_append
    lea rdi,[rip+g_result]
    lea rsi,[rip+.Lg_semicolon]
    mov rcx,r15
    call g_text
    inc rbx
    jmp .Lgs_check_arg
.Lgs_commit:
    mov rdi,rsp
    call g_commit
    add rsp,GB_SIZE
    mov qword ptr [r14+40],2
    pop qword ptr [rip+g_active]
    pop qword ptr [rip+cursor]
    call next_token
    dec qword ptr [rip+g_expansion_depth]
.Lgs_done:
    mov rax,r14
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lg_generic_cycle: ERR "cyclic generic specialization requires unsupported forward declaration"
.Lg_expansion_depth: ERR "generic specialization depth exceeds 64"

# Lower a template string, preserving raw segments and recursively lowering
# only actual interpolation expressions. Existing scanner finds matching '}'.
# rdi=opening backtick, rsi=env, rdx=GB; cursor after backtick.
# Return raw pointer immediately after terminating backtick.
g_lower_template:
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r13,rsi
    mov r14,rdx
.Lglt_segment:
    call scan_template_segment
    mov r15,[rip+cursor]
    push rax
    mov rdi,r14
    mov rsi,r12
    mov rdx,r15
    call g_raw
    pop rax
    test eax,eax
    jz .Lglt_done
    call next_token
    call skip_braced_tokens
    mov r12,[rip+tok_ptr]
    push qword ptr [rip+cursor]
    mov rdi,r15
    mov rsi,r12
    mov rdx,r13
    mov rcx,r14
    call g_lower_range
    pop qword ptr [rip+cursor]
    # The next raw span begins at the interpolation's closing brace.
    jmp .Lglt_segment
.Lglt_done:
    mov rax,r15
    pop r15
    pop r14
    pop r13
    pop r12
    ret

# rdi=start, rsi=end (exclusive original source), rdx=spec or zero,
# rcx=temporary output buffer. Replace only lexical identifiers, not
# comments, quotes or template raw text. Nested specializations restore
# the first token following their generic argument lists.
g_lower_range:
    push r12
    push r13
    push r14
    push r15
    push rbx
    sub rsp,24
    mov r12,rdi
    mov r13,rsi
    mov r14,rdx
    mov r15,rcx
    mov dword ptr [rsp],0 # previous token kind
    mov [rip+cursor],rdi
    call next_token
.Lgl_loop:
    mov rbx,[rip+tok_ptr]
    cmp rbx,r13
    jae .Lgl_done
    mov eax,[rip+tok]
    test eax,eax
    jz .Lgl_done
    cmp eax,TEMPLATE
    je .Lgl_template
    cmp eax,ID
    jne .Lgl_next
    call g_check_reserved
    mov rdi,r14
    mov rsi,rbx
    mov rdx,[rip+tok_len]
    call g_parameter
    test rax,rax
    jz .Lgl_generic
    # A parameter name is reserved in the template. Do not silently
    # permit its use as a field/binding/method declaration or .member.
    cmp dword ptr [rsp],46
    je .Lg_parameter_position
    mov [rsp+8],rax
    mov [rsp+16],rdx
    call next_token
    cmp dword ptr [rip+tok],58
    je .Lg_parameter_position
    cmp dword ptr [rip+tok],61
    je .Lg_parameter_position
    cmp dword ptr [rip+tok],40
    jne .Lgl_param_ok
    cmp dword ptr [rsp],K_NEW
    jne .Lg_parameter_position
.Lgl_param_ok:
    # Typed positions and nominal constructors/static/record syntax.
    mov eax,[rsp]
    cmp eax,58
    je .Lgl_param_emit
    cmp eax,60
    je .Lgl_param_emit
    cmp eax,40
    je .Lgl_param_emit
    cmp eax,44
    je .Lgl_param_emit
    cmp eax,K_NEW
    je .Lgl_param_emit
    cmp eax,K_EXTENDS
    je .Lgl_param_emit
    cmp eax,K_IMPLEMENTS
    je .Lgl_param_emit
    cmp eax,K_INSTANCEOF
    je .Lgl_param_emit
    cmp dword ptr [rip+tok],123
    je .Lgl_param_emit
    cmp dword ptr [rip+tok],46
    jne .Lg_parameter_position
.Lgl_param_emit:
    mov rdi,r15
    mov rsi,r12
    mov rdx,rbx
    call g_raw
    mov rdi,r15
    mov rsi,[rsp+8]
    mov rdx,[rsp+16]
    mov rcx,rbx
    xor r8d,r8d
    call g_append
    # Replacement ends exactly at original identifier end; next lexer
    # token may be separated by trivia, which remains in next raw span.
    mov r12,rbx
.Lgl_param_end:
    inc r12
    mov al,[r12]
    call g_ident_char
    test eax,eax
    jnz .Lgl_param_end
    mov dword ptr [rsp],ID
    jmp .Lgl_loop
.Lgl_generic:
    mov rdi,rbx
    mov rsi,[rip+tok_len]
    call g_find_template
    test rax,rax
    jz .Lgl_next
    # Member names do not participate in top-level template lookup.
    cmp dword ptr [rsp],46
    je .Lgl_next
    mov [rsp+8],rax
    call next_token
    cmp dword ptr [rip+tok],60
    jne .Lg_type_bare
    mov rdi,[rsp+8]
    mov rsi,r14
    call g_arguments
    mov [rsp+8],rax
    mov [rsp+16],rdx
    mov rdi,r15
    mov rsi,r12
    mov rdx,rbx
    call g_raw
    mov rax,[rsp+8]
    mov rdi,r15
    mov rsi,[rax+24]
    mov rdx,[rax+32]
    mov rcx,rbx
    xor r8d,r8d
    call g_append
    mov r12,[rsp+16]
    mov rdi,r15
    lea rsi,[rip+.Lg_space]
    mov rcx,rbx
    call g_text
.Lgl_no_args:
    mov dword ptr [rsp],ID
    jmp .Lgl_loop
.Lgl_template:
    mov rdi,r15
    mov rsi,r12
    mov rdx,rbx
    call g_raw
    mov rdi,rbx
    mov rsi,r14
    mov rdx,r15
    call g_lower_template
    mov r12,rax
    mov [rip+cursor],rax
    mov dword ptr [rsp],TEMPLATE
    call next_token
    jmp .Lgl_loop
.Lgl_next:
    mov eax,[rip+tok]
    mov [rsp],eax
    call next_token
    jmp .Lgl_loop
.Lgl_done:
    mov rdi,r15
    mov rsi,r12
    mov rdx,r13
    call g_raw
    add rsp,24
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lg_parameter_position: ERR "generic type parameter cannot be used as a value or member name"

# Append a new type parameter to template r12. Token is ID.
g_add_param:
    push r13
    push r14
    push r15
    mov r13,[rip+tok_ptr]
    mov r14,[rip+tok_len]
    xor r15d,r15d
.Lgap_dup:
    cmp r15,[r12+64]
    jae .Lgap_new
    mov rax,r15
    shl rax,4
    add rax,[r12+48]
    mov rdi,r13
    mov rsi,r14
    mov rdx,[rax]
    mov rcx,[rax+8]
    call g_equal
    test eax,eax
    jnz .Lg_duplicate_param
    inc r15
    jmp .Lgap_dup
.Lgap_new:
    lea rdi,[r12+48]
    lea rsi,[r15+1]
    shl rsi,4
    jo compiler_capacity_error
    call vec_ensure
    shl r15,4
    mov [rax+r15],r13
    mov [rax+r15+8],r14
    inc qword ptr [r12+64]
    pop r15
    pop r14
    pop r13
    ret
.Lg_duplicate_param: ERR "duplicate generic type parameter"

# Names already encountered at file scope, to reject a template/ordinary
# declaration collision in either direction. Ordinary duplicates remain
# the core parser's responsibility. rdi=name, rsi=len, edx=generic flag.
g_register_name:
    push r12
    push r13
    push r14
    push r15
    mov r14d,edx
    call module_resolve_name
    mov r12,rax
    mov r13,rdx
    mov r15,[rip+g_names]
.Lgrn_scan:
    test r15,r15
    jz .Lgrn_add
    mov rdi,r12
    mov rsi,r13
    mov rdx,[r15+8]
    mov rcx,[r15+16]
    call g_equal
    test eax,eax
    jz .Lgrn_next
    mov eax,[r15+24]
    or eax,r14d
    jnz .Lg_duplicate_name
.Lgrn_next:
    mov r15,[r15]
    jmp .Lgrn_scan
.Lgrn_add:
    mov edi,32
    call compiler_arena_alloc
    mov rcx,[rip+g_names]
    mov [rax],rcx
    mov [rax+8],r12
    mov [rax+16],r13
    mov [rax+24],r14
    mov [rip+g_names],rax
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lg_duplicate_name: ERR "generic declaration name conflicts with an existing declaration"

# Given current token in a non-binding top-level declaration, advance to
# its matching body close (ignoring comments/strings/interpolations).
g_body_end:
.Lgbe_seek:
    mov eax,[rip+tok]
    test eax,eax
    jz .Lg_body_error
    cmp eax,123
    je .Lgbe_open
    cmp eax,TEMPLATE
    je .Lgbe_template
    cmp eax,59
    je .Lg_body_error
    call next_token
    jmp .Lgbe_seek
.Lgbe_template:
    call skip_template_tokens
    jmp .Lgbe_seek
.Lgbe_open:
    call next_token
    call skip_braced_tokens
    mov rax,[rip+cursor]
    ret
.Lg_body_error: ERR "expected declaration body in generic source"

# Global let/const end at top-level semicolon; braced struct literals
# and template interpolation may contain nested braces.
g_binding_end:
    mov eax,[rip+tok]
    test eax,eax
    jz .Lg_body_error
    cmp eax,59
    je .Lgbe_binding_done
    cmp eax,123
    jne .Lgbe_binding_template
    call next_token
    call skip_braced_tokens
    call next_token
    jmp g_binding_end
.Lgbe_binding_template:
    cmp eax,TEMPLATE
    jne .Lgbe_binding_next
    call skip_template_tokens
    jmp g_binding_end
.Lgbe_binding_next:
    call next_token
    jmp g_binding_end
.Lgbe_binding_done:
    mov rax,[rip+cursor]
    ret

# Entry before ordinary parsing. Collect templates in source order and
# specialize uses before each ordinary top-level declaration.
generic_lower:
    call g_has_template
    test eax,eax
    jz .Lgeneric_return
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov rax,[rip+source]
    mov [rip+g_original_source],rax
    mov rax,[rip+source_end]
    mov [rip+g_original_end],rax
    mov rax,[rip+source]
    mov [rip+cursor],rax
    call next_token
.Lgeneric_top:
    cmp dword ptr [rip+tok],0
    je .Lgeneric_finish
    mov r13,[rip+tok_ptr] # declaration start
.Lgeneric_modifiers:
    mov eax,[rip+tok]
    cmp eax,K_ABSTRACT
    je .Lgeneric_modifier
    cmp eax,K_FINAL
    jne .Lgeneric_kind
.Lgeneric_modifier:
    call next_token
    jmp .Lgeneric_modifiers
.Lgeneric_kind:
    mov r14d,eax
    cmp eax,K_CLASS
    je .Lgeneric_name
    cmp eax,K_STRUCT
    je .Lgeneric_name
    cmp eax,K_INTERFACE
    je .Lgeneric_name
    cmp eax,K_FUNCTION
    je .Lgeneric_name
    cmp eax,K_ENUM
    je .Lgeneric_name
    cmp eax,K_LET
    je .Lgeneric_name
    cmp eax,K_CONST
    jne .Lg_top_error
.Lgeneric_name:
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lg_top_error
    call g_check_reserved
    mov r15,[rip+tok_ptr]
    mov rbx,[rip+tok_len]
    call next_token
    cmp dword ptr [rip+tok],60
    jne .Lgeneric_ordinary
    cmp r14d,K_ENUM
    je .Lg_template_kind
    cmp r14d,K_LET
    je .Lg_template_kind
    cmp r14d,K_CONST
    je .Lg_template_kind
    cmp r14d,K_FUNCTION
    jne .Lgeneric_template
    cmp rbx,4
    jne .Lgeneric_template
    cmp dword ptr [r15],0x6e69616d
    je .Lg_generic_main
.Lgeneric_template:
    mov rdi,r15
    mov rsi,rbx
    mov edx,1
    call g_register_name
    mov edi,GT_SIZE
    call compiler_arena_alloc
    mov r12,rax
    mov [r12+8],r15
    mov [r12+16],rbx
    mov [r12+24],r13
    mov [r12+72],r14
    mov rdi,r15
    mov rsi,rbx
    call module_resolve_name
    mov [r12+80],rax
    mov [r12+88],rdx
    call next_token
.Lgeneric_param:
    cmp dword ptr [rip+tok],ID
    jne .Lg_parameter_error
    call g_check_reserved
    mov rax,[rip+tok_len]
    cmp rax,[r12+16]
    jne .Lgeneric_param_ok
    mov rdi,[rip+tok_ptr]
    mov rsi,rax
    mov rdx,[r12+8]
    mov rcx,[r12+16]
    call g_equal
    test eax,eax
    jnz .Lg_parameter_error
.Lgeneric_param_ok:
    call g_add_param
    call next_token
    cmp dword ptr [rip+tok],44
    jne .Lgeneric_params_end
    call next_token
    jmp .Lgeneric_param
.Lgeneric_params_end:
    call g_gt
    mov [r12+32],rax # exact after '>', including any following trivia
    call g_body_end
    mov [r12+40],rax
    mov rcx,[rip+g_templates]
    mov [r12],rcx
    mov [rip+g_templates],r12
    jmp .Lgeneric_next
.Lgeneric_ordinary:
    mov rdi,r15
    mov rsi,rbx
    xor edx,edx
    call g_register_name
    cmp r14d,K_LET
    je .Lgeneric_binding
    cmp r14d,K_CONST
    je .Lgeneric_binding
    call g_body_end
    jmp .Lgeneric_range
.Lgeneric_binding:
    call g_binding_end
.Lgeneric_range:
    mov r12,rax # original end
    sub rsp,GB_SIZE
    mov rdi,rsp
    xor eax,eax
    mov ecx,GB_SIZE/8
    rep stosq
    mov rdi,r13
    mov rsi,r12
    xor edx,edx
    mov rcx,rsp
    call g_lower_range
    mov rdi,rsp
    call g_commit
    add rsp,GB_SIZE
    mov rax,r12
.Lgeneric_next:
    mov [rip+cursor],rax
    call next_token
    jmp .Lgeneric_top
.Lgeneric_finish:
    cmp qword ptr [rip+g_templates],0
    jne .Lgeneric_finish_real
    lea rdi,[rip+g_result]
    call g_drop
    mov rax,[rip+source]
    mov [rip+cursor],rax
    mov [rip+tok_ptr],rax
    jmp .Lgeneric_pop
.Lgeneric_finish_real:
    # Preserve EOF diagnostics. A generic-only source still has a
    # valid empty lowered buffer and produces missing-main normally.
    lea rdi,[rip+g_result]
    mov rsi,[rip+g_result+16]
    add rsi,16
    jo compiler_capacity_error
    call vec_ensure
    mov rdx,[rip+g_result+16]
    lea rcx,[rax+rdx]
    mov byte ptr [rcx],0
    mov [rip+source_end],rcx
    mov [rip+source],rax
    mov rcx,[rip+g_result+8]
    mov [rip+source+8],rcx
    mov [rip+cursor],rax
    mov [rip+tok_ptr],rax
    mov qword ptr [rip+g_lowered],1
.Lgeneric_pop:
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
.Lgeneric_return:
    ret
.Lg_top_error: ERR "expected top-level declaration in generic source"
.Lg_template_kind: ERR "only classes, structs, interfaces and free functions may be generic"
.Lg_generic_main: ERR "main cannot be generic"
.Lg_parameter_error: ERR "expected unique generic type parameter name"

# Internal directive emitted by lowering; no generated runtime code.
# Return eax=1 if handled, 0 if ordinary token. Only lowered input may
# contain these private identifiers; original identifiers were rejected.
generic_check:
    xor eax,eax
    cmp qword ptr [rip+g_lowered],0
    je .Lgcc_return
    cmp dword ptr [rip+tok],ID
    jne .Lgcc_return
    cmp qword ptr [rip+tok_len],13
    jne .Lgcc_return
    mov rdi,[rip+tok_ptr]
    mov esi,13
    lea rdx,[rip+.Lg_check_name]
    mov ecx,13
    call g_equal
    test eax,eax
    jz .Lgcc_return
    call next_token
    call parse_type
    cmp eax,TVOID
    je .Lg_type_invalid
    EXPECT 59
    mov eax,1
.Lgcc_return:
    ret

# Diagnostic source location mapping after expansion.
# rsi=current source, rdx=current token -> original base and byte pointer.
generic_map_location:
    cmp qword ptr [rip+g_lowered],0
    je .Lgml_ret
    sub rdx,rsi
    mov rsi,[rip+g_original_source]
    cmp rdx,[rip+g_result+16]
    jae .Lgml_eof
    mov r8,[rip+g_result+24]
    mov rcx,[rip+g_result+40]
.Lgml_loop:
    test rcx,rcx
    jz .Lgml_eof
    mov rax,[r8]
    cmp rdx,rax
    jb .Lgml_eof
    add rax,[r8+8]
    cmp rdx,rax
    jb .Lgml_found
    add r8,GM_SIZE
    dec rcx
    jmp .Lgml_loop
.Lgml_found:
    sub rdx,[r8]
    cmp qword ptr [r8+24],0
    jne .Lgml_linear
    xor edx,edx
.Lgml_linear:
    add rdx,[r8+16]
    ret
.Lgml_eof:
    mov rdx,[rip+g_original_end]
.Lgml_ret:
    ret

.Lg_prefix: .asciz "__bjs_g_"
.Lg_check_name: .asciz "__bjs_g_check"
.Lg_check: .asciz "__bjs_g_check "
.Lg_semicolon: .asciz ";\n"
.Lg_space: .asciz " "
.Lg_newline: .asciz "\n"
.Lg_lbracket: .asciz "["
.Lg_rbracket: .asciz "]"
.bss
.balign 8
g_templates: .quad 0
g_specs: .quad 0
g_names: .quad 0
g_active: .quad 0
g_serial: .quad 0
g_expansion_depth: .quad 0
g_type_depth: .quad 0
g_original_source: .quad 0
g_original_end: .quad 0
g_lowered: .quad 0
g_result: .zero GB_SIZE
.text
