#!/usr/bin/env python3
"""Execute actual compact PE bytes with redirected Win64 ABI mocks on Linux."""
from pathlib import Path
import os, shutil, subprocess, sys, tempfile, unittest
ROOT=Path(__file__).resolve().parents[1]
@unittest.skipUnless(sys.platform.startswith('linux') and shutil.which('gcc'),'Linux x86-64 GCC fixture')
class LinkedPE(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.temp.cleanup)
        cls.d=Path(cls.temp.name);cls.runner=cls.d/'pe-fixture'
        subprocess.run(['gcc','-std=c17','-Wall','-Wextra','-O2',ROOT/'tests/mock_linked_pe.c','-o',cls.runner],check=True)
    def run_pair(self,src,expected,stdin=None,status=0):
        for opt in ('-O0','-O1'):
            out=self.d/('test-'+opt+'.exe')
            p=subprocess.run([ROOT/'bin/bitjs',src,opt,'--target','windows-x86_64','-o',out],capture_output=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            p=subprocess.run([self.runner,out],input=stdin,capture_output=True,timeout=10)
            self.assertEqual(p.returncode,status,p.stderr);self.assertEqual(p.stdout,expected)
            if status:self.assertIn(b'BitJS runtime error:',p.stderr)
            else:self.assertEqual(p.stderr,b'')
    def test_examples(self):
        for name in ('runtime-linking','runtime-linking-text','runtime-linking-aggregate','runtime-linking-unicode','call-codegen','oop-interfaces','oop-inheritance','generics','array-fastpath','global-bindings','constant-folding','xmm-codegen','overloads'):
            with self.subTest(name=name):self.run_pair(ROOT/'examples'/f'{name}.bjs',(ROOT/'examples'/f'EXPECTED-{name.upper()}.txt').read_bytes())
    def test_redirected_input_output(self):
        self.run_pair(ROOT/'tests/smoke.bjs',(ROOT/'tests/smoke-expected.txt').read_bytes(),(ROOT/'tests/smoke-input.txt').read_bytes())
        expected=(ROOT/'examples/EXPECTED-0.0.4.txt').read_bytes().splitlines()[1]+b'\n'
        self.run_pair(ROOT/'examples/input.bjs',expected,(ROOT/'examples/INPUT-0.0.4.txt').read_bytes())
    def test_error_path(self):
        src=self.d/'trap.bjs';src.write_text('function main():void { let x=readInt(); print(10/x); }')
        self.run_pair(src,b'',b'0\n',70)
if __name__=='__main__':unittest.main()
