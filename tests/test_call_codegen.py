#!/usr/bin/env python3
"""Independent semantic oracles and native code-shape for direct O1 calls."""
import os, random, re, subprocess, sys, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CLI=ROOT/"bin"/("bitjs.exe" if sys.platform=="win32" else "bitjs")

class CallCodegen(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.d=Path(self.temp.name)
        self.n=0
    def tearDown(self): self.temp.cleanup()
    def compile(self,source,opt,asm=False,target=None):
        self.n+=1
        src=self.d/f"s{self.n}.bjs"
        out=self.d/f"p{self.n}.exe"
        src.write_text(source)
        cmd=[CLI,src,opt,"-o",out]
        if asm: cmd += ["--emit-ir"]
        if target: cmd += ["--target",target]
        p=subprocess.run(cmd,capture_output=True,env={**os.environ,"PATH":""},timeout=60)
        self.assertEqual(p.returncode,0,p.stderr)
        return out
    def asm(self,source,opt="-O1"):
        return self.compile(source,opt,True).read_text()
    def both(self,source,expected,code=0):
        for opt in ("-O0","-O1"):
            p=subprocess.run([self.compile(source,opt)],capture_output=True,timeout=20)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(code,expected.encode(),b""),opt)
    def test_example_forward_recursion_nested_and_ownership(self):
        self.both((ROOT/"examples/call-codegen.bjs").read_text(),
                  (ROOT/"examples/EXPECTED-CALL-CODEGEN.txt").read_text())
    def test_leaf_shape_forward_and_parameter_staging(self):
        s="""function main():void{print(increment(1));print(square(3));print(constant());print(ident(9));}
        function increment(x:i64):i64{return x+1;}
        function square(x:i64):i64{return x*x;}
        function constant():i64{return 7;}
        function ident(x:i64):i64{return x;}"""
        # Main is the first declared function; all targets are forward.
        o0=self.asm(s,"-O0").split(".set .Lframe",1)[0]
        o1=self.asm(s).split(".set .Lframe",1)[0]
        self.assertEqual(o0.count("call .LF"),4)
        self.assertNotIn("call .LF",o1)
        self.assertNotIn("mov rax,r8",o1)
        self.assertEqual(o1.count("mov r8,rax"),1)
        self.assertIn("mov rcx,r8\n    imul rax,rcx",o1)
        self.both(s,"2\n9\n7\n9\n")
    def test_single_register_recursive_shape_and_real_bytes(self):
        s="""function fib(n:i64):i64{if(n<2){return n;}return fib(n-1)+fib(n-2);}
        function main():void{print(fib(20));}"""
        a=self.asm(s); old=self.asm(s,"-O0")
        self.assertEqual(a.count("mov r8,rax\n    call .LF0"),3)
        self.assertNotIn("add rsp,16",a)
        self.assertNotIn("[rbp+16]",a)
        self.assertIn("push rdx\n    push rax\n    call .LF0",old)
        self.assertIn("mov rax,[rbp+16]",old)
        for t in ("linux-x86_64","windows-x86_64"):
            raw=self.compile(s,"-O1",target=t).read_bytes()
            self.assertIn(b"\x49\x89\xc0\xe8",raw)
            self.assertIn(b"\x4c\x89\xc0",raw)
        self.both(s,"6765\n")
    def test_signed_unsigned_wrap_oracle(self):
        rng=random.Random(280028)
        functions=[]; body=[]; expected=[]
        for typ in ("i8","u8","i16","u16","i32","u32","i64","u64"):
            bits=int(typ[1:]); signed=typ[0]=='i'
            lo=-(1<<(bits-1)) if signed else 0
            hi=(1<<(bits-1) if signed else 1<<bits)-1
            functions += [f"function add_{typ}(x:{typ}):{typ}{{return x+1{typ};}}",
                          f"function mul_{typ}(x:{typ}):{typ}{{return x*x;}}"]
            for x in [lo,hi,0,1]+[rng.randint(lo,hi) for _ in range(10)]:
                for fn,y in [("add",x+1),("mul",x*x)]:
                    z=y%(1<<bits)
                    if signed and z>=1<<(bits-1):z-=1<<bits
                    body.append(f"print({fn}_{typ}({x}{typ}));")
                    expected.append(str(z))
        self.both("function main():void{"+''.join(body)+"}"+''.join(functions),
                  '\n'.join(expected)+'\n')
    def test_large_frame_preserves_register_argument(self):
        n=270
        s="function huge(x:i64):i64{"+''.join(f"let v{i}:i64={i};" for i in range(n))
        s+=f"return x+v{n-1};}}function main():void{{print(huge(500));}}"
        asm=self.asm(s)
        self.assertIn(f".set .Lframe0,{(n+1)*16}",asm)
        self.assertIn("call bjs_stack_probe\n    sub rsp, OFFSET FLAT:.Lframe0\n    mov rax,r8",asm)
        self.assertIn("mov r8,rax\n    call .LF0",asm)
        self.both(s,"769\n")
    def test_nonleaf_and_trapping_arithmetic_not_inlined(self):
        s="""let c:i64=0;
        function side(x:i64):i64{c+=1;return x;}
        function branch(x:i64):i64{if(x==0){return 1;}return x;}
        function div(x:i64):i64{return 90/x;}
        function local(x:i64):i64{let y:i64=x+1;return y;}
        function main():void{print(side(4));print(branch(0));print(div(3));print(local(5));print(c);}"""
        a=self.asm(s)
        for n in range(4):self.assertIn(f"call .LF{n}\n",a)
        self.both(s,"4\n1\n30\n6\n1\n")
        trap="function div(x:i64):i64{return 90/x;}function main():void{print(div(0));}"
        results=[]
        for opt in ("-O0","-O1"):
            p=subprocess.run([self.compile(trap,opt)],capture_output=True,timeout=20)
            results.append((p.returncode,p.stdout,p.stderr))
        self.assertNotEqual(results[0][0],0)
        self.assertEqual(*results)
    def test_float_and_wide_and_managed_return_contract(self):
        s="""function f(x:f64):f64{return x+x;}
        function wide(x:i8):i128{return cast<i128>(x);}
        function str(x:i32):string{return `x${x}`;}
        function ident(x:u128):u128{return x;}
        function main():void{print(f(2.5));print(str(7));print(wide(-128i8));print(ident(1u128<<100u128));}"""
        self.both(s,f"5.000000\nx7\n-128\n{1<<100}\n")
        a=self.asm(s)
        self.assertIn("mov r8,rax\n    call .LF0",a)
        self.assertIn("mov r8,rax\n    call .LF1",a)
        self.assertIn("mov r8,rax\n    call .LF2",a)
        self.assertIn("push rdx\n    push rax\n    call .LF3",a)
    def test_static_initializer_and_main_wrapper(self):
        s="""let a:i64=inc(41);
        function inc(x:i64):i64{return x+1;}
        function main():i32{print(a);return 7;}"""
        self.both(s,"42\n",code=7)
        a=self.asm(s)
        self.assertIn("call .LF1\n",a)
        self.assertNotIn("call .LF0\n",a)
    def test_boolean_and_char_identity(self):
        self.both("""function b(x:bool):bool{return x;}
        function c(x:char):char{return x;}
        function main():void{print(b(false));print(b(true));print(c('A'));}""","false\ntrue\nA\n")
if __name__=="__main__":unittest.main(verbosity=2)
