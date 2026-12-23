#!/usr/bin/env python3
"""Functional, negative, build, and structural tests. PE structure != Windows execution."""
from __future__ import annotations
import os, platform, shutil, struct, subprocess, sys, tempfile, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
from fixture_build import TARGETS, default_target, core_path

HOST = default_target()
NATIVE = os.environ.get("BITJS_TEST_NATIVE") == "1"
CLI = ROOT/"bin"/("bitjs.exe" if HOST==TARGETS[1] else "bitjs") if NATIVE else ROOT/("bitjs-legacy.cmd" if HOST==TARGETS[1] else "bitjs-legacy")
BUILD = ROOT/"tools"/("build.cmd" if HOST==TARGETS[1] else "build.sh")
OTHER = TARGETS[1] if HOST == TARGETS[0] else TARGETS[0]

def host_run(path, *args, env=None):
    if HOST == TARGETS[1] and path.suffix.lower()==".cmd":
        # Controlled fixture arguments; preserve the outer CMD command quotes.
        command = 'cmd.exe /d /s /c "' + ' '.join('"'+str(a)+'"' for a in (path,*args)) + '"'
    else:
        command = [str(path), *map(str,args)]
    return subprocess.run(command, capture_output=True, timeout=30, env=env)

def cli(*args, env=None):
    level=os.environ.get("BITJS_TEST_OPT") if NATIVE else None
    if level:
        if level not in ('-O0','-O1'): raise ValueError("BITJS_TEST_OPT must be -O0 or -O1")
        args=(level,*args)
    return host_run(CLI,*args,env=env)

def build_core(target):
    p=host_run(BUILD,"--target",target)
    if p.returncode:
        raise RuntimeError(p.stderr.decode("utf-8","replace"))
    return core_path(target)

def main_body(body):
    return f"function main(): i32 {{\n{body}\nreturn 0;\n}}\n"

class BitJSTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Rebuild from source; never rely only on shipped binaries.
        if NATIVE:
            if HOST==TARGETS[0] and os.environ.get("BITJS_TEST_PREBUILT")!="1":
                p=host_run(ROOT/"tools/build-native.sh")
                if p.returncode: raise RuntimeError(p.stderr.decode("utf-8","replace"))
            if not CLI.is_file(): raise RuntimeError("native compiler binary missing")
            cls.other_available=True
            return
        build_core(HOST)
        try:
            build_core(OTHER)
            cls.other_available = True
        except (RuntimeError, OSError) as exc:
            cls.other_available = False
            cls.other_unavailable = str(exc)

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name)
        self.src = self.path/"main.bjs"

    def tearDown(self):
        self.temp.cleanup()

    def compile(self, source, *, target=HOST, options=()):
        raw = source.encode("utf-8") if isinstance(source,str) else source
        self.src.write_bytes(raw)
        out = self.path/("program.exe" if target==TARGETS[1] else "program")
        p = cli(self.src, "--target", target,"-o",out,*options)
        return p,out

    def execute(self, source, expected, code=0, stderr=b"", stdin=None):
        p,out = self.compile(source)
        self.assertEqual(p.returncode,0,p.stderr.decode("utf-8","replace"))
        self.assertTrue(out.is_file())
        run = subprocess.run([str(out)],input=stdin,capture_output=True,timeout=8)
        self.assertEqual(run.returncode,code,run.stderr)
        self.assertEqual(run.stdout,expected.encode("utf-8") if isinstance(expected,str) else expected)
        self.assertEqual(run.stderr,stderr)

    def reject(self, source, expected):
        p,out = self.compile(source)
        self.assertNotEqual(p.returncode,0)
        self.assertFalse(out.exists())
        diagnostic=p.stderr.decode("utf-8","replace")
        self.assertRegex(diagnostic,r"main\.bjs:\d+:\d+: error:")
        self.assertIn(expected,diagnostic)

    def test_native_minimal(self): self.execute(main_body('print("Hallo");'),"Hallo\n")
    def test_exit_status(self): self.execute("function main(): i32 { return 7; }","",7)
    def test_void_main(self): self.execute('function main(): void { print("ok"); }',"ok\n")
    def test_inference_and_variables(self): self.execute(main_body("let a = 40; const b: long = 2; let c: i64 = a+b; c=c+1; print(c);"),"43\n")
    def test_i32_wrap(self): self.execute(main_body("print(2147483647+1); print(~0); print(cast<i32>(4294967295));"),"-2147483648\n-1\n-1\n")
    def test_i64_wrap(self): self.execute(main_body("let a: i64=9223372036854775807; print(a+1); print(-a);"),"-9223372036854775808\n-9223372036854775807\n")
    def test_integer_precedence(self): self.execute(main_body("print(1+2*3); print((1+2)*3); print(9-4-2); print(-7/3); print(-7%3);"),"7\n9\n3\n-2\n-1\n")
    def test_bit_ops(self): self.execute(main_body("print((1<<5)|3); print(7&3); print(7^3); print(-4>>1); print(-1>>>1); print(1<<32);"),"35\n3\n4\n-2\n2147483647\n1\n")
    def test_comparisons(self): self.execute(main_body("print(2<3); print(2>=3); print(3==3); print(1!=2); print(-1<0);"),"true\nfalse\ntrue\ntrue\ntrue\n")
    def test_short_circuit(self): self.execute(main_body("print(false && (1/0==0)); print(true || (1/0==0)); print(!false); print(true && false || true);"),"false\ntrue\ntrue\ntrue\n")
    def test_float32_and_float64(self): self.execute(main_body("let x: float = 1.5f*2.0f; let y: double = cast<f64>(x)+0.125; print(x); print(y); print(y>3.0); print(1.25e1);"),"3.000000\n3.125000\ntrue\n12.500000\n")
    def test_float_negative(self): self.execute(main_body("print(-1.25); print(-0.0); print(2.0/4.0); print(cast<f32>(2));"),"-1.250000\n-0.000000\n0.500000\n2.000000\n")
    def test_float_ieee(self): self.execute(main_body("let z = 0.0/0.0; print(z); print(z==z); print(z!=z); print(z<1.0); print(z<=1.0); print(z>1.0); print(z>=1.0); print(1.0/0.0); print(-1.0/0.0);"),"nan\nfalse\ntrue\nfalse\nfalse\nfalse\nfalse\ninf\n-inf\n")
    def test_float_precision(self): self.execute(main_body("print((16777216.0f+1.0f)==16777216.0f); print((16777216.0+1.0)!=16777216.0);"),"true\ntrue\n")
    def test_string_utf8(self): self.execute(main_body('let s = "Grüße 🌍"; print(s); print(s.length); print(s.byteLength); print(s=="Grüße 🌍"); print(s!="x");'),"Grüße 🌍\n7\n12\ntrue\ntrue\n")
    def test_string_escape_and_nul(self): self.execute(main_body(r'let s="a\0b"; print(s); print(s.byteLength); print(s=="a\0b"); print(s=="a"); print("a\t\"b\\c");'),b'a\x00b\n3\ntrue\nfalse\na\t"b\\c\n')
    def test_empty_string(self): self.execute(main_body('print(""==""); print("".length); print("");'),"true\n0\n\n")
    def test_scope_and_shadowing(self): self.execute(main_body('let x=1; { let x=2; print(x); } print(x);'),"2\n1\n")
    def test_if_else_if(self): self.execute(main_body('let x=2; if(x==1){print(1);}else if(x==2){print(2);}else{print(3);}'),"2\n")
    def test_loop_break_continue(self): self.execute(main_body("let i=0; let x=0; while(i<10){i=i+1;if(i==3){continue;}if(i==6){break;}x=x+i;}print(x);"),"12\n")
    def test_for(self): self.execute(main_body("let sum=0;for(let i=0;i<5;i=i+1){if(i==2){continue;}sum=sum+i;}print(sum);"),"8\n")
    def test_for_empty_parts(self): self.execute(main_body("let x=0;for(;;){x=x+1;if(x==3){break;}}print(x);"),"3\n")
    def test_for_binding_scope(self): self.reject(main_body("for(let i=0;i<1;i=i+1){}print(i);"),"unknown local")
    def test_do_while(self): self.execute(main_body("let i=0;do{i=i+1;if(i<3){continue;}}while(i<3);print(i);do{print(1);}while(false);"),"3\n1\n")
    def test_nested_loops(self): self.execute(main_body("let i=0;let x=0;while(i<3){i=i+1;let j=0;while(j<3){j=j+1;if(j==2){break;}x=x+1;}continue;}print(x);"),"3\n")
    def test_recursion(self): self.execute("function fact(n:i32):i64 {if(n<=1){return 1;}else{return n*fact(n-1);}} "+main_body("print(fact(10));"),"3628800\n")
    def test_parameter_order_and_nested_calls(self): self.execute("function diff(a:i32,b:i32):i32{return a-b;} "+main_body("print(diff(10,diff(7,3)));print(2+diff(8,3)*2);"),"6\n12\n")
    def test_eight_parameters(self): self.execute("function f(a:i32,b:i32,c:i32,d:i32,e:i32,f:i32,g:i32,h:i32):i32{return a+2*b+3*c+4*d+5*e+6*f+7*g+8*h;} "+main_body("print(f(1,2,3,4,5,6,7,8));"),"204\n")
    def test_string_return(self): self.execute('function f(s:string):string{return s;} '+main_body('print(f("ok"));'),"ok\n")
    def test_comments(self): self.execute("// line\n/* multi\nline */"+main_body("/* x */ print(2); // z"),"2\n")
    def test_div_zero_runtime(self): self.execute(main_body("print(1/0);"),"",70,b"BitJS runtime error: invalid signed division\n")
    def test_div_overflow_runtime(self): self.execute(main_body("print(cast<i32>(2147483648)/-1);"),"",70,b"BitJS runtime error: invalid signed division\n")
    def test_div_overflow_i64_runtime(self): self.execute(main_body("let n:i64=9223372036854775807+1;print(n/-1);"),"",70,b"BitJS runtime error: invalid signed division\n")
    def test_invalid_syntax(self): self.reject(main_body("let x = ;"),"expected expression")
    def test_type_mismatch(self): self.reject(main_body("let x:bool = 1;"),"type mismatch")
    def test_implicit_narrowing(self): self.reject(main_body("let x:i32=2147483648;"),"type mismatch")
    def test_float_mixing(self): self.reject(main_body("print(1.0f+2.0);"),"invalid operand")
    def test_non_bool_condition(self): self.reject(main_body("if(1){print(1);}"),"condition must be bool")
    def test_const_assignment(self): self.reject(main_body("const x=1;x=2;"),"const")
    def test_duplicate_local(self): self.reject(main_body("let x=1;let x=2;"),"duplicate local")
    def test_undefined_local(self): self.reject(main_body("print(x);"),"unknown local")
    def test_forward_call(self): self.execute(main_body("print(f());")+"function f():i32{return 1;}","1\n")
    def test_forward_mutual_recursion_and_pure_types(self):
        self.execute((ROOT/"examples/declarations.bjs").read_text(),"7\n9\ntrue\nfalse\n1\n")
    def test_forward_nested_record_and_enum(self):
        self.execute(main_body('let p:A=make(); print(p.b.v); print(cast<i32>(p.e));')+
            'function make():A{return A{b:B{v:4},e:E.X};} struct A{b:B;e:E;} struct B{v:i32;} enum E:i32{X=9}',"4\n9\n")
    def test_forward_type_live_locals_and_method_context(self):
        self.execute('class C{private v:i32=17;get():i32{let p=Later{x:this.v};return p.x+this.v;}}'
            'function main():void{let c=new C();print(c.get());let n=3;let p=Other{x:n};print(n+p.x);}'
            'struct Later{x:i32;} struct Other{x:i32;}',"34\n6\n")
    def test_forward_value_type_cycles(self):
        self.reject('struct A{x:B;} struct B{x:A;} '+main_body(''),"cyclic struct/enum layout")
        self.reject('struct A{x:A[];} '+main_body(''),"cyclic struct/enum layout")
    def test_forward_function_signature_and_duplicate(self):
        for body,diag in [
            ('print(f(1,2));','incorrect number of function arguments'),('print(f("s"));','type mismatch')]:
            self.reject(main_body(body)+'function f(x:i32):i32{return x;}',diag)
        self.reject(main_body('')+'function f():void{} function f():void{}',"duplicate function name")
        self.reject(main_body('')+'function f(a:i32,a:i32):void{}',"duplicate local declaration")
        self.reject(main_body('')+'function f():void{print(missing);}',"unknown local")
    def test_forward_global_initialization_watermark(self):
        err=b"BitJS runtime error: global or static binding accessed before initialization\n"
        self.execute('let a:i32=f();let b:i32=12;function f():i32{return b;}' + main_body('print(a);'),"",83,err)
        self.execute('let a:i32=f();let b:string="b";function f():i32{b="x";return 1;}' + main_body(''),"",83,err)
        self.execute('let a:i32=f();class C{static b:i32=5;}function f():i32{return C.b;}' + main_body(''),"",83,err)
        self.execute('let x:i32=7;let a:i32=f();function f():i32{x++;return x;}' + main_body('print(a);print(x);'),"8\n8\n")
    def test_forward_after_generic_check_directive(self):
        self.execute('function id<T>(v:T):T{return v;}' + main_body('print(id<i32>(f()));')+
            'function f():i32{return 99;}',"99\n")
    def test_hash_scopes_and_growth(self):
        prefix=''.join(f'let local{i}:i32={i};' for i in range(1100))
        inner=''.join(f'let local{i}:i32={i+1};' for i in range(700))
        self.execute(main_body(prefix+'{'+inner+'print(local0);print(local699);}'
            'print(local0);print(local699);for(let local0=2;local0<3;local0++){print(local0);}print(local0);print(local1099);'),
            "1\n700\n0\n699\n2\n0\n1099\n")
    def test_hash_function_global_and_type_growth(self):
        declarations=''.join(f'let g{i}:i32={i};struct S{i}{{x:i32;}} function fun{i}():i32{{return g{i};}}' for i in range(280))
        self.execute(declarations+main_body('let s=S279{x:fun279()};print(s.x);print(fun0());print(g127);'),"279\n0\n127\n")

    def test_wrong_arg_count(self): self.reject("function f(x:i32):i32{return x;}"+main_body("print(f());"),"number of function arguments")
    def test_wrong_arg_type(self): self.reject("function f(x:i32):i32{return x;}"+main_body("print(f(true));"),"type mismatch")
    def test_missing_return(self): self.reject("function main(): i32 { if(true){return 0;} }","must return")
    def test_bad_main(self): self.reject("function main(a:i32):i32{return a;}","main requires no parameters")
    def test_missing_main(self): self.reject("function f():i32{return 0;}","missing function main")
    def test_break_outside_loop(self): self.reject(main_body("break;"),"outside loop")
    def test_unsupported_type(self): self.reject(main_body("let x:i256=1;"),"expected supported type")
    def test_string_concat(self): self.execute(main_body('print("a"+"b");'),"ab\n")
    def test_unclosed_string(self): self.reject(main_body('print("a);'),"unterminated string")
    def test_unclosed_comment(self): self.reject(main_body("/* x"),"unterminated block comment")
    def test_bad_escape(self): self.reject(main_body(r'print("\q");'),"unsupported string escape")
    def test_invalid_utf8(self): self.reject(b"\xff","not valid UTF-8")
    def test_nul_source(self): self.reject(b"\x00","NUL")
    def test_integer_literal_overflow(self): self.reject(main_body("print(9223372036854775808);"),"exceeds signed i64")
    def test_deep_expression(self): self.reject(main_body("print("+"("*200+"1"+")"*200+");"),"nesting limit")
    def test_large_source(self): self.execute(" "*350000+main_body("print(42);"),"42\n")
    def test_error_preserves_output(self):
        self.src.write_text(main_body("let x=;"),encoding="utf-8")
        out=self.path/"existing"
        out.write_bytes(b"keep")
        p=cli(self.src,"-o",out)
        self.assertNotEqual(p.returncode,0)
        self.assertEqual(out.read_bytes(),b"keep")
    def test_version(self):
        p=cli("--version")
        self.assertEqual(p.returncode,0)
        self.assertIn(b"0.0.31-overloads" if NATIVE else b"0.0.31-overloads-legacy",p.stdout)
    def test_assembly(self):
        p,out=self.compile(main_body("print(1.0+2.0);"),options=(("--emit-ir" if NATIVE else "-S"),))
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertIn("addsd",out.read_text())
    def test_elf_object(self):
        if NATIVE:self.skipTest("native relocatable object output deferred; legacy -c tested separately")
        if HOST!=TARGETS[0] and not self.other_available:self.skipTest(self.other_unavailable)
        p,out=self.compile(main_body("print(1);"),target=TARGETS[0],options=("-c",))
        self.assertEqual(p.returncode,0,p.stderr)
        data=out.read_bytes()
        self.assertEqual(data[:6],b"\x7fELF\x02\x01")
        self.assertEqual(struct.unpack_from("<HH",data,16),(1,62))
    def test_elf_image(self):
        if HOST!=TARGETS[0] and not self.other_available:self.skipTest(self.other_unavailable)
        p,out=self.compile(main_body("print(1);"),target=TARGETS[0])
        self.assertEqual(p.returncode,0,p.stderr)
        data=out.read_bytes()
        self.assertEqual(data[:6],b"\x7fELF\x02\x01")
        self.assertEqual(struct.unpack_from("<HH",data,16),(2,62))
    def verify_pe(self,data, *, runtime=False):
        self.assertEqual(data[:2],b"MZ")
        pe=struct.unpack_from("<I",data,0x3c)[0]
        self.assertEqual(data[pe:pe+4],b"PE\0\0")
        machine,nsections=struct.unpack_from("<HH",data,pe+4)
        self.assertEqual(machine,0x8664)
        self.assertGreaterEqual(nsections,3)
        self.assertEqual(struct.unpack_from("<I",data,pe+8)[0],0) # deterministic timestamp
        opt=pe+24
        optsize=struct.unpack_from("<H",data,pe+20)[0]
        self.assertEqual(struct.unpack_from("<H",data,opt)[0],0x20b)
        entry=struct.unpack_from("<I",data,opt+16)[0]
        self.assertEqual(struct.unpack_from("<H",data,opt+68)[0],3) # console
        self.assertTrue(struct.unpack_from("<H",data,opt+70)[0]&0x100) # NX
        sections=[]
        sa,fa=struct.unpack_from("<II",data,opt+32)
        hdr=struct.unpack_from("<I",data,opt+60)[0]
        self.assertEqual((sa,fa),(4096,512))
        next_rva=(hdr+sa-1)//sa*sa
        previous_raw_end=hdr
        for i in range(nsections):
            off=opt+optsize+i*40
            name=data[off:off+8].rstrip(b"\0")
            vsize,rva,rawsize,raw=struct.unpack_from("<IIII",data,off+8)
            flags=struct.unpack_from("<I",data,off+36)[0]
            self.assertFalse(flags&0x20000000 and flags&0x80000000, f"W+X {name!r}")
            self.assertEqual(rva,next_rva,f"nonadjacent PE section {name!r}")
            next_rva=rva+(max(vsize,rawsize)+sa-1)//sa*sa
            if rawsize:
                self.assertEqual((raw%fa,rawsize%fa),(0,0))
                self.assertGreaterEqual(raw,previous_raw_end)
                self.assertLessEqual(raw+rawsize,len(data))
                previous_raw_end=raw+rawsize
            sections.append((name,rva,vsize,raw,rawsize,flags))
        self.assertEqual(struct.unpack_from("<I",data,opt+56)[0],next_rva)
        self.assertTrue(any(rva<=entry<rva+size and flags&0x20000000
                            for name,rva,size,raw,rs,flags in sections))
        self.assertTrue(any(name==b".bss" and size and rs==0 and flags&0x80000000
                            for name,rva,size,raw,rs,flags in sections))
        def rva_offset(addr):
            for name,rva,size,raw,rs,flags in sections:
                if rva<=addr<rva+rs:
                    return raw+addr-rva
            self.fail(f"invalid data RVA {addr:x}")
        def cstring(addr):
            off=rva_offset(addr)
            return data[off:data.index(b"\0",off)]
        imp,impsize=struct.unpack_from("<II",data,opt+120)
        self.assertGreater(impsize,0)
        desc=rva_offset(imp)
        names=set()
        dlls=set()
        for i in range(32):
            ilt,stamp,chain,dll,iat=struct.unpack_from("<IIIII",data,desc+i*20)
            if not (ilt or stamp or chain or dll or iat):
                break
            dlls.add(cstring(dll).lower())
            table=rva_offset(ilt or iat)
            for k in range(128):
                ptr=struct.unpack_from("<Q",data,table+k*8)[0]
                if not ptr: break
                self.assertFalse(ptr>>63,"unexpected ordinal-only import")
                names.add(cstring(ptr+2))
            else: self.fail("unterminated import thunk array")
        else: self.fail("unterminated import descriptor array")
        self.assertEqual(dlls,{b"kernel32.dll"})
        required={b"GetStdHandle",b"ReadFile",b"WriteFile",b"ExitProcess",b"GetLastError",
                  b"GetConsoleMode",b"MultiByteToWideChar",b"WriteConsoleW"}
        if runtime:
            all_runtime=required|{b"VirtualAlloc",b"VirtualFree",b"ReadConsoleW",b"WideCharToMultiByte"}
            if NATIVE and os.environ.get("BITJS_TEST_OPT")!="-O0":
                # Only reachable imported functions are required. The exact
                # per-program import/relocation closure is independently
                # checked by test_runtime_linking.py.
                self.assertIn(b"ExitProcess",names)
                self.assertTrue(names<=all_runtime,names-all_runtime)
                return
            required=all_runtime
        self.assertTrue(required<=names,required-names)
    def test_pe_image_structure(self):
        if HOST!=TARGETS[1] and not self.other_available:self.skipTest(self.other_unavailable)
        p,out=self.compile(main_body("print(1);"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)
    def test_pe_compiler_structure(self):
        if HOST!=TARGETS[1] and not self.other_available:self.skipTest(self.other_unavailable)
        self.verify_pe((ROOT/"bin/bitjs.exe" if NATIVE else core_path(TARGETS[1])).read_bytes())
    @unittest.skipUnless(HOST==TARGETS[1],"Windows execution requires Windows host")
    def test_windows_execution(self): self.execute(main_body('print("Windows");'),"Windows\n")
    @unittest.skipUnless(HOST==TARGETS[0],"Linux execution requires Linux host")
    def test_linux_execution(self): self.execute(main_body('print("Linux");'),"Linux\n")

    def test_integer_aliases(self):
        self.execute(main_body("let b:byte=255;let s:short=-32768;let u:uint=4294967295;let l:ulong=18446744073709551615u64;let z:usize=8;let i:isize=-8;print(b);print(s);print(u);print(l);print(z);print(i);"),"255\n-32768\n4294967295\n18446744073709551615\n8\n-8\n")
    def test_integer_literal_bases(self):
        self.execute(main_body("print(0xff);print(0XAb);print(0b1010);print(0B11u8);print(0o777);print(0O17);print(0xffffffffffffffffu64);"),"255\n171\n10\n3\n511\n15\n18446744073709551615\n")
    def test_integer_suffix_width(self):
        self.execute(main_body("print(127i8+1i8);print(32767i16+1i16);print(65535u16+1u16);print(4294967295u32+1u32);print(18446744073709551615u64+1u64);"),"-128\n-32768\n0\n0\n0\n")
    def test_small_signed_modulo(self):
        self.execute(main_body("print(-7i8/3i8);print(-7i16%3i16);print(-1i8>>1i8);print(-1i8>>>1i8);print(1i8<<8i8);print(1u16<<17u16);"),"-2\n-1\n-1\n127\n1\n2\n")
    def test_unsigned_div_and_comparison(self):
        self.execute(main_body("print(0xffffffffffffffffu64/3u64);print(0xffffffffffffffffu64%3u64);print(0xffffffffffffffffu64>1u64);print(0xffffffffffffffffu64<1u64);print(1u64<=0xffffffffffffffffu64);print(0xffffffffffffffffu64>=1u64);"),"6148914691236517205\n0\ntrue\nfalse\ntrue\ntrue\n")
    def test_integer_promotion(self):
        self.execute(main_body("let a:i16=255u8;let b:i64=4294967295u32;print(a+1i16);print(b+1i64);print(255u8+1i32);print(1u8+1u16);"),"256\n4294967296\n256\n2\n")
    def test_literal_context(self):
        self.execute("function f(x:u8):u8{return x;} "+main_body("let a:i8=-128;let b:u16=(65535);let c:i32=-2147483648;print(a);print(b);print(c);print(f(42));"),"-128\n65535\n-2147483648\n42\n")
    def test_explicit_int_casts(self):
        self.execute(main_body("print(cast<u8>(-1));print(cast<i8>(255u8));print(cast<u64>(-1));print(cast<i64>(18446744073709551615u64));print(cast<i16>(65535u32));"),"255\n-1\n18446744073709551615\n-1\n-1\n")
    def test_sizes_and_alignments(self):
        self.execute(main_body("print(sizeof(i8));print(sizeof(u16));print(sizeof(i32));print(sizeof(u64));print(sizeof(char));print(sizeof(bool));print(sizeof(float));print(sizeof(double));print(alignof(string));"),"1\n2\n4\n8\n4\n1\n4\n8\n8\n")
    def test_invalid_base_digit(self): self.reject(main_body("print(0b102);"),"invalid digit")
    def test_invalid_base_empty(self): self.reject(main_body("print(0x);"),"missing digits")
    def test_typed_literal_overflow(self): self.reject(main_body("print(256u8);"),"out of range")
    def test_unsigned_literal_overflow(self): self.reject(main_body("print(18446744073709551616u64);"),"unsigned u64 limit")
    def test_invalid_integer_suffix(self): self.reject(main_body("print(1u256);"),"invalid integer suffix")
    def test_literal_narrowing_range(self): self.reject(main_body("let x:i8=128;"),"type mismatch")
    def test_nonliteral_narrowing(self): self.reject(main_body("let y=1;let x:u8=y;"),"type mismatch")
    def test_expression_narrowing(self): self.reject(main_body("let x:u8=1+2;"),"type mismatch")
    def test_negative_unsigned(self): self.reject(main_body("let x:u64=-1;"),"type mismatch")
    def test_mixed_int_no_safe_type(self): self.reject(main_body("print(1u32+1i32);"),"invalid operand")
    def test_mixed_int_no_safe_type_u64(self): self.reject(main_body("print(1u64+1i64);"),"invalid operand")
    def test_sizeof_void(self): self.reject(main_body("print(sizeof(void));"),"require a value type")
    def test_unsigned_div_zero(self): self.execute(main_body("print(1u64/0u64);"),"",70,b"BitJS runtime error: unsigned division by zero\n")
    def test_small_div_overflow(self): self.execute(main_body("let x:i8=-128;print(x/-1i8);"),"",70,b"BitJS runtime error: invalid signed division\n")
    def test_float_to_integer(self):
        self.execute(main_body("print(cast<i8>(-128.9));print(cast<u8>(255.99));print(cast<i16>(-1.9f));print(cast<u64>(9223372036854775808.0));print(cast<u32>(-0.9));"),"-128\n255\n-1\n9223372036854775808\n0\n")
    def test_unsigned_to_float_rounding(self):
        self.execute(main_body("print(cast<f64>(18446744073709551615u64)==18446744073709551616.0);print(cast<f32>(18446744073709551615u64)==18446744073709551616.0f);"),"true\ntrue\n")
    def test_float_cast_nan(self): self.execute(main_body("print(cast<i64>(0.0/0.0));"),"",73,b"BitJS runtime error: invalid numeric or char conversion\n")
    def test_float_cast_inf(self): self.execute(main_body("print(cast<i32>(1.0/0.0));"),"",73,b"BitJS runtime error: invalid numeric or char conversion\n")
    def test_float_cast_range(self): self.execute(main_body("print(cast<i8>(128.0));"),"",73,b"BitJS runtime error: invalid numeric or char conversion\n")
    def test_float_cast_unsigned_range(self): self.execute(main_body("print(cast<u64>(18446744073709551616.0));"),"",73,b"BitJS runtime error: invalid numeric or char conversion\n")
    def test_char_utf8(self):
        self.execute(main_body("let a:char='🌍';print(a);print('ä');print('€');print('x');print(cast<u32>(a));print(cast<char>(0x1f30d));print('A'<'Z');"),"🌍\nä\n€\nx\n127757\n🌍\ntrue\n")
    def test_char_escapes(self):
        self.execute(main_body(r"print('\0');print('\'');print('\\');"),b"\x00\n'\n\\\n")
    def test_char_invalid_count(self): self.reject(main_body("print('ab');"),"exactly one Unicode scalar")
    def test_char_empty(self): self.reject(main_body("print('');"),"exactly one Unicode scalar")
    def test_char_invalid_cast(self): self.execute(main_body("print(cast<char>(0xd800));"),"",73,b"BitJS runtime error: invalid numeric or char conversion\n")
    def test_char_invalid_negative_cast(self): self.execute(main_body("print(cast<char>(-1));"),"",73,b"BitJS runtime error: invalid numeric or char conversion\n")
    def test_char_numeric_type_error(self): self.reject(main_body("print('a'+1);"),"invalid operand")
    def test_string_index(self):
        self.execute(main_body('let s="ä€🌍";print(s[0]);print(s[1]);print(s[2]);print(s[2]==\'🌍\');'),"ä\n€\n🌍\ntrue\n")
    def test_string_index_out_of_bounds(self): self.execute(main_body('print("ä"[1]);'),"",72,b"BitJS runtime error: string index or range out of bounds\n")
    def test_string_index_negative(self): self.execute(main_body('print("ä"[-1]);'),"",72,b"BitJS runtime error: string index or range out of bounds\n")
    def test_string_methods(self):
        self.execute(main_body('let s="Hallo "+"🌍";print(s.charAt(6));print(s.substring(2,7));print(s.slice(0,5));print(s.size());print(s.includes("lo"));print(s.contains("🌍"));print(s.startsWith("Ha"));print(s.endsWith("🌍"));print(s.indexOf("🌍"));print("🌍a🌍".lastIndexOf("🌍"));print("ö".repeat(4));print(s.toString());'),"🌍\nllo 🌍\nHallo\n10\ntrue\ntrue\ntrue\ntrue\n6\n2\nöööö\nHallo 🌍\n")
    def test_string_empty_search(self):
        self.execute(main_body('print("ä".indexOf(""));print("ä".lastIndexOf(""));print("".includes(""));print("abc".startsWith(""));print("abc".endsWith(""));print("".startsWith("x"));print("ä".indexOf("é"));'),"0\n1\ntrue\ntrue\ntrue\nfalse\n-1\n")
    def test_string_search_overlap(self):
        self.execute(main_body('print("aaaa".lastIndexOf("aa"));print("aaaa".indexOf("aa"));print("ä🍉".endsWith("🍉"));print("ä🍉".startsWith("🍉"));'),"2\n0\ntrue\nfalse\n")
    def test_string_slice_range(self): self.execute(main_body('print("🌍ä".slice(2,2));print("".slice(0,0));'),"\n\n")
    def test_string_slice_bad_range(self): self.execute(main_body('print("ab".slice(2,1));'),"",72,b"BitJS runtime error: string index or range out of bounds\n")
    def test_string_repeat_limit(self): self.execute(main_body('print("ab".repeat(67108864));'),"",72,b"BitJS runtime error: string size exceeds 64 MiB\n")
    def test_string_repeat_overflow(self): self.execute(main_body('print("abc".repeat(9223372036854775807));'),"",72,b"BitJS runtime error: string size exceeds 64 MiB\n")
    def test_string_repeat_empty(self): self.execute(main_body('print("".repeat(9223372036854775807));print("x".repeat(0));'),"\n\n")
    def test_unicode_trim(self):
        self.execute(main_body('print("　 🌍 ".trim());print("　 🌍 ".trimStart());print("　 🌍 ".trimEnd());print("　 ".trim());print("".trim());'),"🌍\n🌍 \n　 🌍\n\n\n")
    def test_string_replace(self):
        self.execute(main_body('print("🌍x🌍x".replace("🌍","A"));print("🌍x🌍x".replaceAll("🌍","A"));print("aaa".replaceAll("aa","B"));print("ä🌍".replaceAll("","|"));print("".replaceAll("","!"));print("ä🌍".replace("","|"));print("abcdef".replaceAll("zz", "x"));print("abc".replaceAll("b",""));'),"Ax🌍x\nAxAx\nBa\n|ä|🌍|\n!\n|ä🌍\nabcdef\nac\n")
    def test_string_padding(self):
        self.execute(main_body('print("a".padStart(6,"🌍ä"));print("a".padEnd(6,"🌍ä"));print("abc".padEnd(1,"!"));print("abc".padEnd(5,""));'),"🌍ä🌍ä🌍a\na🌍ä🌍ä🌍\nabc\nabc\n")
    def test_padding_limit(self): self.execute(main_body('print("a".padEnd(67108865,"x"));'),"",72,b"BitJS runtime error: string size exceeds 64 MiB\n")
    def test_unicode_case_expansion_context(self):
        self.execute(main_body('print("Straße ﬁ İstanbul ὈΔΥΣΣΕΎΣ".toUpperCase());print("Straße ﬁ İstanbul ὈΔΥΣΣΕΎΣ".toLowerCase());print("Σ ΑΣ AΣA AΣͅ AΣͅA ΣΣ".toLowerCase());print("ﬃ ß ʻ 𐐷".toUpperCase());'),"STRASSE FI İSTANBUL ὈΔΥΣΣΕΎΣ\nstraße ﬁ i̇stanbul ὀδυσσεύς\nσ ας aσa aςͅ aσͅa σς\nFFI SS ʻ 𐐏\n")
    def test_unicode_case_oracle(self):
        import random, unicodedata
        if unicodedata.unidata_version!="15.0.0": self.skipTest("requires Unicode 15.0.0 oracle")
        rng=random.Random(44)
        pieces=["AΣ","AΣ\u0345","Σ","A","ß","İ","ſ","𐐷","\u200d","\u0301","\u0345","!","1","ﬃ","ΣΣ", "  ", "ΐ","ձ"]
        samples=["".join(rng.choices(pieces,k=rng.randrange(1,20))) for _ in range(200)]
        self.execute(main_body("\n".join(f'print("{s}".toUpperCase());print("{s}".toLowerCase());' for s in samples)),"".join(s.upper()+"\n"+s.lower()+"\n" for s in samples))
    def test_string_method_wrong_type(self): self.reject(main_body('print("a".repeat("1"));'),"type mismatch")
    def test_string_method_wrong_count(self): self.reject(main_body('print("a".slice(0));'),"unexpected token")
    def test_dynamic_string_alias_and_assignment(self):
        self.execute(main_body('let a="a"+"b";let b=a;a=a;a=a+"c";print(b);print(a);print(b==b);print(a!=b);'),"ab\nabc\ntrue\ntrue\n")
    def test_dynamic_string_function_and_discard(self):
        self.execute('function f(a:string,b:string):string {let c=a+b;return c;} '+main_body('let x=f("a","b");print(f(x,x));f(x,"!");print(x);'),"abab\nab\n")
    def test_dynamic_string_recursive_return(self):
        self.execute('function f(n:i32):string {if(n==0){return "";}let s=f(n-1);return s+"ä";} '+main_body('print(f(10));f(5);'),"ä"*10+"\n")
    def test_dynamic_string_return_nested_scope(self):
        self.execute('function f(a:string):string {for(let s=a+"x";true;s=s+"y"){let t=s+"z";if(true){let p=t+"!";return p;}}return "";} '+main_body('print(f("a"+"b"));'),"abxz!\n")
    def test_dynamic_string_loop_cleanup(self):
        self.execute(main_body('let x="!"+"!";for(let s=x+"a";s.length<8;s=s+"x"){let temp=s+"?";if(temp.length==5){continue;}if(temp.length==7){break;}print(temp);}print(x);'),"!!a?\n!!axx?\n!!\n")
    def test_dynamic_string_while_do_cleanup(self):
        self.execute(main_body('let i=0;while(i<5){let t="a"+"b";i=i+1;if(i<3){continue;}if(i==4){break;}print(t);}do{let t="c"+"d";i=i-1;if(i>2){continue;}print(t);}while(i>1);'),"ab\ncd\ncd\n")
    def test_short_circuit_no_allocation(self): self.execute(main_body('print(false && ("x".repeat(1000000000)==""));print(true || ("x".repeat(1000000000)==""));'),"false\ntrue\n")
    def test_template_and_multiline(self):
        self.execute(main_body("let n=42;print(`Hallo ${n}, ${3.125}, ${true}, ${'🌍'}`);print(`Zeile 1\nZeile 2: ${`inner ${1+2}`}`);print(`foo \\${bar} \\`x\\` ${\"ä\".toUpperCase()}`);"),"Hallo 42, 3.125000, true, 🌍\nZeile 1\nZeile 2: inner 3\nfoo ${bar} `x` Ä\n")
    def test_template_empty(self): self.execute(main_body('print(``);print(`${"a"+"b"}`);'),"\nab\n")
    def test_template_invalid(self): self.reject(main_body('print(`abc);'),"unterminated template string")
    def test_template_invalid_void(self): self.reject('function v():void{} '+main_body('print(`${v()}`);'),"cannot be converted")
    def test_to_string_primitive(self):
        self.execute(main_body("print(18446744073709551615u64.toString());print((-9223372036854775807-1).toString());print((12.5f).toString());print('🌍'.toString());print(false.toString());"),"18446744073709551615\n-9223372036854775808\n12.500000\n🌍\nfalse\n")
    def test_ownership_stress_memory_limit(self):
        if HOST!=TARGETS[0]:self.skipTest("RLIMIT_AS stress requires Linux")
        import resource
        p,out=self.compile(main_body('let root="x".repeat(262144);let total:i64=0;for(let i=0;i<1200;i=i+1){let t=root+"y";total=total+t.byteLength;if(i%2==0){continue;}let u=t+"z";}print(total);'))
        self.assertEqual(p.returncode,0,p.stderr)
        def memory_limit(): resource.setrlimit(resource.RLIMIT_AS,(128*1024*1024,128*1024*1024))
        run=subprocess.run([str(out)],capture_output=True,timeout=10,preexec_fn=memory_limit)
        self.assertEqual(run.returncode,0,run.stderr)
        self.assertEqual(run.stdout,b"314574000\n")
    def test_dynamic_frame(self):
        p,out=self.compile(main_body("let x=1;print(x);"),options=(("--emit-ir" if NATIVE else "-S"),))
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertIn(".set .Lframe0,16",out.read_text())

    # 0.0.3 operator semantics, including effects and ownership.
    def test_compound_assignments(self):
        self.execute(main_body("let x=10;x+=2;x-=4;x*=3;x/=2;x%=5;x|=8;x&=11;x^=3;x<<=2;x>>=1;x>>>=1;x**=2;print(x);"),"81\n")
    def test_compound_self_string(self):
        self.execute(main_body('let s="a"+"b";let old=s;s+=s;print(old);print(s);'),"ab\nabab\n")
    def test_compound_float(self):
        self.execute(main_body("let x=2.5;x+=1.5;x*=2.0;x/=4.0;print(x);"),"2.000000\n")
    def test_compound_requires_compatible_type(self):
        self.reject(main_body("let x:u8=1;x+=1;"),"type mismatch")
    def test_compound_no_narrow(self):
        self.reject(main_body("let x:i8=1;x+=2;"),"type mismatch")
    def test_compound_const(self): self.reject(main_body("const x=1;x+=1;"),"const")
    def test_inc_dec_values(self):
        self.execute(main_body("let x=3;print(x++);print(++x);print(x--);print(--x);print(x++ + ++x);print(x);++x;x--;"),"3\n5\n5\n3\n8\n5\n")
    def test_inc_dec_width_wrap(self):
        self.execute(main_body("let x:u8=255;print(x++);print(x);print(--x);let y:i8=-128;print(--y);"),"255\n0\n255\n127\n")
    def test_inc_const(self): self.reject(main_body("const x=1;print(x++);"),"const")
    def test_predec_const(self): self.reject(main_body("const x=1;--x;"),"const")
    def test_inc_bad_type(self): self.reject(main_body('let x="x";x++;'),"integer binding")
    def test_inc_bad_target(self): self.reject(main_body("print(++(1));"),"named integer binding")
    def test_for_update(self):
        self.execute(main_body("let x=0;for(let i=0;i<5;i++){if(i==2){continue;}x+=i;}for(let j=2;j>0;--j){x+=j;}print(x);"),"11\n")
    def test_power_precedence(self):
        self.execute(main_body("print(2**3**2);print(2*3**2);print(-2**2);print(0**0);print(3u8**6u8);print(2u64**18446744073709551615u64);"),"512\n18\n4\n1\n217\n0\n")
    def test_negative_exponent(self):
        self.execute(main_body("print(2**-1);"),"",75,b"BitJS runtime error: negative integer exponent\n")
    def test_power_float_unsupported(self):
        self.reject(main_body("print(2.0**3.0);"),"invalid operand")
    def test_conditional_lazy(self):
        self.execute(main_body("let x=0;print(true?++x:1/0);print(false?1/0:++x);print(x);print(false?1:true?2:3);print(true||false?4:5);"),"1\n2\n2\n2\n4\n")
    def test_conditional_string_ownership(self):
        self.execute(main_body('let a="a"+"b";let b=true?a:"x".repeat(1000000000);b+="!";print(a);print(b);print(false?"bad":"x"+"y");'),"ab\nab!\nxy\n")
    def test_conditional_bool_required(self): self.reject(main_body("print(1?2:3);"),"requires bool")
    def test_conditional_same_type(self): self.reject(main_body("print(true?1:2u64);"),"same non-void type")
    def test_conditional_void(self): self.reject("function v():void{}"+main_body("let a=true?v():v();"),"same non-void type")

    # Exact 128-bit values, both high/low words, cross-call and cleanup.
    def test_wide_literals_bounds(self):
        self.execute(main_body("print(340282366920938463463374607431768211455u128);print(170141183460469231731687303715884105727i128);print(-170141183460469231731687303715884105727i128-1i128);print(0xffffffffffffffffffffffffffffffffu128);print(0b1u128);print(0o177u128);"),"340282366920938463463374607431768211455\n170141183460469231731687303715884105727\n-170141183460469231731687303715884105728\n340282366920938463463374607431768211455\n1\n127\n")
    def test_wide_unsigned_literal_overflow(self):
        self.reject(main_body("print(340282366920938463463374607431768211456u128);"),"unsigned u128 limit")
    def test_wide_signed_literal_overflow(self):
        self.reject(main_body("print(170141183460469231731687303715884105728i128);"),"out of range")
    def test_wide_layout(self):
        self.execute(main_body("print(sizeof(i128));print(alignof(u128));"),"16\n16\n")
    def test_wide_mixed_widen(self):
        self.execute(main_body("let x:i128=-3;let y:u128=18446744073709551615u64;print(x);print(y);print(x+18446744073709551615u64);print(1u64+x);print(y+1u64);print(1u64+y);let z:u128=42;print(z);"),"-3\n18446744073709551615\n18446744073709551612\n-2\n18446744073709551616\n18446744073709551616\n42\n")
    def test_wide_reject_lossy_implicit(self):
        self.reject(main_body("let x:i128=1;let y:i64=x;"),"type mismatch")
    def test_wide_reject_mixed_signedness(self):
        self.reject(main_body("print(1i128+1u128);"),"invalid operand")
    def test_wide_casts(self):
        self.execute(main_body("print(cast<u128>(-1));print(cast<i128>(0xffffffffffffffffffffffffffffffffu128));print(cast<u64>(0x10000000000000001u128));print(cast<i8>(0x100000000000000ffu128));print(cast<i128>('🌍'));print(cast<char>(0x1f30du128));"),"340282366920938463463374607431768211455\n-1\n1\n-1\n127757\n🌍\n")
    def test_wide_cast_char_high(self):
        self.execute(main_body("print(cast<char>(0x10000000000000041u128));"),"",73,b"BitJS runtime error: invalid numeric or char conversion\n")
    def test_wide_float_cast_rejected(self):
        self.reject(main_body("print(cast<f64>(1i128));"),"unsupported explicit conversion")
    def test_float_wide_cast_rejected(self):
        self.reject(main_body("print(cast<i128>(1.0));"),"unsupported explicit conversion")
    def test_wide_functions_recursion(self):
        self.execute('function fib(n:i32):u128{let temp="x"+"y";if(n==0){return 1u128<<100u128;}return fib(n-1)+1u128;} function mix(a:u128,b:string,c:i128,d:u64):i128{return cast<i128>(a)+c+cast<i128>(d)+b.length;} '+main_body('print(fib(8));print(mix(18446744073709551616u128,"a"+"b",-7i128,3u64));'),"1267650600228229401496703205384\n18446744073709551614\n")
    def test_wide_binding_conditional_update(self):
        self.execute(main_body('let x=0xffffffffffffffffffffffffffffffffu128;print(x++);print(x);print(--x);x+=1u128;x=1u128<<120u128;x>>=64u128;print(x);let y=true?x:0u128;print(y);print(`wide=${y}`);'),"340282366920938463463374607431768211455\n0\n340282366920938463463374607431768211455\n72057594037927936\n72057594037927936\nwide=72057594037927936\n")
    def test_wide_signed_overflow_div(self):
        self.execute(main_body("print(cast<i128>(0x80000000000000000000000000000000u128)/-1i128);"),"",70,b"BitJS runtime error: invalid signed division\n")
    def test_wide_signed_div_zero(self):
        self.execute(main_body("print(1i128/0i128);"),"",70,b"BitJS runtime error: invalid signed division\n")
    def test_wide_unsigned_div_zero(self):
        self.execute(main_body("print(1u128/0u128);"),"",70,b"BitJS runtime error: unsigned division by zero\n")
    def test_wide_negative_power(self):
        self.execute(main_body("print(2i128**-1i128);"),"",75,b"BitJS runtime error: negative integer exponent\n")
    def test_wide_oracle(self):
        import random
        rng=random.Random(582)
        M=1<<128; mask=M-1; sign=1<<127
        def rep(n,signed):
            return f"cast<i128>(0x{n&mask:x}u128)" if signed else f"0x{n&mask:x}u128"
        def wrap(n,signed):
            n&=mask
            return n-M if signed and n>=sign else n
        def text(value):
            if isinstance(value,bool):return str(value).lower()
            return str(value)
        # 48 pairs of each signedness, including boundary values.
        body=[]; expected=[]
        for signed in (False,True):
            pairs=[(0,1),(mask,1),(mask,mask),(sign,2),(sign-1,mask),(sign,sign)]
            pairs += [(rng.getrandbits(128),rng.getrandbits(128)) for _ in range(42)]
            for raw_a,raw_b in pairs:
                a,b=wrap(raw_a,signed),wrap(raw_b,signed)
                A,B=rep(a,signed),rep(b,signed)
                q=(abs(a)//abs(b))*(-1 if (a<0)!=(b<0) else 1)
                ops=[("+",a+b),("-",a-b),("*",a*b),("&",a&b),("|",a|b),("^",a^b),
                     ("<<",a<<(b&127)),(">>",a>>(b&127)),(">>>",(a&mask)>>(b&127)),
                     ("/",q),("%",a-q*b),("==",a==b),("!=",a!=b),("<",a<b),("<=",a<=b),(">",a>b),(">=",a>=b)]
                for op,val in ops:
                    body.append(f"print({A}{op}{B});")
                    expected.append(text(val if isinstance(val,bool) else wrap(val,signed)))
                body.extend([f"print(~{A});",f"print(-{A});"])
                expected.extend([str(wrap(~a,signed)),str(wrap(-a,signed))])
                exp=rng.getrandbits(127 if signed else 128)
                body.append(f"print({A}**{rep(exp,signed)});")
                expected.append(str(wrap(pow(a,exp,M),signed)))
        # Keep each source below the native 256 KiB source cap.
        mid=len(body)//2
        for start,end in ((0,mid),(mid,len(body))):
            self.execute(main_body("\n".join(body[start:end])),"\n".join(expected[start:end])+"\n")
    def test_wide_cross_target(self):
        if HOST!=TARGETS[1] and not self.other_available:self.skipTest(self.other_unavailable)
        p,out=self.compile(main_body("let x=0xffffffffffffffffffffffffffffffffu128;print(x/3u128);"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    def test_long_utf8_redirected(self):
        # Both endpoints: complete raw UTF-8 bytes through pipes.
        self.execute(main_body('print("x".repeat(511)+"🌍"+"ä".repeat(300));'),"x"*511+"🌍"+"ä"*300+"\n")
    def test_windows_console_bridge_mock(self):
        if HOST!=TARGETS[0]:self.skipTest("Windows API mock harness executes on Linux")
        from fixture_build import assemble
        # Boundary 512 falls inside a 4-byte scalar, then inside a 3-byte scalar.
        raw=("x"*511+"🌍"+"y"*507+"€"+"ä"*260+"\n").encode()
        chunks=[]; wide=bytearray(); pos=0
        # Independently determine max whole-scalar chunks via UTF-8 decoding.
        while pos<len(raw):
            end=min(pos+512,len(raw))
            while True:
                try: converted=raw[pos:end].decode().encode("utf-16-le"); break
                except UnicodeDecodeError: end-=1
            chunks.append((pos,end-pos,len(wide),len(converted)//2))
            wide.extend(converted);pos=end
        def asm_bytes(label,data):
            return label+":\n"+"\n".join(".byte "+",".join(map(str,data[i:i+48])) for i in range(0,len(data),48))+"\n"
        fixture=(".equ WINDOWS,1\n.equ FIXTURE_CHUNKS,"+str(len(chunks))+"\n"
                 +(ROOT/"tests/mock_windows_console.s").read_text()
                 +"\n.text\n"+(ROOT/"runtime/os.s").read_text()
                 +"\n.section .rodata\n"+asm_bytes("fixture_utf8",raw)
                 +"fixture_utf8_end:\n"+asm_bytes("fixture_utf16",wide)
                 +"\n.balign 4\nfixture_chunks:\n"
                 +"\n".join(".long "+",".join(map(str,row)) for row in chunks)
                 +'\n.section .note.GNU-stack,"",@progbits\n')
        out=self.path/"console-mock"
        assemble(TARGETS[0],fixture,out)
        p=subprocess.run([str(out)],capture_output=True,timeout=5)
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertEqual(p.stdout,bytes(wide)+raw)
    def test_pe_reproducibility(self):
        if HOST!=TARGETS[1] and not self.other_available:self.skipTest(self.other_unavailable)
        p,out=self.compile(main_body('print("repro");'),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        first=out.read_bytes()
        p,out=self.compile(main_body('print("repro");'),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertEqual(first,out.read_bytes())

    def test_core_cache_marker(self):
        if NATIVE:self.skipTest("no compiler cache in standalone backend")
        path=core_path(HOST)
        marker=path.with_name(path.name+(".source" if HOST==TARGETS[1] else ".stamp"))
        self.assertTrue(marker.is_file())
        before=path.stat().st_mtime_ns
        p,out=self.compile(main_body("print(1);"))
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertEqual(path.stat().st_mtime_ns,before)
        marker.unlink()
        p,out=self.compile(main_body("print(1);"))
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertTrue(marker.is_file())

    def test_tool_failure_preserves_destination(self):
        if NATIVE:self.skipTest("no external tools in standalone backend")
        self.src.write_text(main_body("print(1);"),encoding="utf-8")
        out=self.path/"existing-program"
        out.write_bytes(b"keep")
        env=os.environ.copy()
        env["BITJS_ELF_AS" if HOST==TARGETS[0] else "BITJS_AS"]=str(self.path/"missing-assembler")
        p=cli(self.src,"-o",out,env=env)
        self.assertNotEqual(p.returncode,0)
        self.assertEqual(out.read_bytes(),b"keep")

    def test_strict_native_utf8_validation(self):
        for raw in (b"\xc0\x80",b"\xed\xa0\x80",b"\xf4\x90\x80\x80",
                    b"\xe2\x82",b"\x80",b"\xe2A\x80",b"\xf5\x80\x80\x80"):
            with self.subTest(raw=raw):
                self.reject(b"// "+raw,"not valid UTF-8")
        self.reject(b"// x\x00","NUL")

    def test_output_must_not_overwrite_source(self):
        original=main_body("print(1);").encode()
        self.src.write_bytes(original)
        p=cli(self.src,"-o",self.src)
        self.assertNotEqual(p.returncode,0)
        self.assertEqual(self.src.read_bytes(),original)

    def test_no_python_on_path(self):
        if NATIVE:
            # Empty PATH, no shell, assembler, linker, Python, runtime file or project cwd.
            self.src.write_text(main_body('print(read());'),encoding="utf-8")
            only=self.path/("bitjs.exe" if HOST==TARGETS[1] else "bitjs")
            shutil.copy2(CLI,only)
            out=self.path/("standalone.exe" if HOST==TARGETS[1] else "standalone")
            env={"PATH":str(self.path/"empty"),"LC_ALL":"C"}
            if HOST==TARGETS[1]:env.update({k:v for k,v in os.environ.items() if k.upper() in ("SYSTEMROOT","WINDIR")})
            p=subprocess.run([str(only),str(self.src),"-o",str(out)],cwd=self.path,env=env,capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([str(out)],cwd=self.path,env=env,input="Grüße 🌍\n".encode(),capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,"Grüße 🌍\n".encode())
            return
        if HOST!=TARGETS[0]:self.skipTest("restricted PATH harness is Linux-specific")
        path=self.path/"no-python"
        path.mkdir()
        for name in ("uname","dirname","cat","sha256sum","cut","mktemp","mkdir","rm",
                     "mv","chmod","od","tr","realpath","as","ld"):
            tool=shutil.which(name)
            self.assertIsNotNone(tool,name)
            (path/name).symlink_to(tool)
        env={"PATH":str(path),"LC_ALL":"C"}
        p=subprocess.run(["/bin/sh","-c","! command -v python && ! command -v python3 && ! command -v py"],
                         env=env,capture_output=True)
        self.assertEqual(p.returncode,0,p.stdout)
        p=host_run(BUILD,"--target",HOST,env=env)
        self.assertEqual(p.returncode,0,p.stderr)
        self.src.write_text(main_body('print(read());'),encoding="utf-8")
        out=self.path/"no-python-program"
        p=cli(self.src,"-o",out,env=env)
        self.assertEqual(p.returncode,0,p.stderr)
        p=subprocess.run([str(out)],input="Grüße 🌍\n".encode(),capture_output=True,env=env)
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertEqual(p.stdout,"Grüße 🌍\n".encode())

    # 0.0.4 – line/scalar input, exact numeric conversions and output.
    def test_read_unicode_lines(self):
        self.execute(main_body('let a=read();let b=read();print(a);print(a.length);print(b);print(b.byteLength);print(eof());'),
                     "Grüße 🌍\n7\n日本語\n9\ntrue\n",stdin="Grüße 🌍\r\n日本語".encode())
    def test_read_empty_line_and_eof(self):
        self.execute(main_body('print(eof());print(read().length);print(eof());print(read().length);print(eof());'),
                     "false\n0\nfalse\n0\ntrue\n",stdin=b"\n\r\n")
    def test_read_last_cr_not_removed(self):
        self.execute(main_body("print(read().byteLength);"),"2\n",stdin=b"x\r")
    def test_read_preserves_nul_and_bom(self):
        self.execute(main_body("write(read());"),b"\xef\xbb\xbfx\x00y",stdin=b"\xef\xbb\xbfx\x00y\n")
    def test_read_char_and_line_share_buffer(self):
        self.execute(main_body('print(readChar());print(readChar());print(read());print(cast<u32>(readChar()));print(cast<u32>(readChar()));print(eof());'),
                     "🌍\nä\nrest\n13\n10\ntrue\n",stdin="🌍ärest\r\n\r\n".encode())
    def test_read_boundary_utf8(self):
        line="x"*4095+"🌍"+"y"*4093+"€"
        self.execute(main_body('let x=read();print(x.length);print(x.byteLength);print(x[4095]);print(x[x.length-1]);print(eof());'),
                     f"{len(line)}\n{len(line.encode())}\n🌍\n€\ntrue\n",stdin=(line+"\n").encode())
    def test_eof_does_not_consume(self):
        self.execute(main_body('print(eof());print(eof());print(readChar());print(eof());print(eof());'),"false\nfalse\nA\ntrue\ntrue\n",stdin=b"A")
    def test_read_eof_error(self):
        self.execute(main_body("print(read());"),"",76,b"BitJS runtime error: end of input\n",stdin=b"")
    def test_read_char_eof_error(self):
        self.execute(main_body("print(readChar());"),"",76,b"BitJS runtime error: end of input\n",stdin=b"")
    def test_read_numeric_eof_error(self):
        self.execute(main_body("print(readInt());"),"",76,b"BitJS runtime error: end of input\n",stdin=b"")
    def test_read_invalid_unicode(self):
        for raw in (b"\xc0\xaf",b"\xed\xa0\x80",b"\xe0\x80\x80",b"\xf4\x90\x80\x80",b"\xf0\x9f",b"\x80",b"\xff"):
            with self.subTest(raw=raw):
                self.execute(main_body("print(read());"),"",78,b"BitJS runtime error: invalid Unicode input\n",stdin=raw)
    def test_read_invalid_unicode_boundary(self):
        self.execute(main_body("print(read());"),"",78,b"BitJS runtime error: invalid Unicode input\n",stdin=b"x"*4095+b"\xe2X")
    def test_read_char_invalid_unicode(self):
        self.execute(main_body("print(readChar());"),"",78,b"BitJS runtime error: invalid Unicode input\n",stdin=b"\xf4\x90\x80\x80")
    def test_read_line_max(self):
        self.execute(main_body("print(read().byteLength);"),"1048576\n",stdin=b"x"*1048576+b"\n")
    def test_read_line_limit(self):
        self.execute(main_body("print(read());"),"",79,b"BitJS runtime error: input line exceeds 1 MiB\n",stdin=b"x"*1048577+b"\n")
    def test_read_discard_and_ownership(self):
        self.execute(main_body('let n=0;while(!eof()){read();n++;}print(n);'),"1200\n",stdin=b"owned string\n"*1200)
    def test_read_function_return_and_alias(self):
        self.execute('function get():string{return read();} '+main_body('let a=get();let alias=a;a=get();print(alias);print(a);'),
                     "one\ntwo\n",stdin=b"one\ntwo\n")
    def test_write_primitives(self):
        self.execute(main_body('''write("a");write(42);write(false);write('🌍');write(3.125);write(1.5f);write(18446744073709551615u64);write(340282366920938463463374607431768211455u128);print("!");'''),
                     "a42false🌍3.1250001.50000018446744073709551615340282366920938463463374607431768211455!\n")
    def test_write_owned(self):
        self.execute(main_body('let s="a"+"b";write(s);write(s+"c");print(s);'),"ababcab\n")
    def test_write_void_rejected(self):
        self.reject("function v():void{}"+main_body("write(v());"),"cannot write void")
    def test_input_args_rejected(self):
        self.reject(main_body("print(read(1));"),"unexpected token")
    def test_input_types(self):
        self.reject(main_body("let x:i32=readInt();"),"type mismatch")
    def test_input_builtin_reserved(self):
        self.reject("function read():i32{return 0;}"+main_body(""),"expected function name")
    def test_read_int_bounds_and_trim(self):
        self.execute(main_body('print(readInt());print(readInt());print(readInt());print(readInt());print(eof());'),
                     "9223372036854775807\n-9223372036854775808\n0\n42\ntrue\n",
                     stdin=b" +9223372036854775807 \r\n-9223372036854775808\n-000\n\t0042")
    def test_read_int_invalid(self):
        for raw in (b"9223372036854775808",b"-9223372036854775809",b"18446744073709551616",b"+",b"1.0",b"0xff",b"1 2",b"12abc",b"\n",b"  \n",b"1\x00"):
            with self.subTest(raw=raw):
                self.execute(main_body("print(readInt());"),"",77,b"BitJS runtime error: invalid or out-of-range numeric input\n",stdin=raw)
    def test_read_int_oracle(self):
        import random
        rng=random.Random(501)
        samples=[-2**63,2**63-1,0]+[rng.randrange(-2**63,2**63) for _ in range(300)]
        self.execute(main_body("while(!eof()){print(readInt());}"),"".join(str(x)+"\n" for x in samples),
                     stdin=("".join(str(x)+"\n" for x in samples)).encode())
    def test_read_float_syntax(self):
        self.execute(main_body("while(!eof()){print(readFloat());}"),
                     "3.125000\n-0.500000\n1000.000000\n2.000000\n-0.000000\n0.000000\n",
                     stdin=b" 3.125 \r\n-.5\n+1E3\n2.\n-0\n1e-1000000")
    def test_read_float_invalid(self):
        for raw in (b"1e309",b"1.7976931348623159e308",b"nan",b"inf",b"1,5",b"1e",b".",b"-.",b"1.2.3",b"1e+",b"1e1000001",b"2 3",b"1f",b"\n",b"9"*769):
            with self.subTest(raw=raw):
                self.execute(main_body("print(readFloat());"),"",77,b"BitJS runtime error: invalid or out-of-range numeric input\n",stdin=raw)
    def test_read_float_bit_oracle(self):
        # Directly emit the returned IEEE binary64 bits via native code,
        # independent of the existing 6-decimal display formatter.
        from fixture_build import image_source,assemble
        import random,math,decimal
        samples=["0","-0","3.125","-.5","+1e3","1.7976931348623157e308","5e-324",
                 "2.2250738585072014e-308","2.2250738585072011e-308",
                 "2.4703282292062327e-324","2.4703282292062328e-324",
                 "9007199254740993","9007199254740995",
                 "0.1000000000000000055511151231257827021181583404541015625"]
        with decimal.localcontext() as ctx:
            ctx.prec=1200
            half=decimal.Decimal(2)**-1075
            tie=decimal.Decimal(2)**-1022-half
            # Exact ties, including the subnormal/normal boundary.
            samples.extend([str(half),str(-half),str(tie),str(-tie)])
        rng=random.Random(144)
        for _ in range(1500):
            d="".join(str(rng.randrange(10)) for _ in range(rng.randrange(1,769)))
            sample=("-" if rng.randrange(2) else "")+d[0]+"."+d[1:]+"e"+str(rng.randrange(-340,309))
            if math.isfinite(float(sample)):samples.append(sample)
        # 768 significant digits, extreme exponents and ties.
        samples.extend(["1."+"2"*767,"-1."+"9"*767+"e-324","1e-1000000","-1e-1000000"])
        asm=image_source(HOST, """
bjs_main:
    call bjs_eof
    test rax,rax
    jnz .Loracle_done
    call bjs_read_float
    push rax
    mov rdi,rsp
    mov esi,8
    call write_out
    add rsp,8
    jmp bjs_main
.Loracle_done:
    xor eax,eax
    ret
""")
        out=self.path/("float-oracle.exe" if HOST==TARGETS[1] else "float-oracle")
        assemble(HOST,asm,out)
        p=subprocess.run([str(out)],input=("\n".join(samples)+"\n").encode(),capture_output=True,timeout=20)
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertEqual(len(p.stdout),len(samples)*8)
        for i,sample in enumerate(samples):
            self.assertEqual(p.stdout[i*8:i*8+8],struct.pack("<d",float(sample)),sample)
    def test_input_interactive_does_not_wait_for_eof(self):
        import threading,queue
        p,out=self.compile(main_body('write("Name: ");let name=read();print(name);'))
        self.assertEqual(p.returncode,0,p.stderr)
        with subprocess.Popen([str(out)],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE) as run:
            result=queue.Queue()
            def reader():result.put(run.stdout.read(6))
            th=threading.Thread(target=reader,daemon=True);th.start()
            try:
                self.assertEqual(result.get(timeout=5),b"Name: ")
                run.stdin.write(b"Anna\n")
                run.stdin.flush()
                # stdin stays OPEN until process exits.
                self.assertEqual(run.wait(timeout=5),0)
                self.assertEqual(run.stdout.read(),b"Anna\n")
                self.assertEqual(run.stderr.read(),b"")
            finally:
                if run.poll() is None:run.kill()
                th.join(timeout=2)
    def test_input_cross_target(self):
        if HOST!=TARGETS[1] and not self.other_available:self.skipTest(self.other_unavailable)
        p,out=self.compile(main_body('write("Name: ");print(read());print(readInt());print(readFloat());print(readChar());print(eof());'),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)
    def test_windows_input_bridge_mock(self):
        if HOST!=TARGETS[0]:self.skipTest("Windows API mock harness executes on Linux")
        from fixture_build import assemble
        # The first ReadConsoleW ends in a high surrogate; later a read
        # contains ONLY one high surrogate. Check exact buffers at conversion.
        pieces=["x"*511,"🌍","y"*20+"\r\n","😀尾\n"]
        wide="".join(pieces).encode("utf-16-le")
        lengths=[512,1,22,1,3]
        self.assertEqual(sum(lengths)*2,len(wide))
        # Ctrl+Z as first console code unit in subsequent read.
        data=wide+b"\x1a\x00"
        reads=[];pos=0
        for units in lengths+[1]:
            reads.append((pos,units));pos+=units*2
        conv=[];utf8=bytearray();off=0
        for s in pieces:
            w=s.encode("utf-16-le"); b=s.encode()
            conv.append((off,len(w)//2,len(utf8),len(b)))
            off+=len(w);utf8.extend(b)
        raw="Datei 🌍 ä\r\n".encode()+b"\x00"
        def asm_bytes(label,data):
            return label+":\n"+"\n".join(".byte "+",".join(map(str,data[i:i+48])) for i in range(0,len(data),48))+"\n"
        fixture=(".equ WINDOWS,1\n.equ FLOAT_BIG_WORDS,64\n"
                 +f".equ FIXTURE_READS,{len(reads)}\n.equ FIXTURE_CONVERTS,{len(conv)}\n"
                 +(ROOT/"tests/mock_windows_input.s").read_text()
                 +"\n.text\n"+(ROOT/"runtime/input.s").read_text()
                 +"\n"+(ROOT/"runtime/data.s").read_text()
                 +"\n.section .rodata\n"+asm_bytes("fixture_console_data",data)
                 +asm_bytes("fixture_utf8",utf8)+asm_bytes("fixture_file",raw)+"fixture_file_end:\n"
                 +"\n.balign 4\nfixture_read_table:\n"
                 +"\n".join(".long "+",".join(map(str,row)) for row in reads)
                 +"\nfixture_convert_table:\n"
                 +"\n".join(".long "+",".join(map(str,row)) for row in conv)
                 +'\n.section .note.GNU-stack,"",@progbits\n')
        out=self.path/"input-mock"
        assemble(TARGETS[0],fixture,out)
        p=subprocess.run([str(out)],capture_output=True,timeout=8)
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertEqual(p.stdout,bytes(utf8)+raw)

    # 0.0.8 first-class fixed-size value arrays, packed primitive payloads.
    def test_array_example(self):
        self.execute((ROOT/"examples/arrays.bjs").read_text(encoding="utf-8"),
                     (ROOT/"examples/EXPECTED-ARRAYS.txt").read_bytes())
    def test_array_all_primitive_types(self):
        rows=[
            ("i8","-127i8","-1","-127\n-1\n",1),
            ("i16","-32767i16","-128","-32767\n-128\n",2),
            ("i32","-2147483647","-2","-2147483647\n-2\n",4),
            ("i64","-9223372036854775807i64","-3","-9223372036854775807\n-3\n",8),
            ("i128","cast<i128>(0x80000000000000000000000000000000u128)","-9","-170141183460469231731687303715884105728\n-9\n",16),
            ("u8","255u8","254","255\n254\n",1),
            ("u16","65535u16","65534","65535\n65534\n",2),
            ("u32","4294967295u32","4294967294u32","4294967295\n4294967294\n",4),
            ("u64","18446744073709551615u64","18446744073709551614u64","18446744073709551615\n18446744073709551614\n",8),
            ("u128","340282366920938463463374607431768211455u128","2u128 ** 127u128","340282366920938463463374607431768211455\n170141183460469231731687303715884105728\n",16),
            ("f32","-1.25f","3.125f","-1.250000\n3.125000\n",4),
            ("f64","-0.0","3.125","-0.000000\n3.125000\n",8),
            ("bool","true","false","true\nfalse\n",1),
            ("char","'🌍'","'ä'","🌍\nä\n",4),
            ("string",'"a"+"b"','"🦊"+"x"',"ab\n🦊x\n",8),
        ]
        for typ,value,replacement,expected,width in rows:
            with self.subTest(typ=typ):
                self.execute(main_body(f"let a:{typ}[2]=[{value},{value}];let b=a;b[1]={replacement};print(a[1]);print(b[1]);print(sizeof({typ}[2]));print(alignof({typ}[2]));"),
                             expected+f"{width*2}\n{width}\n")
    def test_array_alias_and_self_assignment(self):
        self.execute(main_body('let a=["a"+"b","x"+"y"];let b=a;let c=b;a=a;a[0]=a[0];b[0]=b[1];b[1]="z"+"z";print(a[0]);print(c[1]);print(b[0]);print(b[1]);a=b;print(a[0]);'),
                     "ab\nxy\nxy\nzz\nxy\n")
    def test_array_return_parameter_and_discard(self):
        self.execute('function edit(a:string[2]):string[2]{a[0]=a[0]+"!";return a;} function rec(a:string[2],n:i32):string[2]{if(n==0){return a;}return rec(edit(a),n-1);} '+main_body('let a=["a"+"b","c"+"d"];let b=rec(a,4);edit(b);print(b[0]);print(a[0]);print(rec(a,1)[1]);print((true?b:a)[0]);'),
                     "ab!!!!\nab\ncd\nab!!!!\n")
    def test_array_scope_cleanup_and_bounded_stress(self):
        code='function arr(n:i32):string[2]{return ["a".repeat(4096)+n.toString(),"b".repeat(4096)];} '+main_body('for(let i=0;i<1500;i++){let a=arr(i);let b=a;b[0]=a[1]+"!";if(i<1498){continue;}print(a[1].length);break;}let last=arr(1);last[1]=last[0];print(last[1].length);')
        p,out=self.compile(code)
        self.assertEqual(p.returncode,0,p.stderr)
        if HOST==TARGETS[0]:
            import resource
            def limit(): resource.setrlimit(resource.RLIMIT_AS,(64*1024*1024,64*1024*1024))
            r=subprocess.run([out],capture_output=True,timeout=10,preexec_fn=limit)
        else:
            r=subprocess.run([out],capture_output=True,timeout=10)
        self.assertEqual((r.returncode,r.stdout,r.stderr),(0,b"4096\n4097\n",b""))
    def test_array_index_and_literal_evaluation_once(self):
        self.execute(main_body('let i=0;let a=[i++,i++,i++];let j=0;a[j++]=i++;print(i);print(j);print(a[0]);print(a[1]);print(a[2]);print([10,20][1]);print([10,20].length);print([readInt(),readInt()][0]);'),
                     "4\n1\n3\n1\n2\n20\n2\n17\n",stdin=b"17\n23\n")
    def test_array_for_update_and_narrowing(self):
        self.execute(main_body('let a=[0u8,0u8];let i=0;for(;i<2;a[i++]=42){}print(a[0]);print(a[1]);print(a[1u8]);let b:byte[2]=a;print(b.length);'),
                     "42\n42\n42\n2\n")
    def test_array_max_length(self):
        items=",".join(str(i) for i in range(6000))
        self.execute(main_body(f"let a=[{items}];let b=a;b[5999]=42;print(a[5999]);print(b[5999]);print(a.length);"),"5999\n42\n6000\n")
    def test_array_bounds(self):
        for body in ('let a=[1,2];print(a[-1]);','let a=[1,2];print(a[2]);','let a=[1,2];print(a[9223372036854775807]);','let a=[1,2];a[-1]=0;','let a=[1,2];a[2]=0;','let a=["x"];let b=a;b[1]="y";'):
            with self.subTest(body=body):
                self.execute(main_body(body),"",80,b"BitJS runtime error: array index out of bounds\n")
    def test_array_invalid_literal(self):
        for body,err in (("let a=[];","empty array"),("let a=[1,2i64];","identical concrete"),("let a=[[1],[2,3]];","identical concrete"),("let a=[1,true];","identical concrete"),("let a:i32[0]=[1];","positive unsuffixed length"),("let a:i32[4097]=[1];","type mismatch"),("let a:i32[2u8]=[1,2];","unsuffixed length"),("let a:void[2]=[1,2];","non-void value type"),("let a:i32[1][1]=[1];","type mismatch")):
            with self.subTest(body=body[:65]):
                self.reject(main_body(body),err)
    def test_array_type_and_operations_rejected(self):
        for body,err in (("let a:i8[2]=[1,256];","type mismatch"),("let a:i32[3]=[1,2];","type mismatch"),("let a=[1];a=[2,3];","type mismatch"),("let a=[1];a[0]=true;","type mismatch"),("let a=[1];print(a[true]);","type mismatch"),("const a=[1];a[0]=2;","const"),("let a=[1];a[0]+=true;","invalid operand"),("let a=[true];a[0]++;","integer field"),("let a=[1];print(a);","cannot print entire array"),("let a=[1];print(a==a);","invalid operand"),("let a=[1];print(a.byteLength);","unsupported member"),("let a=[1];print(cast<i64>(a));","unsupported explicit conversion"),("let a=[1];let b=true?a:[1i64];","same non-void type"),('let s="x";s[0]=\'y\';',"mutable array")):
            with self.subTest(body=body):
                self.reject(main_body(body),err)
        self.reject("function f(x:i32[1]):void{}"+main_body("f([1,2]);"),"type mismatch")
    def test_array_cross_target(self):
        p,out=self.compile((ROOT/"examples/arrays.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    # 0.0.9 dynamic arrays: COW resizing, contextual empty literal, split.
    def test_dynamic_array_example(self):
        self.execute((ROOT/"examples/dynamic-arrays.bjs").read_text(encoding="utf-8"),
                     (ROOT/"examples/EXPECTED-DYNAMIC-ARRAYS.txt").read_bytes())
    def test_dynamic_array_context_and_conversions(self):
        self.execute('function empty():i32[]{return [];} function count(a:i32[]):i64{return a.length;} '+main_body('let a:i32[]=empty();print(a.length);a=[1,2];print(count(a));print(count([]));print(count([1,2,3]));a=[];print(a.length);let b=cast<i32[]>([1]);b.push(2);print(b.length);let c=cast<i32[]>([]);print(c.length);let d:i32[]=true?[]:[];print(d.length);print(sizeof(i32[]));print(alignof(char[]));'),
                     "0\n2\n0\n3\n0\n2\n0\n0\n8\n8\n")
    def test_dynamic_array_all_primitive_types(self):
        rows=[
            ("i8","-127i8","-1","-127\n-1\n"),
            ("i16","-32767i16","-128","-32767\n-128\n"),
            ("i32","-2147483647","-2","-2147483647\n-2\n"),
            ("i64","-9223372036854775807i64","-3","-9223372036854775807\n-3\n"),
            ("i128","cast<i128>(0x80000000000000000000000000000000u128)","-9","-170141183460469231731687303715884105728\n-9\n"),
            ("u8","255u8","254","255\n254\n"),
            ("u16","65535u16","65534","65535\n65534\n"),
            ("u32","4294967295u32","4294967294u32","4294967295\n4294967294\n"),
            ("u64","18446744073709551615u64","18446744073709551614u64","18446744073709551615\n18446744073709551614\n"),
            ("u128","340282366920938463463374607431768211455u128","2u128 ** 127u128","340282366920938463463374607431768211455\n170141183460469231731687303715884105728\n"),
            ("f32","-1.25f","3.125f","-1.250000\n3.125000\n"),
            ("f64","-0.0","3.125","-0.000000\n3.125000\n"),
            ("bool","true","false","true\nfalse\n"),
            ("char","'🌍'","'ä'","🌍\nä\n"),
            ("string",'"a"+"b"','"🦊"+"x"',"ab\n🦊x\n"),
        ]
        for typ,value,replacement,expected in rows:
            with self.subTest(typ=typ):
                self.execute(main_body(f"let a:{typ}[]=[];a.push({value});let b=a;print(a.pop());b.push({replacement});print(b.pop());print(b.length);print(a.length);"),
                             expected+"1\n0\n")
    def test_dynamic_array_fixed_copy_and_shared_empty(self):
        self.execute(main_body('let fixed=["a"+"b"];let a:string[]=fixed;let b=a;a.push("x"+"y");b[0]="c"+"d";print(fixed[0]);print(a[0]);print(b[0]);print(a.length);print(b.length);const empty:string[]=[];let c=empty;let d=c;c.push("foo"+"bar");print(empty.length);print(d.length);print(c.pop());print(c.length);'),
                     "ab\nab\ncd\n2\n1\n0\n0\nfoobar\n0\n")
    def test_dynamic_array_push_pop_expression_order(self):
        self.execute(main_body('let a:i32[]=[10,20];let i=0;print(a.push(a.pop()));print(a[1]);print(a.push(i++));print(i);print(a.pop());a[0]=a.pop();print(a[0]);print(a.length);let s:string[]=["x"+"y"];s.pop();print(s.length);'),
                     "2\n20\n3\n1\n0\n20\n1\n0\n")
    def test_dynamic_array_parameter_return_and_discard(self):
        self.execute('function grow(a:string[],n:i32):string[]{if(n==0){return a;}a.push(n.toString());return grow(a,n-1);} function shrink(a:string[]):string[]{a.pop();return a;} '+main_body('let a:string[]=[];let b=grow(a,5);shrink(b);let c=shrink(b);print(b.length);print(c.length);print(c.pop());print(b.pop());print(a.length);'),
                     "5\n4\n2\n1\n0\n")
    def test_dynamic_array_capacity_stress(self):
        self.execute(main_body('let a:i32[]=[];for(let i=0;i<4096;i++){a.push(i);}let b=a;print(a.length);print(a.pop());print(b[4095]);a.push(77);print(a[4095]);let sum:i64=0;while(b.length>0){sum+=b.pop();}print(sum);print(b.length);b.push(42);print(b.pop());print(b.length);'),
                     "4096\n4095\n4095\n77\n8386560\n0\n42\n0\n")
    def test_dynamic_array_string_cleanup_stress(self):
        code=main_body('for(let i=0;i<2500;i++){let a:string[]=[];a.push("🌍".repeat(1024));a.push("x".repeat(100));let b=a;a.pop();b.push(a[0]);b[0]=b.pop();if(i<2499){continue;}print(a[0].length);print(b.length);break;}')
        p,out=self.compile(code)
        self.assertEqual(p.returncode,0,p.stderr)
        if HOST==TARGETS[0]:
            import resource
            def limit():resource.setrlimit(resource.RLIMIT_AS,(64*1024*1024,64*1024*1024))
            r=subprocess.run([out],capture_output=True,timeout=10,preexec_fn=limit)
        else:
            r=subprocess.run([out],capture_output=True,timeout=10)
        self.assertEqual((r.returncode,r.stdout,r.stderr),(0,b"1024\n2\n",b""))
    def test_dynamic_array_mutation_in_for_update(self):
        self.execute(main_body('let a:i32[]=[];let i=0;for(;i<5;a.push(i++)){}print(a.length);for(;a.length>0;a.pop()){}print(a.length);let s:string[]=["a"+"b"];for(;s.length>0;s.pop()){}print(s.length);'),
                     "5\n0\n0\n")
    def test_dynamic_array_errors(self):
        for body,msg in (
            ('let a:i32[]=[];print(a.pop());',b"pop from empty array"),
            ('let a:string[]=[];a.pop();',b"pop from empty array"),
            ('let a:i32[]=[];print(a[0]);',b"array index out of bounds"),
            ('let a:i32[]=[1];a.pop();a[0]=2;',b"array index out of bounds")):
            with self.subTest(body=body):
                self.execute(main_body(body),"",80,b"BitJS runtime error: "+msg+b"\n")
    def test_dynamic_array_rejected_forms(self):
        for body,err in (
            ('let a:i32[]=[1i64];',"type mismatch"),
            ('let a:i32[]=[1];let b:i32[1]=a;',"type mismatch"),
            ('let a:i32[1]=[];',"empty array"),
            ('let a:i32[]=[];a.push(true);',"type mismatch"),
            ('let a:i32[]=[];a.push();',"expected expression"),
            ('let a:i32[]=[];a.pop(1);',"unexpected token"),
            ('let a=[1];a.push(2);',"dynamic T[]"),
            ('let a=[1];print(a.pop());',"dynamic T[]"),
            ('const a:i32[]=[];a.push(1);',"const"),
            ('const a:i32[]=[1];print(a.pop());',"const"),
            ('let a:i32[]=[1];print((a).pop());',"unsupported member"),
            ('let a:i32[][]=[[1i64]];',"type mismatch"),
            ('let a=[[]];',"identical concrete"),
            ('let a:i32[]=[];let b:string[]=a;',"type mismatch"),
            ('let a=cast<i32[]>([1i64]);',"type mismatch"),
            ('let a=cast<i32[1]>(cast<i32[]>([1]));',"type mismatch"),
            ('let a:i32[]=[];print(a);',"cannot print entire array"),
            ('let a=i32;', "expected expression")):
            with self.subTest(body=body):
                self.reject(main_body(body),err)
    def test_split_unicode_and_empty_fields(self):
        self.execute(main_body(r'let a="🌍;;ä;".split(";"); print(a.length);print(a[0]);print(a[1]);print(a[2]);print(a[3]);let b="a🌍é".split("");print(b.length);print(b[1]);print(b[3]);print("".split("").length); print("".split(",").length);print("".split(",")[0]);print("ab".split("abc")[0]);print("aaaaa".split("aa").length);print("aaaaa".split("aa")[2]);print("x\0y\0".split("\0").length);print("x\0y".split("\0")[1]);'),
                     "4\n🌍\n\nä\n\n4\n🌍\ń\n0\n1\n\nab\n3\na\n3\ny\n")
    def test_split_dynamic_mutation_and_temporaries(self):
        self.execute(main_body('let a=("a;"+"b;").split(";");let b=a;print(b.pop());b.push("c"+"d");b[0]=b.pop();print(a[0]);print(b[0]);print(b.length);print(("one"+";two").split(";")[1]);print("a".split(",").length);'),
                     "\na\ncd\n2\ntwo\n1\n")
    def test_split_max_results(self):
        self.execute(main_body('let a=",".repeat(4095).split(",");print(a.length);print(a[4095]);let b="🌍".repeat(4096).split("");print(b.length);print(b[4095]);'),
                     "4096\n\n4096\n🌍\n")
        for code in ('print(",".repeat(4096).split(",").length);','print("x".repeat(4097).split("").length);'):
            self.execute(main_body(code),"4097\n")
    def test_split_randomized_oracle(self):
        import random
        rng=random.Random(9009)
        chars=["a","b","ä","🌍",";","\x00","́","中"]
        def lit(s):
            return '"'+s.replace("\\","\\\\").replace('"','\\"').replace("\x00","\\0")+'"'
        for batch in range(5):
            body=[];expected=[]
            for j in range(40):
                src="".join(rng.choices(chars,k=rng.randrange(0,40)))
                sep="".join(rng.choices(chars,k=rng.randrange(0,4)))
                fields=src.split(sep) if sep else list(src)
                body.append("{let a="+lit(src)+".split("+lit(sep)+");print(a.length);for(let i=0;i<a.length;i++){print(a[i].byteLength);print(a[i]);}}")
                expected.append(str(len(fields))+"\n"+"".join(str(len(x.encode()))+"\n"+x+"\n" for x in fields))
            self.execute(main_body("\n".join(body)),"".join(expected))
    def test_dynamic_array_randomized_value_oracle(self):
        import random
        rng=random.Random(90091)
        names=["a","b","c"]
        for typ in ("i32","string"):
            vals={name:[] for name in names}
            body=[f"let {name}:{typ}[]=[];" for name in names]
            output=[]
            for _ in range(600):
                a,b=rng.choices(names,k=2)
                op=rng.randrange(6)
                value=rng.randrange(-10000,10000) if typ=="i32" else "🌍"+str(rng.randrange(10000))
                literal=str(value) if typ=="i32" else '"🌍"+"'+value[1:]+'"'
                if op==0:
                    vals[a]=vals[b].copy()
                    body.append(f"{a}={b};")
                elif op==1 or not vals[a]:
                    vals[a].append(value)
                    body.append(f"print({a}.push({literal}));")
                    output.append(str(len(vals[a]))+"\n")
                elif op==2:
                    output.append(str(vals[a].pop())+"\n")
                    body.append(f"print({a}.pop());")
                elif op==3:
                    i=rng.randrange(len(vals[a]))
                    vals[a][i]=value
                    body.append(f"{a}[{i}]={literal};")
                elif op==4:
                    i=rng.randrange(len(vals[a]))
                    output.append(str(vals[a][i])+"\n")
                    body.append(f"print({a}[{i}]);")
                else:
                    output.append(str(len(vals[a]))+"\n")
                    body.append(f"print({a}.length);")
            self.execute(main_body("\n".join(body)),"".join(output))
    def test_dynamic_array_cross_target(self):
        p,out=self.compile((ROOT/"examples/dynamic-arrays.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    def test_records_example(self):
        self.execute((ROOT/"examples/records.bjs").read_text(encoding="utf-8"),(ROOT/"examples/EXPECTED-RECORDS.txt").read_bytes())

    def test_struct_all_primitive_fields(self):
        fields=[
            ("i8","-128","-7","-128\n-7\n",1),
            ("i16","-32768","-2","-32768\n-2\n",2),
            ("i32","-2147483648","-2","-2147483648\n-2\n",4),
            ("i64","-9223372036854775807","-2","-9223372036854775807\n-2\n",8),
            ("u8","255","42","255\n42\n",1),
            ("u16","65535","42","65535\n42\n",2),
            ("u32","4294967295","42","4294967295\n42\n",4),
            ("u64","18446744073709551615u64","42","18446744073709551615\n42\n",8),
            ("i128","-170141183460469231731687303715884105727i128","-2","-170141183460469231731687303715884105727\n-2\n",16),
            ("u128","340282366920938463463374607431768211455u128","2u128 ** 127u128","340282366920938463463374607431768211455\n170141183460469231731687303715884105728\n",16),
            ("bool","true","false","true\nfalse\n",1),
            ("char","'🌍'","'ä'","🌍\nä\n",4),
            ("f32","1.5f","-2.25f","1.500000\n-2.250000\n",4),
            ("f64","3.125","-4.5","3.125000\n-4.500000\n",8),
            ("string",'"Grüße"+"🌍"','"neu"',"Grüße🌍\nneu\n",8),
        ]
        decl="struct All { "+"".join(f"f{i}:{t};" for i,(t,a,b,o,w) in enumerate(fields))+" } "
        body="let a=All { "+",".join(f"f{i}:{a}" for i,(t,a,b,o,w) in enumerate(fields))+" }; let b=a; "
        output=""
        size=0
        for i,(t,a,b,o,w) in enumerate(fields):
            body+=f"b.f{i}={b};print(a.f{i});print(b.f{i});"
            output+=o
            size=(size+w-1)//w*w+w
        size=(size+15)//16*16
        body+="print(sizeof(All));print(alignof(All));"
        self.execute(decl+main_body(body),output+f"{size}\n16\n")

    def test_struct_temporary_and_strings(self):
        src='''struct Pair { a:string; b:string; }
        function make(s:string):Pair{return Pair {a:s,b:s};}
        function echo(p:Pair):Pair{return p;}
        function discard():Pair{return make("drop"+"me");}
        '''+main_body('''let s="🌍"+"ä"; let p=make(s); let q=p;
        q.a=q.b; q.b=q.a+"!"; p=p; q=echo(q); discard();
        print(p.a);print(p.b);print(q.a);print(q.b);
        print(make("abc").a.length);print((true?q:p).b);
        print(Pair{a:"a",b:"b"}.b);''')
        self.execute(src,"🌍ä\n🌍ä\n🌍ä\n🌍ä!\n3\n🌍ä!\nb\n")

    def test_struct_return_recursion_and_scope(self):
        src='''struct Item { count:i64; text:string; }
        function recur(p:Item,n:i32):Item {
            if(n==0){return p;} p.count=p.count+1;
            return recur(p,n-1);
        }'''+main_body('''let a=Item{count:0,text:"heap"+"!"};
        let b=recur(a,25); print(b.count); print(a.count);
        for(let i=0;i<200;i++){let p=b;p.text=p.text+"x";
           if(i==100){break;} if(i%2==0){continue;} let q=p;}
        print(b.text);''')
        self.execute(src,"25\n0\nheap!\n")

    def test_struct_cow_oracle(self):
        import random
        rng=random.Random(9681)
        vals=[[i,f"x{i}"] for i in range(3)]
        body=[f'let p{i}=P{{n:{i},s:"x{i}"+"!"}};' for i in range(3)]
        vals=[[i,f"x{i}!"] for i in range(3)]
        expected=[]
        for i in range(350):
            a,b=rng.randrange(3),rng.randrange(3)
            op=rng.randrange(5)
            if op==0:
                vals[a]=vals[b][:]
                body.append(f"p{a}=p{b};")
            elif op==1:
                num=rng.randrange(-1000,1000);vals[a][0]=num
                body.append(f"p{a}.n={num};")
            elif op==2:
                vals[a][1]=vals[b][1]+"🌍"
                body.append(f'p{a}.s=p{b}.s+"🌍";')
            else:
                body.append(f"print(p{a}.n);print(p{a}.s);")
                expected.extend([str(vals[a][0]),vals[a][1]])
        self.execute("struct P{n:i32;s:string;}"+main_body("\n".join(body)),"\n".join(expected)+"\n")

    def test_struct_natural_alignment(self):
        src='''enum E:i16{A=-1} struct P{a:u8;b:E;c:u128;d:bool;} struct S{a:u8;b:u8;}'''
        self.execute(src+main_body("print(sizeof(P));print(alignof(P));print(sizeof(S));print(alignof(S));print(sizeof(E));print(alignof(E));"),"48\n16\n2\n1\n2\n2\n")

    def test_enum_boundaries_and_same_type_equality(self):
        cases=[("i8","-128","127"),("u8","0","255"),("i16","-32768","32767"),("u16","0","65535"),("i32","-2147483648","2147483647"),("u32","0","4294967295"),("i64","-9223372036854775808u64","9223372036854775807"),("u64","0","18446744073709551615u64")]
        declarations=[];body=[];output=[]
        for i,(t,a,b) in enumerate(cases):
            e=f"E{i}"
            declarations.append(f"enum {e}:{t}{{A={a},B={b},}}")
            body.append(f"let v{i}={e}.A;print(cast<{t}>(v{i}));v{i}={e}.B;print(cast<{t}>(v{i}));print(v{i}=={e}.B);print(v{i}!={e}.A);")
            output.extend([a.removesuffix("u64"),b.removesuffix("u64"),"true","true"])
        self.execute(" ".join(declarations)+main_body(" ".join(body)),"\n".join(output)+"\n")

    def test_enum_in_struct_and_function(self):
        self.execute('''enum Code:i8{Bad=-1,Good=127} struct S{code:Code;}
        function id(c:Code):Code{return c;}
        '''+main_body("let s=S{code:Code.Bad};print(cast<i8>(s.code));s.code=id(Code.Good);print(cast<i8>(s.code));print(s.code==Code.Good);"),"-1\n127\ntrue\n")

    def test_struct_invalid_declarations(self):
        for prefix,diag in [
            ("struct X{}","expected member name"),
            ("struct X{a:void;}","struct field requires"),
            ("struct X{a:void[];}","non-void value type"),
            ("struct X{a:X;}","expected supported type"),
            ("struct A{x:i32;} struct X{a:Missing;}","expected supported type"),
            ("struct X{a:i32;a:string;}","duplicate member"),
            ("struct X{a:i32;} enum X:u8{A=0}","duplicate type"),
        ]:
            with self.subTest(prefix=prefix):self.reject(prefix+main_body(""),diag)

    def test_struct_bad_initialization_and_mutation(self):
        prefix="struct P{x:i32;s:string;} struct Q{x:i32;s:string;}"
        for body,diag in [
            ('let a=P{x:1};',"unexpected token"),
            ('let a=P{s:"x",x:1};',"declaration order"),
            ('let a=P{x:1,x:2};',"declaration order"),
            ('let a=P{x:1,s:2};',"type mismatch"),
            ('const a=P{x:1,s:"a"};a.x=2;',"const binding"),
            ('let a=P{x:1,s:"a"};print(a.y);',"unknown struct field"),
            ('let a=P{x:1,s:"a"};a.x+=true;',"invalid operand"),
            ('let a:P=Q{x:1,s:"a"};',"type mismatch"),
            ('let a=P{x:1,s:"a"};print(a==a);',"invalid operand"),
            ('let a:P[]=[Q{x:1,s:"a"}];',"type mismatch"),
            ('let a=[P{x:1,s:"a"},Q{x:1,s:"a"}];',"array literal elements"),
        ]:
            with self.subTest(body=body):self.reject(prefix+main_body(body),diag)

    def test_enum_invalid_declarations(self):
        for prefix,diag in [
            ("enum E:f64{A=1}","underlying type"),
            ("enum E:i128{A=1}","underlying type"),
            ("enum E:u8{}","expected member name"),
            ("enum E:u8{A=256}","outside underlying"),
            ("enum E:u8{A=-1}","outside underlying"),
            ("enum E:i8{A=128}","outside underlying"),
            ("enum E:i8{A=-129}","outside underlying"),
            ("enum E:u8{A=1,B=1}","duplicate enum variant value"),
            ("enum E:u8{A=1,A=2}","duplicate member"),
            ("enum E:u8{A}","unexpected token"),
        ]:
            with self.subTest(prefix=prefix):self.reject(prefix+main_body(""),diag)

    def test_enum_nominal_safety(self):
        prefix="enum E:u8{A=1} enum F:u8{A=1}"
        for body,diag in [
            ("let a:E=1;","type mismatch"),
            ("let a:E=F.A;","type mismatch"),
            ("print(E.A==F.A);","invalid operand"),
            ("print(E.A+E.A);","invalid operand"),
            ("print(E.A<E.A);","invalid operand"),
            ("let a=cast<E>(1);","unsupported explicit conversion"),
            ("let a=cast<F>(E.A);","unsupported explicit conversion"),
            ("let a=cast<u64>(E.A);","unsupported explicit conversion"),
            ("print(E.Missing==E.A);","unknown struct field or enum variant"),
            ("let a:E[]=[F.A];","type mismatch"),
        ]:
            with self.subTest(body=body):self.reject(prefix+main_body(body),diag)

    def test_dynamic_compiler_functions_parameters_locals(self):
        params=",".join(f"arg{i}:i32" for i in range(300))
        args=",".join(str(i) for i in range(300))
        functions=" ".join(f"function fun{i}():i32{{return {i};}}" for i in range(530))
        bindings="".join(f"let local{i}={i};" for i in range(600))
        prefix=functions+f" function sum({params}):i32{{{bindings}return arg299+local599+fun529();}}"
        self.execute(prefix+main_body(f"print(sum({args}));"),"1427\n")

    def test_dynamic_compiler_method_parameter_table(self):
        params=",".join(f"arg{i}:i32" for i in range(20))
        args=",".join(str(i) for i in range(20))
        prefix=f"class C{{x:i32;constructor({params}){{this.x=arg19;}} m({params}):i32{{return this.x+arg18;}}}}"
        self.execute(prefix+main_body(f"let a=new C({args});print(a.m({args}));"),"37\n")

    def test_dynamic_compiler_distinct_array_types_and_wide_sizeof(self):
        values="".join(f"let value{i}=sizeof(u8[{i+1}]);" for i in range(8250))
        self.execute(main_body(values+"print(value8249);print(sizeof(i64[1000000000]));"),"8250\n8000000000\n")

    def test_dynamic_array_above_old_capacity(self):
        self.execute(main_body("let a:i32[]=[];for(let i=0;i<20000;i++){a.push(i);}let b=a;b[19999]=42;print(a.length);print(a[19999]);print(b.pop());print(b.length);"),"20000\n19999\n42\n19999\n")

    @unittest.skipUnless(NATIVE and HOST==TARGETS[0],"native Linux encoder stress")
    def test_dynamic_native_ir_image_and_label_tables(self):
        # 132k independent blocks => >262144 named and numeric labels; >4 MiB code.
        # Keep the stress workload nonconstant so O1 still exercises the
        # large encoder/label tables rather than legitimately deleting it.
        source=main_body("let flag:bool=false;let six:i32=6;"+"if(flag){print(six/2);print(six/2);}"*132000+"print(42);")
        p,out=self.compile(source)
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertGreater(out.stat().st_size,4194304)
        result=subprocess.run([out],capture_output=True,timeout=8)
        self.assertEqual((result.returncode,result.stdout,result.stderr),(0,b"42\n",b""))
        p,pe=self.compile(source,target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(pe.read_bytes(),runtime=True)
        self.assertGreater(pe.stat().st_size,4194304)

    @unittest.skipUnless(NATIVE and HOST==TARGETS[0],"native Linux RLIMIT_AS")
    def test_dynamic_compiler_allocation_failure_preserves_output(self):
        import resource
        self.src.write_text(" "*8000000+main_body("print(1);"))
        out=self.path/"existing"
        out.write_bytes(b"keep")
        def limit():resource.setrlimit(resource.RLIMIT_AS,(4*1024*1024,4*1024*1024))
        p=subprocess.run([CLI,self.src,"-o",out],capture_output=True,timeout=10,preexec_fn=limit)
        self.assertEqual(p.returncode,1,p.stderr)
        self.assertIn(b"compiler memory allocation",p.stderr)
        self.assertEqual(out.read_bytes(),b"keep")

    def test_nominal_declaration_limits(self):
        defs=" ".join(f"struct S{i}{{x:i32;}}" for i in range(130))
        self.execute(defs+main_body("let a=S129{x:1};print(a.x);"),"1\n")
        (self.path/("program.exe" if HOST==TARGETS[1] else "program")).unlink()
        fields="".join(f"field{i}:u128;" for i in range(4200))
        vals=",".join(f"field{i}:{i}u128" for i in range(4200))
        self.execute("struct Large{"+fields+"}"+main_body("let a=Large{"+vals+"};let b=a;b.field4199=42u128;print(a.field4199);print(b.field4199);print(sizeof(Large));"),"4199\n42\n67200\n")
        (self.path/("program.exe" if HOST==TARGETS[1] else "program")).unlink()

    def test_records_cross_target(self):
        p,out=self.compile((ROOT/"examples/records.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    def test_aggregate_example(self):
        self.execute((ROOT/"examples/aggregates.bjs").read_text(encoding="utf-8"),(ROOT/"examples/EXPECTED-AGGREGATES.txt").read_bytes())

    def test_aggregate_nested_struct_value_copies(self):
        self.execute('''struct Leaf {s:string; n:u128;}
        struct Branch {x:Leaf;y:Leaf;}
        function make():Branch{let l=Leaf{s:"x"+"🌍",n:1u128<<100u128};return Branch{x:l,y:l};}
        function change(p:Branch):Branch{p.y.s=p.x.s+"!";p.x.n=2u128;return p;}
        '''+main_body('''let a=make();let b=change(a);b.x.s="new";let c=b.y;c.s="third";b.y=c;
        print(a.x.s);print(a.y.s);print(a.x.n);print(b.x.s);print(b.x.n);print(b.y.s);
        print(make().x.s);print((true?a:b).x.n);'''),
        "x🌍\nx🌍\n1267650600228229401496703205376\nnew\n2\nthird\nx🌍\n1267650600228229401496703205376\n")

    def test_aggregate_fixed_struct_arrays(self):
        src='''struct P { v:i32; s:string; } function f(a:P[2]):P[2]{a[1].v=99;return a;}'''
        self.execute(src+main_body('''let a=[P{v:1,s:"a"+"b"},P{v:2,s:"c"+"d"}];let b=f(a);b[0].s="new";
        print(a[0].s);print(b[0].s);print(a[1].v);print(b[1].v);print(sizeof(P[2]));print(alignof(P[2]));'''),
        "ab\nnew\n2\n99\n32\n8\n")

    def test_aggregate_dynamic_struct_array_growth_pop(self):
        src='''struct P { v:u128; s:string; } function collect():P[]{let a:P[]=[];for(let i=0;i<80;i++){a.push(P{v:cast<u128>(i),s:i.toString()+"🌍"});}return a;}'''
        self.execute(src+main_body('''let a=collect();let b=a;let last=b.pop();last.s="last";b[0].s="first";
        print(a.length);print(b.length);print(a[79].s);print(last.s);print(a[0].s);print(b[0].s);print(last.v);
        b.pop();b.push(a[79]);print(b.pop().s);print(b.length);'''),
        "80\n79\n79🌍\nlast\n0🌍\nfirst\n79\n79🌍\n78\n")

    def test_aggregate_enum_arrays_all_underlying(self):
        cases=[("i8","-128","127"),("u8","0","255"),("i16","-32768","32767"),("u16","0","65535"),("i32","-2147483648","2147483647"),("u32","0","4294967295"),("i64","-9223372036854775808u64","9223372036854775807"),("u64","0","18446744073709551615u64")]
        declarations=[];body=[];output=[]
        for i,(t,a,b) in enumerate(cases):
            e=f"E{i}"
            declarations.append(f"enum {e}:{t}{{A={a},B={b}}}")
            body.append(f"let a{i}:{e}[]=[{e}.A];a{i}.push({e}.B);let b{i}=a{i};print(cast<{t}>(a{i}[0]));print(cast<{t}>(b{i}.pop()));a{i}[0]={e}.B;print(b{i}[0]=={e}.A);")
            output.extend([a.removesuffix("u64"),b.removesuffix("u64"),"true"])
        self.execute(" ".join(declarations)+main_body(" ".join(body)),"\n".join(output)+"\n")

    def test_aggregate_multidimensional_fixed_dynamic_widen(self):
        self.execute(main_body('''let f:i32[2][2]=[[1,2],[3,4]];let d:i32[][]=f;d[0].push(99);
        print(d[0].length);print(f[0].length);let p:i32[][2]=cast<i32[][2]>(f);p[1].pop();
        print(p[1].length);print(f[1].length);let x=[[1,2,3],[4,5,6]];
        print(sizeof(i32[3][2]));print(alignof(i32[3][2]));print(x[1][2]);
        let rag:i32[][]=[cast<i32[]>([1]),cast<i32[]>([2,3])];rag.push([]);rag[2].push(8);
        print(rag[0].length);print(rag[1].length);print(rag[2][0]);'''),
        "3\n2\n1\n2\n24\n4\n6\n1\n2\n8\n")

    def test_aggregate_path_index_rhs_evaluation(self):
        self.execute(main_body('''let a:i32[][]=[[10,20],[30,40]];let i=0;let j=0;
        a[i++][j++]=a[0].pop();print(i);print(j);print(a[0][0]);print(a[0].length);
        let b:i32[]=[10,20];print(b[b.pop()-19]);print(b.length);
        print(a[i++].push(j++));print(i);print(j);print(a[1].pop());'''),
        "1\n1\n20\n1\n20\n1\n3\n2\n2\n1\n")

    def test_aggregate_layout_logical_vs_runtime(self):
        self.execute('''struct A{x:u8;y:u128;} struct B{a:u8;b:A;c:i32[3];d:string[];}
        struct C{x:B[2];y:bool;}'''+main_body('''let a=A{x:1,y:3u128};let b=B{a:2,b:a,c:[1,2,3],d:[]};
        let c=C{x:[b,b],y:true};c.x[1].b.y=7;print(c.x[0].b.y);print(c.x[1].b.y);
        print(sizeof(A));print(alignof(A));print(sizeof(B));print(alignof(B));print(sizeof(C));print(alignof(C));'''),
        "3\n7\n32\n16\n80\n16\n176\n16\n")

    def test_aggregate_wide_nested_push_pop(self):
        self.execute('struct A{x:u128[][];s:string[][];}'+main_body('''let a=A{x:[[1u128,2u128]],s:[cast<string[]>(["🌍"+"x"])]};
        let b=a;print(b.x[0].push(340282366920938463463374607431768211455u128));print(b.x[0].pop());
        print(b.s[0].pop());print(a.s[0][0]);b.s[0].push("y");print(b.s[0][0]);print(a.x[0].length);'''),
        "3\n340282366920938463463374607431768211455\n🌍x\n🌍x\ny\n2\n")

    def test_aggregate_recursive_call_and_discard(self):
        src='''struct P{arrays:string[][];} function grow(p:P,n:i32):P{if(n==0){return p;}p.arrays[0].push(n.toString()+"🌍");return grow(p,n-1);}
        function discard(p:P):P{return grow(p,2);}'''
        self.execute(src+main_body('''let a=P{arrays:[cast<string[]>([])]};let b=grow(a,20);discard(b);
        print(a.arrays[0].length);print(b.arrays[0].length);print(b.arrays[0][0]);print(b.arrays[0].pop());
        for(let i=0;i<100;i++){let c=b;c.arrays[0].pop();if(i==50){break;}continue;}print(b.arrays[0].length);'''),
        "0\n20\n20🌍\n1🌍\n19\n")

    def test_aggregate_random_path_cow_oracle(self):
        import random,copy
        rng=random.Random(38491)
        vals=[[[0,1],[2,3]],[[4,5],[6,7]],[[8,9],[10,11]]]
        body=[f"let a{i}:i32[][]={str(v).replace(' ','')};" for i,v in enumerate(vals)]
        expected=[]
        for tick in range(600):
            a,b=rng.randrange(3),rng.randrange(3)
            row=rng.randrange(2);op=rng.randrange(6)
            if op==0:
                vals[a]=copy.deepcopy(vals[b]);body.append(f"a{a}=a{b};")
            elif op==1:
                v=rng.randrange(-1000,1000);vals[a][row].append(v);body.append(f"a{a}[{row}].push({v});")
            elif op==2 and vals[a][row]:
                expected.append(str(vals[a][row].pop()));body.append(f"print(a{a}[{row}].pop());")
            elif op==3 and vals[a][row]:
                ix=rng.randrange(len(vals[a][row]));v=rng.randrange(100);vals[a][row][ix]=v;body.append(f"a{a}[{row}][{ix}]={v};")
            elif op==4:
                vals[a][row]=vals[b][row][:];body.append(f"a{a}[{row}]=a{b}[{row}];")
            else:
                expected.append(str(len(vals[a][row])));body.append(f"print(a{a}[{row}].length);")
        self.execute(main_body("\n".join(body)),"\n".join(expected)+"\n")

    def test_aggregate_deep_depth_and_limits(self):
        # Sixty-four nested array types; path read, mutation, recursive RC cleanup.
        n=64
        typ="i32"+"[1]"*n
        literal="["*n+"7"+"]"*n
        path="[0]"*n
        self.execute(main_body(f"let a:{typ}={literal};let b=a;b{path}=9;print(a{path});print(b{path});"),"7\n9\n")
        (self.path/("program.exe" if HOST==TARGETS[1] else "program")).unlink()
        self.reject(main_body("let a:i32"+"[]"*65+"=[];"),"aggregate type depth")
        self.reject(main_body("print(sizeof(i32[9223372036854775807]));"),"logical aggregate size")
        self.reject("struct A { v:u8[9223372036854775807];x:u8; }"+main_body(""),"logical aggregate size")

    def test_aggregate_recursive_type_and_nominal_rejections(self):
        for prefix,diag in [
            ("struct X{self:X;}","expected supported type"),
            ("struct X{children:X[];}","expected supported type"),
            ("struct X{y:Y;} struct Y{x:X;}","expected supported type"),
            ("struct X{child:void[];}","non-void value type"),
        ]:
            with self.subTest(prefix=prefix):self.reject(prefix+main_body(""),diag)
        self.reject("struct A{x:i32;}struct B{x:i32;}"+main_body("let a:A[][]=[[B{x:1}]];"),"type mismatch")
        self.reject("enum E:u8{A=0}enum F:u8{A=0}"+main_body("let a:E[][]=[[F.A]];"),"type mismatch")

    def test_aggregate_nested_error_paths(self):
        for body,err in [
            ("let a:i32[][]=[[1]];print(a[0][1]);","array index out of bounds"),
            ("let a:i32[][]=[[1]];a[0][-1]=2;","array index out of bounds"),
            ("let a:i32[][]=[];a[0].push(1);","array index out of bounds"),
            ("let a:i32[][]=[cast<i32[]>([])];a[0].pop();","pop from empty array"),
        ]:
            with self.subTest(body=body):self.execute(main_body(body),"",80,("BitJS runtime error: "+err+"\n").encode())
        (self.path/("program.exe" if HOST==TARGETS[1] else "program")).unlink()
        for body,diag in [
            ("const a:i32[][]=[[1]];a[0][0]=2;","const"),
            ("const a:i32[][]=[[1]];print(a[0].pop());","const"),
            ("let a=[[1]];a[0].push(2);","dynamic T[]"),
            ("let a:i32[][]=[[1]];a[0][0]=true;","type mismatch"),
            ("let a:i32[][]=[[1]];let b:i32[1][1]=a;","type mismatch"),
            ("let a:i32[1][]=[[1]];let b:i32[][1]=a;","type mismatch"),
            ("let a:i32[][]=[[1]];a[0].push(true);","type mismatch"),
        ]:
            with self.subTest(body=body):self.reject(main_body(body),diag)

    def test_aggregate_cleanup_under_memory_limit(self):
        code='struct Leaf{s:string[];} struct Root{rows:Leaf[][];}'+main_body('for(let i=0;i<1800;i++){let a=Root{rows:[[Leaf{s:["🌍".repeat(1024)]}]]};let b=a;b.rows[0][0].s=["z".repeat(4096)];let c=b.rows[0][0];c.s.pop();if(i<1799){continue;}print(a.rows[0][0].s[0].length);print(b.rows[0][0].s[0].length);break;}')
        p,out=self.compile(code)
        self.assertEqual(p.returncode,0,p.stderr)
        if HOST==TARGETS[0]:
            import resource
            def limit():resource.setrlimit(resource.RLIMIT_AS,(64*1024*1024,64*1024*1024))
            r=subprocess.run([out],capture_output=True,timeout=10,preexec_fn=limit)
        else:
            r=subprocess.run([out],capture_output=True,timeout=10)
        self.assertEqual((r.returncode,r.stdout,r.stderr),(0,b"1024\n4096\n",b""))
    def test_aggregate_pe_cross_target(self):
        p,out=self.compile((ROOT/"examples/aggregates.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    def test_classes_example(self):
        self.execute((ROOT/"examples/classes.bjs").read_text(encoding="utf-8"),(ROOT/"examples/EXPECTED-CLASSES.txt").read_bytes())

    def test_oop_access_static_example(self):
        self.execute((ROOT/"examples/oop-access-static.bjs").read_text(encoding="utf-8"),(ROOT/"examples/EXPECTED-OOP-ACCESS-STATIC.txt").read_bytes())

    def test_oop_access_same_class_other_object_and_protected(self):
        prefix="""class Secret {
            private x:i32;
            protected y:i32=7;
            private constructor(n:i32){this.x=n;}
            private readX():i32{return this.x;}
            protected readY():i32{return this.y;}
            public static make(n:i32):Secret{return new Secret(n);}
            public add(other:Secret):i32{other.x+=1;return this.x+other.readX()+other.readY();}
            public static inspect(other:Secret):i32{return other.readX();}
        }"""
        self.execute(prefix+main_body("let a=Secret.make(2);let b=Secret.make(3);print(a.add(b));print(Secret.inspect(b));"),"13\n4\n")

    def test_oop_access_rejections_all_paths_and_receivers(self):
        prefix="""class A{
            private x:i32;protected list:i32[]=[1];private static count:i32;
            private constructor(){} public static make():A{return new A();}
            private secret():i32{return this.x;}
            protected static hidden():i32{return A.count;}
        } struct S{a:A;}"""
        for body in [
            "let a=A.make();print(a.x);",
            "let a=A.make();a.x=1;",
            "let a=A.make();a.x++;",
            "let a=A.make();a.x+=1;",
            "let a=A.make();a.list.push(1);",
            "let a=A.make();print(a.list[0]);",
            "let a=A.make();print(a.secret());",
            "print(A.make().secret());",
            "print(A.make().x);",
            "let s=S{a:A.make()};s.a.x=3;",
            "let a=[A.make()];a[0].list[0]=4;",
            "print(A.count);", "A.count=4;", "A.count++;", "++A.count;",
            "print(A.hidden());", "A.hidden();", "new A();",
        ]:
            with self.subTest(body=body):
                self.reject(prefix+main_body(body),"cannot access private or protected")
        for body in ["return a.x;","return a.secret();","return A.hidden();"]:
            with self.subTest(other=body):
                self.reject(prefix+"class B{readValue(a:A):i32{"+body+"}}"+main_body(""),"cannot access private or protected")

    def test_oop_static_instance_namespace_checks(self):
        prefix="class C{v:i32;static n:i32; get():i32{return this.v;}static readValue():i32{return C.n;}}"
        for body,diag in [
            ("print(C.v);","instance class member requires"),
            ("C.v=2;","instance class member requires"),
            ("print(C.get());","instance class member requires"),
            ("let c=new C();print(c.n);","static class member requires"),
            ("let c=new C();c.n=2;","static class member requires"),
            ("let c=new C();print(c.readValue());","static class member requires"),
            ("print(new C().readValue());","static class member requires"),
            ("let c=new C();c.readValue();","static class member requires"),
            ("let C=1;print(C.n);","member access"),
        ]:
            with self.subTest(body=body):self.reject(prefix+main_body(body),diag)
        self.reject("class C{static readValue():i32{return this.v;}}"+main_body(""),"this is only available")

    def test_oop_modifier_and_duplicate_rejections(self):
        for prefix,diag in [
            ("class C{public private x:i32;}","conflicting class member modifiers"),
            ("class C{private private x:i32;}","conflicting class member modifiers"),
            ("class C{static static x:i32;}","conflicting class member modifiers"),
            ("class C{static constructor(){}}","constructor cannot be static"),
            ("class C{static n:void;}","non-void value type"),
            ("class C{static n:i32;static n:i32;}","duplicate member"),
            ("class C{static n:i32;n:i32;}","duplicate member"),
            ("class C{n:i32;static n:i32;}","duplicate member"),
            ("class C{static n:i32; n():i32{return 1;}}","duplicate function"),
            ("class C{n:i32;static n():i32{return 1;}}","duplicate function"),
            ("class C{static n():i32{return 1;} n():i32{return 2;}}","duplicate function"),
            ("class C{private}","expected function name"),
        ]:
            with self.subTest(prefix=prefix):self.reject(prefix+main_body(""),diag)

    def test_oop_static_initialization_order_once_and_independent_instances(self):
        prefix="""function tag(v:i32):i32{print(v);return v;}
        class A{public static a:i32=tag(1); x:i32=tag(4);static b:i32=tag(2);}
        class B{static y:i32=tag(A.b+1);static z:i32=A.a;v:i32=tag(5);}
        class Never{static n:i32=tag(9);}
        """
        self.execute(prefix+main_body("print(8);new A();new A();new B();print(B.z);print(B.y);"),"1\n2\n3\n9\n8\n4\n4\n5\n1\n3\n")

    def test_oop_static_methods_forward_recursive_typing(self):
        prefix="""class C{
          private n:i32;
          private constructor(n:i32){this.n=n;}
          public static make(n:i32):C{return C.build(n);}
          private static build(n:i32):C{return new C(n);}
          static even(n:i32):bool{if(n==0){return true;}return C.odd(n-1);}
          static odd(n:i32):bool{if(n==0){return false;}return C.even(n-1);}
          static wide(n:u128):u128{return n+1u128;}
          static text(s:string):string{return s+"!";}
          get():i32{return this.n;}
        }"""
        self.execute(prefix+main_body('print(C.make(42).get());print(C.even(12));print(C.odd(12));print(C.wide(18446744073709551616u128));print(C.text("abc"));C.text("discard");'),"42\ntrue\nfalse\n18446744073709551617\nabc!\n")

    def test_oop_static_slots_updates_wide_strings_paths_and_exit(self):
        prefix="""struct S{v:string;values:i32[];}
        class Child{n:i32;}
        class Vars {
           static n:i32;static wide:u128=18446744073709551616u128;
           static text:string="a"+"b";static a:i32[]=[1,2];
           static s:S=S{v:"x"+"y",values:[10]};
           static child:Child=new Child();
        }"""
        body="""print(Vars.n++);print(++Vars.n);for(Vars.n=0;Vars.n<3;Vars.n++){}
        print(Vars.n);Vars.wide+=1u128;print(Vars.wide++);print(Vars.wide);
        let copy=Vars.text;Vars.text+="!";print(copy);print(Vars.text);
        let a=Vars.a;Vars.a[0]+=9;Vars.a.push(3);print(a[0]);print(Vars.a[0]);print(Vars.a.pop());
        let s=Vars.s;Vars.s.values.push(20);Vars.s.v+="!";print(s.values.length);print(Vars.s.values[1]);print(Vars.s.v);
        let c=Vars.child;Vars.child.n=8;print(c.n);Vars.child=new Child();print(c.n);print(Vars.child.n);return 37;"""
        self.execute(prefix+"function main():i32{"+body+"}","0\n2\n3\n18446744073709551617\n18446744073709551618\nab\nab!\n1\n10\n3\n1\n20\nxy!\n8\n8\n0\n",37)

    def test_oop_static_slots_many_fields_and_managed_cleanup(self):
        # Exceed the pointer-vector initial page; fields span many arena chunks.
        fields="".join(f"static field{i}:i32={i};" for i in range(750))
        prefix="class X{"+fields+'static values:string[]=[];static label:string="begin";}'
        body='for(let i=0;i<2000;i++){X.values.push("x".repeat(4096));X.label="t"+"ext";X.values.pop();}print(X.field749);print(X.values.length);print(X.label);'
        self.execute(prefix+main_body(body),"749\n0\ntext\n")

    def test_oop_static_pe_cross_target(self):
        p,out=self.compile((ROOT/"examples/oop-access-static.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    def test_class_defaults_empty_and_fresh_initializers(self):
        self.execute('''enum E:u8{A=2} struct S{v:string;}
        class Empty {}
        class A {
          n:i32; b:bool; f:f64; wide:u128; c:char; s:string; a:string[];
          fixed:i32[2]=[1,2]; e:E=E.A; obj:Empty=new Empty();
          v:S=S{v:"a"+"b"};
          change():void{this.a.push("x"+"y");this.fixed[0]=9;this.v.v="z";}
        }'''+main_body('''let a=new A();let b=new A();a.change();
        print(a.n);print(a.b);print(a.f);print(a.wide);print(a.c.toString().byteLength);
        print(a.s.length);print(a.a[0]);print(b.a.length);print(b.fixed[0]);print(b.v.v);
        print(cast<u8>(a.e));print(a.obj==b.obj);print(sizeof(Empty));print(alignof(A));new Empty();'''),
        "0\nfalse\n0.000000\n0\n1\n0\nxy\n0\n1\nab\n2\nfalse\n8\n8\n")

    def test_class_reference_copy_and_rebinding(self):
        self.execute('''class C{v:i32;constructor(v:i32){this.v=v;}set(v:i32):void{this.v=v;}}
        function change(c:C):C{c.set(5);c=new C(10);return c;}'''+main_body('''let a=new C(1);const b=a;let c=change(a);
        print(a.v);print(b.v);print(c.v);print(a==b);print(a!=c);a=new C(20);print(b.v);print(a.v);
        b.v=6;print(b.v);a=a;print(a==a);print(new C(1)!=new C(1));'''),
        "5\n5\n10\ntrue\ntrue\n5\n20\n6\ntrue\ntrue\n")

    def test_class_forward_methods_recursive_and_template_scan(self):
        self.execute('''class C{
          value:i32;
          even(n:i32):bool{if(n==0){return true;}return this.odd(n-1);}
          constructor(n:i32){this.set(n);}
          odd(n:i32):bool{if(n==0){return false;}return this.even(n-1);}
          set(n:i32):void{this.value=n;}
          desc():string{/* } { */return `x{ ${`nested ${this.value}`} }\\` y`;}
          main():i32{return this.value;}
        }
        function set(n:i32):i32{return n+1;}'''+main_body('''let c=new C(3);print(c.even(8));print(c.odd(5));print(c.desc());print(c.main());print(set(3));'''),
        "true\ntrue\nx{ nested 3 }` y\n3\n4\n")

    def test_class_independent_namespaces_and_nominality(self):
        self.execute('''class A{v:i32=1;readValue():i32{return this.v;}}
        class B{v:i32=2;readValue():i32{return this.v;}}
        function readValue():i32{return 3;}'''+main_body('''print(new A().readValue());print(new B().readValue());print(readValue());'''),"1\n2\n3\n")
        (self.path/("program.exe" if HOST==TARGETS[1] else "program")).unlink()
        self.reject('class A{}class B{}'+main_body('let a:A=new B();'),"type mismatch")
        self.reject('class A{}class B{}'+main_body('print(new A()==new B());'),"invalid operand")

    def test_class_managed_arguments_and_returns(self):
        self.execute('''class Box{
          v:u128;s:string;a:string[];
          constructor(v:u128,s:string,a:string[]){this.v=v;this.s=s;this.a=a;}
          copy():Box{return this;}
          wide(v:u128):u128{return this.v+v;}
          text():string{return this.s+"!";}
          values():string[]{return this.a;}
        }
        function take(b:Box):Box{return b.copy();}'''+main_body('''let a=new Box(18446744073709551616u128,"a"+"b",["x"+"y"]);
        print(a.wide(1u128));print(a.text());print(a.values()[0]);print(take(a)==a);
        a.copy();a.text();a.values();take(a);new Box(0u128,"z"+"z",[]);'''),
        "18446744073709551617\nab!\nxy\ntrue\n")

    def test_class_nested_value_vs_reference_semantics(self):
        src='''class C{v:i32;constructor(v:i32){this.v=v;}set(v:i32):void{this.v=v;}}
        struct S{c:C;list:C[];}
        class D{s:S=S{c:new C(1),list:[]};}
        '''
        self.execute(src+main_body('''let a=new D();a.s.list.push(a.s.c);let b=a.s;let c=b;
        b.c.v=4;print(c.c.v);b.c=new C(7);print(a.s.c.v);print(b.c.v);
        b.list[0].set(9);print(a.s.list[0].v);b.list.push(new C(10));print(c.list.length);print(b.list.length);
        const d=a;d.s.list.push(new C(20));print(a.s.list.length);let popped=d.s.list.pop();print(popped.v);'''),
        "4\n4\n7\n9\n1\n2\n2\n20\n")

    def test_class_array_identity_and_value_copies(self):
        self.execute('''class C{v:i32;constructor(v:i32){this.v=v;}inc():void{this.v++;}}'''+main_body('''
        let fixed=[new C(1),new C(2)];let a:C[]=fixed;let b=a;
        a[0].inc();print(fixed[0].v);print(b[0].v);a[1]=new C(20);print(fixed[1].v);
        a.push(new C(30));let last=a.pop();print(last.v);print(b.length);
        let m:C[][]=[[a[0],a[1]]];m[0][0].inc();print(a[0].v);
        const ca=a;ca[0].inc();print(a[0].v);'''),"2\n2\n2\n30\n2\n3\n4\n")

    def test_class_construction_evaluation_order_and_receiver_once(self):
        self.execute('''function marker(i:i32):i32{print(i);return i;}
        class C { v:i32=marker(1); constructor(v:i32){print(v);this.v=v;}
           add(v:i32):C{this.v+=v;return this;}}
        function pick(a:C[]):C{print(4);return a[0];}'''+main_body('''let a=new C(marker(2));let arr=[a];let i=0;
        arr[i++].add(marker(3));print(i);pick(arr).add(5).add(6);print(a.v);
        a.add(a.add(1).v);print(a.v);'''),"1\n2\n2\n3\n1\n4\n16\n34\n")

    def test_class_seven_explicit_arguments(self):
        self.execute('''class C{n:i32;constructor(a:i32,b:i32,c:i32,d:i32,e:i32,f:i32,g:i32){this.n=a+b+c+d+e+f+g;}
        sum(a:i32,b:i32,c:i32,d:i32,e:i32,f:i32,g:i32):i32{return this.n+a+b+c+d+e+f+g;}}'''+
        main_body('print(new C(1,2,3,4,5,6,7).sum(1,2,3,4,5,6,7));'),"56\n")

    def test_class_fields_must_be_acyclic_and_initialized(self):
        for prefix,diag in [
            ("class C{self:C;}","expected supported type"),
            ("class C{children:C[];}","expected supported type"),
            ("class C{a:Later;}class Later{}","expected supported type"),
            ("class C{v:void;}","non-void value type"),
            ("class C{}class D{c:C;}","explicit initializer"),
            ("class C{v:i32=true;}","type mismatch"),
            ("class C{v:i32=this.v;}","this is only available"),
            ("class C{v:i32;v:i32;}","duplicate member"),
            ("class C{v:i32;v():i32{return 1;}}","duplicate function"),
            ("class C{m():void{}m():void{}}","duplicate function"),
            ("class C{constructor(){}constructor(){}}","duplicate function"),
            ("class C{constructor(){return 1;}}","unexpected token"),
            ("class C{m():i32{}}","must return"),
            ("class C{m():void{let this=0;}}","expected binding name"),
            ("class C{m():void{this=new C();}}","const binding"),
            ("class C{m():void{}v:i32;}","unexpected token"),
        ]:
            with self.subTest(prefix=prefix):self.reject(prefix+main_body(""),diag)

    def test_class_call_and_type_errors(self):
        prefix='class C{x:i32;constructor(n:i32){this.x=n;}m(n:i32):void{this.x=n;}}'
        for body,diag in [
            ("let c=new C();","incorrect number"),
            ("let c=new C(true);","type mismatch"),
            ("let c=new C(1,2);","incorrect number"),
            ("let c=new C(1);c.m();","incorrect number"),
            ("let c=new C(1);c.m(true);","type mismatch"),
            ("let c=new C(1);c.missing();","unknown class member"),
            ("let c=new C(1);print(c.m);","unknown class member"),
            ("let c=C{x:1};","require new"),
            ("let c=new Missing();","previously declared class"),
            ("const c=new C(1);c=new C(2);","const binding"),
            ("let c=new C(1);print(c);","cannot print"),
            ("let c=new C(1);print(c< c);","invalid operand"),
            ("let c=new C(1);c.constructor(2);","unknown struct field"),
            ("print(this);","this is only available"),
        ]:
            with self.subTest(body=body):self.reject(prefix+main_body(body),diag)
        self.reject('struct S{x:i32;}'+main_body("let s=new S(1);"),"previously declared class")

    def test_class_compound_and_postfix_path_updates(self):
        self.execute('''class C{v:i32;w:u128;s:string;arr:i32[]= [1,2];b:u8=255;
        inc():void{this.v++;this.w++;this.s+="a";this.arr[1]*=3;this.b++;}}'''+
        main_body('''const c=new C();c.inc();c.inc();c.v-=1;c.w--;c.arr[1]/=2;
        print(c.v);print(c.w);print(c.s);print(c.arr[1]);print(c.b);
        let a=[1,2];let b=a;let i=0;a[i++]+=9;a[1]--;print(i);print(a[0]);print(a[1]);print(b[0]);'''),
        "1\n1\naa\n9\n1\n1\n10\n1\n1\n")

    def test_class_constructor_early_return_and_cleanup(self):
        self.execute('''class C{s:string;constructor(early:bool){let a="a"+"b";
           if(early){this.s=a;return;}this.s=a+"c";}}'''+
        main_body('''print(new C(true).s);print(new C(false).s);for(let i=0;i<100;i++){new C(i==0);}'''),"ab\nabc\n")

    def test_class_random_reference_aliasing(self):
        import random
        rng=random.Random(12)
        values=[0,1,2,3,4,5]
        handles=list(range(6))
        body=["let a:C[]=[new C(0),new C(1),new C(2),new C(3),new C(4),new C(5)];"]
        expected=[]
        for _ in range(500):
            i=rng.randrange(6);j=rng.randrange(6);op=rng.randrange(4)
            if op==0:
                n=rng.randrange(200);body.append(f"a[{i}].v={n};");values[handles[i]]=n
            elif op==1:
                body.append(f"a[{i}]=a[{j}];");handles[i]=handles[j]
            elif op==2:
                n=rng.randrange(200);body.append(f"a[{i}]=new C({n});");handles[i]=len(values);values.append(n)
            else:
                body.append(f"print(a[{i}]==a[{j}]);");expected.append(str(handles[i]==handles[j]).lower())
            body.append(f"print(a[{j}].v);");expected.append(str(values[handles[j]]))
        self.execute('class C{v:i32;constructor(v:i32){this.v=v;}}'+main_body("\n".join(body)),"\n".join(expected)+"\n")

    def test_class_cleanup_under_memory_limit(self):
        source='''class Leaf{s:string;constructor(s:string){this.s=s;}}
        class Root{items:Leaf[];constructor(){this.items.push(new Leaf("🌍".repeat(4096)));}}
        '''+main_body('''for(let i=0;i<1800;i++){let a=new Root();let b=a;let v=a.items.pop();b.items.push(v);
        if(i<1799){continue;}print(a.items[0].s.length);break;}''')
        p,out=self.compile(source)
        self.assertEqual(p.returncode,0,p.stderr)
        if HOST==TARGETS[0]:
            import resource
            def limit():resource.setrlimit(resource.RLIMIT_AS,(64*1024*1024,64*1024*1024))
            r=subprocess.run([out],capture_output=True,timeout=10,preexec_fn=limit)
        else:
            r=subprocess.run([out],capture_output=True,timeout=10)
        self.assertEqual((r.returncode,r.stdout,r.stderr),(0,b"4096\n",b""))

    def test_class_pe_cross_target(self):
        p,out=self.compile((ROOT/"examples/classes.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    def test_inheritance_example(self):
        self.execute((ROOT/"examples/oop-inheritance.bjs").read_text(encoding="utf-8"),(ROOT/"examples/EXPECTED-OOP-INHERITANCE.txt").read_bytes())

    def test_inheritance_constructor_and_field_initializer_order(self):
        self.execute("""function tag(n:i32):i32{print(n);return n;}
        class A{x:i32=tag(1);constructor(n:i32){print(n);}}
        class B extends A{y:i32=tag(2);constructor(n:i32){super(n+1);print(n);}}
        class C extends B{z:i32=tag(3);}
        class D extends C{constructor(){super(8);print(10);}}
        """+main_body("let c=new C(7); print(c.x+c.y+c.z);new D();"),"1\n2\n3\n8\n7\n6\n1\n2\n3\n9\n8\n10\n")

    def test_inheritance_implicit_super_and_virtual_calls_in_constructor(self):
        self.execute("""class A{constructor(){print(this.value());}virtual value():i32{return 1;}}
        class B extends A{v:i32=9;constructor(){print(this.v);}override value():i32{return this.v;}}
        class C extends B{constructor(){super();print(7);}}
        """+main_body("new C();"),"9\n9\n7\n")

    def test_inheritance_protected_private_and_static(self):
        self.execute("""class A{private n:i32=7;protected x:i32=2;protected static s:i32=5;
        private secret():i32{return this.n;}readValue():i32{return this.secret();}
        protected virtual val():i32{return this.x;}static f():i32{return A.s;}}
        class B extends A{public override val():i32{return super.val()+B.s;}setX():void{this.x=3;B.s++;}}
        """+main_body("let b=new B();b.setX();print(b.readValue());print(b.val());print(B.f());"),"7\n9\n6\n")

    def test_inheritance_managed_fields_and_virtual_arguments(self):
        self.execute("""class A{s:string="a";a:i32[]=[1,2];virtual value(s:string,w:u128,r:i32[]):string{return this.s+s+`${w}`+`${r.length}`;}}
        class B extends A{override value(s:string,w:u128,r:i32[]):string{this.s+="b";return super.value(s,w,r);}}
        function f(a:A):A{return a;}struct Wrap{v:A;}
        """+main_body('''let b=new B();let a:A=f(b);let w=Wrap{v:b};let list:A[]=[];list.push(b);
        print(a==b);print(cast<A>(b)==w.v);print(list[0].value("!",5u128,[1,2,3]));print(w.v.s);
        a.a.push(3);print(b.a.length);'''),"true\ntrue\nab!53\nab\n3\n")

    def test_inheritance_multiple_virtual_slots_and_direct_super(self):
        self.execute("""class A{virtual x():i32{return 1;}virtual y():i32{return 2;}plain():i32{return this.x()+this.y();}}
        class B extends A{override y():i32{return 20;}virtual z():i32{return 30;}}
        class C extends B{override x():i32{return super.x()+100;}override z():i32{return super.z()+300;}}
        class D extends A{override x():i32{return 900;}}
        """+main_body("let a:A=new C();let b:B=new C();let d:A=new D();print(a.plain());print(b.z());print(d.plain());"),"121\n330\n902\n")

    def test_inheritance_readonly_constructor_and_reference_field(self):
        self.execute("""class A{v:i32;}
        class B{readonly name:string;readonly static n:i32=3;readonly a:A=new A();readonly arr:i32[]=[1];
        constructor(s:string){this.name=s;this.name=s+"!";}}
        class C extends B{}
        """+main_body('let c=new C("x");c.a.v=5;print(c.name);print(C.n);print(c.a.v);print(c.arr[0]);'),"x!\n3\n5\n1\n")

    def test_inheritance_reject_invalid_declarations(self):
        for prefix,diag in [
            ("class A extends A{}","previously declared class"),
            ("struct A{x:i32;}class B extends A{}","previously declared class"),
            ("class B extends Missing{}","previously declared class"),
            ("class A{private constructor(){}}class B extends A{}","private constructor"),
            ("class A{virtual v:i32;}","require an instance method"),
            ("class A{virtual static f():void{}}","non-private instance method"),
            ("class A{private virtual f():void{}}","non-private instance method"),
            ("class A{virtual constructor(){}}","not a constructor"),
            ("class A{readonly f():void{}}","fields only"),
            ("class A{override f():void{}}","inherited virtual method"),
            ("class A{f():void{}}class B extends A{override f():void{}}","inherited virtual method"),
            ("class A{virtual f():void{}}class B extends A{f():void{}}","method hiding"),
            ("class A{virtual f():i32{return 1;}}class B extends A{override f():i64{return 1;}}","types must match"),
            ("class A{virtual f(a:i32):void{}}class B extends A{override f(a:i64):void{}}","types must match"),
            ("class A{virtual f():void{}}class B extends A{override protected f():void{}}","reduce visibility"),
            ("class A{x:i32;}class B extends A{x:i32;}","duplicate member"),
            ("class A{static x:i32;}class B extends A{x:i32;}","duplicate member"),
            ("class A{f():void{}}class B extends A{f:i32;}","duplicate member"),
            ("class A{constructor(n:i32){}}class B extends A{constructor(){}}","must start with super"),
            ("class A{constructor(){}}class B extends A{constructor(){super();super();}}","unexpected token"),
            ("class A{private x:i32;}class B extends A{f():i32{return this.x;}}","cannot access private or protected"),
            ("class A{readonly x:i32;}class B extends A{constructor(){this.x=3;}}","readonly"),
            ("class A{readonly x:i32;constructor(){let a=this;a.x=3;}}","readonly"),
            ("class A{readonly x:i32;constructor(){this.x++;}}","readonly"),
        ]:
            with self.subTest(prefix=prefix):self.reject(prefix+main_body(""),diag)

    def test_inheritance_reject_invalid_conversion_and_access(self):
        prefix="class A{protected x:i32;readonly y:i32;readonly arr:i32[]=[1];readonly static n:i32=1;virtual f():void{}}class B extends A{}class C{}"
        for body,diag in [
            ("let a:A=new B();let b:B=a;","type mismatch"),
            ("let b:B[]= [new B()];let a:A[]= b;","type mismatch"),
            ("let b:B=new B();print(b.x);","cannot access private or protected"),
            ("let b=new B();b.y=3;","readonly"),
            ("let b=new B();b.arr[0]=3;","readonly"),
            ("let b=new B();b.arr.push(3);","readonly"),
            ("let b=new B();let n=b.arr.pop();","readonly"),
            ("A.n=2;","const"),
            ("print(new B()==new C());","invalid operand"),
            ("super.f();","super requires"),
        ]:
            with self.subTest(body=body):self.reject(prefix+main_body(body),diag)

    def test_inheritance_many_slots_and_levels(self):
        fields="".join(f"field{i}:i32={i};" for i in range(90))
        methods="".join(f"virtual m{i}():i32{{return this.field{i};}}" for i in range(90))
        prefix="class V0{"+fields+methods+"}"
        for i in range(1,80):
            prefix+=f"class V{i} extends V{i-1}{{override m0():i32{{return super.m0()+1;}}}}"
        self.execute(prefix+main_body("let a:V0=new V79();print(a.m0());print(a.m89());"),"79\n89\n")

    def test_inheritance_vtable_growth(self):
        prefix="class A{"+"".join(f"virtual v{i}():i32{{return {i};}}" for i in range(600))+"}class B extends A{override v599():i32{return 999;}virtual last():i32{return 777;}}"
        self.execute(prefix+main_body("let b=new B();let a:A=b;print(a.v0());print(a.v599());print(b.last());"),"0\n999\n777\n")

    def test_inheritance_cycle_guard(self):
        prefix="class A{}class B extends A{parent:A=new A();children:A[];}"
        error=b"BitJS runtime error: cyclic class ownership is not supported\n"
        for body in ["let b=new B();b.parent=b;","let b=new B();b.children.push(b);",
                     "let a=new B();let b=new B();a.parent=b;b.parent=a;",
                     "let a=new B();let b=new B();a.children.push(b);b.children.push(a);",
                     "let b=new B();let refs:A[]=[];refs.push(b);b.children=refs;"]:
            with self.subTest(body=body):self.execute(prefix+main_body(body),"",code=81,stderr=error)
        self.execute(prefix+main_body("let a=new B();let b=new B();let refs:A[]=[];refs.push(b);refs.push(b);a.children=refs;a.parent=b;a.children.push(b);print(a.children.length);print(a.parent==b);"),"3\ntrue\n")

    def test_inheritance_pe_cross_target(self):
        p,out=self.compile((ROOT/"examples/oop-inheritance.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)


    def test_interfaces_example(self):
        self.execute((ROOT/"examples/oop-interfaces.bjs").read_text(encoding="utf-8"),(ROOT/"examples/EXPECTED-OOP-INTERFACES.txt").read_bytes())

    def test_interfaces_diamond_and_inherited_dispatch(self):
        self.execute("""interface I{f():i32;}interface J extends I{g():i32;}
        interface K extends I{f():i32;}interface L extends J,K{}
        class A implements L{virtual f():i32{return 1;}g():i32{return 2;}}
        class B extends A{override f():i32{return 3;}}
        """+main_body("let l:L=new B();let j:J=l;let k:K=l;let i:I=k;print(l.f());print(j.g());print(k.f());print(i.f());print(j==k);"),"3\n2\n3\n3\ntrue\n")

    def test_interfaces_managed_and_wide_arguments(self):
        self.execute("""interface I{f(s:string,w:u128,a:i32[]):string;}
        class A implements I{tag:string="a";virtual f(s:string,w:u128,a:i32[]):string{return this.tag+s+`${w}`+`${a.length}`;}}
        class B extends A{override f(s:string,w:u128,a:i32[]):string{this.tag+="b";return super.f(s,w,a);}}
        function id(a:I):I{return a;}struct S{item:I;}
        let global:I=new B();let refs:I[];
        """+main_body('let s=S{item:id(global)};refs.push(s.item);print(refs[0].f("!",5u128,[1,2,3]));print(cast<B>(global).tag);print(refs.pop()==global);'),"ab!53\nab\ntrue\n")

    def test_interfaces_self_referencing_signatures(self):
        self.execute("""interface I{identity():I;}class A implements I{identity():I{return this;}}
        """+main_body("let i:I=new A();print(i.identity()==i);print(i.identity() instanceof A);"),"true\ntrue\n")

    def test_interfaces_casts_and_membership(self):
        self.execute("""interface I{}interface J{}interface K{}class A implements I{}
        class B extends A implements J{}class C implements K{}
        """+main_body("let a:A=new B();let b=cast<B>(a);let i:I=a;let j=cast<J>(i);print(a instanceof B);print(i instanceof J);print(j instanceof A);print(j instanceof K);print(j instanceof C);print(j==i);print(cast<A>(j)==b);print(new C() instanceof I);"),"true\ntrue\ntrue\nfalse\nfalse\ntrue\ntrue\nfalse\n")

    def test_interfaces_failed_checked_cast(self):
        error=b"BitJS runtime error: invalid checked reference cast\n"
        prefix="interface I{}interface J{}class A implements I{}class B extends A implements J{}"
        for body in ["let a:A=new A();let b=cast<B>(a);","let i:I=new A();let j=cast<J>(i);","let a:A=new A();let j=cast<J>(a);"]:
            with self.subTest(body=body):self.execute(prefix+main_body(body),"",code=82,stderr=error)

    def test_interfaces_abstract_inheritance(self):
        self.execute("""interface I{v():i32;}abstract class A implements I{protected abstract n():i32;v():i32{return this.n();}}
        abstract class B extends A{protected abstract override n():i32;}
        final class C extends B{protected final override n():i32{return 8;}}
        """+main_body("let a:A=new C();let i:I=a;print(a.v());print(i.v());print(i instanceof B);"),"8\n8\ntrue\n")

    def test_interfaces_abstract_incomplete_contract(self):
        self.execute("""interface I{v():i32;}abstract class A implements I{}class B extends A{v():i32{return 9;}}
        """+main_body("let i:I=new B();print(i.v());"),"9\n")

    def test_interfaces_reject_bad_contracts(self):
        for prefix,diag in [
            ("interface I{x:i32;}","expected"),
            ("interface I{static f():void;}","public instance method"),
            ("interface I{private f():void;}","public instance method"),
            ("interface I{f():void{}}","expected"),
            ("class A{}interface I extends A{}","previously declared interface"),
            ("interface I extends I{}","previously declared interface"),
            ("interface I{}class A extends I{}","previously declared class"),
            ("class A{}class B implements A{}","previously declared interface"),
            ("interface I{f():void;}class A implements I{}","unimplemented interface method"),
            ("interface I{f():i32;}class A implements I{f():i64{return 1;}}","types must match"),
            ("interface I{f():void;}class A implements I{private f():void{}}","public instance method"),
            ("interface I{f():void;}class A implements I{static f():void{}}","public instance method"),
            ("interface I{f():i32;}interface J{f():i64;}interface K extends I,J{}","conflicting inherited interface"),
            ("interface I{f():void;}interface J extends I{f():i32;}","conflicting inherited interface"),
            ("class A{abstract f():void;}","requires an abstract class"),
            ("abstract class A{abstract f():void;}class B extends A{}","unimplemented abstract method"),
            ("final class A{}class B extends A{}","cannot extend final class"),
            ("class A{virtual final f():void{}}class B extends A{override f():void{}}","cannot override final method"),
            ("abstract class A{abstract f():void;}class B extends A{override f():void{super.f();}}","cannot call abstract base method"),
        ]:
            with self.subTest(prefix=prefix):self.reject(prefix+main_body(""),diag)

    def test_interfaces_reject_invalid_reference_operations(self):
        prefix="interface I{}interface J{}abstract class A implements I{}class B extends A{}class C{}"
        for body,diag in [
            ("new I();","cannot instantiate"),("new A();","cannot instantiate"),
            ("let i:I;","initializer"),("let i:I=new C();","type mismatch"),
            ("let i:I=new B();let j:J=i;","type mismatch"),
            ("let a:A=new B();let c=cast<C>(a);","unsupported explicit conversion"),
            ("print(1 instanceof I);","instanceof requires"),
            ("let i:I=new B();print(i instanceof i32);","instanceof requires"),
            ("let a:B[]=[];let b:I[]=a;","type mismatch"),
        ]:
            with self.subTest(body=body):self.reject(prefix+main_body(body),diag)

    def test_interfaces_cycle_guard(self):
        prefix="interface I{}class A implements I{children:I[];}"
        self.execute(prefix+main_body("let a=new A();let i:I=a;a.children.push(i);"),"",code=81,stderr=b"BitJS runtime error: cyclic class ownership is not supported\n")

    def test_interfaces_table_growth(self):
        prefix="interface I{"+"".join(f"m{i}():i32;" for i in range(600))+"}class A implements I{"+"".join(f"m{i}():i32{{return {i};}}" for i in range(600))+"}"
        self.execute(prefix+main_body("let i:I=new A();print(i.m0());print(i.m599());print(i instanceof A);"),"0\n599\ntrue\n")

    def test_interfaces_membership_growth(self):
        prefix="".join(f"interface I{i}{{}}" for i in range(520))+"class A implements "+",".join(f"I{i}" for i in range(520))+"{}"
        self.execute(prefix+main_body("let i:I0=new A();print(i instanceof I519);let j=cast<I519>(i);print(i==j);"),"true\ntrue\n")

    def test_interfaces_pe_cross_target(self):
        p,out=self.compile((ROOT/"examples/oop-interfaces.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    def test_generics_example(self):
        self.execute((ROOT/"examples/generics.bjs").read_text(encoding="utf-8"),(ROOT/"examples/EXPECTED-GENERICS.txt").read_bytes())

    def test_generics_alias_identity_and_statics(self):
        prefix="""class Counter<T>{static n:i32;value:T;constructor(v:T){this.value=v;Counter<T>.n++;}
        get():T{return this.value;}}"""
        self.execute(prefix+main_body("""let a:Counter<int>=new Counter<i32>(9);
        let b=new Counter<int>(3);let c=new Counter<string>("a");print(Counter<i32>.n);
        print(Counter<int>.n);print(Counter<string>.n);print(a instanceof Counter<int>);
        print(a.get()+b.get());print(c.get());"""),"2\n2\n1\ntrue\n12\na\n")

    def test_generics_concrete_array_canonicalization(self):
        self.execute("""struct Box<T>{v:T;}"""+main_body("""let a:Box<int[0x2]>=Box<i32[2]>{v:[1,2]};
        let b:Box<i32[2]>=a;let c:Box<int[]>=Box<i32[]>{v:[]};c.v.push(7);
        print(b.v[1]);print(c.v.length);print(c.v[0]);print(sizeof(Box<int[2]>));"""),"2\n1\n7\n8\n")

    def test_generics_struct_managed_copy_and_wide(self):
        self.execute("""struct Pair<K,V>{key:K;value:V;}function echo<T>(a:T):T{return a;}"""+
        main_body('let p=Pair<string,u128>{key:"a",value:340282366920938463463374607431768211455u128};let q=echo<Pair<string,u128>>(p);q.key+="b";print(p.key);print(q.key);print(q.value);'),"a\nab\n340282366920938463463374607431768211455\n")

    def test_generics_recursive_free_function(self):
        self.execute("""function recur<T>(value:T,n:i32):T{if(n==0){return value;}return recur<T>(value,n-1);}
        function twice<T>(v:T):T{return recur<T>(v,2);}"""+main_body('print(twice<string>("x"));print(twice<i128>(77i128));'),"x\n77\n")

    def test_generics_subtypes_abstract_final_and_casts(self):
        self.execute("""interface I<T>{v():T;}interface J<T>extends I<T>{}
        abstract class A<T>implements J<T>{protected item:T;constructor(item:T){this.item=item;}abstract v():T;}
        final class B<T>extends A<T>{final override v():T{return this.item;}}
        """+main_body('let i:I<string>=new B<string>("foo");print(i.v());print(i instanceof A<string>);print(i instanceof B<string>);let b=cast<B<string>>(i);print(b.v());'),"foo\ntrue\ntrue\nfoo\n")

    def test_generics_checked_cast_different_specialization(self):
        prefix="""interface I{}class B<T> implements I{v:T;constructor(v:T){this.v=v;}}"""
        self.execute(prefix+main_body('let a:I=new B<i32>(1);let b=new B<string>("x");print(a instanceof B<string>);'),"false\n")
        self.execute(prefix+main_body('let a:I=new B<i32>(1);let b=cast<B<string>>(a);'),"",code=82,stderr=b"BitJS runtime error: invalid checked reference cast\n")

    def test_generics_nested_type_and_shift_tokens(self):
        self.execute("""struct Box<T>{v:T;}function echo<T>(a:T):T{return a;}"""+
        main_body('let a:Box<Box<Box<i32>>>=Box<Box<Box<i32>>>{v:Box<Box<i32>>{v:Box<i32>{v:9}}};print(echo<Box<Box<Box<i32>>>>(a).v.v.v);print(16>>2);print(16>>>2);'),"9\n4\n4\n")

    def test_generics_template_interpolation(self):
        self.execute("""function echo<T>(a:T):T{return a;}function wrap<T>(a:T):string{return `raw echo<T>(a) ${echo<T>(a)} ${`${echo<T>(a)}!`}`;}
        """+main_body('print(wrap<i32>(7));print("echo<T>");'),"raw echo<T>(a) 7 7!\necho<T>\n")

    def test_generics_default_fields_and_arrays(self):
        self.execute("""struct Value<T>{v:T;}class Vector<T>{items:T[];push(v:T):void{this.items.push(v);}get(i:i64):T{return this.items[i];}}
        """+main_body('let a:Value<i32>;let b:Value<string>;let c=new Vector<Value<i32>>();a.v=6;c.push(a);a.v=9;print(c.get(0).v);print(b.v.length);'),"6\n0\n")

    def test_generics_self_interface_and_self_class_methods(self):
        self.execute("""interface I<T>{id():I<T>;value():T;}
        class C<T> implements I<T>{v:T;constructor(v:T){this.v=v;}id():I<T>{return this;}value():T{return this.v;}clone():C<T>{return new C<T>(this.v);}}
        """+main_body('let c=new C<i32>(8);let i:I<i32>=c;print(i.id()==c);print(c.clone().value());'),"true\n8\n")

    def test_generics_invalid_arguments_and_types(self):
        for prefix,body,diag in [
            ("struct Box<T>{v:T;}","let x:Box;","explicit type arguments"),
            ("struct Box<T>{v:T;}","let x:Box<i32,string>;","wrong number"),
            ("struct Box<T>{v:T;}","let x:Box<>;","wrong number"),
            ("struct Pair<T,U>{x:T;y:U;}","let x:Pair<i32>;","wrong number"),
            ("struct Box<T>{x:i32;}","let x:Box<void>;","non-void value type"),
            ("struct Box<T>{x:i32;}","let x:Box<Missing>;","expected supported type"),
            ("struct Box<T>{x:i32;}","let x:Box<42>;","concrete non-void"),
            ("struct Box<T>{x:i32;}","let x:Box<i32[0]>;","concrete non-void"),
            ("struct Box<T>{v:T;}","let x:Box<i32>=Box<string>{v:\"x\"};","type mismatch"),
            ("class Box<T>{v:T;constructor(v:T){this.v=v;}}","let x:Box<i32>=new Box<string>(\"x\");","type mismatch"),
            ("interface I<T>{v():T;}class B<T> implements I<T>{v():i32{return 1;}}","new B<string>();","types must match"),
            ("function id<T>(v:T):T{return v;}","print(id<i32>(\"x\"));","type mismatch"),
            ("function id<T>(v:T):T{return v;}","print(id(1));","explicit type arguments"),
            ("class Box<T>{v:T;}","let __bjs_g_0=1;","reserved"),
            ("function f<T>(v:T):T{let T:i32=1;return v;}","print(f<i32>(2));","cannot be used as"),
        ]:
            with self.subTest(prefix=prefix,body=body):self.reject(prefix+main_body(body),diag)

    def test_generics_invalid_declarations_and_cycles(self):
        for prefix,body,diag in [
            ("class B<T,T>{}","", "duplicate generic type parameter"),
            ("class B<>{}","", "expected unique generic"),
            ("class B<T>{}class B<T>{}","", "name conflicts"),
            ("class B{}class B<T>{}","", "name conflicts"),
            ("class B<T>{}class B{}","", "name conflicts"),
            ("function main<T>():void{}","", "main cannot be generic"),
            ("enum E<T>:i32{A=0}","", "only classes, structs"),
            ("function f<T>(v:T):T{return f<T[]>([v])[0];}","print(f<i32>(1));","generic specialization depth"),
            ("function a<T>(v:T):T{return b<T>(v);}function b<T>(v:T):T{return a<T>(v);}","print(a<i32>(1));","cyclic generic specialization"),
        ]:
            with self.subTest(prefix=prefix):self.reject(prefix+main_body(body),diag)

    def test_generics_multiple_arguments_and_many_specializations(self):
        prefix="struct Box<T>{v:T;}"+ "".join(f"struct P{i}{{x:i32;}}" for i in range(120))
        source=prefix+main_body("".join(f"let a{i}:Box<P{i}>;" for i in range(120))+"a119.v.x=42;print(a119.v.x);")
        self.execute(source,"42\n")

    def test_generics_source_location(self):
        source="function bad<T>(v:T):T{\n    return \"not a number\";\n}\nfunction main():void{\n    print(bad<i32>(7));\n}\n"
        p,_=self.compile(source)
        self.assertNotEqual(p.returncode,0)
        self.assertIn(b":2:",p.stderr)
        self.assertIn(b"type mismatch",p.stderr)

    def test_generics_comments_aliases_and_raw_strings(self):
        self.execute("""/* class Pretend<T> {} */function /* declaration */ pick /* params */ <T>(a:T):T{return a;}
        """+main_body('print(pick /* use */ <int>(1));print(pick<i32>(2));print(`class X<T> foo ${pick<int>(3)}`);'),"1\n2\nclass X<T> foo 3\n")

    def test_generics_pe_cross_target(self):
        p,out=self.compile((ROOT/"examples/generics.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)

    def test_global_bindings_example(self):
        self.execute((ROOT/"examples/global-bindings.bjs").read_text(encoding="utf-8"),(ROOT/"examples/EXPECTED-GLOBAL-BINDINGS.txt").read_bytes())

    def test_global_default_primitives_and_wide_slots(self):
        source="""
        let a:i8;let b:i16;let c:i32;let d:i64;let e:i128;
        let f:u8;let g:u16;let h:u32;let i:u64;let j:u128;
        let k:bool;let l:char;let m:f32;let n:f64;let text:string;
        function main():i32{
            print(a);print(b);print(c);print(d);print(e);
            print(f);print(g);print(h);print(i);print(j);
            print(k);print(l == cast<char>(0));print(m);print(n);print(text.length);
            e=34028236692093846346337460743176821145i128;
            j=340282366920938463463374607431768211455u128;
            e++;j++;print(e);print(j);
            return 0;
        }"""
        self.execute(source,"0\n"*10+"false\ntrue\n0.000000\n0.000000\n0\n34028236692093846346337460743176821146\n0\n")

    def test_global_binding_lexical_shadowing_and_updates(self):
        self.execute("""let i:i32;
        function tick():i32{++i;return i++;}
        function parameter(i:i32):i32{i++;return i;}
        """+main_body("""print(i);print(tick());print(i);print(parameter(99));print(i);
        {let i:i32;i+=5;print(i);}print(i);
        for(let i:i32;i<2;++i){print(i);}print(i);
        for(;i<4;i++){print(i);}print(i);"""),"0\n1\n2\n100\n2\n5\n2\n0\n1\n2\n2\n3\n4\n")

    def test_global_binding_initialization_order_with_statics(self):
        source="""let counter:i32;
        function tag(n:i32):i32{counter++;print(n);return n;}
        let first=tag(1);
        class A{static p:i32=tag(2);static q:i32=first;}
        let second:i32=tag(3);let previous:i32=A.p;
        class B{static p:i32=tag(4);}
        let last=tag(5);
        """+main_body("print(counter);print(first);print(second);print(previous);print(A.q);print(last);")
        self.execute(source,"1\n2\n3\n4\n5\n5\n1\n3\n2\n1\n5\n")

    def test_global_binding_class_identity_and_managed_slots(self):
        self.execute("""class C{s:string;constructor(s:string){this.s=s;}}
        let g:C=new C("a");const pinned:C=g;let text:string;let arr:C[];
        struct S{p:C;}let s=S{p:g};
        function change():void{g.s+="x";arr.push(g);text=g.s;}
        """+main_body("""change();change();print(arr.length);print(s.p.s);print(pinned.s);print(text);
        g=new C("b");print(pinned==g);print(arr.pop().s);print(g.s);"""),"2\naxx\naxx\naxx\nfalse\naxx\nb\n")

    def test_global_binding_default_struct_enum_and_fixed_array(self):
        self.execute("""enum E:i16{First=-12,Second=0}
        struct P{x:i32;label:string;list:i32[];mode:E;}
        struct Q{p:P;items:P[2];numbers:i32[4][3];}
        let global:Q;let variants:E[3];
        """+main_body("""print(global.p.mode==E.First);print(variants[2]==E.First);
        print(global.items[1].list.length);print(global.numbers[2][3]);
        let a:Q;let b:Q;a.items[0].list.push(3);a.items[0].label="hey";a.numbers[1][2]=8;
        print(a.items[1].list.length);print(a.items[1].label.length);
        print(a.numbers[0][2]);print(b.items[0].label.length);print(global.numbers[1][2]);
        print(a.items[0].list[0]);print(a.numbers[1][2]);"""),"true\ntrue\n0\n0\n0\n0\n0\n0\n0\n3\n8\n")

    def test_global_binding_default_class_and_static_fields(self):
        self.execute("""enum E:u8{One=1,Two=2}
        struct P{x:i32;s:string;}
        class C {e:E; point:P; list:P[2];static p:P;static mode:E[2];static a:string[2];}
        """+main_body("""let a=new C();let b=new C();a.point.x=7;a.list[0].s="hello";
        C.p.x=6;C.a[1]="hi";print(a.e==E.One);print(a.point.x);print(b.point.x);
        print(a.list[1].s.length);print(b.list[0].s.length);print(C.p.x);print(C.mode[1]==E.One);print(C.a[0].length);print(C.a[1]);"""),"true\n7\n0\n0\n0\n6\ntrue\n0\nhi\n")

    def test_global_binding_default_lifetime_local_loops_and_large_fixed(self):
        self.execute("""struct P{a:string;list:i32[];}let out:P[2];
        function run():i64{for(let i:i32;i<1000;i++){let p:P;p.a="hello";p.list.push(i);
        let x:P[4];x[0]=p;if(i==999){out[1]=x[0];return x[1].a.length;}}return 5;}
        """+main_body("""print(run());print(out[1].a);print(out[1].list[0]);
        let big:u8[1000000];big[999999]=42;print(big[0]);print(big[999999]);"""),"0\nhello\n999\n0\n42\n")

    def test_global_binding_const_and_invalid_declarations(self):
        for source,diag in [
            ("let x;"+main_body(""),"requires an explicit type"),
            (main_body("let x;"),"requires an explicit type"),
            ("const x:i32;"+main_body(""),"const binding requires"),
            (main_body("const x:i32;"),"const binding requires"),
            ("let x:void;"+main_body(""),"void is not a value type"),
            (main_body("let x:void;"),"void is not a value type"),
            ("let x:i32;let x:i32;"+main_body(""),"conflicting global binding name"),
            ("let x:i32;function x():i32{return 0;}"+main_body(""),"conflicting global binding name"),
            ("function x():i32{return 0;}let x:i32;"+main_body(""),"conflicting global binding name"),
            ("let x:i32;class x{}"+main_body(""),"conflicting global binding name"),
            ("class x{}let x:i32;"+main_body(""),"conflicting global binding name"),
            ("let x:i32=x;"+main_body(""),"unknown local"),
            ("let x:i32=y;let y:i32;"+main_body(""),"unknown local"),
            ("function f(x:i32):i32{return x;}let y:i32=x;"+main_body(""),"unknown local"),
            ("function f():i32{return later;}let later:i32;"+main_body(""),"unknown local"),
            ("class C{}let c:C;"+main_body(""),"class reference requires explicit initializer"),
            ("class C{}"+main_body("let c:C;"),"class reference requires explicit initializer"),
            ("class C{}"+main_body("let c:C[2];"),"class reference requires explicit initializer"),
            ("class C{}struct S{v:C;}"+main_body("let s:S;"),"class reference requires explicit initializer"),
            ("const x:i32=2;"+main_body("x++;"),"const"),
            ("const x:i32=2;"+main_body("++x;"),"const"),
            ("const x:i32[]= [1];"+main_body("x[0]=3;"),"const"),
            ("const x:i32[]= [1];"+main_body("x.push(3);"),"const"),
        ]:
            with self.subTest(source=source):self.reject(source,diag)

    def test_global_binding_dynamic_count_and_exit_code(self):
        source="".join(f"let global{i}:i32={i};" for i in range(1100))
        self.execute(source+"function main():i32{global1099++;print(global1099);return 17;}","1100\n",code=17)

    def test_global_binding_array_of_class_default_dynamic(self):
        self.execute("class C{v:i32=4;}let a:C[];"+main_body("a.push(new C());print(a[0].v);"),"4\n")

    def test_global_binding_cross_target(self):
        p,out=self.compile((ROOT/"examples/global-bindings.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)



    # 0.0.20 quality: signed minimum, contextual literals and differential checks.
    def test_quality_example(self):
        self.execute((ROOT/"examples/quality.bjs").read_text(encoding="utf-8"),
                     (ROOT/"examples/EXPECTED-QUALITY.txt").read_bytes())

    def test_quality_signed_minimum_all_bases(self):
        code=[]; values=[]
        for bits in (8,16,32,64,128):
            magnitude=1<<(bits-1)
            for spelling in (str(magnitude),hex(magnitude),oct(magnitude),bin(magnitude)):
                code.append(f"print(-{spelling}i{bits});")
                values.append(str(-magnitude))
        code.append("print(-9223372036854775808);")
        values.append("-9223372036854775808")
        self.execute(main_body("".join(code)), "\n".join(values)+"\n")

    def test_quality_minimum_reject_positive_and_outside(self):
        for bits in (8,16,32,64,128):
            magnitude=1<<(bits-1)
            for expression in (f"{magnitude}i{bits}",f"+{magnitude}i{bits}",f"-{magnitude+1}i{bits}"):
                with self.subTest(expression=expression):
                    self.reject(main_body(f"print({expression});"),"out of range")
        for expression in ("9223372036854775808", "-9223372036854775809"):
            with self.subTest(expression=expression):
                self.reject(main_body(f"print({expression});"),"exceeds signed i64")
        self.reject("enum E:i16{Bad=128i8}"+main_body(""),"enum")
        self.execute("enum E:i64{Min=-9223372036854775808i64}"+main_body("print(cast<i64>(E.Min));"),"-9223372036854775808\n")

    def test_quality_contexts_and_array_value_semantics(self):
        source="""
struct S { a:u8[]; f:f32; }
class C { a:u8[]=[4,5]; f:f32=2.5; }
class A { virtual value():i32{return 1;} } class B extends A{override value():i32{return 2;}}
let global:u8[]=[1,2];
function g(a:u8[],f:f32):u8[]{print(a[0]);print(f);return [254,255];}
function main():void{
 let a:u8[]=[1,2,3]; let other=a; other[0]=255; print(a[0]);print(other[0]);
 a=[42];print(a[0]); let b:i64[2]=[1,2];print(b[1]);
 let nested:u8[][]=[[],[1,2,3],[255]];nested.push([45,46]);print(nested[3][1]);print(nested[0].length);
 let s=S{a:[3,4],f:3.125};s.a=[7,8];print(s.a[1]);print(s.f);
 let c=new C();print(c.a[1]);print(c.f);
 let r=g([11],1.25);print(r[1]);print(global[1]);
 let polymorphic:A[]=[new B(),new A()];print(polymorphic[0].value());print(polymorphic[1].value());
 let grouped:u8[]=([17]);print(grouped[0]);
}
"""
        self.execute(source,"1\n255\n42\n2\n46\n0\n8\n3.125000\n5\n2.500000\n11\n1.250000\n255\n2\n2\n1\n17\n")

    def test_quality_context_reject_lossy_or_heterogeneous(self):
        for body in (
            "let a:u8[]=[256];",
            "let a:u8[]=[-1];",
            "let x=2;let a:u8[]=[x];",
            "let a:i8[]=[128];",
            "let a:u8[2]=[1];",
            "let a:u8[][]=[[1],[256]];",
            "let a:i32[]=[1i64];",
            "let a:f32[]=[1.0, true];",
            "let x:f64=1.0;let a:f32[]=[x];",
            "let x:f64=1.0;let y:f32=x;",
            "let x:f32=1.0+2.0;",
            "let x:f32=cast<f64>(1.0);",
        ):
            with self.subTest(body=body): self.reject(main_body(body),"type mismatch")
        self.reject(main_body("let a=[1,2i64];"),"identical concrete")
        self.reject(main_body("let a=[[]];"),"identical concrete")

    def test_quality_context_float_exact_and_no_context_leak(self):
        # Halfway to the next f32 and just above (below f64 resolution).
        self.execute(main_body("""
let a:f32=1.000000059604644775390625;
let b:f32=1.00000005960464477539062500000000000001;
let c:f32=-(1.00000005960464477539062500000000000001);
let d:f32=-0.0;
print(a==1.0f);print(b>1.0f);print(c < -1.0f);print(d);
let x=1.0;print(sizeof(f64));print(x+2.0);
let arr:f32[]=[1.25,2.5];print(arr[1]);
"""),"true\ntrue\ntrue\n-0.000000\n8\n3.000000\n2.500000\n")

    def test_quality_scientific_boundary(self):
        self.execute(main_body("""
print(1e-10);print(-1e-10);print(1e15);print(-1e15);
print(5e-324);print(1.7976931348623157e308);print(1e-45f);
print(3.4028234663852886e38f);
print(-0.0);print(1e-6);print(999999999999.0);
print(1.0/0.0);print(-1.0/0.0);print(0.0/0.0);
print(`scientific=${1e-10}`);
"""),"1e-10\n-1e-10\n1e+15\n-1e+15\n4.9406564584124654e-324\n1.7976931348623157e+308\n1.40129846e-45\n3.40282347e+38\n-0.000000\n0.000001\n999999999999.000000\ninf\n-inf\nnan\nscientific=1e-10\n")

    def test_quality_scientific_differential_oracle(self):
        import random, math
        rng=random.Random(20261221)
        statements=[]; expected=[]
        for bits,packfmt,intfmt,prec in [(32,"<f","<I",8),(64,"<d","<Q",16)]:
            count=0
            while count<160:
                v=struct.unpack(packfmt,struct.pack(intfmt,rng.getrandbits(bits)))[0]
                if not math.isfinite(v) or not v or 1e-6<=abs(v)<1e12: continue
                count+=1
                literal=repr(v)+("f" if bits==32 else "")
                statements.append(f"print({literal});")
                mant,exponent=format(v,f".{prec}e").split("e")
                mant=mant.rstrip("0").rstrip(".")
                expected.append(f"{mant}e{int(exponent):+d}")
        self.execute(main_body("".join(statements)),"\n".join(expected)+"\n")

    def test_quality_differential_context_arrays_and_integer_arithmetic(self):
        import random
        rng=random.Random(0xB17)
        lines=[]; expected=[]
        for width,typ in [(8,"i8"),(16,"i16"),(32,"i32"),(64,"i64"),(128,"i128")]:
            mod=1<<width; half=mod//2
            def signed(v): return (v+half)%mod-half
            for i in range(50):
                a=rng.randrange(-half,half);b=rng.randrange(-half,half)
                # Typed suffixes preserve width, including the signed minimum.
                lines += [f"print({a}{typ}+{b}{typ});",f"print({a}{typ}*{b}{typ});"]
                expected += [str(signed(a+b)),str(signed(a*b))]
        for i in range(75):
            values=[rng.randrange(256) for _ in range(6)]
            j=rng.randrange(6); v=rng.randrange(256)
            code=",".join(map(str,values))
            lines.append(f"{{let a:u8[]=[{code}];let b=a;b[{j}]={v};print(a[{j}]);print(b[{j}]);}}")
            expected += [str(values[j]),str(v)]
        self.execute(main_body("".join(lines)),"\n".join(expected)+"\n")

    def test_quality_cross_target(self):
        p,out=self.compile((ROOT/"examples/quality.bjs").read_text(encoding="utf-8"),target=TARGETS[1])
        self.assertEqual(p.returncode,0,p.stderr)
        self.verify_pe(out.read_bytes(),runtime=True)


if __name__=="__main__":
    print(f"Host: {platform.platform()} ({HOST})", flush=True)
    unittest.main(verbosity=2)
