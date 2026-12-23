"""Linux-only API-mock validation of Windows *compiler host* path.
No real Windows loader/API is exercised. Optional Python test tooling.
"""
import pathlib, subprocess, tempfile, unittest, sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
PARTS=("src/core.s","src/lexer.s","src/symbols.s","src/statements.s",
       "src/expressions.s","src/string_methods.s","src/binary.s","src/arrays.s","src/records.s","src/generics.s","src/modules.s","runtime/input_float.s","runtime/os.s","runtime/heap.s","src/memory.s","src/storage.s",
       "src/native_backend.s","src/native_image.s","src/native_cli.s",
       "tests/mock_windows_native_cli.s")
@unittest.skipUnless(sys.platform.startswith("linux"),"Linux fixture")
class WindowsHostMock(unittest.TestCase):
    def build_mock(self,d,cmd,*,move_failures=0,move_error=32,expect_moves=-1,expect_sleeps=-1):
        utf16=cmd.encode('utf-16-le')+b"\x00\x00"
        # Use the same textual runtime snapshot consumed by Windows' COFF
        # bootstrap. Only the section directive is adapted for this ELF mock.
        body=[".equ WINDOWS,1\n.equ NATIVE_DRIVER,1\n.equ COFF_BOOTSTRAP,1\n"]
        body.append(f".equ MOCK_MOVE_FAILURES,{move_failures}\n.equ MOCK_MOVE_ERROR,{move_error}\n"
                    f".equ MOCK_EXPECT_MOVES,{expect_moves}\n.equ MOCK_EXPECT_SLEEPS,{expect_sleeps}\n")
        for part in PARTS:
            if part=="src/native_backend.s":body.append(".text\n")
            text=(ROOT/part).read_text()
            if part=="src/native_image.s":
                text=text.replace('.section .rdata,"dr"','.section .rodata,"a"')
            body.append(text+"\n")
        body.append(".section .rodata\nmock_cmdline:\n")
        for i in range(0,len(utf16),32):body.append(".byte "+",".join(str(x) for x in utf16[i:i+32])+"\n")
        body.append('.section .note.GNU-stack,"",@progbits\n')
        asm=d/"mock.s";obj=d/"mock.o";exe=d/"mock"
        asm.write_text("".join(body))
        subprocess.run(["as","-I",ROOT,"--64","-o",obj,asm],check=True,cwd=ROOT)
        subprocess.run(["ld","-m","elf_x86_64","-z","noexecstack","-o",exe,obj],check=True)
        return exe

    def _publish_case(self, error, failures, attempts, sleeps, success):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="publish Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs"
            out=d/"previous.exe"
            cross=d/"cross.exe"
            source.write_text('function main(): void { print(42); }')
            out.write_bytes(b"previous output")
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"',
                                move_failures=failures,move_error=error,
                                expect_moves=attempts,expect_sleeps=sleeps)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            if success:
                self.assertEqual(p.returncode,0,p.stderr)
                self.assertEqual(p.stderr,b"")
                subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],check=True)
                self.assertEqual(out.read_bytes(),cross.read_bytes())
            else:
                self.assertEqual(p.returncode,1,p.stderr)
                self.assertIn(f"MoveFileExW, Win32 error {error}".encode(),p.stderr)
                self.assertIn(str(out).encode(),p.stderr)
                self.assertNotIn(b"999",p.stderr)
                self.assertEqual(out.read_bytes(),b"previous output")
            self.assertEqual(list(d.glob("previous.exe.bitjs-*.tmp")),[])

    def test_register_allocator_cross_target_identical(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="native Win mock registers ") as d:
            d=pathlib.Path(d).resolve()
            source=ROOT/'examples/register-allocation.bjs'
            for opt in ("-O0","-O1"):
                out=d/f"win{opt}.exe"
                cross=d/f"linux{opt}.exe"
                mock=self.build_mock(d,f'"bitjs.exe" "{source}" {opt} -o "{out}"')
                r=subprocess.run([mock],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                subprocess.run([ROOT/'bin/bitjs',source,opt,'--target','windows-x86_64','-o',cross],check=True)
                self.assertEqual(out.read_bytes(),cross.read_bytes())

    def test_runtime_link_snapshot_cross_target_identical(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="native Win mock profiles ") as d:
            d=pathlib.Path(d).resolve()
            for suffix in ("","-text","-aggregate","-unicode"):
                with self.subTest(suffix=suffix):
                    source=ROOT/('examples/runtime-linking'+suffix+'.bjs')
                    out=d/('win'+suffix+'.exe')
                    cross=d/('linux'+suffix+'.exe')
                    mock=self.build_mock(d,f'"bitjs.exe" "{source}" -O1 -o "{out}"')
                    r=subprocess.run([mock],capture_output=True,timeout=10)
                    self.assertEqual(r.returncode,0,r.stderr)
                    subprocess.run([ROOT/'bin/bitjs',source,'-O1','--target','windows-x86_64','-o',cross],check=True)
                    self.assertEqual(out.read_bytes(),cross.read_bytes())

    def test_publish_transient_sharing_violation(self):
        self._publish_case(32,2,3,2,True)

    def test_publish_transient_lock_violation(self):
        self._publish_case(33,1,2,1,True)

    def test_publish_transient_access_denied(self):
        self._publish_case(5,5,6,5,True)

    def test_publish_persistent_lock_preserves_destination(self):
        self._publish_case(32,20,6,5,False)

    def test_publish_persistent_access_denied(self):
        self._publish_case(5,20,6,5,False)

    def test_publish_unrelated_error_not_retried(self):
        self._publish_case(112,20,1,0,False)

    def test_publish_missing_directory_diagnostic(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="publish Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs"
            source.write_text('function main(): void { print(42); }')
            out=d/"missing"/"result.exe"
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"',
                                expect_moves=0,expect_sleeps=0)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,1,p.stderr)
            self.assertIn(b"CreateFileW, Win32 error 3",p.stderr)
            self.assertIn(str(out).encode(),p.stderr)
            self.assertFalse(out.exists())

    def test_windows_host_native_cli_abi(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="native Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source with spaces.bjs"
            out=d/"result with spaces"
            source.write_text('function main(): i32 { print("Windows host mock 🌍"); return 0; }',encoding='utf-8')
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" --target linux-x86_64 -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([out],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,"Windows host mock 🌍\n".encode())

    def test_windows_typed_ir_dump_matches_linux_host(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="native Win mock typed ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs"
            out=d/"host.tir"
            cross=d/"linux.tir"
            source.write_bytes((ROOT/'examples/typed-ir.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" --emit-typed-ir -O0 -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--emit-typed-ir','-O0','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertIn(b"binary mul lhs=i32 rhs=i32 common=i32",out.read_bytes())
            self.assertEqual(out.read_bytes(),cross.read_bytes())
    def test_windows_default_target_snapshot_pe_matches_linux_cross(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="native Win mock PE ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs"
            out=d/"hello.exe"
            cross=d/"cross.exe"
            source.write_text('function main(): i32 { print("Windows"); return 0; }',encoding='utf-8')
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes()[:2],b"MZ")
            self.assertEqual(out.read_bytes(),cross.read_bytes())
    def test_windows_records_snapshot_pe_matches_linux_cross(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="native Win mock PE ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs"
            out=d/"hello.exe"
            cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/records.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes()[:2],b"MZ")
            self.assertEqual(out.read_bytes(),cross.read_bytes())
    def test_windows_aggregates_snapshot_pe_matches_linux_cross(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="native Win mock PE ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs"
            out=d/"hello.exe"
            cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/aggregates.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes()[:2],b"MZ")
            self.assertEqual(out.read_bytes(),cross.read_bytes())
    def test_windows_host_growing_source_ir_image(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="scaling Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"large.bjs"
            out=d/"large.exe"
            cross=d/"cross.exe"
            source.write_text(" "*350000+"function main():i32{let flag:bool=false;let six:i32=6;"+'if(flag){print(six/2);}'*18000+"return 0;}")
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=20)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=20)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertGreater(out.stat().st_size,1048576)
            self.assertEqual(out.read_bytes(),cross.read_bytes())

    def test_windows_scaling_runtime_heap_abi(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="scaling runtime Win mock ") as d:
            d=pathlib.Path(d)
            ir=d/"scaling.ir"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/scaling.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            exe=d/"scaling"
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,(ROOT/'examples/EXPECTED-SCALING.txt').read_bytes(),b""))

    def test_windows_array_runtime_heap_abi(self):
        # Assemble the actual user IR with WINDOWS=1 runtime and Win64
        # heap/output doubles, then link it as ELF for execution on Linux.
        # This validates real generated calls, COW and malloc/free balance,
        # not actual Windows APIs or loading a PE image.
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array Win mock ") as d:
            d=pathlib.Path(d)
            ir=d/"array.ir"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/arrays.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            exe=d/"array"
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-ARRAYS.txt').read_bytes())
            self.assertEqual(p.stderr,b"")
    def test_windows_compiler_host_arrays(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array compiler Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"array.bjs"
            out=d/"array"
            source.write_bytes((ROOT/'examples/arrays.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" --target linux-x86_64 -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([out],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-ARRAYS.txt').read_bytes())

    def test_windows_dynamic_array_runtime_heap_abi(self):
        # Assemble the actual user IR with WINDOWS=1 runtime and Win64
        # heap/output doubles, then link it as ELF for execution on Linux.
        # This validates real generated calls, COW and malloc/free balance,
        # not actual Windows APIs or loading a PE image.
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array Win mock ") as d:
            d=pathlib.Path(d)
            ir=d/"array.ir"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/dynamic-arrays.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            exe=d/"array"
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-DYNAMIC-ARRAYS.txt').read_bytes())
            self.assertEqual(p.stderr,b"")
    def test_windows_compiler_host_dynamic_arrays(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array compiler Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"array.bjs"
            out=d/"array"
            source.write_bytes((ROOT/'examples/dynamic-arrays.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" --target linux-x86_64 -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([out],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-DYNAMIC-ARRAYS.txt').read_bytes())
    def test_windows_record_runtime_heap_abi(self):
        # Assemble the actual user IR with WINDOWS=1 runtime and Win64
        # heap/output doubles, then link it as ELF for execution on Linux.
        # This validates real generated calls, COW and malloc/free balance,
        # not actual Windows APIs or loading a PE image.
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array Win mock ") as d:
            d=pathlib.Path(d)
            ir=d/"array.ir"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/records.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            exe=d/"array"
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-RECORDS.txt').read_bytes())
            self.assertEqual(p.stderr,b"")
    def test_windows_compiler_host_records(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array compiler Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"array.bjs"
            out=d/"array"
            source.write_bytes((ROOT/'examples/records.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" --target linux-x86_64 -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([out],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-RECORDS.txt').read_bytes())
    def test_windows_aggregate_runtime_heap_abi(self):
        # Assemble the actual user IR with WINDOWS=1 runtime and Win64
        # heap/output doubles, then link it as ELF for execution on Linux.
        # This validates real generated calls, COW and malloc/free balance,
        # not actual Windows APIs or loading a PE image.
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array Win mock ") as d:
            d=pathlib.Path(d)
            ir=d/"array.ir"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/aggregates.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            exe=d/"array"
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-AGGREGATES.txt').read_bytes())
            self.assertEqual(p.stderr,b"")
    def test_windows_compiler_host_aggregates(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array compiler Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"array.bjs"
            out=d/"array"
            source.write_bytes((ROOT/'examples/aggregates.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" --target linux-x86_64 -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([out],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-AGGREGATES.txt').read_bytes())

    def test_windows_classes_snapshot_pe_matches_linux_cross(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="native Win mock PE ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs"
            out=d/"hello.exe"
            cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/classes.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes()[:2],b"MZ")
            self.assertEqual(out.read_bytes(),cross.read_bytes())
    def test_windows_class_runtime_heap_abi(self):
        # Assemble the actual user IR with WINDOWS=1 runtime and Win64
        # heap/output doubles, then link it as ELF for execution on Linux.
        # This validates real generated calls, COW and malloc/free balance,
        # not actual Windows APIs or loading a PE image.
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array Win mock ") as d:
            d=pathlib.Path(d)
            ir=d/"array.ir"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/classes.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            exe=d/"array"
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-CLASSES.txt').read_bytes())
            self.assertEqual(p.stderr,b"")
    def test_windows_compiler_host_classes(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="array compiler Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"array.bjs"
            out=d/"array"
            source.write_bytes((ROOT/'examples/classes.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" --target linux-x86_64 -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([out],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(p.stdout,(ROOT/'examples/EXPECTED-CLASSES.txt').read_bytes())

    def test_windows_oop_static_snapshot_byte_identical(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs";out=d/"oop.exe";cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/oop-access-static.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes(),cross.read_bytes())

    def test_windows_oop_static_runtime_heap_balance(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop runtime Win mock ") as d:
            d=pathlib.Path(d);ir=d/"oop.ir";exe=d/"oop"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/oop-access-static.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,(ROOT/'examples/EXPECTED-OOP-ACCESS-STATIC.txt').read_bytes(),b""))

    def test_windows_oop_inheritance_snapshot_byte_identical(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs";out=d/"oop.exe";cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/oop-inheritance.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes(),cross.read_bytes())

    def test_windows_oop_inheritance_runtime_heap_balance(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop runtime Win mock ") as d:
            d=pathlib.Path(d);ir=d/"oop.ir";exe=d/"oop"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/oop-inheritance.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,(ROOT/'examples/EXPECTED-OOP-INHERITANCE.txt').read_bytes(),b""))

    def test_windows_global_bindings_snapshot_byte_identical(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs";out=d/"oop.exe";cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/global-bindings.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes(),cross.read_bytes())

    def test_windows_global_bindings_runtime_heap_balance(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop runtime Win mock ") as d:
            d=pathlib.Path(d);ir=d/"oop.ir";exe=d/"oop"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/global-bindings.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,(ROOT/'examples/EXPECTED-GLOBAL-BINDINGS.txt').read_bytes(),b""))

    def test_windows_inheritance_cycle_guard_heap_balance(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="inheritance heap mock ") as d:
            d=pathlib.Path(d);source=d/"source.bjs";ir=d/"source.ir";exe=d/"program"
            source.write_text("class A{}class B extends A{parent:A=new A();children:A[];}function main():i32{let a=new B();let b=new B();a.parent=b;a.children.push(b);a.children.push(b);print(a.children.length);return 0;}")
            p=subprocess.run([ROOT/'bin/bitjs',source,'--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,b"2\n",b""))

    def test_windows_oop_static_compiler_access_rejection(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop Win access ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs";out=d/"out.exe"
            source.write_text("class C{private static secret:i32;}function main():i32{return C.secret;}")
            out.write_bytes(b"keep")
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,1,p.stderr)
            self.assertIn(b"cannot access private or protected",p.stderr)
            self.assertEqual(out.read_bytes(),b"keep")

    def test_windows_oop_interfaces_snapshot_byte_identical(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs";out=d/"oop.exe";cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/oop-interfaces.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes(),cross.read_bytes())


    def test_windows_oop_interfaces_runtime_heap_balance(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop runtime Win mock ") as d:
            d=pathlib.Path(d);ir=d/"oop.ir";exe=d/"oop"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/oop-interfaces.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,(ROOT/'examples/EXPECTED-OOP-INTERFACES.txt').read_bytes(),b""))


    def test_windows_modules_snapshot_byte_identical(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="module Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=ROOT/'examples/modules/main.bjs';out=d/"modules.exe";cross=d/"cross.exe"
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes(),cross.read_bytes())

    def test_windows_modules_runtime_heap_balance(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="module runtime Win mock ") as d:
            d=pathlib.Path(d);ir=d/"modules.ir";exe=d/"modules"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/modules/main.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,(ROOT/'examples/modules/EXPECTED.txt').read_bytes(),b""))

    def test_windows_generics_snapshot_byte_identical(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"source.bjs";out=d/"oop.exe";cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/generics.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes(),cross.read_bytes())



    def test_windows_generics_runtime_heap_balance(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="oop runtime Win mock ") as d:
            d=pathlib.Path(d);ir=d/"oop.ir";exe=d/"oop"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/generics.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,(ROOT/'examples/EXPECTED-GENERICS.txt').read_bytes(),b""))




    def test_windows_quality_source_host_pe_matches_linux_cross(self):
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="quality Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/"quality.bjs"; out=d/"quality.exe"; cross=d/"cross.exe"
            source.write_bytes((ROOT/'examples/quality.bjs').read_bytes())
            exe=self.build_mock(d,f'"bitjs.exe" "{source}" -o "{out}"')
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([ROOT/'bin/bitjs',source,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(out.read_bytes(),cross.read_bytes())

    def test_windows_quality_scientific_and_context_runtime_heap_balance(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="quality runtime Win mock ") as d:
            d=pathlib.Path(d);ir=d/"quality.ir";exe=d/"quality"
            p=subprocess.run([ROOT/'bin/bitjs',ROOT/'examples/quality.bjs','--emit-ir','-o',ir],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            asm=image_source(TARGETS[1],ir.read_text())
            asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
            assemble(TARGETS[0],asm,exe)
            p=subprocess.run([exe],capture_output=True,timeout=10)
            self.assertEqual((p.returncode,p.stdout,p.stderr),(0,(ROOT/'examples/EXPECTED-QUALITY.txt').read_bytes(),b""))


    def test_windows_fastpath_mock_heap_and_pe(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="fastpath Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/'fastpath.bjs'; out=d/'fastpath.exe'; cross=d/'cross.exe'
            source.write_bytes((ROOT/'examples/array-fastpath.bjs').read_bytes())
            expected=(ROOT/'examples/EXPECTED-ARRAY-FASTPATH.txt').read_bytes()
            for level in ('-O0','-O1'):
                exe=self.build_mock(d,f'"bitjs.exe" "{source}" {level} -o "{out}"')
                r=subprocess.run([exe],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                r=subprocess.run([ROOT/'bin/bitjs',source,level,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                self.assertEqual(out.read_bytes(),cross.read_bytes())
                ir=d/'fastpath.ir'; exe=d/'runtime'
                r=subprocess.run([ROOT/'bin/bitjs',source,level,'--emit-ir','-o',ir],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                asm=image_source(TARGETS[1],ir.read_text())
                asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
                assemble(TARGETS[0],asm,exe)
                r=subprocess.run([exe],capture_output=True,timeout=10)
                self.assertEqual((r.returncode,r.stdout,r.stderr),(0,expected,b""))

    def test_windows_scalar_codegen_mock_heap_and_pe(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="scalar-codegen Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/'scalar-codegen.bjs'; 
            source.write_bytes((ROOT/'examples/scalar-codegen.bjs').read_bytes())
            expected=(ROOT/'examples/EXPECTED-SCALAR-CODEGEN.txt').read_bytes()
            for level in ('-O0','-O1'):
                out=d/f'scalar{level}.exe'; cross=d/f'cross{level}.exe'
                exe=self.build_mock(d,f'"bitjs.exe" "{source}" {level} -o "{out}"')
                r=subprocess.run([exe],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                r=subprocess.run([ROOT/'bin/bitjs',source,level,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                self.assertEqual(out.read_bytes(),cross.read_bytes())
                ir=d/'scalar-codegen.ir'; exe=d/'runtime'
                r=subprocess.run([ROOT/'bin/bitjs',source,level,'--emit-ir','-o',ir],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                asm=image_source(TARGETS[1],ir.read_text())
                asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
                assemble(TARGETS[0],asm,exe)
                r=subprocess.run([exe],capture_output=True,timeout=10)
                self.assertEqual((r.returncode,r.stdout,r.stderr),(0,expected,b""))

    def test_windows_xmm_codegen_mock_heap_and_pe(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="xmm-codegen Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/'xmm-codegen.bjs'; 
            source.write_bytes((ROOT/'examples/xmm-codegen.bjs').read_bytes())
            expected=(ROOT/'examples/EXPECTED-XMM-CODEGEN.txt').read_bytes()
            for level in ('-O0','-O1'):
                out=d/f'xmm{level}.exe'; cross=d/f'cross{level}.exe'
                exe=self.build_mock(d,f'"bitjs.exe" "{source}" {level} -o "{out}"')
                r=subprocess.run([exe],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                r=subprocess.run([ROOT/'bin/bitjs',source,level,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                self.assertEqual(out.read_bytes(),cross.read_bytes())
                ir=d/'xmm-codegen.ir'; exe=d/'runtime'
                r=subprocess.run([ROOT/'bin/bitjs',source,level,'--emit-ir','-o',ir],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                asm=image_source(TARGETS[1],ir.read_text())
                asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
                assemble(TARGETS[0],asm,exe)
                r=subprocess.run([exe],capture_output=True,timeout=10)
                self.assertEqual((r.returncode,r.stdout,r.stderr),(0,expected,b""))

    def test_windows_call_codegen_mock_heap_and_pe(self):
        from fixture_build import assemble, image_source, TARGETS
        with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix="call-codegen Win mock ") as d:
            d=pathlib.Path(d).resolve()
            source=d/'call-codegen.bjs'; 
            source.write_bytes((ROOT/'examples/call-codegen.bjs').read_bytes())
            expected=(ROOT/'examples/EXPECTED-CALL-CODEGEN.txt').read_bytes()
            for level in ('-O0','-O1'):
                out=d/f'call{level}.exe'; cross=d/f'cross{level}.exe'
                exe=self.build_mock(d,f'"bitjs.exe" "{source}" {level} -o "{out}"')
                r=subprocess.run([exe],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                r=subprocess.run([ROOT/'bin/bitjs',source,level,'--target','windows-x86_64','-o',cross],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                self.assertEqual(out.read_bytes(),cross.read_bytes())
                ir=d/'call-codegen.ir'; exe=d/'runtime'
                r=subprocess.run([ROOT/'bin/bitjs',source,level,'--emit-ir','-o',ir],capture_output=True,timeout=10)
                self.assertEqual(r.returncode,0,r.stderr)
                asm=image_source(TARGETS[1],ir.read_text())
                asm+="\n"+(ROOT/'tests/mock_windows_array.s').read_text()+'\n.section .note.GNU-stack,"",@progbits\n'
                assemble(TARGETS[0],asm,exe)
                r=subprocess.run([exe],capture_output=True,timeout=10)
                self.assertEqual((r.returncode,r.stdout,r.stderr),(0,expected,b""))

if __name__=="__main__":unittest.main(verbosity=2)
