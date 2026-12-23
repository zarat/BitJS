# Native CLI. No shell, process spawn, libc, assembler or linker at compiler time.
.text
.equ NCLI_PATH_MAX,4096
native_init:
    mov dword ptr [rip+opt_level],1
    mov dword ptr [rip+native_target],WINDOWS
.if WINDOWS
    call native_windows_args
    mov r12,[rip+native_argc]
    lea r13,[rip+native_argv]
.else
    lea rax,[rsp+8]
    mov r12,[rax]
    lea r13,[rax+8]
.endif
    test r12,r12
    jz .Lcli_invalid
    dec r12
    add r13,8
.Lcli_arg:
    test r12,r12
    jz .Lcli_done
    mov r14,[r13]
    mov rdi,r14
    lea rsi,[rip+.Lcli_version]
    call native_equal
    test eax,eax
    jnz .Lcli_print_version
    mov rdi,r14
    lea rsi,[rip+.Lcli_help]
    call native_equal
    test eax,eax
    jnz .Lcli_print_help
    mov rdi,r14
    lea rsi,[rip+.Lcli_h]
    call native_equal
    test eax,eax
    jnz .Lcli_print_help
    mov rdi,r14
    lea rsi,[rip+.Lcli_target]
    call native_equal
    test eax,eax
    jnz .Lcli_next_target
    mov rdi,r14
    lea rsi,[rip+.Lcli_target_eq]
    call nb_prefix
    test rax,rax
    jnz .Lcli_target_value
    mov rdi,r14
    lea rsi,[rip+.Lcli_o]
    call native_equal
    test eax,eax
    jnz .Lcli_output
    mov rdi,r14
    lea rsi,[rip+.Lcli_ir]
    call native_equal
    test eax,eax
    jnz .Lcli_set_ir
    mov rdi,r14
    lea rsi,[rip+.Lcli_typed_ir]
    call native_equal
    test eax,eax
    jnz .Lcli_set_typed_ir
    mov rdi,r14
    lea rsi,[rip+.Lcli_O0]
    call native_equal
    test eax,eax
    jnz .Lcli_set_O0
    mov rdi,r14
    lea rsi,[rip+.Lcli_O1]
    call native_equal
    test eax,eax
    jnz .Lcli_set_O1
    mov rdi,r14
    lea rsi,[rip+.Lcli_opt]
    call native_equal
    test eax,eax
    jnz .Lcli_opt_value
    cmp byte ptr [r14],'-'
    je .Lcli_invalid
    cmp qword ptr [rip+native_source_path],0
    jne .Lcli_invalid
    mov [rip+native_source_path],r14
    jmp .Lcli_next
.Lcli_next_target:
    cmp r12,2
    jb .Lcli_invalid
    dec r12
    add r13,8
    mov rax,[r13]
.Lcli_target_value:
    mov r14,rax
    mov rdi,r14
    lea rsi,[rip+.Lcli_elf]
    call native_equal
    test eax,eax
    jnz .Lcli_elf_target
    mov rdi,r14
    lea rsi,[rip+.Lcli_pe]
    call native_equal
    test eax,eax
    jz .Lcli_invalid
    mov dword ptr [rip+native_target],1
    jmp .Lcli_next
.Lcli_elf_target:
    mov dword ptr [rip+native_target],0
    jmp .Lcli_next
.Lcli_output:
    cmp r12,2
    jb .Lcli_invalid
    dec r12
    add r13,8
    mov rax,[r13]
    mov [rip+native_output_path],rax
    jmp .Lcli_next
.Lcli_opt_value:
    cmp r12,2
    jb .Lcli_invalid
    dec r12
    add r13,8
    mov rax,[r13]
    cmp word ptr [rax],0x30
    je .Lcli_set_O0
    cmp word ptr [rax],0x31
    jne .Lcli_invalid
.Lcli_set_O1:
    mov dword ptr [rip+opt_level],1
    jmp .Lcli_next
.Lcli_set_O0:
    mov dword ptr [rip+opt_level],0
    jmp .Lcli_next
.Lcli_set_ir:
    mov dword ptr [rip+native_ir],1
    jmp .Lcli_next
.Lcli_set_typed_ir:
    mov dword ptr [rip+native_ir],2
.Lcli_next:
    dec r12
    add r13,8
    jmp .Lcli_arg

.Lcli_done:
    mov rdi,[rip+native_source_path]
    test rdi,rdi
    jz .Lcli_invalid
    call native_strlen
    cmp rax,5
    jb .Lcli_invalid
    cmp rax,NCLI_PATH_MAX-32
    ja .Lcli_invalid
    mov rdi,[rip+native_source_path]
    cmp dword ptr [rdi+rax-4],0x736a622e # .bjs
    jne .Lcli_invalid
    cmp qword ptr [rip+native_output_path],0
    jne .Lcli_check_path
    lea rcx,[rax-4]
    mov rsi,rdi
    lea rdi,[rip+native_default_path]
    cld
    rep movsb
    cmp dword ptr [rip+native_ir],0
    jne .Lcli_ir_ext
    cmp dword ptr [rip+native_target],0
    je .Lcli_default_end
    mov dword ptr [rdi],0x6578652e # .exe
    add rdi,4
    jmp .Lcli_default_end
.Lcli_ir_ext:
    cmp dword ptr [rip+native_ir],2
    jne .Lcli_asm_ext
    mov dword ptr [rdi],0x7269742e # .tir
    add rdi,4
    jmp .Lcli_default_end
.Lcli_asm_ext:
    mov dword ptr [rdi],0x0072692e # .ir
    add rdi,3
.Lcli_default_end:
    mov byte ptr [rdi],0
    lea rax,[rip+native_default_path]
    mov [rip+native_output_path],rax
.Lcli_check_path:
    mov rdi,[rip+native_output_path]
    call native_strlen
    test rax,rax
    jz .Lcli_invalid
    cmp rax,NCLI_PATH_MAX-32
    ja .Lcli_invalid
    mov rdi,[rip+native_source_path]
    mov rsi,[rip+native_output_path]
    call native_equal
    test eax,eax
    jnz .Lcli_alias
    ret
.Lcli_print_version:
    lea rdi,[rip+.Lcli_version_text]
    mov esi,.Lcli_version_end-.Lcli_version_text
    call write_out
    xor edi,edi
    jmp terminate
.Lcli_print_help:
    lea rdi,[rip+.Lcli_help_text]
    mov esi,.Lcli_help_end-.Lcli_help_text
    call write_out
    xor edi,edi
    jmp terminate
.Lcli_invalid:
    lea rdi,[rip+.Lcli_usage_error]
    jmp native_die
.Lcli_alias:
    lea rdi,[rip+.Lcli_alias_error]
    jmp native_die
native_die:
    call err_cstr
    mov edi,1
    jmp terminate

native_strlen:
    xor eax,eax
.Lcl_len:
    cmp byte ptr [rdi+rax],0
    je .Lcl_len_done
    inc rax
    jmp .Lcl_len
.Lcl_len_done:
    ret
native_equal:
    xor eax,eax
.Lcl_eq:
    mov cl,[rdi]
    cmp cl,[rsi]
    jne .Lcl_eq_done
    test cl,cl
    jz .Lcl_eq_yes
    inc rdi
    inc rsi
    jmp .Lcl_eq
.Lcl_eq_yes:
    mov eax,1
.Lcl_eq_done:
    ret

native_emit_final:
    cmp dword ptr [rip+native_ir],2
    je .Lcli_emit_ir
    cmp dword ptr [rip+opt_level],1
    jne .Lcli_emit_optimized
    call native_peephole
    call native_inline_leaves
    call native_allocate_registers
    call native_xmm_peephole
.Lcli_emit_optimized:
    cmp dword ptr [rip+native_ir],0
    jne .Lcli_emit_ir
    call nb_assemble
    mov rdi,[rip+nb_image]
    mov rsi,[rip+nb_image_size]
    jmp .Lcli_publish
.Lcli_emit_ir:
    mov rdi,[rip+output]
    mov rsi,[rip+out_ptr]
    sub rsi,rdi
.Lcli_publish:
    call native_write_file
    xor edi,edi
    jmp terminate

# Create unique sibling temporary name: output + ".bitjs-" + fixed pid hex.
# Existing temporary files are not overwritten or removed.
native_temp_name:
    push r12
    mov r12,rdi # pid
    mov rdi,[rip+native_output_path]
    call native_strlen
    mov rcx,rax
    mov rsi,rdi
    lea rdi,[rip+native_temp_path]
    cld
    rep movsb
    mov dword ptr [rdi],0x7469622e # .bit
    mov dword ptr [rdi+3],0x2d736a74 # tjs-
    add rdi,7
    mov ecx,8
    mov eax,r12d
    rol eax,4
.Lcli_hex:
    mov edx,eax
    and edx,15
    add dl,'0'
    cmp dl,'9'
    jbe .Lcli_hex_digit
    add dl,39
.Lcli_hex_digit:
    mov [rdi],dl
    inc rdi
    rol eax,4
    dec ecx
    jnz .Lcli_hex
    mov dword ptr [rdi],0x706d742e # .tmp
    mov byte ptr [rdi+4],0
    pop r12
    ret

.if !WINDOWS
# Linux x86-64 direct syscalls.
native_read_source:
    push r12
    push r13
    push r14
    push r15
    mov r12,rdi
    mov r13,rsi
    mov rdi,[rip+native_source_path]
    mov esi,0x800 # O_NONBLOCK: reject FIFOs without blocking
    xor edx,edx
    mov eax,2 # open
    syscall
    test rax,rax
    js .Lcli_src_fail
    mov r14,rax
    mov rdi,r14
    lea rsi,[rip+native_source_stat]
    mov eax,5 # fstat
    syscall
    test rax,rax
    js .Lcli_src_close_fail
    mov eax,[rip+native_source_stat+24]
    and eax,0xf000
    cmp eax,0x8000 # regular file
    jne .Lcli_src_close_fail
    # Compare source and existing destination by dev/ino (follows symlinks).
    mov rdi,[rip+native_output_path]
    lea rsi,[rip+native_dest_stat]
    mov eax,4 # stat
    syscall
    test rax,rax
    js .Lcli_read_start
    mov rax,[rip+native_source_stat]
    cmp rax,[rip+native_dest_stat]
    jne .Lcli_read_start
    mov rax,[rip+native_source_stat+8]
    cmp rax,[rip+native_dest_stat+8]
    je .Lcli_alias
.Lcli_read_start:
    xor r15d,r15d
.Lcli_read_loop:
    mov rdi,r15
    call source_room
    mov r12,rax
    mov rdi,r14
    lea rsi,[r12+r15]
    mov edx,65536
    xor eax,eax
    syscall
    cmp rax,-4
    je .Lcli_read_loop
    test rax,rax
    js .Lcli_src_close_fail
    jz .Lcli_read_end
    add r15,rax
    jc compiler_capacity_error
    jmp .Lcli_read_loop
.Lcli_read_end:
    mov rdi,r14
    mov eax,3
    syscall
    mov rax,r15
    jmp .Lcli_read_return
.Lcli_src_close_fail:
    mov rdi,r14
    mov eax,3
    syscall
.Lcli_src_fail:
    cmp qword ptr [rip+m_reading],0
    jne module_read_failure
    lea rdi,[rip+.Lcli_read_error]
    jmp native_die
.Lcli_read_return:
    pop r15
    pop r14
    pop r13
    pop r12
    ret

native_write_file:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,rsi
    mov eax,39 # getpid
    syscall
    mov rdi,rax
    call native_temp_name
    lea rdi,[rip+native_temp_path]
    mov esi,0xc1 # O_WRONLY|O_CREAT|O_EXCL
    mov edx,0755
    cmp dword ptr [rip+native_ir],0
    je .Lcli_open_temp
    mov edx,0644
.Lcli_open_temp:
    mov eax,2
    syscall
    test rax,rax
    js .Lcli_write_fail
    mov r14,rax
.Lcli_write_loop:
    test r13,r13
    jz .Lcli_write_end
    mov rdi,r14
    mov rsi,r12
    mov rdx,r13
    mov eax,1
    syscall
    cmp rax,-4
    je .Lcli_write_loop
    test rax,rax
    jle .Lcli_write_close_fail
    add r12,rax
    sub r13,rax
    jmp .Lcli_write_loop
.Lcli_write_end:
    mov rdi,r14
    mov eax,3
    syscall
    test rax,rax
    js .Lcli_remove_fail
    lea rdi,[rip+native_temp_path]
    mov rsi,[rip+native_output_path]
    mov eax,82 # rename
    syscall
    test rax,rax
    js .Lcli_remove_fail
    pop r14
    pop r13
    pop r12
    ret
.Lcli_write_close_fail:
    mov rdi,r14
    mov eax,3
    syscall
.Lcli_remove_fail:
    lea rdi,[rip+native_temp_path]
    mov eax,87 # unlink
    syscall
.Lcli_write_fail:
    lea rdi,[rip+.Lcli_write_error]
    jmp native_die

.else
# Windows native APIs using Microsoft x64 ABI at each call site.
# GetCommandLineW -> UTF-8 -> native Windows quoting parser.
native_windows_args:
    push rbp
    mov rbp,rsp
    and rsp,-16
    sub rsp,64
    call [rip+__imp_GetCommandLineW]
    mov r8,rax
    mov ecx,65001
    mov edx,0x80 # WC_ERR_INVALID_CHARS
    mov r9d,-1
    lea rax,[rip+native_cmdline]
    mov [rsp+32],rax
    mov qword ptr [rsp+40],131072
    mov qword ptr [rsp+48],0
    mov qword ptr [rsp+56],0
    call [rip+__imp_WideCharToMultiByte]
    test eax,eax
    jz .Lcli_invalid
    cld
    lea rsi,[rip+native_cmdline]
    lea rdi,[rip+native_parsed_args]
    lea r9,[rip+native_argv]
    xor r8d,r8d
.Lcw_ws:
    mov al,[rsi]
    test al,al
    jz .Lcw_finish
    cmp al,32
    je .Lcw_ws_next
    cmp al,9
    jne .Lcw_arg
.Lcw_ws_next:
    inc rsi
    jmp .Lcw_ws
.Lcw_arg:
    cmp r8d,64
    jae .Lcli_invalid
    mov [r9+r8*8],rdi
    inc r8d
    xor edx,edx # quoted flag
.Lcw_char:
    mov al,[rsi]
    test al,al
    jz .Lcw_arg_end
    cmp al,92
    je .Lcw_slash
    cmp al,34
    je .Lcw_quote
    test edx,edx
    jnz .Lcw_copy
    cmp al,32
    je .Lcw_arg_end
    cmp al,9
    je .Lcw_arg_end
.Lcw_copy:
    mov [rdi],al
    inc rdi
    inc rsi
    jmp .Lcw_char
.Lcw_quote:
    xor edx,1
    inc rsi
    jmp .Lcw_char
.Lcw_slash:
    xor ecx,ecx
.Lcw_count:
    cmp byte ptr [rsi],92
    jne .Lcw_slash_end
    inc ecx
    inc rsi
    jmp .Lcw_count
.Lcw_slash_end:
    cmp byte ptr [rsi],34
    jne .Lcw_slash_copy_all
    mov r10d,ecx
    shr ecx,1
    mov al,92
    rep stosb
    test r10d,1
    jnz .Lcw_literal_quote
    jmp .Lcw_quote
.Lcw_literal_quote:
    mov al,34
    jmp .Lcw_copy
.Lcw_slash_copy_all:
    mov al,92
    rep stosb
    jmp .Lcw_char
.Lcw_arg_end:
    mov byte ptr [rdi],0
    inc rdi
    jmp .Lcw_ws
.Lcw_finish:
    mov [rip+native_argc],r8
    mov rsp,rbp
    pop rbp
    ret

# Convert a UTF-8 file path (RDI) to UTF-16 in RSI (NCLI_PATH_MAX code units).
native_wide_path:
    push rbp
    mov rbp,rsp
    and rsp,-16
    sub rsp,48
    mov r8,rdi
    mov r9d,-1
    mov [rsp+32],rsi
    mov qword ptr [rsp+40],NCLI_PATH_MAX
    mov ecx,65001
    mov edx,8 # MB_ERR_INVALID_CHARS
    call [rip+__imp_MultiByteToWideChar]
    test eax,eax
    jz .Lcli_invalid
    mov rsp,rbp
    pop rbp
    ret

# CreateFileW read-only; compares file identity via GetFileInformationByHandle.
native_read_source:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    push r15
    and rsp,-16
    sub rsp,80
    mov r12,rdi
    mov r13,rsi
    mov rdi,[rip+native_source_path]
    lea rsi,[rip+native_source_wide]
    call native_wide_path
    mov rdi,[rip+native_output_path]
    lea rsi,[rip+native_output_wide]
    call native_wide_path
    lea rcx,[rip+native_source_wide]
    mov edx,0x80000000 # GENERIC_READ
    mov r8d,1 # FILE_SHARE_READ
    xor r9d,r9d
    mov qword ptr [rsp+32],3 # OPEN_EXISTING
    mov qword ptr [rsp+40],0x80
    mov qword ptr [rsp+48],0
    call [rip+__imp_CreateFileW]
    cmp rax,-1
    je .Lcw_read_error
    mov r14,rax
    mov rcx,r14
    lea rdx,[rip+native_source_stat]
    call [rip+__imp_GetFileInformationByHandle]
    test eax,eax
    jz .Lcw_read_close
    test dword ptr [rip+native_source_stat],0x10 # directory
    jnz .Lcw_read_close
    lea rcx,[rip+native_output_wide]
    xor edx,edx # query attributes only
    mov r8d,7
    xor r9d,r9d
    mov qword ptr [rsp+32],3
    mov qword ptr [rsp+40],0x80
    mov qword ptr [rsp+48],0
    call [rip+__imp_CreateFileW]
    cmp rax,-1
    je .Lcw_read_start
    mov r15,rax
    mov rcx,r15
    lea rdx,[rip+native_dest_stat]
    call [rip+__imp_GetFileInformationByHandle]
    mov [rsp+64],eax
    mov rcx,r15
    call [rip+__imp_CloseHandle]
    cmp dword ptr [rsp+64],0
    je .Lcw_read_start
    mov eax,[rip+native_source_stat+28] # volume serial
    cmp eax,[rip+native_dest_stat+28]
    jne .Lcw_read_start
    mov rax,[rip+native_source_stat+44] # file index high,low
    cmp rax,[rip+native_dest_stat+44]
    je .Lcli_alias
.Lcw_read_start:
    xor r15d,r15d
.Lcw_read_loop:
    mov rdi,r15
    call source_room
    mov r12,rax
    mov rcx,r14
    lea rdx,[r12+r15]
    mov r8d,65536
    lea r9,[rsp+64]
    mov qword ptr [rsp+32],0
    call [rip+__imp_ReadFile]
    test eax,eax
    jz .Lcw_read_close
    mov eax,[rsp+64]
    test eax,eax
    jz .Lcw_read_end
    add r15,rax
    jc compiler_capacity_error
    jmp .Lcw_read_loop
.Lcw_read_end:
    mov rcx,r14
    call [rip+__imp_CloseHandle]
    mov rax,r15
    lea rsp,[rbp-32]
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    ret
.Lcw_read_close:
    mov rcx,r14
    call [rip+__imp_CloseHandle]
.Lcw_read_error:
    cmp qword ptr [rip+m_reading],0
    jne module_read_failure
    lea rdi,[rip+.Lcli_read_error]
    jmp native_die

# Win64 staging and atomic publication. Never delete the existing output.
# Capture GetLastError immediately; cleanup can overwrite the last error.
# Retry only the final MoveFileExW for potentially transient locks.
native_write_file:
    push rbp
    mov rbp,rsp
    push r12
    push r13
    push r14
    and rsp,-16
    sub rsp,80
    mov r12,rdi
    mov r13,rsi
    call [rip+__imp_GetCurrentProcessId]
    mov edi,eax
    call native_temp_name
    lea rdi,[rip+native_temp_path]
    lea rsi,[rip+native_temp_wide]
    call native_wide_path
    lea rcx,[rip+native_temp_wide]
    mov edx,0x40000000 # GENERIC_WRITE
    xor r8d,r8d
    xor r9d,r9d
    mov qword ptr [rsp+32],1 # CREATE_NEW
    mov qword ptr [rsp+40],0x80
    mov qword ptr [rsp+48],0
    call [rip+__imp_CreateFileW]
    cmp rax,-1
    je .Lcw_create_fail
    mov r14,rax
.Lcw_write_loop:
    test r13,r13
    jz .Lcw_write_end
    mov rcx,r14
    mov rdx,r12
    mov r8d,1048576
    cmp r13,r8
    cmovb r8,r13
    lea r9,[rsp+64]
    mov qword ptr [rsp+32],0
    call [rip+__imp_WriteFile]
    test eax,eax
    jz .Lcw_write_fail
    mov eax,[rsp+64]
    test eax,eax
    jz .Lcw_write_zero
    add r12,rax
    sub r13,rax
    jmp .Lcw_write_loop
.Lcw_write_end:
    mov rcx,r14
    call [rip+__imp_CloseHandle]
    test eax,eax
    jz .Lcw_close_fail
    # Delays 50,100,200,400,800 ms; at most 6 move attempts.
    mov r12d,50
.Lcw_move_retry:
    lea rcx,[rip+native_temp_wide]
    lea rdx,[rip+native_output_wide]
    mov r8d,9 # MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH
    call [rip+__imp_MoveFileExW]
    test eax,eax
    jnz .Lcw_published
    call [rip+__imp_GetLastError]
    mov r13d,eax
    # ACCESS_DENIED may be returned for an image with an open section,
    # but is also a permanent permission error. Never modify permissions.
    cmp eax,5
    je .Lcw_move_maybe_retry
    cmp eax,32 # ERROR_SHARING_VIOLATION
    je .Lcw_move_maybe_retry
    cmp eax,33 # ERROR_LOCK_VIOLATION
    jne .Lcw_move_fail
.Lcw_move_maybe_retry:
    cmp r12d,800
    ja .Lcw_move_fail
    mov ecx,r12d
    call [rip+__imp_Sleep]
    shl r12d,1
    jmp .Lcw_move_retry
.Lcw_published:
    lea rsp,[rbp-24]
    pop r14
    pop r13
    pop r12
    pop rbp
    ret
.Lcw_create_fail:
    call [rip+__imp_GetLastError]
    mov r13d,eax
    lea r12,[rip+.Lcw_stage_create]
    jmp .Lcw_publish_diagnostic # no owned temporary file
.Lcw_write_fail:
    call [rip+__imp_GetLastError]
    mov r13d,eax
    lea r12,[rip+.Lcw_stage_write]
    jmp .Lcw_close_then_remove
.Lcw_write_zero:
    mov r13d,29 # ERROR_WRITE_FAULT: successful zero-byte write, no progress
    lea r12,[rip+.Lcw_stage_write_zero]
.Lcw_close_then_remove:
    mov rcx,r14
    call [rip+__imp_CloseHandle]
    jmp .Lcw_remove
.Lcw_close_fail:
    call [rip+__imp_GetLastError]
    mov r13d,eax
    lea r12,[rip+.Lcw_stage_close]
    jmp .Lcw_remove
.Lcw_move_fail:
    lea r12,[rip+.Lcw_stage_move]
.Lcw_remove:
    lea rcx,[rip+native_temp_wide]
    call [rip+__imp_DeleteFileW]
    test eax,eax
    jnz .Lcw_publish_diagnostic
    # Retain original error even if cleanup failed. Report the staging path.
    lea rdi,[rip+.Lcw_cleanup_warn]
    call err_cstr
    lea rdi,[rip+native_temp_path]
    call err_cstr
    lea rdi,[rip+.Lcw_newline]
    call err_cstr
.Lcw_publish_diagnostic:
    lea rdi,[rip+.Lcw_diag_prefix]
    call err_cstr
    mov rdi,r12
    call err_cstr
    lea rdi,[rip+.Lcw_diag_code]
    call err_cstr
    mov edi,r13d
    call err_number
    lea rdi,[rip+.Lcw_diag_path]
    call err_cstr
    mov rdi,[rip+native_output_path]
    call err_cstr
    lea rdi,[rip+.Lcw_newline]
    jmp native_die

.Lcw_diag_prefix: .asciz "bitjs: error: cannot publish output ("
.Lcw_diag_code: .asciz ", Win32 error "
.Lcw_diag_path: .asciz "): "
.Lcw_stage_create: .asciz "CreateFileW"
.Lcw_stage_write: .asciz "WriteFile"
.Lcw_stage_write_zero: .asciz "WriteFile made no progress"
.Lcw_stage_close: .asciz "CloseHandle"
.Lcw_stage_move: .asciz "MoveFileExW"
.Lcw_cleanup_warn: .asciz "bitjs: warning: could not remove temporary file: "
.Lcw_newline: .asciz "\n"
.endif

.Lcli_version: .asciz "--version"
.Lcli_help: .asciz "--help"
.Lcli_h: .asciz "-h"
.Lcli_target: .asciz "--target"
.Lcli_target_eq: .asciz "--target="
.Lcli_o: .asciz "-o"
.Lcli_ir: .asciz "--emit-ir"
.Lcli_typed_ir: .asciz "--emit-typed-ir"
.Lcli_O0: .asciz "-O0"
.Lcli_O1: .asciz "-O1"
.Lcli_opt: .asciz "-O"
.Lcli_elf: .asciz "linux-x86_64"
.Lcli_pe: .asciz "windows-x86_64"
.Lcli_version_text: .ascii "BitJS 0.0.31-overloads (standalone backend)\n"
.Lcli_version_end:
.Lcli_help_text: .ascii "Usage: bitjs [--target linux-x86_64|windows-x86_64] [-o OUTPUT] [-O0|-O1] [--emit-ir|--emit-typed-ir] source.bjs\nDefault -O1: direct safe primitive array accesses. -O0: reference path. Native ELF64 and PE32+ output; no external tools. --emit-ir writes internal ASM body; --emit-typed-ir writes verified hybrid typed IR (.tir).\n"
.Lcli_help_end:
.Lcli_usage_error: .asciz "bitjs: error: invalid arguments (use --help); -S/-c are legacy bootstrap modes\n"
.Lcli_alias_error: .asciz "bitjs: error: output must not overwrite the source file\n"
.Lcli_read_error: .asciz "bitjs: error: cannot read source file\n"
.Lcli_write_error: .asciz "bitjs: error: cannot publish output; verify path, permissions and file locks\n"

.bss
.balign 8
native_target: .long 0
native_ir: .long 0
native_source_path: .quad 0
native_output_path: .quad 0
native_default_path: .zero NCLI_PATH_MAX
native_temp_path: .zero NCLI_PATH_MAX
.balign 8
native_source_stat: .zero 256
native_dest_stat: .zero 256
.if WINDOWS
native_argc: .quad 0
native_argv: .zero 64*8
native_cmdline: .zero 131072
native_parsed_args: .zero 131072
native_source_wide: .zero NCLI_PATH_MAX*2
native_output_wide: .zero NCLI_PATH_MAX*2
native_temp_wide: .zero NCLI_PATH_MAX*2
.endif
