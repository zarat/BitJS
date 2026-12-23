"""Native multi-file module tests, including namespace and generic boundaries."""
from __future__ import annotations
import os, pathlib, subprocess, tempfile, unittest, sys
from fixture_build import TARGETS, default_target
ROOT=pathlib.Path(__file__).resolve().parents[1]
HOST=default_target()
CLI=ROOT/"bin"/("bitjs.exe" if HOST==TARGETS[1] else "bitjs")

class Modules(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.d=pathlib.Path(self.temp.name)
        self.src=self.d/"main.bjs"
        self.out=self.d/("program.exe" if HOST==TARGETS[1] else "program")
    def tearDown(self):
        self.temp.cleanup()
    def file(self,name,body):
        p=self.d/name
        p.parent.mkdir(parents=True,exist_ok=True)
        p.write_bytes(body.encode("utf-8") if isinstance(body,str) else body)
        return p
    def compile(self,body=None,*,target=HOST,out=None,cwd=None,source=None,extra=()):
        if body is not None:self.file("main.bjs",body)
        return subprocess.run([CLI,source or self.src,"--target",target,"-o",out or self.out,*extra],cwd=cwd,
            capture_output=True,timeout=20,env={**os.environ,"PATH":""})
    def execute(self,body,expected):
        p=self.compile(body)
        self.assertEqual(p.returncode,0,p.stderr)
        r=subprocess.run([self.out],capture_output=True,timeout=10)
        self.assertEqual((r.returncode,r.stdout,r.stderr),(0,expected.encode(),b""))
    def reject(self,body,diag):
        p=self.compile(body)
        self.assertNotEqual(p.returncode,0,p.stderr)
        self.assertIn(diag.encode(),p.stderr)
        self.assertFalse(self.out.exists())
        return p
    def test_module_forward_functions_and_value_types(self):
        self.file("lib.bjs", 'export function make():P{return create();} function create():P{return P{x:9};} export struct P{x:i32;}')
        self.execute('import {P as Point,make} from "./lib.bjs";function main():void{let p:Point=make();print(local(p));} function local(p:Point):i32{return p.x;}',"9\n")
    def test_module_forward_private_name_stays_private(self):
        self.file("lib.bjs",'export function f():i32{return hidden();} function hidden():i32{return 3;}')
        self.reject('import {f} from "./lib.bjs";function main():void{print(hidden());}',"unknown function")
    def test_module_example(self):
        p=self.compile(source=ROOT/"examples/modules/main.bjs")
        self.assertEqual(p.returncode,0,p.stderr)
        r=subprocess.run([self.out],capture_output=True,timeout=10)
        self.assertEqual((r.returncode,r.stdout,r.stderr),(0,(ROOT/"examples/modules/EXPECTED.txt").read_bytes(),b""))
    def test_module_diamond_globals_and_initialization_order(self):
        self.file("common.bjs",'''function init():i32{print("common");return 0;}
            export let counter:i32=init();
            export function tick():i32{counter++;return counter;}''')
        self.file("dir/a.bjs",'''import {tick} from "../common.bjs";
            function init():i32{print("a");return tick();}
            export let value:i32=init();''')
        self.file("dir/b.bjs",'''import {tick} from ".././common.bjs";
            function init():i32{print("b");return tick();}
            export let value:i32=init();''')
        self.execute('''import {value as a} from "./dir/a.bjs";
            import {value as b} from "./dir/b.bjs";
            import {counter as c,tick} from "./common.bjs";
            import "./dir/../common.bjs";
            function init():i32{print("root");return c;}
            let n=init();
            function main():void{print(a);print(b);print(n);c=10;print(tick());}''',
            "common\na\nb\nroot\n1\n2\n2\n11\n")
    def test_module_separate_namespaces_and_nominal_identity(self):
        self.file("a.bjs",'''function value():i32{return 1;} struct Hidden{v:i32;}
            export class C{h:Hidden=Hidden{v:value()};get():i32{return this.h.v;}}''')
        self.file("b.bjs",'''function value():i32{return 2;} struct Hidden{v:i32;}
            export class C{h:Hidden=Hidden{v:value()};get():i32{return this.h.v;}}''')
        self.execute('''import {C as A} from "./a.bjs";import {C as B} from "./b.bjs";
            function value():i32{return 3;}
            function main():void{let a=new A();let b=new B();print(a.get());print(b.get());print(value());print(a instanceof B);}''',"1\n2\n3\nfalse\n")
        self.out.unlink()
        self.reject('''import {C as A} from "./a.bjs";import {C as B} from "./b.bjs";
            function main():void{let a:A=new B();}''',"type mismatch")
    def test_module_exports_all_declaration_kinds(self):
        self.file("lib.bjs",'''export enum E:i32{First=5,Second=7}
            export struct P{x:i32;e:E;} export interface I{get():i32;}
            export class C implements I{static n:i32=9;get():i32{return C.n;}}
            export const k:i32=8;export let v:i32=7;
            export function f(p:P):i32{return p.x+cast<i32>(p.e);}''')
        self.execute('''import {E,P,I,C,k,v,f} from "./lib.bjs";
            function main():void{let p=P{x:2,e:E.Second};let c:I=new C();print(f(p));print(c.get());C.n++;print(c.get());print(k);v++;print(v);}''',"9\n9\n10\n8\n8\n")
    def test_module_generics_cross_namespace_and_alias_identity(self):
        self.file("types.bjs",'''export class User{private n:string;constructor(s:string){this.n=s;}name():string{return this.n;}}''')
        self.file("lib.bjs",'''class User{}
            function tag():string{return "lib";}
            export class Box<T>{static n:i32;v:T[];constructor(v:T){this.v.push(v);Box<T>.n++;}
            get():T{return this.v[0];}origin():string{return tag();}}
            export function identity<T>(v:T):T{return v;}''')
        self.file("bridge.bjs",'''import {User as BUser} from "./types.bjs";import {Box as BBox} from "./lib.bjs";
            export function make():BBox<BUser>{return new BBox<BUser>(new BUser("bridge"));}''')
        self.execute('''import {User as X,User as Y} from "./types.bjs";import {Box,identity} from "./lib.bjs";
            import {make} from "./bridge.bjs";
            function tag():string{return "root";}
            function main():void{let a:Box<X>=make();let b:Box<Y>=new Box<Y>(new Y("root"));
            print(a.get().name());print(identity<X>(b.get()).name());print(Box<X>.n);print(Box<Y>.n);print(a.origin());print(tag());}''',
            "bridge\nroot\n2\n2\nlib\nroot\n")
    def test_module_generic_interface_and_cast(self):
        self.file("i.bjs","export interface I<T>{v():T;}")
        self.file("b.bjs",'''import {I as Contract} from "./i.bjs";
            export abstract class A<T> implements Contract<T>{protected x:T;constructor(x:T){this.x=x;}abstract v():T;}
            export final class B<T> extends A<T>{final override v():T{return this.x;}}''')
        self.execute('''import {I} from "./i.bjs";import {A,B} from "./b.bjs";
            function main():void{let i:I<string>=new B<string>("ok");print(i.v());print(i instanceof A<string>);print(cast<B<string>>(i).v());}''',"ok\ntrue\nok\n")
    def test_module_generic_private_nominal_argument_does_not_leak(self):
        self.file("lib.bjs",'''class Secret{} export struct Box<T>{n:i32;}''')
        self.reject('''import {Box} from "./lib.bjs";function main():void{let x:Box<Secret>;}''',"not visible in this module")
    def test_module_generic_same_spelling_different_types(self):
        self.file("a.bjs","export struct P{x:i32;}")
        self.file("b.bjs","export struct P{x:i32;}")
        self.file("box.bjs","export struct Box<T>{v:T;}")
        self.reject('''import {P as A} from "./a.bjs";import {P as B} from "./b.bjs";
            import {Box} from "./box.bjs";function main():void{let a:Box<A>=Box<B>{v:B{x:1}};}''',"type mismatch")
    def test_module_local_shadowing_and_contextual_words(self):
        self.file("lib.bjs","export let value:i32=3;export class C{x:i32=7;}")
        self.execute('''import {value,C} from "./lib.bjs";
            function main():void{let from=1;let as=2;print(value);{let value=9;print(value);}
            print(value);let C=5;print(C);let c=new C();print(c.x);print(from+as);}''',"3\n9\n3\n5\n7\n3\n")
    def test_module_path_relative_to_importer_and_unicode(self):
        self.file("nested space/inner/数据.bjs",'export function value():string{return "🌍";}')
        self.file("nested space/lib.bjs",'''import {value} from "./inner/数据.bjs";export function f():string{return value();}''')
        self.file("main.bjs",'''import {f} from "./nested space/lib.bjs";function main():void{print(f());}''')
        p=self.compile(cwd=self.d/"nested space")
        self.assertEqual(p.returncode,0,p.stderr)
        r=subprocess.run([self.out],capture_output=True,timeout=10)
        self.assertEqual((r.returncode,r.stdout,r.stderr),(0,"🌍\n".encode(),b""))
    def test_module_comment_and_template_text(self):
        self.file("lib.bjs","export function value():i32{return 5;}")
        self.execute('''/* import {} from "./absent.bjs"; */
            import /* comment */ {value as from,} from "./lib.bjs";
            function main():void{print("export class X");print(`import value ${from()}`);}''',"export class X\nimport value 5\n")
    def test_module_private_and_missing_exports(self):
        self.file("lib.bjs","function hidden():i32{return 1;}export function shown():i32{return hidden();}")
        for name in ("hidden","absent"):
            with self.subTest(name=name):self.reject(f'import {{{name}}} from "./lib.bjs";function main():void{{}}',"not exported")
        self.reject('import {shown} from "./lib.bjs";function main():void{print(hidden());}',"unknown function")
        self.reject('import "./lib.bjs";function main():void{print(shown());}',"unknown function")
        self.file("bridge.bjs",'import {shown} from "./lib.bjs";export function call():i32{return shown();}')
        self.reject('import {shown} from "./bridge.bjs";function main():void{}',"not exported")
    def test_module_duplicate_names_and_late_import(self):
        self.file("lib.bjs","export function f():i32{return 1;}")
        for body,diag in [
            ('import {f,f} from "./lib.bjs";function main():void{}',"conflicting name"),
            ('import {f} from "./lib.bjs";function f():void{}function main():void{}',"conflicting name"),
            ('function main():void{}import {f} from "./lib.bjs";',"before declarations"),
            ('export {f};function main():void{}',"expected top-level declaration"),
            ('import * from "./lib.bjs";function main():void{}',"unexpected token"),
            ('import {f} from "./lib.bjs" function main():void{}',"invalid module import"),
            ('import {f} from "lib.bjs";function main():void{}',"relative"),
            ('import {f} from "/lib.bjs";function main():void{}',"relative"),
            ('import {f} from "./lib.txt";function main():void{}',"relative"),
            ('import {f} from "./lib.bjs";function main():void{let __bjs_m_0=1;}',"reserved"),
            ('import {f} from "./lib.bjs";function main():void{print(`${__bjs_m_0()}`);}',"reserved"),
        ]:
            with self.subTest(body=body):self.reject(body,diag)
    def test_module_cycles_and_missing_file(self):
        self.file("a.bjs",'import "./b.bjs";')
        self.file("b.bjs",'import "./a.bjs";')
        self.reject('import "./a.bjs";function main():void{}',"cyclic module import")
        self.reject('import "./main.bjs";function main():void{}',"cyclic module import")
        self.reject('import "./absent.bjs";function main():void{}',"cannot read imported module")
    @unittest.skipUnless(HOST==TARGETS[0],"POSIX hardlink/FIFO test")
    def test_module_file_identity_and_fifo(self):
        a=self.file("a.bjs",'function init():i32{print("once");return 0;}export let n=init();')
        os.link(a,self.d/"alias.bjs")
        self.execute('import {n} from "./a.bjs";import {n as alias} from "./alias.bjs";function main():void{n++;print(alias);}',"once\n1\n")
        self.out.unlink()
        os.mkfifo(self.d/"fifo.bjs")
        self.reject('import "./fifo.bjs";function main():void{}',"cannot read imported module")
    def test_module_diagnostic_locations(self):
        self.file("lib.bjs",'''export function bad():i32 {
            return "wrong";
        }''')
        p=self.reject('import {bad} from "./lib.bjs";function main():void{print(bad());}',"type mismatch")
        self.assertIn(b"lib.bjs:2:",p.stderr)
        self.file("lib.bjs",'''export function bad<T>(v:T):T {
            return "wrong";
        }''')
        p=self.reject('import {bad} from "./lib.bjs";function main():void{print(bad<i32>(1));}',"type mismatch")
        self.assertIn(b"lib.bjs:2:",p.stderr)
        self.file("lib.bjs","export function okay():i32{return 1;}")
        p=self.reject('import {okay} from "./lib.bjs";\nfunction main():void{\nprint(unknown());\n}',"unknown function")
        self.assertIn(b"main.bjs:3:",p.stderr)
    def test_module_root_main_only_and_const_import(self):
        self.file("lib.bjs","export function main():i32{return 7;}export const n:i32=1;")
        self.reject('import {main} from "./lib.bjs";',"missing function main")
        self.execute('import {main as other} from "./lib.bjs";function main():void{print(other());}',"7\n")
        self.out.unlink()
        self.reject('import {n} from "./lib.bjs";function main():void{n=2;}',"const")
    def test_module_protects_imported_source_and_existing_output(self):
        lib=self.file("lib.bjs","export function f():i32{return 1;}")
        raw=lib.read_bytes()
        p=self.compile('import {f} from "./lib.bjs";function main():void{}',out=lib)
        self.assertNotEqual(p.returncode,0)
        self.assertEqual(lib.read_bytes(),raw)
        self.out.write_bytes(b"keep")
        p=self.compile('import {missing} from "./lib.bjs";function main():void{}')
        self.assertNotEqual(p.returncode,0)
        self.assertEqual(self.out.read_bytes(),b"keep")
    def test_module_many_modules(self):
        for i in range(150):self.file(f"m{i}.bjs",f"export function f():i32{{return {i};}}")
        imports="".join(f'import {{f as fn{i}}} from "./m{i}.bjs";' for i in range(150))
        self.execute(imports+"function main():void{print(fn0());print(fn149());}","0\n149\n")
    def test_module_empty_large_invalid_utf8(self):
        self.file("empty.bjs","")
        self.file("large.bjs"," "*350000+"export function f():i32{return 8;}")
        self.execute('import "./empty.bjs";import {f} from "./large.bjs";function main():void{print(f());}',"8\n")
        self.out.unlink()
        self.file("bad.bjs",b"\xff")
        p=self.reject('import "./bad.bjs";function main():void{}',"source is not valid UTF-8")
        self.assertIn(b"bad.bjs:1:1:",p.stderr)
    def test_module_standalone_cross_pe_and_deterministic(self):
        src=ROOT/"examples/modules/main.bjs"
        for target in TARGETS:
            a=self.d/"first";b=self.d/"second"
            p=self.compile(source=src,target=target,out=a)
            self.assertEqual(p.returncode,0,p.stderr)
            p=self.compile(source=src,target=target,out=b)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(a.read_bytes(),b.read_bytes())
            self.assertTrue(a.read_bytes().startswith(b"MZ" if target==TARGETS[1] else b"\x7fELF"))
    def test_module_false_positive_raw_prefilter(self):
        self.execute('''let importText:string="import example";function main():void{print(importText);print("export");}''',"import example\nexport\n")

if __name__=="__main__":unittest.main(verbosity=2)
