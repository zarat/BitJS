#!/usr/bin/env python3
"""Independent mathematical oracles plus O0/O1 differential tests.
The normal compiler requires neither Python nor external tools.
"""
import os, random, re, subprocess, sys, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
WIN=sys.platform=="win32"
CLI=ROOT/"bin"/("bitjs.exe" if WIN else "bitjs")

class Folding(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.d=Path(self.temp.name)
        self.n=0
        self.env={**os.environ,"PATH":""}
    def tearDown(self):
        self.temp.cleanup()
    def compile(self, source, level, mode=None, target=None):
        self.n+=1
        src=self.d/f"case{self.n}.bjs"
        out=self.d/f"out{self.n}{('.ir' if mode else ('.exe' if WIN else ''))}"
        src.write_text(source)
        args=[str(CLI),level,str(src),"-o",str(out)]
        if mode: args.append(mode)
        if target: args.extend(("--target",target))
        p=subprocess.run(args,capture_output=True,env=self.env,timeout=60)
        return p,out
    def execute(self,source,level):
        p,out=self.compile(source,level)
        self.assertEqual(p.returncode,0,p.stderr)
        return subprocess.run([out],capture_output=True,timeout=15)
    def asm(self,source,level):
        p,out=self.compile(source,level,"--emit-ir")
        self.assertEqual(p.returncode,0,p.stderr)
        return out.read_text()
    def both(self,source,expected):
        for level in ("-O0","-O1"):
            p=self.execute(source,level)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,expected.encode(),b""),level)

    def test_exact_review_example(self):
        source="function main():void{print(1+2*3);}"
        self.both(source,"7\n")
        ref=self.asm(source,"-O0"); opt=self.asm(source,"-O1")
        self.assertIn("imul rax,rcx",ref)
        self.assertIn("    mov eax,7\n    call bjs_print_int\n",opt)
        self.assertNotIn("imul rax,rcx",opt)
        self.assertNotIn("add rax,rcx",opt)
        self.assertNotIn("push rax",opt)
        self.assertLess(len(opt),len(ref))

    def test_nested_oracle(self):
        rng=random.Random(240024)
        lines=[]; expected=[]
        # 640 random, deeply nested expression trees, each with wrap.
        for signed in (True,False):
            for width in (8,16,32,64,128):
                typ=("i" if signed else "u")+str(width)
                mask=(1<<width)-1
                lo=-(1<<(width-1)) if signed else 0
                hi=(1<<(width-1))-1 if signed else mask
                def norm(x):
                    x&=mask
                    return x-(1<<width) if signed and x>hi else x
                def tree(depth):
                    if not depth:
                        a=rng.randint(lo,hi)
                        return f"({a}{typ})",a
                    if rng.randrange(5)==0:
                        t,v=tree(depth-1);op=rng.choice(("-","~"))
                        return f"({op}{t})",norm(-v if op=="-" else ~v)
                    a,x=tree(depth-1); b,y=tree(depth-1)
                    op=rng.choice(("+","-","*","&","|","^","<<",">>",">>>"))
                    shift=y&(width-1)
                    v={"+":lambda:x+y,"-":lambda:x-y,"*":lambda:x*y,
                       "&":lambda:x&y,"|":lambda:x|y,"^":lambda:x^y,
                       "<<":lambda:x<<shift,">>":lambda:x>>shift,
                       ">>>":lambda:(x&mask)>>shift}[op]()
                    return f"({a} {op} {b})",norm(v)
                for _ in range(64):
                    t,v=tree(rng.randint(1,4))
                    lines.append("print("+t+");")
                    expected.append(str(v))
        source="function main():void{\n"+"\n".join(lines)+"\n}"
        result="\n".join(expected)+"\n"
        self.both(source,result)
        opt=self.asm(source,"-O1")
        self.assertNotRegex(opt,r"\b(?:imul rax,rcx|call bjs_mul128|shl rax,cl|call bjs_shl128)\b")

    def test_mixed_widths_and_signedness(self):
        rng=random.Random(240025)
        types=[(s,w,("i" if s else "u")+str(w)) for s in (True,False) for w in (8,16,32,64,128)]
        lines=[];expected=[]
        for sa,wa,ta in types:
            for sb,wb,tb in types:
                if sa!=sb and (wa if sa else wb)<=(wb if sa else wa):continue
                common_signed=sa or sb
                width=max(wa,wb); mask=(1<<width)-1
                hi=(1<<(width-1))-1 if common_signed else mask
                a=rng.randint(-(1<<(wa-1)) if sa else 0,(1<<(wa-1))-1 if sa else (1<<wa)-1)
                b=rng.randint(-(1<<(wb-1)) if sb else 0,(1<<(wb-1))-1 if sb else (1<<wb)-1)
                for op,v in (("+",a+b),("-",a-b),("*",a*b),("<",a<b),(">=",a>=b),("==",a==b)):
                    lines.append(f"print(({a}{ta}) {op} ({b}{tb}));")
                    if isinstance(v,bool):expected.append(str(v).lower())
                    else:
                        v&=mask
                        expected.append(str(v-(1<<width) if common_signed and v>hi else v))
        self.both("function main():void{\n"+"\n".join(lines)+"\n}","\n".join(expected)+"\n")

    def test_division_and_power_safe_folds(self):
        rng=random.Random(240026); lines=[]; expected=[]
        for signed in (True,False):
            for w in (8,16,32,64):
                t=("i" if signed else "u")+str(w); m=(1<<w)-1; hi=(1<<(w-1))-1 if signed else m
                lo=-(1<<(w-1)) if signed else 0
                def norm(v):
                    v&=m
                    return v-(1<<w) if signed and v>hi else v
                for _ in range(24):
                    a=rng.randint(lo,hi);b=rng.randint(lo,hi)
                    if b==0 or signed and a==lo and b==-1:b=1
                    q=abs(a)//abs(b)*(-1 if (a<0)!=(b<0) else 1)
                    e=rng.randint(0,hi)
                    for op,rhs,v in (("/",b,q),("%",b,a-q*b),("**",e,pow(a,e,1<<w))):
                        lines.append(f"print(({a}{t}) {op} ({rhs}{t}));")
                        expected.append(str(norm(v)))
        source="function main():void{\n"+"\n".join(lines)+"\n}"
        self.both(source,"\n".join(expected)+"\n")
        opt=self.asm(source,"-O1")
        self.assertNotRegex(opt,r"\b(?:idiv rcx|div rcx|call bjs_pow64)\b")

    def test_traps_stay_runtime_traps(self):
        cases=("1i32/0i32","1u64%0u64","-128i8 / -1i8",
               "-32768i16 % (-1i16)","-2147483648i32 / -1i32",
               "-9223372036854775808i64 / -1i64","2i32**(-1i32)",
               "1i128/0i128","2i128**(-1i128)")
        for expr in cases:
            with self.subTest(expr=expr):
                source=f'function main():void{{print(123);print({expr});print(456);}}'
                a=self.execute(source,"-O0");b=self.execute(source,"-O1")
                self.assertNotEqual(a.returncode,0)
                self.assertEqual((a.returncode,a.stdout,a.stderr),(b.returncode,b.stdout,b.stderr))
                self.assertEqual(b.stdout,b"123\n")

    def test_branch_dce_and_typecheck_unreachable(self):
        src="""function main():void{
            if (1+2==4) {print(314159);} else {print(7);}
            while (false) {print(271828);}
            for(let i=0;false;i++){print(987654);}
            do{print(8);}while(false);
        }"""
        self.both(src,"7\n8\n")
        ref=self.asm(src,"-O0");opt=self.asm(src,"-O1")
        for marker in ("314159","271828"):
            self.assertIn(marker,ref);self.assertNotIn(marker,opt)
        self.assertIn("jmp .LB",opt)
        for level in ("-O0","-O1"):
            p,out=self.compile('function main():void{if(false){let bad:i32="x";}}',level)
            self.assertNotEqual(p.returncode,0)
            self.assertFalse(out.exists())

    def test_side_effect_barriers_and_shortcircuit(self):
        s="""let hits:i32=0;
        function hit():i32{hits++;return 10;}
        function test():bool{hits++;return true;}
        function main():void{
            print((1+2)*hit() + (4*5));
            print(false && test());
            print(true || test());
            if(false){print(hit());}
            if(test()){print(7);}
            print(hits);
            let a:i32[]=[1,2];let b=a; b[1-1]=3*4;print(a[0]);print(b[0]);
        }"""
        self.both(s,"50\nfalse\ntrue\n7\n2\n1\n12\n")

    def test_floats_and_large_wide_division_unchanged(self):
        s="function main():void{print(1.0/2.0);print(123u128/3u128);print(2u128**10u128);}"
        self.both(s,"0.500000\n41\n1024\n")
        opt=self.asm(s,"-O1")
        self.assertIn("divsd xmm0,xmm1",opt)
        self.assertIn("call bjs_div_u128",opt)
        self.assertIn("call bjs_pow128",opt)

    def test_bool_char_and_raw_barriers(self):
        s="function main():void{print(!false);print(true==false);print('a'<'b');print((1+2)==3 ? 5 : 6);}"
        self.both(s,"true\nfalse\ntrue\n5\n")
        opt=self.asm(s,"-O1")
        self.assertNotIn("sete al",opt)

    def test_dump_keeps_typed_producers(self):
        p,out=self.compile("function main():void{if(1+2==3){print(-1);}}","-O1","--emit-typed-ir")
        self.assertEqual(p.returncode,0,p.stderr)
        t=out.read_text()
        self.assertIn("typed IR v2",t);self.assertIn("push lhs_words=1",t)
        self.assertIn("binary add lhs=i32",t);self.assertIn("branch mode=0",t)
        self.assertIn("unary neg",t)

if __name__=="__main__":unittest.main()
