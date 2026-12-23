#!/usr/bin/env python3
"""Typed IR integration, differential scalar semantics and verifier mutations.

The standalone compiler is used directly. The optional assembler fixture
invokes the real verifier from the compiler source on Linux; the CLI has
no mutation/debug backdoor.
"""
from pathlib import Path
import os, random, re, subprocess, sys, tempfile, unittest

ROOT=Path(__file__).resolve().parents[1]
WIN=sys.platform=="win32"
CLI=ROOT/"bin"/("bitjs.exe" if WIN else "bitjs")

def run(*args, **kw):
    return subprocess.run([str(x) for x in args],capture_output=True,timeout=60,**kw)

class TypedIR(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.d=Path(self.temp.name)
        self.src=self.d/"case.bjs"
        self.env={**os.environ,"PATH":""}
    def tearDown(self):
        self.temp.cleanup()
    def cli(self,*args):
        return run(CLI,*args,env=self.env)
    def dump(self,body,level="-O0"):
        self.src.write_text(body,encoding="utf-8")
        p=self.cli(level,"--emit-typed-ir",self.src)
        self.assertEqual(p.returncode,0,p.stderr)
        return self.src.with_suffix(".tir").read_text()
    def execute(self,source,expected,level):
        self.src.write_text(source,encoding="utf-8")
        out=self.d/("out.exe" if WIN else "out")
        p=self.cli(level,self.src,"-o",out)
        self.assertEqual(p.returncode,0,p.stderr)
        p=run(out)
        self.assertEqual((p.returncode,p.stdout,p.stderr),(0,expected.encode(),b""))
    def test_typed_dump_and_legacy_asm_dump_distinct(self):
        body=(ROOT/"examples/typed-ir.bjs").read_text()
        text=self.dump(body)
        self.assertIn("BitJS typed IR v2",text)
        self.assertIn("binary mul lhs=i32 rhs=i32 common=i32 lhs_words=1 result=i32",text)
        self.assertIn("binary add lhs=i8 rhs=i64 common=i64 lhs_words=1 result=i64",text)
        self.assertIn("binary add lhs=u128 rhs=u128 common=u128 lhs_words=2 result=u128",text)
        self.assertIn("binary lt lhs=char rhs=char common=char lhs_words=1 result=bool",text)
        ids=[int(x) for x in re.findall(r"^\s*@([0-9]+) ",text,re.M)]
        self.assertEqual(ids,list(range(len(ids))))
        self.assertIn("    call bjs_print_int",text) # unconverted raw fragment
        p=self.cli("-O0","--emit-ir",self.src)
        self.assertEqual(p.returncode,0,p.stderr)
        asm=self.src.with_suffix(".ir").read_text()
        self.assertIn("imul rax,rcx",asm)
        self.assertNotIn("    @",asm)
        # O1's typed records are unchanged before lowering. Raw hybrid spans
        # deliberately omit the unused high lane for narrow local scalars.
        opt=self.dump(body,"-O1")
        records=lambda t: re.findall(r"^\s*@[^\n]*",t,re.M)
        self.assertEqual(records(text),records(opt))
        self.assertIn("mov [rbp-8],rdx",text)
        self.assertNotIn("mov [rbp-8],rdx",opt)
        self.assertNotEqual(text,opt)
    def test_binary_flags_and_wide_lanes(self):
        t=self.dump("function main():void{print(1i32/2i32);print(2i64**3i64);print(3u128*4u128);print(1i8+2i128);}")
        self.assertRegex(t,r"binary div .*flags=10 ")
        self.assertRegex(t,r"binary pow .*flags=11 ")
        self.assertRegex(t,r"binary mul lhs=u128 rhs=u128.*lhs_words=2 .*flags=13 ")
        self.assertIn("binary add lhs=i8 rhs=i128 common=i128 lhs_words=1 result=i128",t)
    def test_exact_contextual_f32_rewrite(self):
        t=self.dump("function main():void{let f:f32=-(-1.25);print(f);}")
        self.assertIn("const low=1067450368 result=f32",t)
        self.assertNotIn("result=f64",t)
        self.assertEqual(t.count(" const low="),1)
    def test_zero_records(self):
        text=self.dump("function main():void{}")
        self.assertIn("typed IR v2",text)
        self.assertNotRegex(text,re.compile(r"^\s*@\d+",re.M))
    def test_mixed_ownership_and_array_effect_proof(self):
        # The call in one index must retain the general snapshot path;
        # pure scalar arithmetic can keep the optimized checked path.
        source="""let a:i64[]=[4i64,7i64];function idx():i32{a.push(9i64);return 1;}
        function main():void{let b:i64[]=[1i64,2i64];print(b[1-1]);b[1]=2i64+4i64;print(b[1]);
        print(a[idx()]);print(a.length);print("x"+"y");}"""
        self.execute(source,"1\n6\n7\n3\nxy\n","-O0")
        self.execute(source,"1\n6\n7\n3\nxy\n","-O1")
        self.src.write_text(source)
        out=self.d/"array.ir"
        p=self.cli("-O1","--emit-ir",self.src,"-o",out)
        self.assertEqual(p.returncode,0,p.stderr)
        text=out.read_text()
        self.assertIn("bjs_array_bounds_error",text)
        self.assertIn("call bjs_path_get",text)
    def test_invalid_operation_preserves_existing_destination(self):
        self.src.write_text("function main():void{print(1i64+true);}")
        out=self.d/"old.tir";out.write_bytes(b"untouched")
        p=self.cli("--emit-typed-ir",self.src,"-o",out)
        self.assertNotEqual(p.returncode,0)
        self.assertIn(b"invalid operand types",p.stderr)
        self.assertEqual(out.read_bytes(),b"untouched")
    def test_differential_integer_operations(self):
        # Independent mathematical model: wrap to width, arithmetic
        # signed shifts, modulo-width shift counts, truncating division.
        rng=random.Random(230023)
        lines=[];expected=[]
        for signed in (True,False):
            for width in (8,16,32,64,128):
                typ=("i" if signed else "u")+str(width)
                mask=(1<<width)-1
                lo=-(1<<(width-1)) if signed else 0
                hi=(1<<(width-1))-1 if signed else mask
                def norm(x):
                    x&=mask
                    return x-(1<<width) if signed and x>hi else x
                for op in ("+","-","*","/","%","&","|","^","<<",">>",">>>","==","!=","<",">","<=",">="):
                    for i in range(3):
                        a=rng.randint(lo,hi); b=rng.randint(lo,hi)
                        if op in ("/","%") and (b==0 or (signed and a==lo and b==-1)):b=1
                        if op in ("<<",">>",">>>"): b=rng.randint(0,min(hi,width*3))
                        shift=b&(width-1)
                        if op=="+":v=norm(a+b)
                        elif op=="-":v=norm(a-b)
                        elif op=="*":v=norm(a*b)
                        elif op in ("/","%"):
                            q=abs(a)//abs(b)*(-1 if (a<0)!=(b<0) else 1)
                            v=norm(q if op=="/" else a-q*b)
                        elif op=="&":v=norm(a&b)
                        elif op=="|":v=norm(a|b)
                        elif op=="^":v=norm(a^b)
                        elif op=="<<":v=norm(a<<shift)
                        elif op==">>":v=norm(a>>shift)
                        elif op==">>>":v=norm((a&mask)>>shift)
                        elif op=="==":v=a==b
                        elif op=="!=":v=a!=b
                        elif op=="<":v=a<b
                        elif op==">":v=a>b
                        elif op=="<=":v=a<=b
                        else:v=a>=b
                        lines.append(f"print(({a}{typ}) {op} ({b}{typ}));")
                        expected.append(str(v).lower())
        source="function main():void{\n"+"\n".join(lines)+"\n}"
        result="\n".join(expected)+"\n"
        for level in ("-O0","-O1"):self.execute(source,result,level)

@unittest.skipUnless(sys.platform.startswith("linux") and os.uname().machine=="x86_64","Linux x86-64 internal verifier fixture")
class VerifierMutation(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp=tempfile.TemporaryDirectory()
        d=Path(cls.temp.name)
        parts=("src/core.s","src/lexer.s","src/symbols.s","src/statements.s",
               "src/expressions.s","src/string_methods.s","src/binary.s","src/arrays.s",
               "src/records.s","src/generics.s","src/modules.s","runtime/input_float.s",
               "runtime/os.s","runtime/heap.s","src/memory.s","src/storage.s")
        s=".equ WINDOWS,0\n"+"\n".join((ROOT/p).read_text() for p in parts)
        s+=r"""
.text
.global tir_test_entry
tir_test_entry:
    mov rbx,[rsp+16]
    movzx ebx,byte ptr [rbx]
    and rsp,-16
    lea rax,[rip+tir_fixture_source]
    mov [rip+source],rax
    lea rax,[rax+1]
    mov [rip+source_end],rax
    lea rdi,[rip+output]
    mov esi,1
    call vec_ensure
    mov [rip+out_ptr],rax
    mov edi,TI32
    mov esi,7
    xor edx,edx
    lea rcx,[rip+tir_fixture_source]
    call ir_emit_const
    mov edi,43
    mov esi,TI32
    mov edx,TI32
    lea rcx,[rip+tir_fixture_source]
    call binary_emit
    mov rax,[rip+ir_records]
    lea rdx,[rax+IR_SIZE]
    mov rcx,[rip+output]
    cmp bl,'a'
    jne 1f
    mov dword ptr [rdx+IR_OP],999
    jmp tir_finish_test
1:  cmp bl,'b'
    jne 2f
    mov dword ptr [rdx+IR_RHS],TBOOL
    jmp tir_finish_test
2:  cmp bl,'c'
    jne 3f
    mov dword ptr [rdx+IR_RESULT],TI64
    jmp tir_finish_test
3:  cmp bl,'d'
    jne 4f
    or dword ptr [rdx+IR_FLAGS],IRF_CALL
    jmp tir_finish_test
4:  cmp bl,'e'
    jne 5f
    mov dword ptr [rdx+IR_LWORDS],2
    jmp tir_finish_test
5:  cmp bl,'f'
    jne 6f
    mov qword ptr [rax+IR_HIGH],1
    jmp tir_finish_test
6:  cmp bl,'g'
    jne 7f
    mov qword ptr [rdx+IR_SOURCE],2
    jmp tir_finish_test
7:  cmp bl,'h'
    jne 8f
    mov qword ptr [rcx+IR_ANCHOR_SIZE+1],0
    jmp tir_finish_test
8:  cmp bl,'i'
    jne 9f
    sub qword ptr [rip+out_ptr],1
    jmp tir_finish_test
9:  cmp bl,'j'
    jne 10f
    sub qword ptr [rip+out_ptr],IR_ANCHOR_SIZE
    jmp tir_finish_test
10: cmp bl,'k'
    jne 11f
    mov dword ptr [rax+IR_KIND],9
    jmp tir_finish_test
11: cmp bl,'l'
    jne 12f
    mov dword ptr [rdx+IR_RESERVED],1
    jmp tir_finish_test
12: cmp bl,'m'
    jne 13f
    mov qword ptr [rip+ir_count],0
    jmp tir_finish_test
13: cmp bl,'n'
    jne 14f
    mov qword ptr [rax+IR_LOW],0x80000000
    jmp tir_finish_test
14: cmp bl,'o'
    jne 15f
    mov dword ptr [rdx+IR_COMMON],TI64
    jmp tir_finish_test
15: cmp bl,'p'
    jb tir_finish_test
    cmp bl,'u'
    ja tir_finish_test
    # Append a valid new-kind record then corrupt one field.
    cmp bl,'q'
    ja 16f
    mov eax,TI64
    lea rcx,[rip+tir_fixture_source]
    call ir_emit_push
    mov rax,[rip+ir_records]
    add rax,IR_SIZE*2
    cmp bl,'p'
    jne 17f
    mov dword ptr [rax+IR_LWORDS],2
    jmp tir_finish_test
17: mov qword ptr [rax+IR_LOW],1
    jmp tir_finish_test
16: cmp bl,'s'
    ja 18f
    mov eax,TI32
    mov esi,45
    lea rcx,[rip+tir_fixture_source]
    call ir_emit_unary
    mov rax,[rip+ir_records]
    add rax,IR_SIZE*2
    cmp bl,'r'
    jne 19f
    mov dword ptr [rax+IR_OP],33
    jmp tir_finish_test
19: mov dword ptr [rax+IR_COMMON],TI64
    jmp tir_finish_test
18: mov qword ptr [rip+label_id],1
    xor edi,edi
    xor esi,esi
    lea rcx,[rip+tir_fixture_source]
    call ir_emit_branch
    mov rax,[rip+ir_records]
    add rax,IR_SIZE*2
    cmp bl,'t'
    jne 20f
    mov qword ptr [rax+IR_LOW],1
    jmp tir_finish_test
20: mov dword ptr [rax+IR_OP],4
tir_finish_test:
    call ir_finish
    xor edi,edi
    jmp terminate
tir_fixture_source: .byte 0,0
.section .note.GNU-stack,"",@progbits
"""
        # x86-64 mov qword [mem],imm32 sign-extends. Set a noncanonical
        # positive 0x80000000 through a zero-extending register instead.
        s=s.replace("mov qword ptr [rax+IR_LOW],0x80000000","mov r8d,0x80000000\n    mov [rax+IR_LOW],r8")
        asm=d/"verifier.s"; obj=d/"verifier.o";cls.exe=d/"verifier";asm.write_text(s)
        subprocess.run(["as","-I",ROOT,"--64","-o",obj,asm],check=True,cwd=ROOT)
        subprocess.run(["ld","-m","elf_x86_64","-z","noexecstack","-e","tir_test_entry","-o",cls.exe,obj],check=True)
    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()
    def test_valid_records(self):
        p=run(self.exe,"0")
        self.assertEqual((p.returncode,p.stderr),(0,b""))
    def test_malformed_records_and_stream(self):
        for case in "abcdefghijklmnopqrstu":
            with self.subTest(case=case):
                p=run(self.exe,case)
                self.assertEqual(p.returncode,1)
                self.assertIn(b"internal typed IR verification failed",p.stderr)

if __name__=="__main__":unittest.main()
