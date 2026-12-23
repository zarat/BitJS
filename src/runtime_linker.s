# Native reachability/linking of assembler-generated runtime fragments.
# The complete template is the sole source of instruction/data bytes.
# All original RVA bases outside .text remain fixed; only runtime .text and
# the file offsets of later sections move. PC32 deltas are re-applied below.
.text
.equ RL_PART_SIZE,20
.equ RL_OLD,0
.equ RL_SIZE,4
.equ RL_ALIGN,8
.equ RL_FIRST,12
.equ RL_COUNT,16
.equ RL_MAX_PARTS,256
.equ RL_MAX_EXPORTS,128
.equ RL_MAX_IMPORTS,32

nb_link_runtime:
    lea r12,[rip+nb_elf_link_meta]
    cmp dword ptr [rip+native_target],0
    je .Lrl_meta
    lea r12,[rip+nb_pe_link_meta]
.Lrl_meta:
    mov ecx,[r12]
    test ecx,ecx
    jz nb_bad
    cmp ecx,RL_MAX_PARTS
    ja nb_bad
    mov [rip+rl_nparts],ecx
    mov eax,[r12+4]
    test eax,eax
    jz nb_bad
    cmp eax,RL_MAX_EXPORTS
    ja nb_bad
    mov [rip+rl_nexports],eax
    mov eax,[r12+8]
    cmp eax,4096
    ja nb_bad
    mov [rip+rl_nrelocs],eax
    mov eax,[r12+12]
    cmp eax,RL_MAX_IMPORTS
    ja nb_bad
    mov [rip+rl_nimports],eax
    lea rax,[r12+16]
    mov [rip+rl_parts],rax
    imul ecx,RL_PART_SIZE
    add rax,rcx
    mov [rip+rl_export_map],rax
    mov ecx,[rip+rl_nexports]
    lea rax,[rax+rcx*4]
    mov [rip+rl_relocs],rax
    mov rax,[rip+nb_exports]
    mov [rip+rl_original_exports],rax
    sub rax,[rip+nb_template]
    sub rax,5
    jc nb_bad
    cmp rax,[rip+nb_prefix_size]
    jae nb_bad
    mov [rip+rl_text_file],rax
    # Manifest and full export table must agree. User roots come only from
    # resolved symbols, never from source text or relocation table slots.
    lea r13,[rip+rl_keep]
    mov byte ptr [r13],1 # mandatory entry (startup, ownership checks)
    lea r14,[rip+nb_rt_used_exports]
    xor ebx,ebx
.Lrl_root:
    cmp ebx,[rip+rl_nexports]
    jae .Lrl_closure
    mov rax,[rip+rl_export_map]
    mov ecx,[rax+rbx*4]
    cmp ecx,[rip+rl_nparts]
    jae nb_bad
    mov rax,[rip+rl_original_exports]
    mov edx,[rax+rbx*4]
    imul eax,ecx,RL_PART_SIZE
    add rax,[rip+rl_parts]
    sub edx,[rax+RL_OLD]
    cmp edx,[rax+RL_SIZE]
    jae nb_bad
    cmp byte ptr [r14+rbx],0
    je .Lrl_root_next
    mov byte ptr [r13+rcx],1
.Lrl_root_next:
    inc ebx
    jmp .Lrl_root

# Pending=1; visited=2. Scan to fixed point, at most N processed fragments.
.Lrl_closure:
    xor r15d,r15d
    xor ebx,ebx
.Lrl_visit:
    cmp ebx,[rip+rl_nparts]
    jae .Lrl_closure_end
    cmp byte ptr [r13+rbx],1
    jne .Lrl_visit_next
    mov byte ptr [r13+rbx],2
    mov r15d,1
    imul eax,ebx,RL_PART_SIZE
    add rax,[rip+rl_parts]
    mov ecx,[rax+RL_FIRST]
    mov edx,[rax+RL_COUNT]
    add edx,ecx
    jc nb_bad
    cmp edx,[rip+rl_nrelocs]
    ja nb_bad
    mov rsi,[rip+rl_relocs]
.Lrl_edge:
    cmp ecx,edx
    jae .Lrl_visit_next
    mov eax,[rsi+rcx*8+4]
    test eax,eax
    js .Lrl_external
    cmp eax,[rip+rl_nparts]
    jae nb_bad
    cmp byte ptr [r13+rax],0
    jne .Lrl_edge_next
    mov byte ptr [r13+rax],1
    jmp .Lrl_edge_next
.Lrl_external:
    cmp eax,-1
    je .Lrl_edge_next
    neg eax
    sub eax,2
    cmp dword ptr [rip+native_target],1
    jne nb_bad
    cmp eax,[rip+rl_nimports]
    jae nb_bad
    lea rdi,[rip+rl_import_used]
    mov byte ptr [rdi+rax],1
.Lrl_edge_next:
    inc ecx
    jmp .Lrl_edge
.Lrl_visit_next:
    inc ebx
    jmp .Lrl_visit
.Lrl_closure_end:
    test r15d,r15d
    jnz .Lrl_closure

# Stable original section order; each fragment retains its original alignment.
    xor ebx,ebx
    xor r15d,r15d
    lea r14,[rip+rl_offsets]
.Lrl_layout:
    cmp ebx,[rip+rl_nparts]
    jae .Lrl_layout_done
    mov dword ptr [r14+rbx*4],-1
    cmp byte ptr [r13+rbx],2
    jne .Lrl_layout_next
    imul eax,ebx,RL_PART_SIZE
    add rax,[rip+rl_parts]
    mov ecx,[rax+RL_ALIGN]
    test ecx,ecx
    jz nb_bad
    cmp ecx,64
    ja nb_bad
    lea edx,[rcx-1]
    test ecx,edx
    jnz nb_bad
    add r15d,edx
    neg ecx
    and r15d,ecx
    mov [r14+rbx*4],r15d
    add r15d,[rax+RL_SIZE]
    jc nb_bad
    # Packed fragment cannot exceed its original entry-relative end.
    mov ecx,[rax+RL_OLD]
    add ecx,[rax+RL_SIZE]
    cmp r15d,ecx
    ja nb_bad
.Lrl_layout_next:
    inc ebx
    jmp .Lrl_layout
.Lrl_layout_done:
    cmp dword ptr [r14],0
    jne nb_bad
    mov [rip+rl_text_size],r15d
    # Rebuild the file layout and (on Windows) import descriptors.
    cmp dword ptr [rip+native_target],0
    jne .Lrl_pe
    call rl_elf_layout
    jmp .Lrl_copy
.Lrl_pe:
    call rl_pe_layout
    call rl_pe_imports
.Lrl_copy:
    # Zero actual raw text (including alignment padding) before copying.
    mov rdi,[rip+nb_image]
    add rdi,[rip+rl_text_file]
    mov ecx,[rip+rl_text_raw]
    xor eax,eax
    cld
    rep stosb
    xor ebx,ebx
    lea r14,[rip+rl_offsets]
.Lrl_copy_part:
    cmp ebx,[rip+rl_nparts]
    jae .Lrl_patch_begin
    mov edx,[r14+rbx*4]
    cmp edx,-1
    je .Lrl_copy_next
    mov rdi,[rip+nb_image]
    add rdi,[rip+rl_text_file]
    add rdi,rdx
    imul eax,ebx,RL_PART_SIZE
    add rax,[rip+rl_parts]
    mov rsi,[rip+nb_template]
    add rsi,[rip+rl_text_file]
    mov ecx,[rax+RL_OLD]
    add rsi,rcx
    mov ecx,[rax+RL_SIZE]
    rep movsb
.Lrl_copy_next:
    inc ebx
    jmp .Lrl_copy_part

# Apply explicit assembler relocation records. Original linked PC32 encodes
# S+A-P. New value = original + (new S-old S) - (new P-old P).
# Same-section local branches/data are unchanged. Import calls are RIP+disp32
# with A=-4 (verified by manifest generator) and use newly constructed IAT.
.Lrl_patch_begin:
    xor ebx,ebx
.Lrl_patch_part:
    cmp ebx,[rip+rl_nparts]
    jae .Lrl_publish_exports
    mov r15d,[r14+rbx*4]
    cmp r15d,-1
    je .Lrl_patch_next
    imul eax,ebx,RL_PART_SIZE
    add rax,[rip+rl_parts]
    mov r12,rax
    mov r13d,[rax+RL_FIRST]
    mov ecx,[rax+RL_COUNT]
    add ecx,r13d
    mov [rip+rl_reloc_end],ecx
.Lrl_patch_one:
    cmp r13d,[rip+rl_reloc_end]
    jae .Lrl_patch_next
    mov rsi,[rip+rl_relocs]
    mov ecx,[rsi+r13*8]
    mov edx,[rsi+r13*8+4]
    lea eax,[rcx+4]
    cmp eax,[r12+RL_SIZE]
    ja nb_bad
    mov rdi,[rip+nb_image]
    add rdi,[rip+rl_text_file]
    add rdi,r15
    add rdi,rcx
    movsxd rax,dword ptr [rdi]
    mov r8d,[r12+RL_OLD]
    add rax,r8
    sub rax,r15
    test edx,edx
    js .Lrl_patch_external
    mov r8d,[r14+rdx*4]
    cmp r8d,-1
    je nb_bad
    add rax,r8
    imul edx,RL_PART_SIZE
    add rdx,[rip+rl_parts]
    mov edx,[rdx+RL_OLD]
    sub rax,rdx
    jmp .Lrl_store_disp
.Lrl_patch_external:
    cmp edx,-1
    je .Lrl_store_disp
    neg edx
    sub edx,2
    lea r8,[rip+rl_import_iat]
    mov eax,[r8+rdx*4]
    test eax,eax
    jz nb_bad
    mov edx,[rip+rl_entry_rva]
    sub rax,rdx
    sub rax,r15
    sub rax,rcx
    sub rax,4
.Lrl_store_disp:
    movsxd rdx,eax
    cmp rax,rdx
    jne nb_bad
    mov [rdi],eax
    inc r13d
    jmp .Lrl_patch_one
.Lrl_patch_next:
    inc ebx
    jmp .Lrl_patch_part

# Rebuild the actual export table (zero for omitted parts) and keep a duplicate
# of only these offsets in compiler BSS so vec_ensure may move the image.
.Lrl_publish_exports:
    mov r12,[rip+rl_original_exports]
    mov r13,[rip+rl_export_map]
    lea r15,[rip+rl_export_slots]
    mov rdi,[rip+nb_image]
    add rdi,[rip+rl_text_file]
    add rdi,5
    xor ecx,ecx
.Lrl_export:
    cmp ecx,[rip+rl_nexports]
    jae .Lrl_complete
    mov edx,[r13+rcx*4]
    mov eax,[r14+rdx*4]
    cmp eax,-1
    jne .Lrl_export_live
    xor eax,eax
    jmp .Lrl_export_store
.Lrl_export_live:
    add eax,[r12+rcx*4]
    imul edx,RL_PART_SIZE
    add rdx,[rip+rl_parts]
    sub eax,[rdx+RL_OLD]
    test eax,eax
    jz nb_bad
.Lrl_export_store:
    mov [r15+rcx*4],eax
    mov [rdi+rcx*4],eax
    inc ecx
    jmp .Lrl_export
.Lrl_complete:
    mov [rip+nb_exports],r15
    mov rax,[rip+nb_image]
    add rax,[rip+nb_prefix_size]
    mov [rip+nb_code_start],rax
    ret

# ELF: old text VA / BSS VA / user VA unchanged, only raw file lengths
# and the user PT_LOAD offset change. No section table is published.
rl_elf_layout:
    mov r8,[rip+nb_image]
    mov rsi,[r8+32]
    add rsi,r8
    movzx ecx,word ptr [r8+56]
    xor edx,edx
.Lrle_ph:
    test ecx,ecx
    jz .Lrle_done
    cmp dword ptr [rsi],1
    jne .Lrle_next
    mov rax,[rsi+8]
    cmp rax,[rip+rl_text_file]
    jne .Lrle_other
    cmp dword ptr [rsi+4],5
    jne nb_bad
    mov eax,[rip+rl_text_size]
    cmp rax,[rsi+32]
    ja nb_bad
    mov [rsi+32],rax
    mov [rsi+40],rax
    mov edx,1
    jmp .Lrle_next
.Lrle_other:
    # The only file-backed load after text is the existing user segment.
    cmp qword ptr [rsi+32],0
    je .Lrle_next
    cmp rax,[rip+rl_text_file]
    jb .Lrle_next
    cmp rax,[rip+nb_prefix_size]
    jne nb_bad
.Lrle_next:
    add rsi,56
    dec ecx
    jmp .Lrle_ph
.Lrle_done:
    test edx,edx
    jz nb_bad
    mov eax,[rip+rl_text_size]
    add eax,4095
    and eax,-4096
    mov [rip+rl_text_raw],eax
    add rax,[rip+rl_text_file]
    cmp rax,[rip+nb_prefix_size]
    ja nb_bad
    mov [rip+nb_prefix_size],rax
    add r8,[rip+nb_patch_record]
    mov [r8+8],rax
    ret

# PE: preserve all section RVAs/VirtualSize (including the old text virtual
# reservation) so BSS/other sections and .bjs stay adjacent. Shrink .text raw
# bytes, copy the immutable file suffix, rebase only the raw file pointers.
rl_pe_layout:
    mov r8,[rip+nb_image]
    mov r9,[rip+nb_pe_header]
    add r9,r8
    mov eax,[r9+24+16]
    mov [rip+rl_entry_rva],eax
    movzx ecx,word ptr [r9+6]
    movzx eax,word ptr [r9+20]
    lea rsi,[r9+rax+24]
    mov r12,rsi
    mov r13d,ecx
    xor r15d,r15d
.Lrlp_find:
    test ecx,ecx
    jz nb_bad
    mov eax,[rsi+20]
    cmp rax,[rip+rl_text_file]
    je .Lrlp_text
    add rsi,40
    dec ecx
    jmp .Lrlp_find
.Lrlp_text:
    cmp dword ptr [rsi],0x7865742e # .tex
    jne nb_bad
    mov eax,[rsi+12]
    cmp eax,[rip+rl_entry_rva]
    jne nb_bad
    mov eax,[rip+rl_text_size]
    add eax,511
    and eax,-512
    mov [rip+rl_text_raw],eax
    mov edx,[rsi+16]
    cmp eax,edx
    ja nb_bad
    mov [rsi+16],eax
    mov r15d,edx
    sub r15d,eax
    sub [r9+24+4],r15d # SizeOfCode
    mov rax,[rip+rl_text_file]
    add rax,rdx # old suffix file offset
    mov rcx,[rip+nb_prefix_size]
    sub rcx,rax
    jc nb_bad
    mov rsi,[rip+nb_template]
    add rsi,rax
    mov rdi,[rip+nb_image]
    add rdi,rax
    sub rdi,r15
    cld
    rep movsb
    sub [rip+nb_prefix_size],r15
    mov rsi,r12
    mov ecx,r13d
.Lrlp_rebase:
    test ecx,ecx
    jz .Lrlp_check
    mov eax,[rsi+20]
    cmp rax,[rip+rl_text_file]
    jbe .Lrlp_next
    sub eax,r15d
    mov [rsi+20],eax
    cmp dword ptr [rsi],0x6164692e # .ida
    jne .Lrlp_next
    cmp dword ptr [rsi+4],0x6174 # ta
    jne nb_bad
    mov [rip+rl_idata_file],eax
    mov eax,[rsi+12]
    mov [rip+rl_idata_rva],eax
    mov eax,[rsi+16]
    mov [rip+rl_idata_raw],eax
    mov eax,[rsi+8]
    mov [rip+rl_idata_virtual],eax
.Lrlp_next:
    add rsi,40
    dec ecx
    jmp .Lrlp_rebase
.Lrlp_check:
    cmp dword ptr [rip+rl_idata_file],0
    je nb_bad
    ret

# Reconstruct one conventional import descriptor for KERNEL32.dll with
# compact, NUL-terminated ILT/IAT tables and only the selected hint/name
# records. RVAs fit within the pre-existing .idata virtual reservation;
# file/section RVA layout and permissions remain the same.
rl_pe_imports:
    xor ecx,ecx
    xor r12d,r12d
    lea r13,[rip+rl_import_used]
.Lrli_count:
    cmp ecx,[rip+rl_nimports]
    jae .Lrli_setup
    cmp byte ptr [r13+rcx],0
    je .Lrli_count_next
    inc r12d
.Lrli_count_next:
    inc ecx
    jmp .Lrli_count
.Lrli_setup:
    test r12d,r12d
    jz nb_bad # ExitProcess is mandatory
    mov r14,[rip+nb_image]
    mov eax,[rip+rl_idata_file]
    add r14,rax
    mov rdi,r14
    mov ecx,[rip+rl_idata_raw]
    xor eax,eax
    rep stosb
    # descriptor+null descriptor: 40 bytes. Each thunk is 8 bytes.
    lea r15d,[r12*8+8]
    lea ebx,[r15+40] # IAT offset
    lea r10d,[rbx+r15] # name region
    cmp r10d,[rip+rl_idata_raw]
    jae nb_bad
    mov r11d,[rip+rl_idata_rva]
    lea eax,[r11+40]
    mov [r14],eax
    lea eax,[r11+rbx]
    mov [r14+16],eax
    lea eax,[r11+r10]
    mov [r14+12],eax
    lea rdi,[r14+r10]
    lea rsi,[rip+rl_kernel32]
    mov ecx,13 # KERNEL32.dll plus NUL
    lea eax,[r10+rcx+1]
    and eax,-2
    cmp eax,[rip+rl_idata_raw]
    ja nb_bad
    rep movsb
    mov r10d,eax
    # Set PE Import and IAT directory entries.
    mov r8,[rip+nb_image]
    add r8,[rip+nb_pe_header]
    mov [r8+24+120],r11d
    mov dword ptr [r8+24+124],40
    lea eax,[r11+rbx]
    mov [r8+24+208],eax
    mov [r8+24+212],r15d
    lea rsi,[rip+nb_pe_import_names]
    xor edx,edx # manifest index
    xor r9d,r9d # selected index
.Lrli_name:
    cmp edx,[rip+rl_nimports]
    jae .Lrli_done
    mov rdi,rsi
.Lrli_scan:
    cmp byte ptr [rdi],0
    je .Lrli_scanned
    inc rdi
    jmp .Lrli_scan
.Lrli_scanned:
    inc rdi
    cmp byte ptr [r13+rdx],0
    je .Lrli_skip
    mov rcx,rdi
    sub rcx,rsi # name length including NUL
    lea eax,[r10+rcx+3]
    and eax,-2
    cmp eax,[rip+rl_idata_raw]
    ja nb_bad
    cmp eax,[rip+rl_idata_virtual]
    ja nb_bad
    # hint=0 (already zeroed), ASCII name after the two-byte hint.
    lea r8d,[r11+r10]
    mov [r14+r9*8+40],r8
    lea r12,[r14+rbx]
    mov [r12+r9*8],r8
    lea r8d,[r11+rbx]
    lea r8d,[r8+r9*8]
    lea r12,[rip+rl_import_iat]
    mov [r12+rdx*4],r8d
    lea rdi,[r14+r10+2]
    rep movsb
    mov r10d,eax
    inc r9d
    jmp .Lrli_next
.Lrli_skip:
    mov rsi,rdi
.Lrli_next:
    inc edx
    jmp .Lrli_name
.Lrli_done:
    ret
rl_kernel32: .asciz "KERNEL32.dll"

.bss
.balign 8
nb_rt_used_exports: .zero RL_MAX_EXPORTS
rl_keep: .zero RL_MAX_PARTS
rl_offsets: .zero RL_MAX_PARTS*4
rl_export_slots: .zero RL_MAX_EXPORTS*4
rl_import_used: .zero RL_MAX_IMPORTS
rl_import_iat: .zero RL_MAX_IMPORTS*4
.balign 8
rl_parts: .quad 0
rl_export_map: .quad 0
rl_relocs: .quad 0
rl_original_exports: .quad 0
rl_text_file: .quad 0
rl_nparts: .long 0
rl_nexports: .long 0
rl_nrelocs: .long 0
rl_nimports: .long 0
rl_text_size: .long 0
rl_text_raw: .long 0
rl_reloc_end: .long 0
rl_entry_rva: .long 0
rl_idata_file: .long 0
rl_idata_rva: .long 0
rl_idata_raw: .long 0
rl_idata_virtual: .long 0
