#!/usr/bin/env python3
"""O0/O1 differential, independent scalar oracles, and actual XMM encoding checks."""
import math, os, random, re, struct, subprocess, sys, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CLI=ROOT/"bin"/("bitjs.exe" if sys.platform=="win32" else "bitjs")

class XMMCodegen(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.d=Path(self.temp.name)
        self.n=0
    def tearDown(self):
        self.temp.cleanup()
    def compile(self, source, opt, asm=False, target=None):
        self.n+=1
        src=self.d/f"s{self.n}.bjs"
        out=self.d/(f"p{self.n}.ir" if asm else f"p{self.n}.exe")
        src.write_text(source)
        cmd=[CLI,src,opt,"-o",out]
        if asm: cmd += ["--emit-ir"]
        if target: cmd += ["--target",target]
        p=subprocess.run(cmd,capture_output=True,env={**os.environ,"PATH":""},timeout=60)
        self.assertEqual(p.returncode,0,p.stderr)
        return out
    def asm(self,src,opt="-O1"):
        return self.compile(src,opt,True).read_text()
    def both(self,src,expected):
        for opt in ("-O0","-O1"):
            p=subprocess.run([self.compile(src,opt)],capture_output=True,timeout=20)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,expected.encode(),b""),opt)
    def test_demo(self):
        self.both((ROOT/"examples/xmm-codegen.bjs").read_text(),
                  (ROOT/"examples/EXPECTED-XMM-CODEGEN.txt").read_text())
    def test_all_eight_homes_and_spills(self):
        # Ten simultaneously active float bindings; all used inside loop.
        src='function main():void{'+''.join(f'let x{i}:f64={i+1}.0;' for i in range(10))
        src+='for(let i=0;i<5;i++){'+''.join(f'x{j}=x{j}+x{(j+1)%10};' for j in range(10))+'}'
        src+=''.join(f'print(x{j});' for j in range(10))+'}'
        x=list(range(1,11))
        for _ in range(5):
            for j in range(10): x[j]+=x[(j+1)%10]
        self.both(src,''.join(f"{n:.6f}\n" for n in x))
        asm=self.asm(src)
        saves={int(r):int(o) for o,r in re.findall(r"movdqu \[rbp-(\d+)\],xmm(\d+)",asm)}
        self.assertEqual(set(saves),set(range(8,16)))
        restores={int(r):int(o) for r,o in re.findall(r"movdqu xmm(\d+),\[rbp-(\d+)\]",asm)}
        self.assertEqual(saves,restores)
        self.assertRegex(asm,r"addsd xmm0,xmm(?:[89]|1[0-5])")
        self.assertNotIn("movdqu",self.asm(src,"-O0"))
        for target in ("linux-x86_64","windows-x86_64"):
            raw=self.compile(src,"-O1",target=target).read_bytes()
            for r,o in saves.items():
                disp=(-o).to_bytes(4,"little",signed=True)
                self.assertIn(bytes([0xf3,0x44,0x0f,0x7f,0x85+8*(r-8)])+disp,raw)
                self.assertIn(bytes([0xf3,0x44,0x0f,0x6f,0x85+8*(r-8)])+disp,raw)
    @unittest.skipUnless(sys.platform.startswith("linux"),"GNU/Linux ABI fixture")
    def test_full_128_bit_callee_save(self):
        # Independent native caller supplies distinct low/high sentinel qwords.
        # Main's body allocates all eight XMM homes and calls the print runtime.
        from fixture_build import assemble, image_source, TARGETS
        src='function main():void{'+''.join(f'let a{i}:f64={i+1}.0;' for i in range(8))
        src+='for(let i=0;i<2;i++){'+''.join(f'a{j}=a{j}+a{j};' for j in range(8))+'}'
        src+=''.join(f'print(a{j});' for j in range(8))+'}'
        body=self.asm(src)
        self.assertEqual(len(re.findall(r"movdqu \[rbp-\d+\],xmm\d+",body)),8)
        m=re.search(r"^\.set bjs_main, (\.LF\d+)$",body,re.M)
        self.assertIsNotNone(m)
        entry=m[1]
        body=body.replace(m[0],".set bjs_main, .LXmmProbe")
        body+="\n.text\n.LXmmProbe:\n    sub rsp,8\n"
        for r in range(8,16):
            body+=f"    movdqu xmm{r},[rip+.LXmmData{r}]\n"
        body+=f"    call {entry}\n"
        for r in range(8,16):
            body+=f"    movdqa xmm0,xmm{r}\n    pcmpeqb xmm0,[rip+.LXmmData{r}]\n    pmovmskb eax,xmm0\n    cmp eax,65535\n    jne .LXmmFail\n"
        body+="    xor eax,eax\n    add rsp,8\n    ret\n.LXmmFail:\n    mov eax,99\n    add rsp,8\n    ret\n"
        body+=".balign 16\n"
        for r in range(8,16):
            body+=f".LXmmData{r}: .quad {0x123456789abcdef0+r},{0xfedcba9876543210-r}\n"
        exe=self.d/"abi"
        assemble(TARGETS[0],image_source(TARGETS[0],body),exe)
        p=subprocess.run([exe],capture_output=True,timeout=10)
        self.assertEqual((p.returncode,p.stdout,p.stderr),(0,"".join(f"{4*i:.6f}\n" for i in range(1,9)).encode(),b""))
    def test_reuse_with_wide_and_managed_slots(self):
        src="""function main():void{
            {let v:f64=1.5; for(let i=0;i<3;i++){v=v+v;} print(v);}
            {let v:u128=(1u128<<100u128)+7u128; print(v); }
            {let v:string="Bit"+"JS"; print(v);}
            {let v:f32=2.0f;for(let i=0;i<2;i++){v=v*v;}print(v);}
        }"""
        self.both(src,f"12.000000\n{(1<<100)+7}\nBitJS\n16.000000\n")
        # Slot 16 has wide/managed occupants later. Full XMM save there is illegal.
        self.assertNotRegex(self.asm(src),r"movdqu \[rbp-16\],")
    def test_repeated_f32_f64_shadowing(self):
        # Cast f64 with high mantissa bits to f32: f32 GPR writes must be canonical.
        src="""function main():void{
            let d:f64=1.125;
            for(let i=0;i<3;i++){d=d*2.0;}
            {let a:f32=cast<f32>(d);let b:f32=1.5f;
             for(let i=0;i<4;i++){a=a*b+1.0f;}print(a);}
            {let a:f64=d+0.125; for(let i=0;i<3;i++){a=a-0.125;}print(a);}
            print(d);
        }"""
        a=9.0
        for _ in range(4): a=a*1.5+1
        self.both(src,f"{a:.6f}\n8.750000\n9.000000\n")
    def test_scalar_oracles_and_chains(self):
        # Dyadic fractions: exact for both formats; preserve grouping and division.
        rng=random.Random(270027)
        source=[]; exp=[]
        for typ,suf in (("f32","f"),("f64","")):
            for _ in range(24):
                a,b,c=(rng.randint(2,20)/4 for _ in range(3)); n=rng.randrange(1,5)
                lit=lambda x:f"{x:.2f}{suf}"
                source.append(f"{{let a:{typ}={lit(a)};let b:{typ}={lit(b)};let c:{typ}={lit(c)};"+
                    f"for(let i=0;i<{n};i++){{a=(a+b)*{lit(.5)}-c/{lit(2)};b=b+{lit(.25)};c=c-{lit(.25)};}}print(a);print(b);print(c);}}")
                for i in range(n):
                    a=(a+b)*.5-c/2;b+=.25;c-=.25
                exp.extend(f"{x:.6f}\n" for x in (a,b,c))
        self.both("function main():void{"+"".join(source)+"}","".join(exp))
    def test_nan_infinity_signed_zero(self):
        src="""function main():void {
            let z:f64=-0.0;let a:f64=1.0;let inf:f64=a/0.0;
            let nan:f64=0.0/0.0;
            for(let i=0;i<3;i++){z=z*a; nan=nan+a; inf=inf+a;}
            print(z);print(inf);print(nan==nan);print(nan<inf);
            let f:f32=-0.0f;let g:f32=2.0f;
            for(let i=0;i<3;i++){f=f*g;}print(f);
        }"""
        self.both(src,"-0.000000\ninf\nfalse\nfalse\n-0.000000\n")
    def test_calls_loop_and_early_returns(self):
        src="""function recur(n:i32,x:f64):f64{
           let a:f64=x*x; let b:f64=x+1.0;
           if(n==0){return a+a+b+b;}
           let r=recur(n-1,x+1.0);
           if(n==2){return r+a+a+b+b;}
           return r+a+a+b+b;
        }
        function main():void{
            let x:f64=2.0; let y:f64=3.0;
            for(let i=0;i<3;i++){ x=x+y;print(recur(i,x)); y=y+1.0; }
            print(x);print(y);
        }"""
        x,y=2,3; e=[]
        for i in range(3):
            x+=y
            e.append(sum(2*(z*z+z+1) for z in range(x,x+i+1)))
            y+=1
        self.both(src,"".join(f"{n:.6f}\n" for n in e+[x,y]))
        asm=self.asm(src)
        # Multiple return paths in recur use the same physical-save set.
        f=asm.split(".set .Lframe",1)[0]
        self.assertIn("movdqu",f)
        saves={(r,o) for o,r in re.findall(r"movdqu \[rbp-(\d+)\],xmm(\d+)",f)}
        for ret in re.findall(r"((?:    movdqu xmm\d+,\[rbp-\d+\]\n)+)    leave\n    ret",f):
            self.assertEqual(set(re.findall(r"movdqu xmm(\d+),\[rbp-(\d+)\]",ret)),saves)
        self.assertEqual(len(re.findall(r"movdqu xmm\d+,\[rbp-\d+\]\n    leave",f)),f.count("    leave"))

if __name__=="__main__": unittest.main()
