# Native module loader and namespace resolver. Each file retains its
# original source and path. The parser sees a dependency-ordered copy
# with imports/export prefixes replaced by spaces; offsets stay exact.
# Module identity is actual file identity, not spelling of its path.
.equ MD_SIZE,112
# +0 next, +8 path, +16 original source, +24 capacity, +32 length
# +40/+48 identity, +56 state, +64 symbols, +72 flat offset,
# +80 sanitized copy, +88 entry flag, +96 source order bookkeeping.
.equ MS_SIZE,64
# +0 next, +8/+16 local name, +24/+32 canonical name,
# +40 exported (owned declaration only), +48 owner, +56 kind.
.equ MI_SIZE,48
# temporary import spec list: next, remote ptr/len, alias ptr/len, anchor
.equ MODULE_PATH_LIMIT,4064

# All builds share the resolver. Legacy stdin cores have no file context.
# Input: rdi/rsi=name slice. Output: rax/rdx=canonical slice, ecx=found.
# Unknown names deliberately retain their spelling (all real module
# names are mangled, so an unknown cannot resolve another file's symbol).
module_resolve_name:
    mov rax,rdi
    mov rdx,rsi
    xor ecx,ecx
    cmp qword ptr [rip+m_enabled],0
    je .Lmr_ret
    # Compiler-generated identities bypass a second lookup.
    cmp rsi,8
    jb .Lmr_scope
    movabs r8,0x5f6d5f736a625f5f # __bjs_m_
    cmp [rdi],r8
    je .Lmr_internal
    movabs r8,0x5f675f736a625f5f # __bjs_g_
    cmp [rdi],r8
    je .Lmr_internal
.Lmr_scope:
    push r12
    push r13
    push r10
    mov r12,rdi
    mov r13,rsi
    mov rdx,rdi
    # If name is in the generic-expanded source, undo its source map.
    cmp qword ptr [rip+g_lowered],0
    je .Lmr_flat
    mov rsi,[rip+source]
    cmp rdx,rsi
    jb .Lmr_flat
    cmp rdx,[rip+source_end]
    ja .Lmr_flat
    call generic_map_location
.Lmr_flat:
    call module_flat_owner
    test rax,rax
    jz .Lmr_unknown
    mov rdi,rax
    mov rsi,r12
    mov rdx,r13
    call module_find_symbol
    test rax,rax
    jz .Lmr_unknown
    mov rdx,[rax+32]
    mov rax,[rax+24]
    mov ecx,1
    jmp .Lmr_done
.Lmr_unknown:
    mov rax,r12
    mov rdx,r13
    xor ecx,ecx
.Lmr_done:
    pop r10
    pop r13
    pop r12
.Lmr_ret:
    ret
.Lmr_internal:
    mov ecx,1
    ret

# rdx=pointer in flattened original source. rax=module or 0.
module_flat_owner:
    xor eax,eax
    cmp qword ptr [rip+m_enabled],0
    je .Lmfo_ret
    mov r8,rdx
    sub r8,[rip+m_flat_base]
    jc .Lmfo_ret
    mov r9,[rip+m_modules]
.Lmfo_next:
    test r9,r9
    jz .Lmfo_ret
    mov r10,[r9+72]
    cmp r8,r10
    jb .Lmfo_skip
    add r10,[r9+32]
    cmp r8,r10
    jbe .Lmfo_found
.Lmfo_skip:
    mov r9,[r9]
    jmp .Lmfo_next
.Lmfo_found:
    mov rax,r9
.Lmfo_ret:
    ret

# rdi=module, rsi/rdx=local name; returns symbol record or zero.
module_find_symbol:
    push r12
    push r13
    push r14
    mov r12,[rdi+64]
    mov r13,rsi
    mov r14,rdx
.Lmfs_loop:
    test r12,r12
    jz .Lmfs_done
    mov rdi,r13
    mov rsi,r14
    mov rdx,[r12+8]
    mov rcx,[r12+16]
    call g_equal
    test eax,eax
    jnz .Lmfs_done
    mov r12,[r12]
    jmp .Lmfs_loop
.Lmfs_done:
    mov rax,r12
    pop r14
    pop r13
    pop r12
    ret

# Core diagnostic source map after generic_map_location.
# rsi/rdx=source base/token; return original file base/token.
module_map_location:
    cmp qword ptr [rip+m_enabled],0
    je .Lmml_ret
    push rsi
    push rdx
    call module_flat_owner
    pop rdx
    pop rsi
    test rax,rax
    jnz .Lmml_mapped
    mov rax,[rip+m_flat_base]
    add rax,[rip+m_flat_len]
    cmp rdx,rax
    jne .Lmml_ret
    mov rax,[rip+m_root]
    mov rsi,[rax+16]
    mov rdx,rsi
    add rdx,[rax+32]
    jmp .Lmml_path
.Lmml_mapped:
    sub rdx,[rip+m_flat_base]
    sub rdx,[rax+72]
    mov rsi,[rax+16]
    add rdx,rsi
.Lmml_path:
    mov rax,[rax+8]
    mov [rip+m_diag_path],rax
.Lmml_ret:
    ret

# Name of entry-point function, already canonical in module mode.
# rdi/rsi=current free function name, returns eax boolean.
module_is_main:
    cmp qword ptr [rip+m_enabled],0
    jne .Lmim_module
    xor eax,eax
    cmp rsi,4
    jne .Lmim_ret
    cmp dword ptr [rdi],0x6e69616d
    sete al
.Lmim_ret:
    ret
.Lmim_module:
    mov rdx,[rip+m_main_name]
    mov rcx,[rip+m_main_len]
    test rdx,rdx
    jnz g_equal
    xor eax,eax
    ret

# Lexer hook only while scanning original module files. Reserve internal
# names so a user cannot bypass the namespace resolver with a forged ID.
module_check_identifier:
    cmp qword ptr [rip+m_scanning],0
    je .Lmci_ret
    cmp dword ptr [rip+tok],ID
    jne .Lmci_ret
    cmp qword ptr [rip+tok_len],8
    jb .Lmci_ret
    mov rax,[rip+tok_ptr]
    movabs rcx,0x5f6d5f736a625f5f
    cmp [rax],rcx
    je .Lm_reserved
    movabs rcx,0x5f675f736a625f5f
    cmp [rax],rcx
    je .Lm_reserved
.Lmci_ret:
    ret
.Lm_reserved: ERR "identifier prefix __bjs_m_ or __bjs_g_ is reserved in module sources"

.ifdef NATIVE_DRIVER
# Cheap raw prefilter, then lexer confirmation. Preserve old compilation
# and binary output for a root with no real module directives.
module_has_directive:
    push r12
    mov r12,[rip+source]
.Lmhd_raw:
    cmp byte ptr [r12],0
    je .Lmhd_no
    cmp dword ptr [r12],0x6f706d69 # impo
    jne .Lmhd_export
    cmp word ptr [r12+4],0x7472 # rt
    je .Lmhd_scan
.Lmhd_export:
    cmp dword ptr [r12],0x6f707865 # expo
    jne .Lmhd_one
    cmp word ptr [r12+4],0x7472
    je .Lmhd_scan
.Lmhd_one:
    inc r12
    jmp .Lmhd_raw
.Lmhd_scan:
    mov rax,[rip+source]
    mov [rip+cursor],rax
    call next_token
.Lmhd_token:
    mov eax,[rip+tok]
    test eax,eax
    jz .Lmhd_no
    cmp eax,K_IMPORT
    je .Lmhd_yes
    cmp eax,K_EXPORT
    je .Lmhd_yes
    cmp eax,123
    je .Lmhd_brace
    cmp eax,TEMPLATE
    je .Lmhd_template
    call next_token
    jmp .Lmhd_token
.Lmhd_brace:
    call next_token
    call skip_braced_tokens
    call next_token
    jmp .Lmhd_token
.Lmhd_template:
    call skip_template_tokens
    jmp .Lmhd_token
.Lmhd_yes:
    mov eax,1
    jmp .Lmhd_restore
.Lmhd_no:
    xor eax,eax
.Lmhd_restore:
    mov rdx,[rip+source]
    mov [rip+cursor],rdx
    mov [rip+tok_ptr],rdx
    pop r12
    ret

# File identity from the just-read source stat, same OS fields as
# source/destination overwrite guard. Returns rax/rdx.
module_identity:
.if WINDOWS
    mov eax,[rip+native_source_stat+28]
    mov rdx,[rip+native_source_stat+44]
.else
    mov rax,[rip+native_source_stat]
    mov rdx,[rip+native_source_stat+8]
.endif
    ret

# Current source/path already loaded and validated, length at source_end.
# Create module record. rdi=entry flag. Return rax.
module_new:
    push r12
    push r13
    mov r13,rdi
    mov edi,MD_SIZE
    call compiler_arena_alloc
    mov r12,rax
    mov rax,[rip+m_modules]
    mov [r12],rax
    mov [rip+m_modules],r12
    mov rax,[rip+native_source_path]
    mov [r12+8],rax
    mov rax,[rip+source]
    mov [r12+16],rax
    mov rcx,[rip+source+8]
    mov [r12+24],rcx
    mov rcx,[rip+source_end]
    sub rcx,rax
    mov [r12+32],rcx
    call module_identity
    mov [r12+40],rax
    mov [r12+48],rdx
    mov qword ptr [r12+56],1
    mov [r12+88],r13
    mov rdi,[r12+32]
    add rdi,16
    jo compiler_capacity_error
    call compiler_alloc
    mov [r12+80],rax
    mov rdi,rax
    mov rsi,[r12+16]
    mov rcx,[r12+32]
    inc rcx
    cld
    rep movsb
    mov rax,r12
    pop r13
    pop r12
    ret

# Blank original [rsi,rdx) in module's sanitization copy, preserving
# LF/CR for exact byte offsets/line locations; rdi=module.
module_blank:
    sub rdx,rsi
    js compiler_capacity_error
    sub rsi,[rdi+16]
    add rsi,[rdi+80]
.Lmbl:
    test rdx,rdx
    jz .Lmbl_done
    mov al,[rsi]
    cmp al,10
    je .Lmbl_next
    cmp al,13
    je .Lmbl_next
    mov byte ptr [rsi],32
.Lmbl_next:
    inc rsi
    dec rdx
    jmp .Lmbl
.Lmbl_done:
    ret

# Create an owned declaration symbol. rdi=module, rsi=name ptr,
# rdx=len, ecx=export flag, r8d=kind. All namespace names are unique.
module_declare:
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov r12,rdi
    mov r13,rsi
    mov r14,rdx
    mov r15d,ecx
    mov ebx,r8d
    call module_find_symbol
    test rax,rax
    jz .Lmd_new
    cmp ebx,K_FUNCTION
    jne .Lm_name_collision
    cmp qword ptr [rax+56],K_FUNCTION
    jne .Lm_name_collision
    cmp [rax+48],r12
    jne .Lm_name_collision
    cmp [rax+40],r15
    jne .Lm_name_collision
    mov r15,rax
    jmp .Lmd_done
.Lmd_new:
    mov edi,MS_SIZE
    call compiler_arena_alloc
    mov rcx,[r12+64]
    mov [rax],rcx
    mov [r12+64],rax
    mov [rax+8],r13
    mov [rax+16],r14
    mov [rax+40],r15
    mov [rax+48],r12
    mov [rax+56],rbx
    mov r15,rax
    # Stable canonical identifier in the arena.
    sub rsp,GB_SIZE
    mov rdi,rsp
    xor eax,eax
    mov ecx,GB_SIZE/8
    rep stosq
    mov rdi,rsp
    lea rsi,[rip+.Lm_prefix]
    mov rcx,r13
    call g_text
    mov rdi,rsp
    mov rsi,[rip+m_serial]
    inc qword ptr [rip+m_serial]
    jz compiler_capacity_error
    call g_decimal
    mov rdi,rsp
    call g_freeze
    add rsp,GB_SIZE
    mov [r15+24],rax
    mov [r15+32],rdx
    # The only main is a root-file function (regardless of export).
    cmp qword ptr [r12+88],0
    je .Lmd_done
    cmp ebx,K_FUNCTION
    jne .Lmd_done
    cmp r14,4
    jne .Lmd_done
    cmp dword ptr [r13],0x6e69616d
    jne .Lmd_done
    mov [rip+m_main_name],rax
    mov [rip+m_main_len],rdx
.Lmd_done:
    mov rax,r15
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lm_name_collision: ERR "duplicate or conflicting name in module namespace"

# Alias rdi=importing module, rsi=spec, rdx=target module. Only target's
# explicit, owned exports are eligible. Alias is not itself exported.
module_alias:
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r13,rsi
    mov r14,rdx
    mov rdi,r14
    mov rsi,[r13+8]
    mov rdx,[r13+16]
    call module_find_symbol
    test rax,rax
    jz .Lm_missing_export
    cmp qword ptr [rax+40],0
    je .Lm_missing_export
    mov r15,rax
    mov rdi,r12
    mov rsi,[r13+24]
    mov rdx,[r13+32]
    call module_find_symbol
    test rax,rax
    jnz .Lm_name_collision
    mov edi,MS_SIZE
    call compiler_arena_alloc
    mov rcx,[r12+64]
    mov [rax],rcx
    mov [r12+64],rax
    mov rcx,[r13+24]
    mov [rax+8],rcx
    mov rcx,[r13+32]
    mov [rax+16],rcx
    mov rcx,[r15+24]
    mov [rax+24],rcx
    mov rcx,[r15+32]
    mov [rax+32],rcx
    mov rcx,[r15+48]
    mov [rax+48],rcx
    mov rcx,[r15+56]
    mov [rax+56],rcx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lm_missing_export: ERR "imported name is not exported by the target module"

# Contextual 'as' and 'from' leave ordinary identifiers unreserved.
module_is_as:
    xor eax,eax
    cmp dword ptr [rip+tok],ID
    jne .Lmias_ret
    cmp qword ptr [rip+tok_len],2
    jne .Lmias_ret
    mov rcx,[rip+tok_ptr]
    cmp word ptr [rcx],0x7361
    sete al
.Lmias_ret:
    ret
module_expect_from:
    cmp dword ptr [rip+tok],ID
    jne .Lm_import_syntax
    cmp qword ptr [rip+tok_len],4
    jne .Lm_import_syntax
    mov rax,[rip+tok_ptr]
    cmp dword ptr [rax],0x6d6f7266
    jne .Lm_import_syntax
    jmp next_token

# Join path relative to source's directory; preserve physical path
# resolution by not lexically collapsing symlinks or '..'. Quoted import
# paths use portable '/' separators and require explicit .bjs extension.
# rdi=module, rsi=quoted path token pointer, rdx=token len.
module_join_path:
    push r12
    push r13
    push r14
    push r15
    mov r12,[rdi+8]
    lea r13,[rsi+1]
    lea r14,[rdx-2]
    cmp r14,6
    jb .Lm_import_path
    cmp word ptr [r13],0x2f2e # ./
    je .Lmj_path_ok
    cmp word ptr [r13],0x2e2e # ..
    jne .Lm_import_path
    cmp byte ptr [r13+2],47
    jne .Lm_import_path
.Lmj_path_ok:
    cmp dword ptr [r13+r14-4],0x736a622e
    jne .Lm_import_path
    xor ecx,ecx
.Lmj_chars:
    cmp rcx,r14
    jae .Lmj_directory
    mov al,[r13+rcx]
    cmp al,92
    je .Lm_import_path
    cmp al,58
    je .Lm_import_path
    cmp al,34
    je .Lm_import_path
    cmp al,32
    jb .Lm_import_path
    inc rcx
    jmp .Lmj_chars
.Lmj_directory:
    xor r15d,r15d
.if WINDOWS
    # C:relative.bjs has a drive prefix even without directory slash.
    cmp byte ptr [r12+1],58
    jne .Lmj_no_drive
    mov r15d,2
.Lmj_no_drive:
.endif
    xor ecx,ecx
.Lmj_path_scan:
    mov al,[r12+rcx]
    test al,al
    jz .Lmj_allocate
    inc rcx
    cmp al,47
    je .Lmj_separator
.if WINDOWS
    cmp al,92
    je .Lmj_separator
.endif
    jmp .Lmj_path_scan
.Lmj_separator:
    mov r15,rcx
    jmp .Lmj_path_scan
.Lmj_allocate:
    lea rdi,[r15+r14+1]
    cmp rdi,MODULE_PATH_LIMIT
    ja .Lm_import_path
    call compiler_arena_alloc
    push rax
    mov rdi,rax
    mov rsi,r12
    mov rcx,r15
    cld
    rep movsb
    mov rsi,r13
    mov rcx,r14
    rep movsb
    mov byte ptr [rdi],0
    pop rax
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lm_import_path: ERR "module path must be a relative ./ or ../ .bjs path with forward slashes"

# A failed imported file open/read must identify the imported path.
module_read_failure:
    lea rdi,[rip+.Lm_read_error]
    call err_cstr
    mov rdi,[rip+native_source_path]
    call err_cstr
    lea rdi,[rip+.Lm_newline]
    call err_cstr
    mov edi,1
    jmp terminate

# Read/import recursively. rdi=path. Save importer's lexer/source context.
# Duplicate names, symlinks, hardlinks and path case aliases share file
# identity, regardless of textual path spelling. Read once for codegen.
module_load:
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    push qword ptr [rip+source]
    push qword ptr [rip+source+8]
    push qword ptr [rip+source_end]
    push qword ptr [rip+native_source_path]
    push qword ptr [rip+tok_ptr]
    mov [rip+native_source_path],r12
    mov qword ptr [rip+source],0
    mov qword ptr [rip+source+8],0
    mov qword ptr [rip+m_reading],1
    call native_read_source
    mov qword ptr [rip+m_reading],0
    mov rcx,[rip+source]
    mov byte ptr [rcx+rax],0
    mov [rip+cursor],rcx
    mov [rip+tok_ptr],rcx
    add rax,rcx
    mov [rip+source_end],rax
    call module_identity
    mov r13,rax
    mov r14,rdx
    mov r15,[rip+m_modules]
.Lmld_identity:
    test r15,r15
    jz .Lmld_new
    cmp [r15+40],r13
    jne .Lmld_next
    cmp [r15+48],r14
    je .Lmld_existing
.Lmld_next:
    mov r15,[r15]
    jmp .Lmld_identity
.Lmld_existing:
    mov rdi,[rip+source]
    mov rsi,[rip+source+8]
    call os_free
    test rax,rax
    jnz compiler_memory_error
    cmp qword ptr [r15+56],1
    je .Lmld_cycle
    jmp .Lmld_restore
.Lmld_cycle:
    # Restore importer's location before raising diagnostic.
    pop qword ptr [rip+tok_ptr]
    pop qword ptr [rip+native_source_path]
    pop qword ptr [rip+source_end]
    pop qword ptr [rip+source+8]
    pop qword ptr [rip+source]
    ERR "cyclic module import is not supported"
.Lmld_new:
    call validate_source
    xor edi,edi
    call module_new
    mov r15,rax
    mov rdi,r15
    call module_scan
.Lmld_restore:
    pop qword ptr [rip+cursor]
    pop qword ptr [rip+native_source_path]
    pop qword ptr [rip+source_end]
    pop qword ptr [rip+source+8]
    pop qword ptr [rip+source]
    call next_token
    mov rax,r15
    pop r15
    pop r14
    pop r13
    pop r12
    ret

# Parse import directive. Current import token, rdi=module.
# Named imports may alias with contextual 'as'; side-effect imports
# also accepted. Repeated side-effect imports initialize a file once.
module_import:
    push r12
    push r13
    push r14
    push r15
    push rbx
    mov r12,rdi
    mov r13,[rip+tok_ptr] # directive start
    xor r14d,r14d # head import list
    xor r15d,r15d # tail
    call next_token
    cmp dword ptr [rip+tok],STRLIT
    je .Lmi_path
    EXPECT 123
    cmp dword ptr [rip+tok],125
    je .Lmi_named_end
.Lmi_spec:
    cmp dword ptr [rip+tok],ID
    jne .Lm_import_syntax
    mov edi,MI_SIZE
    call compiler_arena_alloc
    mov rbx,rax
    mov rax,[rip+tok_ptr]
    mov [rbx+8],rax
    mov [rbx+24],rax
    mov [rbx+40],rax
    mov rax,[rip+tok_len]
    mov [rbx+16],rax
    mov [rbx+32],rax
    call next_token
    call module_is_as
    test eax,eax
    jz .Lmi_link
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lm_import_syntax
    mov rax,[rip+tok_ptr]
    mov [rbx+24],rax
    mov rax,[rip+tok_len]
    mov [rbx+32],rax
    call next_token
.Lmi_link:
    test r14,r14
    jnz .Lmi_tail
    mov r14,rbx
    jmp .Lmi_tail_done
.Lmi_tail:
    mov [r15],rbx
.Lmi_tail_done:
    mov r15,rbx
    cmp dword ptr [rip+tok],44
    jne .Lmi_named_end
    call next_token
    cmp dword ptr [rip+tok],125
    jne .Lmi_spec
.Lmi_named_end:
    EXPECT 125
    call module_expect_from
.Lmi_path:
    cmp dword ptr [rip+tok],STRLIT
    jne .Lm_import_syntax
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    call module_join_path
    mov rbx,rax
    call next_token
    cmp dword ptr [rip+tok],59
    jne .Lm_import_syntax
    mov r15,[rip+cursor]
    # Save the semicolon location for loader's context restore.
    mov rdi,rbx
    call module_load
    mov rbx,rax # target
.Lmi_alias:
    test r14,r14
    jz .Lmi_blank
    mov rax,[r14+40]
    mov [rip+tok_ptr],rax
    mov rdi,r12
    mov rsi,r14
    mov rdx,rbx
    call module_alias
    mov r14,[r14]
    jmp .Lmi_alias
.Lmi_blank:
    mov rdi,r12
    mov rsi,r13
    mov rdx,r15
    call module_blank
    mov [rip+cursor],r15
    call next_token
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lm_import_syntax: ERR "invalid module import; expected named imports from a quoted path and semicolon"

# Scan imports/declarations, construct module symbols and dependency
# ordered sanitized source. rdi=module. Owner source already current.
module_scan:
    push r12
    push r13
    push r14
    push r15
    push rbx
    inc qword ptr [rip+m_depth]
    cmp qword ptr [rip+m_depth],128
    ja .Lm_depth_error
    mov r12,rdi
    mov rax,[r12+16]
    mov [rip+cursor],rax
    mov qword ptr [rip+m_scanning],1
    call next_token
.Lms_import:
    cmp dword ptr [rip+tok],K_IMPORT
    jne .Lms_top
    mov rdi,r12
    call module_import
    jmp .Lms_import
.Lms_top:
    mov eax,[rip+tok]
    test eax,eax
    jz .Lms_finish
    cmp eax,K_IMPORT
    je .Lm_late_import
    xor r13d,r13d # exported
    cmp eax,K_EXPORT
    jne .Lms_modifiers
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+cursor]
    mov rdi,r12
    call module_blank
    mov r13d,1
    call next_token
.Lms_modifiers:
    mov eax,[rip+tok]
    cmp eax,K_ABSTRACT
    je .Lms_skipmod
    cmp eax,K_FINAL
    jne .Lms_kind
.Lms_skipmod:
    call next_token
    jmp .Lms_modifiers
.Lms_kind:
    mov r14d,eax
    cmp eax,K_CLASS
    je .Lms_name
    cmp eax,K_STRUCT
    je .Lms_name
    cmp eax,K_ENUM
    je .Lms_name
    cmp eax,K_INTERFACE
    je .Lms_name
    cmp eax,K_FUNCTION
    je .Lms_name
    cmp eax,K_LET
    je .Lms_name
    cmp eax,K_CONST
    jne .Lm_export_syntax
.Lms_name:
    call next_token
    cmp dword ptr [rip+tok],ID
    jne .Lm_export_syntax
    mov rdi,r12
    mov rsi,[rip+tok_ptr]
    mov rdx,[rip+tok_len]
    mov ecx,r13d
    mov r8d,r14d
    call module_declare
    call next_token
    cmp r14d,K_LET
    je .Lms_binding
    cmp r14d,K_CONST
    je .Lms_binding
    call g_body_end
    jmp .Lms_next
.Lms_binding:
    call g_binding_end
.Lms_next:
    mov [rip+cursor],rax
    call next_token
    jmp .Lms_top
.Lms_finish:
    # Append a whole sanitized file, only after all dependencies.
    mov rax,[rip+m_flat_len]
    mov [r12+72],rax
    mov rsi,[r12+32]
    add rsi,rax
    jo compiler_capacity_error
    add rsi,17
    jo compiler_capacity_error
    lea rdi,[rip+m_flat]
    call vec_ensure
    mov rdi,rax
    add rdi,[rip+m_flat_len]
    mov rsi,[r12+80]
    mov rcx,[r12+32]
    mov r13,rcx
    cld
    rep movsb
    mov byte ptr [rdi],10
    inc rdi
    mov byte ptr [rdi],0
    inc r13
    add [rip+m_flat_len],r13
    mov rdi,[r12+80]
    mov rsi,[r12+32]
    add rsi,16
    call os_free
    test rax,rax
    jnz compiler_memory_error
    mov qword ptr [r12+80],0
    mov qword ptr [r12+56],2
    dec qword ptr [rip+m_depth]
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lm_late_import: ERR "imports must appear before declarations in a module"
.Lm_export_syntax: ERR "expected top-level declaration after export or in module"
.Lm_depth_error: ERR "module import nesting exceeds 128"

# _start calls after reading/validating root, before generic lowering.
module_lower:
    call module_has_directive
    test eax,eax
    jz .Lml_ret
    mov edi,1
    call module_new
    mov [rip+m_root],rax
    mov rdi,rax
    call module_scan
    mov qword ptr [rip+m_scanning],0
    mov rax,[rip+m_flat]
    mov [rip+m_flat_base],rax
    mov [rip+source],rax
    mov rcx,[rip+m_flat+8]
    mov [rip+source+8],rcx
    mov rcx,[rip+m_flat_len]
    add rcx,rax
    mov [rip+source_end],rcx
    mov [rip+cursor],rax
    mov [rip+tok_ptr],rax
    mov qword ptr [rip+m_enabled],1
.Lml_ret:
    ret
.else
module_lower:
    ret
.endif

.Lm_prefix: .asciz "__bjs_m_"
.Lm_read_error: .asciz "bitjs: error: cannot read imported module: "
.Lm_newline: .asciz "\n"
.bss
.balign 8
m_enabled: .quad 0
m_scanning: .quad 0
m_reading: .quad 0
m_modules: .quad 0
m_root: .quad 0
m_depth: .quad 0
m_serial: .quad 0
m_main_name: .quad 0
m_main_len: .quad 0
m_diag_path: .quad 0
m_flat: .zero 16
m_flat_len: .quad 0
m_flat_base: .quad 0
.text
