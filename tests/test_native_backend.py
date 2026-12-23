#!/usr/bin/env python3
"""Standalone-only tests. Python is purely optional test tooling."""
from pathlib import Path
import math, os, shutil, struct, subprocess, sys, tempfile, unittest
ROOT=Path(__file__).resolve().parents[1]
WIN=sys.platform=="win32"
NATIVE=ROOT/"bin"/("bitjs.exe" if WIN else "bitjs")

class NativeBackend(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.d=Path(self.temp.name)
        self.exe=self.d/NATIVE.name
        shutil.copy2(NATIVE,self.exe)
        self.src=self.d/"Source with space.bjs"
        self.env={"PATH":str(self.d/"EMPTY"), "LC_ALL":"C"}
        if WIN:self.env.update({k:v for k,v in os.environ.items() if k.upper() in ("SYSTEMROOT","WINDIR")})
    def tearDown(self):
        self.temp.cleanup()
    def cli(self,*args):
        return subprocess.run([str(self.exe),*map(str,args)],cwd=self.d,env=self.env,capture_output=True,timeout=10)
    def write(self,body):
        self.src.write_text("function main(): i32 {\n"+body+"\nreturn 0;\n}",encoding="utf-8")
    def run_program(self,out,expected,stdin=None):
        p=subprocess.run([str(out)],cwd=self.d,env=self.env,capture_output=True,input=stdin,timeout=10)
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertEqual(p.stdout,expected)
    def test_isolated_modules_both_targets(self):
        source=shutil.copytree(ROOT/'examples/modules',self.d/'modules')/'main.bjs'
        expected=(source.parent/'EXPECTED.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("modules.exe" if target.startswith("windows") else "app")
            p=self.cli(source,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)
    def test_isolated_both_targets(self):
        self.write('write("Hallo "); print(read());')
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("output.exe" if target.startswith("windows") else "output")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            raw=out.read_bytes()
            if target.startswith("windows"):
                self.assertEqual(raw[:2],b"MZ")
                if WIN:self.run_program(out,"Hallo 🌍\n".encode(),"🌍\n".encode())
                self.verify_pe_layout(raw)
            else:
                self.assertEqual(raw[:6],b"\x7fELF\x02\x01")
                off,=struct.unpack_from("<Q",raw,32)
                n,=struct.unpack_from("<H",raw,56)
                found=False
                for i in range(n):
                    typ,flags,pos,va,pa,fs,ms,align=struct.unpack_from("<IIQQQQQQ",raw,off+i*56)
                    if typ==1:
                        self.assertFalse(flags&1 and flags&2)
                        self.assertLessEqual(pos+fs,len(raw))
                        if va==0x800000:
                            found=True
                            self.assertEqual(raw[pos],0xe9)
                            self.assertEqual(pos+fs,len(raw))
                            self.assertEqual(fs,ms)
                self.assertTrue(found)
                if not WIN:self.run_program(out,"Hallo 🌍\n".encode(),"🌍\n".encode())
    def verify_pe_layout(self,raw):
        """Check loader-relevant adjacency, raw ranges and both startup jumps."""
        self.assertEqual(raw[:2],b"MZ")
        pe,=struct.unpack_from("<I",raw,0x3c)
        self.assertEqual(raw[pe:pe+4],b"PE\0\0")
        opt=pe+24
        n,=struct.unpack_from("<H",raw,pe+6)
        optsize,=struct.unpack_from("<H",raw,pe+20)
        sections=opt+optsize
        sa,fa=struct.unpack_from("<II",raw,opt+32)
        self.assertEqual((sa,fa),(4096,512))
        headers,=struct.unpack_from("<I",raw,opt+60)
        entry,=struct.unpack_from("<I",raw,opt+16)
        expected_va=(headers+sa-1)//sa*sa
        previous_raw_end=headers
        user_va=user_size=None
        entry_off=None
        for i in range(n):
            h=sections+i*40
            name=raw[h:h+8].rstrip(b"\0")
            vs,va,rs,off=struct.unpack_from("<IIII",raw,h+8)
            flags,=struct.unpack_from("<I",raw,h+36)
            self.assertFalse(flags&0x80000000 and flags&0x20000000)
            # Critical regression: section VAs must be ascending AND adjacent.
            self.assertEqual(va,expected_va,f"nonadjacent PE section {name!r}")
            expected_va=va+(max(vs,rs)+sa-1)//sa*sa
            if rs:
                self.assertEqual((rs%fa,off%fa),(0,0))
                self.assertGreaterEqual(off,previous_raw_end)
                self.assertLessEqual(off+rs,len(raw))
                previous_raw_end=off+rs
            if va<=entry<va+rs:
                self.assertTrue(flags&0x20000000)
                entry_off=off+entry-va
            if name==b".bjs":
                self.assertEqual(i,n-1)
                self.assertEqual(raw[off],0xe9)
                self.assertEqual(off+rs,len(raw))
                self.assertTrue(flags&0x20000000)
                jmp,=struct.unpack_from("<i",raw,off+1)
                self.assertGreaterEqual(5+jmp,5)
                self.assertLess(5+jmp,vs)
                user_va,user_size=va,vs
        self.assertIsNotNone(user_va)
        self.assertIsNotNone(entry_off)
        self.assertEqual(struct.unpack_from("<I",raw,opt+56)[0],expected_va)
        # Runtime _start skips the export-offset table then calls .bjs.
        self.assertEqual(raw[entry_off],0xe9)
        skip,=struct.unpack_from("<i",raw,entry_off+1)
        startup=entry_off+5+skip
        self.assertEqual(raw[startup:startup+5],b"\x48\x83\xe4\xf0\xe8")
        rel,=struct.unpack_from("<i",raw,startup+5)
        self.assertEqual(entry+5+skip+4+5+rel,user_va)
        return user_size
    def test_isolated_arrays_both_targets(self):
        self.src.write_bytes((ROOT/'examples/arrays.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-ARRAYS.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("array.exe" if target.startswith("windows") else "array")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)
    def test_isolated_dynamic_arrays_both_targets(self):
        self.src.write_bytes((ROOT/'examples/dynamic-arrays.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-DYNAMIC-ARRAYS.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("array.exe" if target.startswith("windows") else "array")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)
    def test_isolated_records_both_targets(self):
        self.src.write_bytes((ROOT/'examples/records.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-RECORDS.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("records.exe" if target.startswith("windows") else "records")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)
    def test_isolated_aggregates_both_targets(self):
        self.src.write_bytes((ROOT/'examples/aggregates.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-AGGREGATES.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("aggregates.exe" if target.startswith("windows") else "aggregates")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)
    def test_isolated_classes_both_targets(self):
        self.src.write_bytes((ROOT/'examples/classes.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-CLASSES.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("classes.exe" if target.startswith("windows") else "classes")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)
    def test_isolated_oop_access_static_both_targets(self):
        self.src.write_bytes((ROOT/'examples/oop-access-static.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-OOP-ACCESS-STATIC.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("oop.exe" if target.startswith("windows") else "oop")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)

    def test_isolated_oop_inheritance_both_targets(self):
        self.src.write_bytes((ROOT/'examples/oop-inheritance.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-OOP-INHERITANCE.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("oop.exe" if target.startswith("windows") else "oop")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)

    def test_isolated_global_bindings_both_targets(self):
        self.src.write_bytes((ROOT/'examples/global-bindings.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-GLOBAL-BINDINGS.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("oop.exe" if target.startswith("windows") else "oop")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)

    def test_pe_expands_past_page_boundary(self):
        # Ensure growth of .bjs updates both raw/virtual image sizes; the
        # previous single-page test would miss a wrong SizeOfImage rounding.
        self.write('print("'+("x"*10000)+'");')
        out=self.d/"large.exe"
        p=self.cli(self.src,"-o",out,"--target","windows-x86_64")
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertGreater(self.verify_pe_layout(out.read_bytes()),8192)
        if WIN:self.run_program(out,b"x"*10000+b"\n")

    def test_default_name_and_spaces(self):
        self.write('print("space");')
        p=self.cli(self.src)
        self.assertEqual(p.returncode,0,p.stderr)
        out=self.src.with_suffix(".exe" if WIN else "")
        self.run_program(out,b"space\n")
    def test_error_preserves_output(self):
        self.src.write_text("function main(): i32 { let x = ; }")
        out=self.d/"existing"
        out.write_bytes(b"old")
        p=self.cli(self.src,"-o",out)
        self.assertNotEqual(p.returncode,0)
        self.assertEqual(out.read_bytes(),b"old")
        self.assertFalse(list(self.d.glob("*.bitjs-*.tmp")))
    def test_same_file_and_hardlink_rejected(self):
        self.write("print(1);")
        contents=self.src.read_bytes()
        p=self.cli(self.src,"-o",self.src)
        self.assertNotEqual(p.returncode,0)
        alias=self.d/"alias"
        try:os.link(self.src,alias)
        except OSError:self.skipTest("hardlink not available")
        p=self.cli(self.src,"-o",alias)
        self.assertNotEqual(p.returncode,0,p.stderr)
        self.assertEqual(self.src.read_bytes(),contents)
    def test_result_is_deterministic(self):
        self.write('print(123); print("Unicode 🌍");')
        for target in ("linux-x86_64","windows-x86_64"):
            a=self.d/"first"; b=self.d/"second"
            self.assertEqual(self.cli(self.src,"--target",target,"-o",a).returncode,0)
            self.assertEqual(self.cli(self.src,"--target",target,"-o",b).returncode,0)
            self.assertEqual(a.read_bytes(),b.read_bytes())
    def test_float_literal_exact_f32_rounding(self):
        # Halfway to the next f32 from 1.0, then slightly above the halfway
        # point, below f64 resolution: catches f64->f32 double rounding.
        self.write('print(1.000000059604644775390625f == 1.0f); print(1.00000005960464477539062500000000000001f > 1.0f); print(1e-45f > 0.0f); print(1e-46f == 0.0f);')
        out=self.d/"float.exe" if WIN else self.d/"float"
        p=self.cli(self.src,"-o",out)
        self.assertEqual(p.returncode,0,p.stderr)
        self.run_program(out,b"true\ntrue\ntrue\ntrue\n")
    def test_output_failure_preserves_directory(self):
        self.write('print(1);')
        out=self.d/"dir"
        out.mkdir()
        (out/"keep").write_text("unchanged")
        p=self.cli(self.src,"-o",out)
        self.assertNotEqual(p.returncode,0)
        self.assertEqual((out/"keep").read_text(),"unchanged")
        self.assertFalse(list(self.d.glob("*.bitjs-*.tmp")))
    def test_ir_and_cli_flags(self):
        self.write('print(1);')
        p=self.cli(self.src,"--emit-ir","-O","0")
        self.assertEqual(p.returncode,0,p.stderr)
        data=self.src.with_suffix(".ir").read_text()
        self.assertIn("movabs rax,1",data)
        self.assertIn(".set bjs_main",data)
        p=self.cli(self.src,"-c")
        self.assertNotEqual(p.returncode,0)
        self.assertIn(b"legacy",p.stderr)

    def test_isolated_interfaces_both_targets(self):
        self.src.write_bytes((ROOT/'examples/oop-interfaces.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-OOP-INTERFACES.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("oop.exe" if target.startswith("windows") else "oop")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)


    def test_isolated_generics_both_targets(self):
        self.src.write_bytes((ROOT/'examples/generics.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-GENERICS.txt').read_bytes()
        for target in ("linux-x86_64","windows-x86_64"):
            out=self.d/("oop.exe" if target.startswith("windows") else "oop")
            p=self.cli(self.src,"-o",out,"--target",target)
            self.assertEqual(p.returncode,0,p.stderr)
            if target.startswith("windows"):
                self.verify_pe_layout(out.read_bytes())
                if WIN:self.run_program(out,expected)
            elif not WIN:self.run_program(out,expected)



    def test_o1_fastpath_codegen_and_o0_reference(self):
        # Direct 8-byte load + inline unique write. No generic path in O1.
        self.write("let a:i64[]=[1,2];let b=a;b[1]=7;print(b[1]);print(a[1]);")
        for flag in ('-O0','-O1'):
            ir=self.d/(flag+'.ir')
            p=self.cli(self.src,flag,'--emit-ir','-o',ir)
            self.assertEqual(p.returncode,0,p.stderr)
            body=ir.read_text()
            if flag=='-O1':
                self.assertIn('mov rax,[rax+rcx*8+48]',body)
                self.assertIn('cmp qword ptr [rax],1',body)
                self.assertIn('jae bjs_array_bounds_error',body)
                self.assertIn('mov [rax+rcx*8+48],rdx',body)
                self.assertIn('call bjs_array_set',body)
                self.assertNotIn('call bjs_path_get',body)
                self.assertNotIn('call bjs_path_update',body)
            else:
                self.assertIn('call bjs_path_get',body)
                self.assertIn('call bjs_path_update',body)
            out=self.d/('program.exe' if WIN else 'program')
            p=self.cli(self.src,flag,'-o',out)
            self.assertEqual(p.returncode,0,p.stderr)
            self.run_program(out,b'7\n2\n')
        p=self.cli(self.src,'-O','1','--emit-ir','-o',self.d/'split.ir')
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertEqual((self.d/'split.ir').read_bytes(),(self.d/'-O1.ir').read_bytes())
        p=self.cli(self.src,'-O2')
        self.assertNotEqual(p.returncode,0)

    def test_o1_primitives_cow_snapshots_both_targets(self):
        self.src.write_bytes((ROOT/'examples/array-fastpath.bjs').read_bytes())
        expected=(ROOT/'examples/EXPECTED-ARRAY-FASTPATH.txt').read_bytes()
        for level in ('-O0','-O1'):
            for target in ('linux-x86_64','windows-x86_64'):
                out=self.d/(level+('.exe' if target.startswith('windows') else '-elf'))
                p=self.cli(self.src,level,'--target',target,'-o',out)
                self.assertEqual(p.returncode,0,p.stderr)
                if target.startswith('windows'):
                    self.verify_pe_layout(out.read_bytes())
                    if WIN:self.run_program(out,expected)
                elif not WIN:self.run_program(out,expected)
        ir=self.d/'effect.ir'
        p=self.cli(self.src,'-O1','--emit-ir','-o',ir)
        self.assertEqual(p.returncode,0,p.stderr)
        self.assertIn('call bjs_path_get',ir.read_text()) # effectful or nested
        self.assertIn('call bjs_path_update',ir.read_text())

    def test_o1_bounds_fail_equally_before_store(self):
        cases=[
            "let a:i64[]=[];print(a[0]);",
            "let a:i64[]=[1];a[-1]=2;",
            "let a:u8[1]=[8];print(a[9223372036854775807]);",
            "let a:i128[1]=[1i128];let b=a;b[1]=2i128;",
            "let a:f64[]=[1.0];a[1]=2.0;",
            "let a:i64[]=[1];a[0]=a.pop();", # current root empty
        ]
        for body in cases:
            self.write(body)
            for level in ('-O0','-O1'):
                with self.subTest(body=body,level=level):
                    out=self.d/('trap.exe' if WIN else 'trap')
                    p=self.cli(self.src,level,'-o',out)
                    self.assertEqual(p.returncode,0,p.stderr)
                    r=subprocess.run([out],env=self.env,capture_output=True,timeout=10)
                    self.assertEqual((r.returncode,r.stdout,r.stderr),
                        (80,b'',b'BitJS runtime error: array index out of bounds\n'))

    def test_o1_random_primitive_cow_differential(self):
        import random
        rng=random.Random(21021)
        source=[]; expected=[]
        # Independent integer oracle; alias snapshots are checked after each
        # randomly selected read/write for signed/unsigned packed widths.
        for tag,width,signed in [('i8',8,True),('u8',8,False),('i16',16,True),
                ('u16',16,False),('i32',32,True),('u32',32,False),
                ('i64',64,True),('u64',64,False),('i128',128,True),('u128',128,False)]:
            lo=-(1<<(width-1)) if signed else 0
            hi=(1<<(width-1))-1 if signed else (1<<width)-1
            lit=lambda v:f'{v}{tag}'
            initial=[lo,hi]+[rng.randint(lo,hi) for _ in range(6)]
            a=initial[:]
            source.append('{ let a:'+tag+'[]=['+','.join(map(lit,initial))+'];let b=a;')
            for _ in range(30):
                i,j=rng.randrange(8),rng.randrange(8)
                v=rng.randint(lo,hi)
                if rng.randrange(2):
                    source.append(f'a[{i}]={lit(v)};')
                    a[i]=v
                else:
                    source.append(f'a[{i}]=a[{j}];')
                    a[i]=a[j]
                source.append(f'print(a[{i}]);print(b[{i}]);')
                expected += [str(a[i]),str(initial[i])]
            source.append('}')
        self.write('\n'.join(source))
        expect=('\n'.join(expected)+'\n').encode()
        for level in ('-O0','-O1'):
            out=self.d/('random.exe' if WIN else 'random')
            p=self.cli(self.src,level,'-o',out)
            self.assertEqual(p.returncode,0,p.stderr)
            self.run_program(out,expect)

    def test_o1_peephole_immediates_preserve_wide_and_flags(self):
        self.write("let a:i64=100;print(a+2);print(a-4294967296i64);print(a<101);"
                   "let b:i128=18446744073709551616i128;print(b+1);"
                   "print(cast<u64>(4294967295u32));print(18446744073709551615u64);"
                   "print(2+3*4);let d:i64=3;print(a+d);")
        expected=b'102\n-4294967196\ntrue\n18446744073709551617\n4294967295\n18446744073709551615\n14\n103\n'
        for level in ('-O0','-O1'):
            out=self.d/('peephole.exe' if WIN else 'peephole')
            p=self.cli(self.src,level,'-o',out)
            self.assertEqual(p.returncode,0,p.stderr)
            self.run_program(out,expected)
            ir=self.d/(level+'.ir')
            p=self.cli(self.src,level,'--emit-ir','-o',ir)
            self.assertEqual(p.returncode,0,p.stderr)
            if level=='-O1':
                self.assertIn('mov ecx,2',ir.read_text())
                self.assertIn('movabs rcx,4294967296',ir.read_text())
                self.assertIn('mov rcx,[rbp-',ir.read_text())
            else:
                self.assertIn('movabs rax,2',ir.read_text())

if __name__=="__main__":unittest.main(verbosity=2)
