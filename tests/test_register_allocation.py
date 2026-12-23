#!/usr/bin/env python3
"""O0/O1 differential tests; independent arithmetic/ownership expectations.
Only developer tests use Python (and optional GNU as to check encodings).
"""
import os, random, re, shutil, struct, subprocess, sys, tempfile, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WIN = sys.platform == "win32"
CLI = ROOT / "bin" / ("bitjs.exe" if WIN else "bitjs")

class Allocation(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.d = Path(self.temp.name)
        self.n = 0
        self.env = {**os.environ, "PATH": ""}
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
        p = subprocess.run(cmd, capture_output=True, env=self.env, timeout=60)
        self.assertEqual(p.returncode, 0, p.stderr)
        return out
    def asm(self, source, opt):
        return self.compile(source,opt,True).read_text()
    def both(self, source, expected):
        for opt in ("-O0", "-O1"):
            exe = self.compile(source,opt)
            p = subprocess.run([exe], capture_output=True, timeout=20)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,expected.encode(),b""),opt)
    def test_sibling_scopes_frame_peak(self):
        n = 400
        source = "function main():void{let total:i64=0;" + "".join(
            f"{{let a:i64={i};let b:i64=a+1;total+=b;}}" for i in range(n))+"print(total);}"
        self.both(source, f"{n*(n+1)//2}\n")
        self.assertIn(f".set .Lframe0,{16*(1+2*n)}",self.asm(source,"-O0"))
        self.assertIn(".set .Lframe0,48",self.asm(source,"-O1"))
    def test_live_slots_not_reused(self):
        source = "function main():void{"+ "".join(f"let a{i}:i64={i};" for i in range(50))+"print("+ "+".join(f"a{i}" for i in range(50))+");}"
        self.both(source, f"{sum(range(50))}\n")
        self.assertIn(".set .Lframe0,800",self.asm(source,"-O1"))
    def test_reuse_managed_wide_and_loop_cleanup(self):
        source=(ROOT/"examples/register-allocation.bjs").read_text()
        expected=(ROOT/"examples/EXPECTED-REGISTER-ALLOCATION.txt").read_text()
        self.both(source,expected)
        ref,opt=(self.asm(source,l) for l in ("-O0","-O1"))
        self.assertRegex(opt,r"mov \[rbp-\d+\],r12")
        self.assertIn("mov rax,r12",opt)
        self.assertNotRegex(ref,r"\br1[2-5]\b")
        self.assertIn("call bjs_array_release",opt)
        self.assertIn("call bjs_string_release",opt)
        self.assertIn("call bjs_array_set",opt)
    def test_all_four_regs_and_each_return(self):
        # Four simultaneously-live candidates, live over nested calls and recursion.
        source="""function f(n:i64,a:i64,b:i64,c:i64):i64{
          if(n==0){return a+b+c+n+a+b+c;}
          let child=f(n-1,a+1,b+2,c+3);
          if(n==2){return child+a+b+c+n+a+b+c;}
          return child+a*b+c+n+a+b+c;
        } function main():void{print(f(7,2,3,4));}"""
        def f(n,a,b,c):
            if n==0: return 2*(a+b+c)
            x=f(n-1,a+1,b+2,c+3)
            return x+(2*(a+b+c)+n if n==2 else a*b+c+n+a+b+c)
        self.both(source,f"{f(7,2,3,4)}\n")
        asm=self.asm(source,"-O1").split(".set .Lframe0,")[0]
        saves={r:int(n) for n,r in re.findall(r"mov \[rbp-(\d+)\],(r1[2-5])",asm)}
        self.assertEqual(set(saves),{"r12","r13","r14","r15"})
        returns=re.findall(r"((?:    mov r1[2-5],\[rbp-\d+\]\n)+)    leave\n    ret",asm)
        self.assertGreaterEqual(len(returns),3)
        self.assertEqual(len(returns),asm.count("    leave\n"))
        for seq in returns:
            self.assertEqual({r:int(n) for r,n in re.findall(r"mov (r1[2-5]),\[rbp-(\d+)\]",seq)},saves)
    def test_random_loops_wrap_and_mutation(self):
        rng=random.Random(250025)
        source=[]; expected=[]
        # 48 independent loop bodies with spills, nested scopes and shadowing.
        # All values are explicitly u64 and Python masks after each operation.
        mask=(1<<64)-1
        for case in range(48):
            v=[rng.randrange(1<<64) for _ in range(7)]
            constants=[rng.randrange(1,1<<32) for _ in range(7)]
            n=rng.randrange(5,30)
            source.append("{"+ "".join(f"let x{i}:u64={v[i]}u64;" for i in range(7))+f"for(let i=0;i<{n};i++){{")
            for j in range(7):
                k=(j+1)%7
                source.append(f"x{j}=(x{j}+x{k})*{constants[j]}u64;")
            source.append("{let x0:u64=x1^x2; x3+=x0;} }")
            for _ in range(n):
                for j in range(7): v[j]=((v[j]+v[(j+1)%7])*constants[j])&mask
                v[3]=(v[3]+(v[1]^v[2]))&mask
            for j in range(7):
                source.append(f"print(x{j});")
                expected.append(str(v[j]))
            source.append("}")
        self.both("function main():void{"+"\n".join(source)+"}","\n".join(expected)+"\n")
    def test_promoted_wide_high_lane_not_lost(self):
        source="""function f(x:u128):u128{
           let y:u128=(1u128<<126u128)+5u128;
           y+=x; y*=3u128; y^=x;
           print(y); return y+x+y;
        } function main():void {
           let z:u128=(1u128<<100u128)+9u128;
           print(f(z)); print(z);
        }"""
        z=(1<<100)+9; mask=(1<<128)-1
        y=(((((1<<126)+5)+z)*3)^z)&mask
        self.both(source,f"{y}\n{(2*y+z)&mask}\n{z}\n")
    def test_traps_still_identical(self):
        source="""function main():void{let a:i32[]=[1,2,3]; let i=1;
        print(a[i]);i++; print(a[i]);i++;print(a[i]);}"""
        results=[]
        for opt in ("-O0","-O1"):
            p=subprocess.run([self.compile(source,opt)],capture_output=True,timeout=10)
            results.append((p.returncode,p.stdout,p.stderr))
        self.assertEqual(results[0],results[1])
        self.assertNotEqual(results[0][0],0)
        self.assertEqual(results[0][1],b"2\n3\n")
    def test_cross_target_encodings(self):
        # Inspect actual images, not just displayed ASM.
        source=(ROOT/"examples/register-allocation.bjs").read_text()
        asm=self.asm(source,"-O1")
        saves=set((int(o),int(r)) for o,r in re.findall(r"mov \[rbp-(\d+)\],r(1[2-5])",asm))
        self.assertTrue(saves)
        for target in ("linux-x86_64","windows-x86_64"):
            raw=self.compile(source,"-O1",target=target).read_bytes()
            for o,r in saves:
                modrm=0xa5+8*(r-12)
                disp=struct.pack("<i",-o)
                self.assertIn(bytes((0x4c,0x89,modrm))+disp,raw)
                self.assertIn(bytes((0x4c,0x8b,modrm))+disp,raw)

if __name__=="__main__": unittest.main()
