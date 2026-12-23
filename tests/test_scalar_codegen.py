#!/usr/bin/env python3
"""Independent semantic oracles and code-shape checks for O1 scalar lowering."""
import math, os, random, re, subprocess, sys, tempfile, unittest
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
CLI = ROOT / "bin" / ("bitjs.exe" if sys.platform == "win32" else "bitjs")

class ScalarCodegen(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.d = Path(self.temp.name)
        self.n = 0
    def tearDown(self):
        self.temp.cleanup()
    def compile(self, source, opt, asm=False, target=None):
        self.n += 1
        src = self.d / f"s{self.n}.bjs"
        out = self.d / (f"p{self.n}.ir" if asm else f"p{self.n}.exe")
        src.write_text(source)
        cmd = [CLI, src, opt, "-o", out]
        if asm: cmd += ["--emit-ir"]
        if target: cmd += ["--target", target]
        p = subprocess.run(cmd, capture_output=True, env={**os.environ,"PATH":""}, timeout=60)
        self.assertEqual(p.returncode,0,p.stderr)
        return out
    def asm(self, source, opt):
        return self.compile(source,opt,True).read_text()
    def both(self, source, expected):
        for opt in ("-O0","-O1"):
            p = subprocess.run([self.compile(source,opt)],capture_output=True,timeout=20)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,expected.encode(),b""),opt)
    def test_example_mixed_values(self):
        self.both((ROOT/"examples/scalar-codegen.bjs").read_text(),
                  (ROOT/"examples/EXPECTED-SCALAR-CODEGEN.txt").read_text())
    def test_signed_unsigned_branch_oracle(self):
        rng = random.Random(260026)
        ops = [("<",lambda a,b:a<b),(">",lambda a,b:a>b),("<=",lambda a,b:a<=b),
               (">=",lambda a,b:a>=b),("==",lambda a,b:a==b),("!=",lambda a,b:a!=b)]
        source=[]; expected=[]
        for typ in ("i8","u8","i16","u16","i32","u32","i64","u64","i128","u128"):
            bits=int(typ[1:]); signed=typ[0]=="i"
            lo=-(1<<(bits-1)) if signed else 0
            hi=(1<<(bits-1 if signed else bits))-1
            cases=[(lo,hi),(hi,lo),(hi,hi),(0,lo)]+[(rng.randint(lo,hi),rng.randint(lo,hi)) for _ in range(3)]
            for a,b in cases:
                source.append(f"{{let a:{typ}={a}{typ};let b:{typ}={b}{typ};")
                for sym,oracle in ops:
                    source.append(f"if(a{sym}b){{print(true);}}else{{print(false);}}")
                    expected.append(str(oracle(a,b)).lower())
                source.append("}")
        self.both("function main():void{"+"".join(source)+"}","\n".join(expected)+"\n")
    def test_float_unordered_and_zero(self):
        source=[]; expected=[]
        values=[("0.0",0.),("-0.0",-0.),("1.0",1.),("-1.0",-1.),("1.0/0.0",math.inf),
                ("-1.0/0.0",-math.inf),("0.0/0.0",math.nan)]
        ops=[("<",lambda a,b:a<b),(">",lambda a,b:a>b),("<=",lambda a,b:a<=b),
             (">=",lambda a,b:a>=b),("==",lambda a,b:a==b),("!=",lambda a,b:a!=b)]
        for typ in ("f32","f64"):
            for expr,a in values:
                for expr2,b in values:
                    def typed(e):
                        return e.replace("0.0","0.0f").replace("1.0","1.0f") if typ=="f32" else e
                    source.append(f"{{let a:{typ}={typed(expr)};let b:{typ}={typed(expr2)};")
                    for sym,oracle in ops:
                        source.append(f"if(a{sym}b){{print(true);}}else{{print(false);}}")
                        expected.append(str(oracle(a,b)).lower())
                    source.append("}")
        self.both("function main():void{"+"".join(source)+"}","\n".join(expected)+"\n")
    def test_narrow_slot_and_direct_branch_shape(self):
        src="function main():void{let a:i64=1;let b:i64=2;if(a<b){print(a);}print(b);}"
        ref,opt=self.asm(src,"-O0"),self.asm(src,"-O1")
        self.assertIn("mov [rbp-8],rdx",ref)
        self.assertIn("mov rdx,[rbp-8]",ref)
        self.assertNotIn("mov [rbp-8],rdx",opt)
        self.assertNotIn("mov rdx,[rbp-8]",opt)
        self.assertIn("setl al",ref)
        self.assertIn("jge .LB",opt)
        self.assertNotIn("setl al",opt)
        self.both(src,"1\n2\n")
    def test_frame_probe_boundary(self):
        for n in (0,1,256,257):
            source="function main():void{"+"".join(f"let a{i}:i64={i};" for i in range(n))+"print(42);}"
            opt=self.asm(source,"-O1")
            self.assertIn(f".set .Lframe0,{16*n}",opt)
            self.assertIn("call bjs_stack_probe",self.asm(source,"-O0"))
            if n==0:
                self.assertNotIn("call bjs_stack_probe",opt)
                self.assertNotIn("test byte ptr [rdx],0",opt)
            elif n<=256:
                self.assertIn(f"lea rdx,[rsp-{16*n}]\n    test byte ptr [rdx],0",opt)
                self.assertNotIn("call bjs_stack_probe",opt)
            else:
                self.assertIn("call bjs_stack_probe",opt)
            self.both(source,"42\n")
            for target in ("linux-x86_64","windows-x86_64"):
                img=self.compile(source,"-O1",target=target).read_bytes()
                if 0<n<=256:
                    self.assertIn(b"\x48\x8d\x94\x24"+(-16*n).to_bytes(4,"little",signed=True)+b"\xf6\x02\x00",img)
    def test_store_then_widen_and_shadow(self):
        src="""
        function pass(a:i8,b:u64,c:u128,d:f64):i128{
            let s:i64=a; let w:i128=s;
            return w+cast<i128>(b)+cast<i128>(c)+cast<i128>(cast<i64>(d));
        }
        function main():void{
            let u:u64=18446744073709551615u64;
            let w:u128=u;
            print(w); print(pass(-128i8,u,1u128<<100u128,7.0));
            {let x:i64=-3;print(cast<i128>(x));}
            {let x:i128=(1i128<<100i128)+7i128;print(x);}
            {let x:string="Bit"+"JS";print(x);}
            {let x:u32=4294967295u32;print(cast<u128>(x));}
        }"""
        self.both(src,f"{(1<<64)-1}\n{(1<<100)+(1<<64)-122}\n-3\n{(1<<100)+7}\nBitJS\n4294967295\n")
    def test_materialized_boolean_not_fused(self):
        src="""function main():void{let a:i32=1;let b:i32=2;
        let x:bool = a < b; print(x);
        print(a > b); if(x && a < b){print(42);}}"""
        self.assertIn("setl al",self.asm(src,"-O1"))
        self.both(src,"true\nfalse\n42\n")

if __name__=="__main__":
    unittest.main()
