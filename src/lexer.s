# lexer
next_token:
    push rbx
    push r12
    push r13
    mov rbx,[rip+cursor]
.Lskip:
    movzx eax,byte ptr [rbx]
    cmp al,32
    je .Lskip_one
    cmp al,9
    je .Lskip_one
    cmp al,10
    je .Lskip_one
    cmp al,13
    je .Lskip_one
    cmp al,47
    jne .Ltoken_start
    cmp byte ptr [rbx+1],47
    je .Lcomment
    cmp byte ptr [rbx+1],42
    je .Lblockcomment
    jmp .Ltoken_start
.Lskip_one:
    inc rbx
    jmp .Lskip
.Lcomment:
    inc rbx
    cmp byte ptr [rbx],0
    je .Ltoken_start
    cmp byte ptr [rbx],10
    jne .Lcomment
    jmp .Lskip
.Lblockcomment:
    mov [rip+tok_ptr],rbx
    add rbx,2
.Lbc_loop:
    cmp byte ptr [rbx],0
    je .Lbc_error
    cmp byte ptr [rbx],42
    jne .Lbc_next
    cmp byte ptr [rbx+1],47
    je .Lbc_done
.Lbc_next:
    inc rbx
    jmp .Lbc_loop
.Lbc_done:
    add rbx,2
    jmp .Lskip
.Lbc_error:
    ERR "unterminated block comment"
.Ltoken_start:
    mov [rip+tok_ptr],rbx
    mov r12,rbx
    movzx eax,byte ptr [rbx]
    test al,al
    jz .Leof
    cmp al,34
    je .Lstring
    cmp al,39
    je .Lchar_literal
    cmp al,96
    je .Ltemplate_token
    cmp al,48
    jb .Ltry_ident
    cmp al,57
    jbe .Lnumber
.Ltry_ident:
    call is_ident_start
    test eax,eax
    jnz .Lidentifier
    movzx eax,byte ptr [rbx]
    inc rbx
    cmp al,61
    je .Lequal
    cmp al,33
    je .Lnot
    cmp al,60
    je .Lless
    cmp al,62
    je .Lgreater
    cmp al,38
    je .Lamp
    cmp al,124
    je .Lpipe
    cmp al,43
    je .Lplus
    cmp al,45
    je .Lminus
    cmp al,42
    je .Lstar
    cmp al,47
    je .Lcompound
    cmp al,37
    je .Lcompound
    cmp al,94
    je .Lcompound
    # allowed ASCII punctuation
    lea rdi,[rip+.Lpunct]
.Lpunct_loop:
    cmp byte ptr [rdi],0
    je .Linvalid
    cmp al,[rdi]
    je .Llex_done
    inc rdi
    jmp .Lpunct_loop
.Lpunct: .asciz "(){}[];:,.~?"
.Lplus:
    cmp byte ptr [rbx],43
    jne .Lcompound
    inc rbx
    mov eax,OP_INC
    jmp .Llex_done
.Lminus:
    cmp byte ptr [rbx],45
    jne .Lcompound
    inc rbx
    mov eax,OP_DEC
    jmp .Llex_done
.Lstar:
    cmp byte ptr [rbx],42
    jne .Lcompound
    inc rbx
    mov eax,OP_POWER
.Lcompound:
    cmp byte ptr [rbx],61
    jne .Llex_done
    inc rbx
    add eax,OP_ASSIGN_OFFSET
    jmp .Llex_done
.Lequal:
    cmp byte ptr [rbx],61
    jne .Llex_done
    inc rbx
    mov eax,OP_EQ
    jmp .Llex_done
.Lnot:
    cmp byte ptr [rbx],61
    jne .Llex_done
    inc rbx
    mov eax,OP_NE
    jmp .Llex_done
.Lless:
    cmp byte ptr [rbx],61
    je .Lle
    cmp byte ptr [rbx],60
    jne .Llex_done
    inc rbx
    mov eax,OP_SHL
    jmp .Lcompound
.Lle:
    inc rbx
    mov eax,OP_LE
    jmp .Llex_done
.Lgreater:
    cmp byte ptr [rbx],61
    je .Lge
    cmp byte ptr [rbx],62
    jne .Llex_done
    inc rbx
    mov eax,OP_SHR
    cmp byte ptr [rbx],62
    jne .Lcompound
    inc rbx
    mov eax,OP_USHR
    jmp .Lcompound
.Lge:
    inc rbx
    mov eax,OP_GE
    jmp .Llex_done
.Lamp:
    cmp byte ptr [rbx],38
    jne .Lcompound
    inc rbx
    mov eax,OP_AND
    jmp .Llex_done
.Lpipe:
    cmp byte ptr [rbx],124
    jne .Lcompound
    inc rbx
    mov eax,OP_OR
    jmp .Llex_done
.Lidentifier:
    inc rbx
    movzx eax,byte ptr [rbx]
    call is_ident_start
    test eax,eax
    jnz .Lidentifier
    movzx eax,byte ptr [rbx]
    cmp al,48
    jb .Lkeyword
    cmp al,57
    jbe .Lidentifier
.Lkeyword:
    mov r13,rbx
    sub r13,r12
    lea r8,[rip+keyword_table]
.Lkw_next:
    mov eax,[r8]
    test eax,eax
    jz .Lid
    add r8,4
    xor ecx,ecx
.Lkw_cmp:
    cmp byte ptr [r8+rcx],0
    je .Lkw_end
    cmp rcx,r13
    jae .Lkw_skip
    mov dl,[r12+rcx]
    cmp dl,[r8+rcx]
    jne .Lkw_skip
    inc rcx
    jmp .Lkw_cmp
.Lkw_end:
    cmp rcx,r13
    je .Llex_done
.Lkw_skip:
    cmp byte ptr [r8+rcx],0
    je .Lkw_advance
    inc rcx
    jmp .Lkw_skip
.Lkw_advance:
    lea r8,[r8+rcx+1]
    jmp .Lkw_next
.Lid:
    mov eax,ID
    jmp .Llex_done
.Lnumber:
    cmp byte ptr [rbx],48
    jne .Lnum_scan
    mov al,[rbx+1]
    or al,32
    cmp al,120
    je .Lhex_start
    cmp al,98
    je .Lbin_start
    cmp al,111
    je .Loct_start
    # scan decimal digits, optional fraction, optional exponent, f suffix
.Lnum_scan:
    inc rbx
    mov al,[rbx]
    cmp al,48
    jb .Lnum_frac
    cmp al,57
    jbe .Lnum_scan
.Lnum_frac:
    xor r13d,r13d
    cmp byte ptr [rbx],46
    jne .Lnum_exp
    mov al,[rbx+1]
    cmp al,48
    jb .Lnum_exp
    cmp al,57
    ja .Lnum_exp
    mov r13d,1
    inc rbx
.Lfrac_scan:
    inc rbx
    mov al,[rbx]
    cmp al,48
    jb .Lnum_exp
    cmp al,57
    jbe .Lfrac_scan
.Lnum_exp:
    mov al,[rbx]
    or al,32
    cmp al,101
    jne .Lnum_suffix
    mov r13d,1
    inc rbx
    cmp byte ptr [rbx],43
    je .Lexp_sign
    cmp byte ptr [rbx],45
    jne .Lexp_check
.Lexp_sign:
    inc rbx
.Lexp_check:
    mov al,[rbx]
    cmp al,48
    jb .Lnum_bad
    cmp al,57
    ja .Lnum_bad
.Lexp_scan:
    inc rbx
    mov al,[rbx]
    cmp al,48
    jb .Lnum_suffix
    cmp al,57
    jbe .Lexp_scan
.Lnum_suffix:
    mov qword ptr [rip+tok_val],TF64
    cmp byte ptr [rbx],102
    jne .Lnum_class
    inc rbx
    mov r13d,1
    mov qword ptr [rip+tok_val],TF32
.Lnum_class:
    test r13d,r13d
    jnz .Lfloat_tok
    xor eax,eax
    xor r10d,r10d
    mov r8,r12
    mov r9d,10
.Lint_parse:
    cmp r8,rbx
    je .Lint_suffix
    movzx ecx,byte ptr [r8]
    sub ecx,48
    call accum_digit128
    inc r8
    jmp .Lint_parse
.Lhex_start:
    mov r9d,16
    jmp .Lbase_start
.Lbin_start:
    mov r9d,2
    jmp .Lbase_start
.Loct_start:
    mov r9d,8
.Lbase_start:
    add rbx,2
    xor eax,eax
    xor r10d,r10d
    xor r13d,r13d
.Lbase_digit:
    movzx ecx,byte ptr [rbx]
    cmp ecx,48
    jb .Lbase_end
    cmp ecx,57
    jbe .Lbase_decimal
    or ecx,32
    cmp ecx,97
    jb .Lbase_end
    cmp ecx,102
    ja .Lbase_end
    sub ecx,87
    jmp .Lbase_value
.Lbase_decimal:
    sub ecx,48
.Lbase_value:
    cmp ecx,r9d
    jae .Lbase_invalid
    call accum_digit128
    inc rbx
    inc r13d
    jmp .Lbase_digit
.Lbase_end:
    test r13d,r13d
    jz .Lbase_invalid
.Lint_suffix:
    mov [rip+tok_val],rax
    mov [rip+tok_high],r10
    mov dword ptr [rip+tok_numtype],0
    cmp byte ptr [rbx],105
    je .Ltyped_signed
    cmp byte ptr [rbx],117
    je .Ltyped_unsigned
    test r10,r10
    jnz .Lliteral_range
    test rax,rax
    jns .Lint_tok
    mov rcx,0x8000000000000000
    cmp rax,rcx
    je .Lint_min_tok
    jmp .Lliteral_range
.Ltyped_signed:
    xor r13d,r13d
    jmp .Ltyped_width
.Ltyped_unsigned:
    mov r13d,1
.Ltyped_width:
    inc rbx
    cmp byte ptr [rbx],56
    je .Ltyped_8
    cmp word ptr [rbx],0x3631
    je .Ltyped_16
    cmp word ptr [rbx],0x3233
    je .Ltyped_32
    cmp word ptr [rbx],0x3436
    je .Ltyped_64
    cmp word ptr [rbx],0x3231
    jne .Linvalid_suffix
    cmp byte ptr [rbx+2],56
    je .Ltyped_128
.Linvalid_suffix:
    ERR "invalid integer suffix; use i8/i16/i32/i64/i128 or u8/u16/u32/u64/u128"
.Ltyped_128:
    add rbx,3
    mov eax,TI128
    test r13d,r13d
    jz .Ltyped_check
    mov eax,TU128
    jmp .Ltyped_check
.Ltyped_8:
    inc rbx
    mov eax,TI8
    test r13d,r13d
    jz .Ltyped_check
    mov eax,TU8
    jmp .Ltyped_check
.Ltyped_16:
    add rbx,2
    mov eax,TI16
    test r13d,r13d
    jz .Ltyped_check
    mov eax,TU16
    jmp .Ltyped_check
.Ltyped_32:
    add rbx,2
    mov eax,TI32
    test r13d,r13d
    jz .Ltyped_check
    mov eax,TU32
    jmp .Ltyped_check
.Ltyped_64:
    add rbx,2
    mov eax,TI64
    test r13d,r13d
    jz .Ltyped_check
    mov eax,TU64
.Ltyped_check:
    mov [rip+tok_numtype],eax
    call int_info
    cmp eax,128
    je .Ltyped_wide
    cmp qword ptr [rip+tok_high],0
    jne .Lliteral_range
    mov ecx,64
    sub ecx,eax
    test edx,edx
    jnz .Ltyped_max
    inc ecx
.Ltyped_max:
    mov rax,-1
    shr rax,cl
    cmp [rip+tok_val],rax
    jbe .Lint_tok
    test edx,edx
    jnz .Ltyped_range
    inc rax
    cmp [rip+tok_val],rax
    je .Lint_min_tok
    jmp .Ltyped_range
.Ltyped_wide:
    test edx,edx
    jnz .Lint_tok
    cmp qword ptr [rip+tok_high],0
    jns .Lint_tok
    mov rax,0x8000000000000000
    cmp [rip+tok_high],rax
    jne .Ltyped_range
    cmp qword ptr [rip+tok_val],0
    jne .Ltyped_range
.Lint_min_tok:
    mov eax,INTMINLIT
    jmp .Llex_done
.Lint_tok:
    mov eax,INTLIT
    jmp .Llex_done
.Lbase_invalid:
    ERR "invalid digit or missing digits in integer literal"
.Ltyped_range:
    ERR "integer literal out of range for explicit suffix"
.Lfloat_tok:
    mov eax,FLOATLIT
    jmp .Llex_done
.Lnum_bad:
    ERR "malformed exponent"
.Lliteral_range:
    ERR "integer literal exceeds signed i64 without suffix or unsigned u64 limit for <=64-bit types"
.Lwide_literal_range:
    ERR "integer literal exceeds unsigned u128 limit"
# R10:RAX accumulator, R9 radix, RCX digit.
accum_digit128:
    mul r9
    mov r11,rax
    mov rdi,rdx
    mov rax,r10
    mul r9
    test rdx,rdx
    jnz .Lwide_literal_range
    add rax,rdi
    jc .Lwide_literal_range
    mov r10,rax
    mov rax,r11
    add rax,rcx
    adc r10,0
    jc .Lwide_literal_range
    ret
.Ltemplate_token:
    inc rbx
    mov eax,TEMPLATE
    jmp .Llex_done
.Lchar_literal:
    inc rbx
    movzx eax,byte ptr [rbx]
    cmp al,92
    je .Lchar_escape
    cmp al,39
    je .Lchar_bad
    test al,al
    jz .Lchar_bad
    cmp al,10
    je .Lchar_bad
    cmp al,13
    je .Lchar_bad
    inc rbx
    cmp eax,0x80
    jb .Lchar_finish
    cmp eax,0xe0
    jae .Lchar_three
    and eax,0x1f
    mov r13d,1
    jmp .Lchar_decode
.Lchar_three:
    cmp eax,0xf0
    jae .Lchar_four
    and eax,0x0f
    mov r13d,2
    jmp .Lchar_decode
.Lchar_four:
    and eax,7
    mov r13d,3
.Lchar_decode:
    movzx edx,byte ptr [rbx]
    mov ecx,edx
    and ecx,0xc0
    cmp ecx,0x80
    jne .Lchar_bad
    and edx,63
    shl eax,6
    or eax,edx
    inc rbx
    dec r13d
    jnz .Lchar_decode
    jmp .Lchar_finish
.Lchar_escape:
    inc rbx
    movzx eax,byte ptr [rbx]
    test eax,eax
    jz .Lchar_bad
    inc rbx
    cmp eax,39
    je .Lchar_finish
    cmp eax,92
    je .Lchar_finish
    cmp eax,34
    je .Lchar_finish
    cmp eax,110
    je .Lchar_nl
    cmp eax,114
    je .Lchar_cr
    cmp eax,116
    je .Lchar_tab
    cmp eax,48
    je .Lchar_zero
    ERR "unsupported char escape"
.Lchar_nl: mov eax,10; jmp .Lchar_finish
.Lchar_cr: mov eax,13; jmp .Lchar_finish
.Lchar_tab: mov eax,9; jmp .Lchar_finish
.Lchar_zero: xor eax,eax
.Lchar_finish:
    cmp byte ptr [rbx],39
    jne .Lchar_bad
    inc rbx
    mov [rip+tok_val],rax
    mov eax,CHARLIT
    jmp .Llex_done
.Lchar_bad:
    ERR "char literal must contain exactly one Unicode scalar"
.Lstring:
    inc rbx
.Lstring_scan:
    mov al,[rbx]
    test al,al
    jz .Lstring_bad
    cmp al,10
    je .Lstring_bad
    cmp al,13
    je .Lstring_bad
    cmp al,34
    je .Lstring_done
    cmp al,92
    jne .Lstring_next
    inc rbx
    cmp byte ptr [rbx],0
    je .Lstring_bad
    cmp byte ptr [rbx],10
    je .Lstring_bad
    cmp byte ptr [rbx],13
    je .Lstring_bad
.Lstring_next:
    inc rbx
    jmp .Lstring_scan
.Lstring_done:
    inc rbx
    mov eax,STRLIT
    jmp .Llex_done
.Lstring_bad:
    ERR "unterminated string literal"
.Linvalid:
    ERR "invalid source character"
.Leof:
    cmp rbx,[rip+source_end]
    jne .Linvalid
    xor eax,eax
.Llex_done:
    mov [rip+tok],eax
    mov [rip+cursor],rbx
    sub rbx,r12
    mov [rip+tok_len],rbx
    push rax
    call module_check_identifier
    pop rax
    pop r13
    pop r12
    pop rbx
    ret
is_ident_start:
    cmp al,95
    je .Lisid
    and al,0xdf
    cmp al,65
    jb .Lnotid
    cmp al,90
    ja .Lnotid
.Lisid:
    mov eax,1
    ret
.Lnotid:
    xor eax,eax
    ret
.macro KW word,token
    .long \token
    .asciz "\word"
.endm
keyword_table:
    KW function,K_FUNCTION
    KW struct,K_STRUCT
    KW enum,K_ENUM
    KW class,K_CLASS
    KW new,K_NEW
    KW this,K_THIS
    KW constructor,K_CONSTRUCTOR
    KW public,K_PUBLIC
    KW private,K_PRIVATE
    KW protected,K_PROTECTED
    KW static,K_STATIC
    KW extends,K_EXTENDS
    KW super,K_SUPER
    KW virtual,K_VIRTUAL
    KW override,K_OVERRIDE
    KW readonly,K_READONLY
    KW interface,K_INTERFACE
    KW implements,K_IMPLEMENTS
    KW abstract,K_ABSTRACT
    KW final,K_FINAL
    KW instanceof,K_INSTANCEOF
    KW import,K_IMPORT
    KW export,K_EXPORT
    KW let,K_LET
    KW const,K_CONST
    KW return,K_RETURN
    KW if,K_IF
    KW else,K_ELSE
    KW while,K_WHILE
    KW for,K_FOR
    KW do,K_DO
    KW break,K_BREAK
    KW continue,K_CONTINUE
    KW true,K_TRUE
    KW false,K_FALSE
    KW print,K_PRINT
    KW write,K_WRITE
    KW read,K_READ
    KW readChar,K_READCHAR
    KW readInt,K_READINT
    KW readFloat,K_READFLOAT
    KW eof,K_EOF
    KW i8,K_I8
    KW i16,K_I16
    KW u8,K_U8
    KW u16,K_U16
    KW u32,K_U32
    KW u64,K_U64
    KW i128,K_I128
    KW u128,K_U128
    KW byte,K_U8
    KW short,K_I16
    KW uint,K_U32
    KW ulong,K_U64
    KW usize,K_U64
    KW isize,K_I64
    KW sizeof,K_SIZEOF
    KW alignof,K_ALIGNOF
    KW i32,K_I32
    KW int,K_I32
    KW i64,K_I64
    KW long,K_I64
    KW bool,K_BOOL
    KW f32,K_F32
    KW float,K_F32
    KW f64,K_F64
    KW double,K_F64
    KW string,K_STRING
    KW char,K_CHAR
    KW void,K_VOID
    KW cast,K_CAST
    KW length,K_LENGTH
    KW byteLength,K_BYTELENGTH
    .long 0
