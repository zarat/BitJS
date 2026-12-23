#!/usr/bin/env python3
"""Overload selection, ownership, dispatch, diagnostics and native outputs."""
import os, random, subprocess, sys, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CLI=ROOT/'bin'/('bitjs.exe' if sys.platform=='win32' else 'bitjs')
TARGET='windows-x86_64' if sys.platform=='win32' else 'linux-x86_64'
class Overloads(unittest.TestCase):
    def setUp(self):
        self.t=tempfile.TemporaryDirectory()
        self.d=Path(self.t.name)
        self.n=0
    def tearDown(self): self.t.cleanup()
    def compile(self, source, opt, target=TARGET, asm=False):
        self.n+=1
        src=self.d/f's{self.n}.bjs'
        out=self.d/f'p{self.n}.exe'
        src.write_text(source,encoding='utf-8')
        cmd=[CLI,opt,src,'--target',target,'-o',out]
        if asm:cmd+=['--emit-ir']
        p=subprocess.run(cmd,capture_output=True,timeout=30,env={**os.environ,'PATH':''})
        return p,out
    def both(self,source,expected):
        for opt in ('-O0','-O1'):
            with self.subTest(opt=opt):
                p,out=self.compile(source,opt)
                self.assertEqual(p.returncode,0,p.stderr)
                p=subprocess.run([out],capture_output=True,timeout=15)
                self.assertEqual((p.returncode,p.stdout,p.stderr),(0,expected.encode(),b''))
    def reject(self,source,diagnostic):
        for opt in ('-O0','-O1'):
            p,out=self.compile(source,opt)
            self.assertNotEqual(p.returncode,0)
            self.assertFalse(out.exists())
            self.assertIn(diagnostic,p.stderr.decode(errors='replace'))
    def test_example(self):
        self.both((ROOT/'examples/overloads.bjs').read_text(),(ROOT/'examples/EXPECTED-OVERLOADS.txt').read_text())
    def test_forward_return_arity_and_recursion(self):
        self.both('''function main():void{print(f());print(f(4));print(f("a"));print(f(2,3));}
        function f():i32{return 9;}
        function f(x:i32):i32{if(x==0){return 1;}return x*f(x-1);}
        function f(x:string):string{return x+"!";}
        function f(x:i32,y:i32):i32{return x+y;}''','9\n24\na!\n5\n')
    def test_overload_exact_widen_literal(self):
        self.both('''function f(x:i32):i32{return 1;}function f(x:i64):i32{return 2;}
        function g(x:i64):i64{return x;}function g(x:string):i64{return 0;}
        function h(x:u8):u8{return x;}function h(x:string):u8{return 0;}
        function main():void{print(f(1));print(f(1i64));print(g(-99i8));print(h(255));}''','1\n2\n-99\n255\n')
    def test_wide_signed_unsigned_and_staged_nonfinal(self):
        self.both('''function f(a:i128,b:u128,c:string):i128{return a+cast<i128>(b);}
        function f(a:string,b:string,c:string):string{return a+b+c;}
        function main():void{print(f(-9223372036854775808i64,18446744073709551615u64,""));
        print(f(-10i8,2u8,"a"));print(f("a","b","c"));}''','9223372036854775807\n-8\nabc\n')
    def test_arrays_records_class_upcast_and_ownership(self):
        self.both('''struct S{x:i32;} class A{v:i32;}class B extends A{}
        function f(a:S):S{a.x++;return a;}
        function f(a:i32[]):i32[]{a.push(9);return a;}
        function f(a:A):A{a.v++;return a;}
        function main():void{let s=S{x:3};let t=f(s);print(s.x);print(t.x);
        let x:i32[2]=[1,2];let y=f(x);print(x.length);print(y.length);
        let b=new B();let a=f(b);print(b.v);print(a==b);}''','3\n4\n2\n3\n1\ntrue\n')
    def test_single_evaluation_order_and_nested_calls(self):
        self.both('''let calls:i32;
        function tick(x:i32):i32{calls=calls*10+x;return x;}
        function f(a:i32,b:i32):i32{return a*10+b;}
        function f(a:string,b:string):string{return a+b;}
        function main():void{print(f(tick(1),f(tick(2),tick(3))));print(calls);}''','33\n123\n')
    def test_mixed_visibility_and_base_constructor_selection(self):
        self.both('''class A{v:i32;private constructor(s:string){this.v=99;}
        constructor(n:i32){this.v=n;} constructor(){this.v=4;}
        private get(s:string):string{return s+"!";} public get(n:i32):i32{return this.v+n;}
        static make():A{return new A("x");} call():string{return this.get("a");}}
        class B extends A{constructor(){super(10);}}
        class C extends A{constructor(){}}
        function main():void{let b=new B();let c=new C();print(b.get(2));print(c.v);print(A.make().v);print(b.call());}''','12\n4\n99\na!\n')
    def test_inheritance_inherited_overload_new_slot_and_override(self):
        self.both('''class A{virtual f(n:i32):i32{return n+1;}virtual f(s:string):string{return s+"A";}}
        class B extends A{override f(n:i32):i32{return super.f(n)+10;} virtual f(n:i64):i64{return n+100i64;}}
        class C extends B{override f(s:string):string{return super.f(s)+"C";}}
        function main():void{let c=new C();let a:A=c;let b:B=c;
        print(c.f(1));print(c.f(2i64));print(c.f("x"));print(a.f(1));print(a.f("x"));print(b.f(2i64));}''','12\n102\nxAC\n12\nxAC\n102\n')
    def test_interface_multiple_methods_and_derived_interface(self):
        self.both('''interface I{f(x:i32):i32;f(x:string):string;}interface J extends I{}
        class A implements J{f(x:i32):i32{return x+1;}f(x:string):string{return x+"!";}}
        function main():void{let j:J=new A();let i:I=j;print(j.f(2));print(i.f("x"));}''','3\nx!\n')
    def test_generics_overloaded_members(self):
        self.both('''class Box<T>{value:T;constructor(x:T){this.value=x;}
        get():T{return this.value;}get(n:i32):i32{return n+1;}}
        function main():void{let a=new Box<string>("yes");print(a.get());print(a.get(4));}''','yes\n5\n')
    def test_module_exported_group_alias(self):
        (self.d/'lib.bjs').write_text('export function f(x:i32):i32{return x+1;} export function f(x:string):string{return x+"!";}')
        self.both('import {f as g} from "./lib.bjs";function main():void{print(g(4));print(g("yes"));}','5\nyes!\n')
    def test_many_parameters_and_vector_growth(self):
        n=300
        params=','.join(f'x{i}:i128' if i==0 else f'x{i}:i64' for i in range(n))
        args=','.join('-3i64' if i==0 else f'{i}i64' for i in range(n))
        self.both(f'function f({params}):i128{{return x0+cast<i128>(x{n-1});}}'
                  'function f(x:string):string{return x;}'+f'function main():void{{print(f({args}));}}','296\n')
    def test_random_exact_dispatch(self):
        rng=random.Random(310031)
        types=['i8','u8','i16','u16','i32','u32','i64','u64','i128','u128']
        combos=[(a,b) for a in types for b in types]
        rng.shuffle(combos)
        declarations=[]; calls=[]; exp=[]
        for i,(a,b) in enumerate(combos):
            declarations.append(f'function f(a:{a},b:{b}):i32{{return {i};}}')
            calls.append(f'print(f(1{a},2{b}));')
            exp.append(str(i))
        self.both('function main():void{'+''.join(calls)+'}'+''.join(declarations),'\n'.join(exp)+'\n')
    def test_reject_duplicate_alias_and_return_only(self):
        for pre in ('function f(x:i32):i32{return x;}function f(y:int):i64{return y;}',
                    'class C{m(n:i32):i32{return n;}m(n:i32):string{return "";} }',
                    'class C{constructor(x:i32){}constructor(y:int){}}',
                    'interface I{f(x:i32):void;f(y:int):void;}'):
            with self.subTest(pre=pre):self.reject(pre+'function main():void{}','duplicate function')
    def test_reject_ambiguity_and_absent_match(self):
        pre='function f(x:i64):i64{return x;}function f(x:i128):i128{return x;}'
        self.reject(pre+'function main():void{f(1);}','ambiguous overload')
        self.reject(pre+'function main():void{f("x");}','no matching overload')
        self.reject(pre+'function main():void{f();}','no matching overload')
        self.reject('function f(x:u8):u8{return x;}function f(x:string):string{return x;}function main():void{f(256);}','no matching overload')
    def test_reject_inaccessible_selected_method_and_ctor(self):
        pre='class A{private constructor(s:string){}constructor(n:i32){}private f(n:i32):void{}public f(s:string):void{}}'
        self.reject(pre+'function main():void{new A("x");}','cannot access private')
        self.reject(pre+'function main():void{let a=new A(1);a.f(1);}','cannot access private')
        self.reject('class A{private constructor(s:string){}private constructor(n:i32){}}class B extends A{}function main():void{}','private constructor')
    def test_reject_main_mixed_static_and_interface_contract(self):
        self.reject('function main():void{}function main(x:i32):void{}','main cannot be overloaded')
        self.reject('class A{static f(x:i32):void{}f(x:string):void{}}function main():void{}','duplicate function')
        self.reject('interface I{f(x:i32):void;f(x:string):void;}class A implements I{f(x:i32):void{}}function main():void{}','types must match')
    def test_direct_call_targets_no_runtime_overload_dispatch(self):
        src='function f(x:i32):i32{return x+1;}function f(x:string):string{return x+"!";}function main():void{print(f(1));print(f("x"));}'
        p,out=self.compile(src,'-O0',asm=True)
        self.assertEqual(p.returncode,0,p.stderr)
        text=out.read_text()
        self.assertIn('call .LF0',text)
        self.assertIn('call .LF1',text)
        self.assertNotIn('call bjs_overload',text)
    def test_cross_target_headers(self):
        source=(ROOT/'examples/overloads.bjs').read_text()
        for target,magic in [('linux-x86_64',b'\x7fELF'),('windows-x86_64',b'MZ')]:
            for opt in ('-O0','-O1'):
                p,out=self.compile(source,opt,target)
                self.assertEqual(p.returncode,0,p.stderr)
                self.assertTrue(out.read_bytes().startswith(magic))
if __name__=='__main__':unittest.main(verbosity=2)
