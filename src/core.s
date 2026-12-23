# BitJS seed compiler: handwritten x86-64 assembly, no libc.
# stdin: raw source (validated natively as UTF-8); stdout: target-independent GNU assembly.
.intel_syntax noprefix
.text
.global _start
.equ COMPILER_DECIMAL,1 # use exact decimal converter without runtime input
# Stable function record (parameter vector uses base + capacity).
.equ F_NAME,0
.equ F_NAME_LEN,8
.equ F_RETURN,16
.equ F_ARGC,24
.equ F_ID,32
.equ F_PARAMS,40
.equ F_PARAMS_CAP,48
.equ F_OWNER,72
.equ F_CTOR,80
.equ F_FLAGS,88
.equ F_VSLOT,96
.equ F_HEADER,112
.equ F_READY,120
.equ F_FLOAT_SLOTS,128 # O1: float-only slot candidates (bit offset/16-1)
.equ F_OTHER_SLOTS,132 # all non-float occupants, incl. reused slots
.equ F_INLINE_BEGIN,136 # late O1 only: immutable lowered body span
.equ F_INLINE_END,144
.equ F_INLINE_FLAGS,152
.equ F_NEXT,160 # same-name overload chain
.equ F_BASE_GROUP,168 # nearest inherited overload group, head only
.equ F_SIZE,176
# Local binding record; first five fields share global binding layout.
.equ L_NAME,0
.equ L_NAME_LEN,8
.equ L_TYPE,16
.equ L_CONST,20
.equ L_SLOT,24
.equ L_SCOPE,32
.equ L_LINK,40
.equ L_HASH,48
.equ L_SIZE,56
.equ TI32,1
.equ TI64,2
.equ TBOOL,3
.equ TF32,4
.equ TF64,5
.equ TSTRING,6
.equ TVOID,7
.equ TI8,8
.equ TI16,9
.equ TU8,10
.equ TU16,11
.equ TU32,12
.equ TU64,13
.equ TCHAR,14
.equ TI128,15
.equ TU128,16
.equ TEMPTYARRAY,17           # untyped [] until converted to T[]
.equ TARRAY,0x40000000
.equ TENUM,0x10000000
.equ TSTRUCT,0x20000000
.equ TCLASS,0x30000000
.equ D_SIZE,240
.equ A_SIZE,32
.equ MAX_TYPE_DEPTH,64   # recursive runtime/compile stack guard; not a table capacity
.equ MAX_FRAME,0x7ffffff0  # x86-64 signed disp32 / sign-extended imm32
.equ S_RECORD,17
.equ S_ARRAY,18
.equ M_SIZE,64


.equ ID,256
.equ INTLIT,257
.equ FLOATLIT,258
.equ STRLIT,259
.equ K_FUNCTION,260
.equ K_LET,261
.equ K_CONST,262
.equ K_RETURN,263
.equ K_IF,264
.equ K_ELSE,265
.equ K_WHILE,266
.equ K_BREAK,267
.equ K_CONTINUE,268
.equ K_TRUE,269
.equ K_FALSE,270
.equ K_PRINT,271
.equ K_I32,272
.equ K_I64,273
.equ K_BOOL,274
.equ K_F32,275
.equ K_F64,276
.equ K_STRING,277
.equ K_VOID,278
.equ K_CAST,279
.equ OP_EQ,280
.equ OP_NE,281
.equ OP_LE,282
.equ OP_GE,283
.equ OP_AND,284
.equ OP_OR,285
.equ OP_SHL,286
.equ OP_SHR,287
.equ OP_USHR,288
.equ K_LENGTH,289
.equ K_BYTELENGTH,290
.equ K_FOR,291
.equ K_DO,292
.equ K_I8,293
.equ K_I16,294
.equ K_U8,295
.equ K_U16,296
.equ K_U32,297
.equ K_U64,298
.equ K_SIZEOF,299
.equ K_ALIGNOF,300
.equ CHARLIT,301
.equ K_CHAR,302
.equ TEMPLATE,303
.equ OP_POWER,304
.equ OP_INC,305
.equ OP_DEC,306
.equ K_I128,307
.equ K_U128,308
.equ K_WRITE,309
.equ K_READ,310
.equ K_READCHAR,311
.equ K_READINT,312
.equ K_READFLOAT,313
.equ K_EOF,314
.equ K_STRUCT,315
.equ K_ENUM,316
.equ K_CLASS,317
.equ K_NEW,318
.equ K_THIS,319
.equ K_CONSTRUCTOR,320
.equ K_PUBLIC,321
.equ K_PRIVATE,322
.equ K_PROTECTED,323
.equ K_STATIC,324
.equ K_EXTENDS,325
.equ K_SUPER,326
.equ K_VIRTUAL,327
.equ K_OVERRIDE,328
.equ K_READONLY,329
.equ K_INTERFACE,330
.equ K_IMPLEMENTS,331
.equ K_ABSTRACT,332
.equ K_FINAL,333
.equ K_INSTANCEOF,334
.equ K_IMPORT,335
.equ K_EXPORT,336
.equ INTMINLIT,337 # signed minimum magnitude, only legal directly after unary minus
.equ DF_INTERFACE,1
.equ DF_ABSTRACT,2
.equ DF_FINAL,4
.equ MOD_ABSTRACT,128
.equ MOD_FINAL,256
.equ MOD_VIRTUAL,16
.equ MOD_OVERRIDE,32
.equ MOD_READONLY,64
.equ MOD_PRIVATE,1
.equ MOD_PROTECTED,2
.equ MOD_STATIC,4
.equ MOD_PUBLIC,8
.equ MOD_VIS,11
.equ OP_ASSIGN_OFFSET,512

.macro E s:vararg
    jmp 2f
1:  .asciz \s
2:  lea rdi,[rip+1b]
    call emit
.endm
.macro ERR s:vararg
    jmp 2f
1:  .asciz \s
2:  lea rdi,[rip+1b]
    jmp fail
.endm
.macro EXPECT tok
    mov edi,\tok
    call expect
.endm
.macro LABELREF reg
    mov rdi,\reg
    call emit_label_ref
.endm
.macro LABELDEF reg
    mov rdi,\reg
    call emit_label_def
.endm
_start:
.ifdef NATIVE_DRIVER
    call native_init
.endif
    and rsp,-16
.ifdef NATIVE_DRIVER
    call native_read_source
.else
    call compiler_read_stdin
.endif
    test rax,rax
    js .Linputfail
    mov rcx,[rip+source]
    mov [rcx+rax],byte ptr 0
    mov [rip+cursor],rcx
    mov [rip+tok_ptr],rcx
    mov [rip+source_end],rax
    add [rip+source_end],rcx
    call validate_source
    call module_lower
    call generic_lower
    call declaration_discover
    lea rdi,[rip+output]
    mov esi,1
    call vec_ensure
    mov [rip+out_ptr],rax
    mov qword ptr [rip+main_id],-1
    call next_token
.Lprogram:
    call generic_check
    test eax,eax
    jnz .Lprogram
    cmp dword ptr [rip+tok],0
    je .Lend
    cmp dword ptr [rip+tok],K_STRUCT
    je .Lprogram_decl
    cmp dword ptr [rip+tok],K_ENUM
    je .Lprogram_decl
    cmp dword ptr [rip+tok],K_CLASS
    je .Lprogram_decl
    cmp dword ptr [rip+tok],K_INTERFACE
    je .Lprogram_decl
    cmp dword ptr [rip+tok],K_ABSTRACT
    je .Lprogram_decl
    cmp dword ptr [rip+tok],K_FINAL
    je .Lprogram_decl
    cmp dword ptr [rip+tok],K_LET
    je .Lprogram_binding
    cmp dword ptr [rip+tok],K_CONST
    je .Lprogram_binding
    cmp dword ptr [rip+tok],K_IMPORT
    je .Lmodule_context
    cmp dword ptr [rip+tok],K_EXPORT
    je .Lmodule_context
    call parse_function
    jmp .Lprogram
.Lprogram_decl:
    call parse_decl
    jmp .Lprogram
.Lprogram_binding:
    call parse_global_binding
    jmp .Lprogram
.Lend:
    cmp qword ptr [rip+main_id],-1
    je .Lmainfail
    call emit_program_entry
    call ir_finish
.ifdef NATIVE_DRIVER
    jmp native_emit_final
.endif
    mov rdi,[rip+output]
    mov rsi,[rip+out_ptr]
    sub rsi,rdi
    call write_out
    xor edi,edi
    jmp terminate
.Lmodule_context: ERR "import/export requires a file-scope module in the standalone file compiler"
.Linputfail:
    mov rax,[rip+source]
    mov [rip+tok_ptr],rax
    ERR "source could not be read"
.Lmainfail:
    ERR "missing function main(): i32, i64 or void"

# Validate the raw source before the lexer: strict UTF-8, no embedded NUL.
# Diagnostics identify the first byte of the invalid scalar (byte column).
# No host-language preprocessing is needed.
validate_source:
    mov r8,[rip+source]
    mov r9,[rip+source_end]
.Lvs_next:
    cmp r8,r9
    jae .Lvs_done
    mov [rip+tok_ptr],r8
    movzx eax,byte ptr [r8]
    test eax,eax
    jz .Lvs_nul
    inc r8
    cmp eax,0x80
    jb .Lvs_next
    cmp eax,0xc2
    jb .Lvs_bad
    cmp eax,0xdf
    jbe .Lvs_two
    cmp eax,0xef
    jbe .Lvs_three
    cmp eax,0xf4
    ja .Lvs_bad
    and eax,7
    mov ecx,3
    mov edx,0x10000
    jmp .Lvs_cont
.Lvs_two:
    and eax,31
    mov ecx,1
    mov edx,0x80
    jmp .Lvs_cont
.Lvs_three:
    and eax,15
    mov ecx,2
    mov edx,0x800
.Lvs_cont:
    cmp r8,r9
    jae .Lvs_bad
    movzx edi,byte ptr [r8]
    cmp edi,0x80
    jb .Lvs_bad
    cmp edi,0xbf
    ja .Lvs_bad
    and edi,63
    shl eax,6
    or eax,edi
    inc r8
    dec ecx
    jnz .Lvs_cont
    cmp eax,edx
    jb .Lvs_bad
    cmp eax,0x10ffff
    ja .Lvs_bad
    cmp eax,0xd800
    jb .Lvs_next
    cmp eax,0xdfff
    ja .Lvs_next
.Lvs_bad:
    ERR "source is not valid UTF-8"
.Lvs_nul:
    ERR "NUL is not allowed in source"
.Lvs_done:
    mov rax,[rip+source]
    mov [rip+tok_ptr],rax
    ret

# emit helpers. Caller-saved registers may be clobbered.
emit:
    xor esi,esi
.Lemit_length:
    cmp byte ptr [rdi+rsi],0
    je emit_span
    inc rsi
    jmp .Lemit_length

# Emit a span. The source span is in immutable compiler/source/stack memory,
# never in the movable IR buffer. Always keep an extra NUL for the encoder.
emit_span:
    push r12
    push r13
    push r14
    mov r12,rdi
    mov r13,rsi
    mov r14,[rip+out_ptr]
    sub r14,[rip+output]
    mov rsi,r14
    add rsi,r13
    jc compiler_capacity_error
    inc rsi
    jz compiler_capacity_error
    lea rdi,[rip+output]
    call vec_ensure
    lea rdi,[rax+r14]
    mov rsi,r12
    mov rcx,r13
    cld
    rep movsb
    mov byte ptr [rdi],0
    mov [rip+out_ptr],rdi
    pop r14
    pop r13
    pop r12
    ret

# Legacy stdin reader has the same dynamic source storage as native file IO.
compiler_read_stdin:
    push r12
    xor r12d,r12d
.Lstdin_chunk:
    mov rdi,r12
    call source_room
    lea rdi,[rax+r12]
    mov esi,65536
    call read_input
    test rax,rax
    js .Lstdin_done
    add r12,rax
    jc compiler_capacity_error
    cmp rax,65536
    je .Lstdin_chunk
    mov rax,r12
.Lstdin_done:
    pop r12
    ret
# rdi unsigned number.
emit_num:
    sub rsp,32
    mov rax,rdi
    lea rdi,[rsp+31]
    mov byte ptr [rdi],0
    mov ecx,10
.Lemit_digit:
    xor edx,edx
    div rcx
    add dl,48
    dec rdi
    mov [rdi],dl
    test rax,rax
    jnz .Lemit_digit
    call emit
    add rsp,32
    ret
new_label:
    mov rax,[rip+label_id]
    inc qword ptr [rip+label_id]
    ret
emit_label_ref:
    push rdi
    E ".LB"
    pop rdi
    jmp emit_num
emit_label_def:
    call emit_label_ref
    E ":\n"
    ret
# diagnostics: line:column: error: message
fail:
    mov r12,rdi
    mov rsi,[rip+source]
    mov rdx,[rip+tok_ptr]
    call generic_map_location
    call module_map_location
    mov r13d,1
    mov r14d,1
.Lloc:
    cmp rsi,rdx
    jae .Lloc_done
    cmp byte ptr [rsi],10
    je .Lloc_nl
    inc r14
    jmp .Lloc_next
.Lloc_nl:
    inc r13
    mov r14d,1
.Lloc_next:
    inc rsi
    jmp .Lloc
.Lloc_done:
.ifdef NATIVE_DRIVER
    mov rdi,[rip+m_diag_path]
    test rdi,rdi
    jnz .Lnative_path_ready
    mov rdi,[rip+native_source_path]
.Lnative_path_ready:
    test rdi,rdi
    jz .Lno_native_path
    call err_cstr
    lea rdi,[rip+.Lcolon]
    mov esi,1
    call write_err
.Lno_native_path:
.endif
    mov rdi,r13
    call err_number
    lea rdi,[rip+.Lcolon]
    mov esi,1
    call write_err
    mov rdi,r14
    call err_number
    lea rdi,[rip+.Lerror]
    mov esi,9
    call write_err
    mov rdi,r12
    call err_cstr
    lea rdi,[rip+.Lerrnl]
    mov esi,1
    call write_err
    mov edi,1
    jmp terminate
.Lcolon: .byte 58
.Lerror: .ascii ": error: "
.Lerrnl: .byte 10
bjs_input_number_error:
    ERR "floating-point literal out of range or invalid"
err_cstr:
    xor esi,esi
.Lerr_length:
    cmp byte ptr [rdi+rsi],0
    je write_err
    inc rsi
    jmp .Lerr_length
err_number:
    sub rsp,32
    mov rax,rdi
    lea rdi,[rsp+31]
    mov byte ptr [rdi],0
    mov ecx,10
.Lerr_digit:
    xor edx,edx
    div rcx
    add dl,48
    dec rdi
    mov [rdi],dl
    test rax,rax
    jnz .Lerr_digit
    call err_cstr
    add rsp,32
    ret
expect:
    cmp [rip+tok],edi
    jne .Lexpected
    jmp next_token
.Lexpected:
    ERR "unexpected token"
