# Dot-method names are not globally reserved. Each record describes
# name, emitted native call, argument count/types, and result.
# Input: current token is method name (after dot). Generated receiver in RAX,
# owned, as with every string expression.
# Records use explicit relative offsets so PE remains relocation-free.
.macro MREC key,argc,arg1,arg2,result
    .long .Lsm_name_\key-string_methods, .Lsm_call_\key-string_methods
    .long \argc,\arg1,\arg2,\result
.endm
string_methods:
    MREC split,1,TSTRING,0,TARRAY
    MREC size,0,0,0,TI64
    MREC toString,0,0,0,TSTRING
    MREC charAt,1,TI64,0,TSTRING
    MREC substring,2,TI64,TI64,TSTRING
    MREC slice,2,TI64,TI64,TSTRING
    MREC includes,1,TSTRING,0,TBOOL
    MREC contains,1,TSTRING,0,TBOOL
    MREC startsWith,1,TSTRING,0,TBOOL
    MREC endsWith,1,TSTRING,0,TBOOL
    MREC indexOf,1,TSTRING,0,TI64
    MREC lastIndexOf,1,TSTRING,0,TI64
    MREC repeat,1,TI64,0,TSTRING
    MREC trim,0,0,0,TSTRING
    MREC trimStart,0,0,0,TSTRING
    MREC trimEnd,0,0,0,TSTRING
    MREC replace,2,TSTRING,TSTRING,TSTRING
    MREC replaceAll,2,TSTRING,TSTRING,TSTRING
    MREC padStart,2,TI64,TSTRING,TSTRING
    MREC padEnd,2,TI64,TSTRING,TSTRING
    MREC toLowerCase,0,0,0,TSTRING
    MREC toUpperCase,0,0,0,TSTRING
    .long 0,0,0,0,0,0
.macro MSTR key,fn
.Lsm_name_\key: .asciz "\key"
.Lsm_call_\key: .asciz "    call \fn\n"
.endm
    MSTR split,bjs_string_split
    MSTR size,bjs_string_bytelen
    MSTR toString,bjs_string_identity
    MSTR charAt,bjs_string_charat
    MSTR substring,bjs_string_substring
    MSTR slice,bjs_string_substring
    MSTR includes,bjs_string_includes
    MSTR contains,bjs_string_includes
    MSTR startsWith,bjs_string_startswith
    MSTR endsWith,bjs_string_endswith
    MSTR indexOf,bjs_string_indexof
    MSTR lastIndexOf,bjs_string_lastindexof
    MSTR repeat,bjs_string_repeat
    MSTR trim,bjs_string_trim
    MSTR trimStart,bjs_string_trimstart
    MSTR trimEnd,bjs_string_trimend
    MSTR replace,bjs_string_replace
    MSTR replaceAll,bjs_string_replaceall
    MSTR padStart,bjs_string_padstart
    MSTR padEnd,bjs_string_padend
    MSTR toLowerCase,bjs_string_lower
    MSTR toUpperCase,bjs_string_upper

parse_string_method:
    push r12
    push r13
    push r14
    push r15
    cmp dword ptr [rip+tok],ID
    jne .Lsm_unknown
    lea r12,[rip+string_methods]
    mov r13,[rip+tok_ptr]
    mov r14,[rip+tok_len]
    mov r15,r12
.Lsm_next:
    movsxd rax,dword ptr [r15]
    test rax,rax
    jz .Lsm_unknown
    add rax,r12
    xor ecx,ecx
.Lsm_cmp:
    cmp rcx,r14
    je .Lsm_name_end
    mov dl,[r13+rcx]
    cmp dl,[rax+rcx]
    jne .Lsm_skip
    test dl,dl
    jz .Lsm_skip
    inc rcx
    jmp .Lsm_cmp
.Lsm_name_end:
    cmp byte ptr [rax+rcx],0
    je .Lsm_found
.Lsm_skip:
    add r15,24
    jmp .Lsm_next
.Lsm_found:
    call next_token
    EXPECT 40
    cmp dword ptr [r15+8],0
    je .Lsm_close
    E "    push rax\n"
    mov edi,1
    call parse_expr
    mov edi,[r15+12]
    call compatible
    cmp dword ptr [r15+8],1
    je .Lsm_one
    E "    push rax\n"
    EXPECT 44
    mov edi,1
    call parse_expr
    mov edi,[r15+16]
    call compatible
    E "    mov rdx,rax\n    pop rcx\n    pop rax\n"
    jmp .Lsm_close
.Lsm_one:
    E "    mov rcx,rax\n    pop rax\n"
.Lsm_close:
    EXPECT 41
    movsxd rdi,dword ptr [r15+4]
    add rdi,r12
    call emit
    mov eax,[r15+20]
    cmp eax,TARRAY
    jne .Lsm_result
    mov eax,TSTRING
    xor edi,edi
    call intern_array_type
.Lsm_result:
    pop r15
    pop r14
    pop r13
    pop r12
    ret
.Lsm_unknown:
    ERR "unknown or unsupported string method"
