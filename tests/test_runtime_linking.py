#!/usr/bin/env python3
"""Independent graph/byte/relocation/import oracle for native runtime linking."""
from pathlib import Path
import os, re, struct, tempfile, subprocess, unittest
import test_native_backend as native_backend
ROOT = Path(__file__).resolve().parents[1]
WIN = os.name == 'nt'
COMPILER = ROOT/'bin'/('bitjs.exe' if WIN else 'bitjs')
TARGETS = ('linux-x86_64', 'windows-x86_64')
EXPORTS = re.findall(r'^NATIVE_API (\w+)$',(ROOT/'runtime/native_exports.inc').read_text(),re.M)
IMPORTS = (ROOT/'runtime/kernel32.def').read_text().splitlines()[2:]
IMPORTS = [s.strip() for s in IMPORTS]

def u32(raw,at): return struct.unpack_from('<I',raw,at)[0]
def i32(raw,at): return struct.unpack_from('<i',raw,at)[0]
def pe_sections(raw):
    pe=u32(raw,60); opt=pe+24
    count,=struct.unpack_from('<H',raw,pe+6); opts,=struct.unpack_from('<H',raw,pe+20)
    rows=[]
    for i in range(count):
        h=opt+opts+40*i
        name=raw[h:h+8].rstrip(b'\0')
        vs,va,rs,off=struct.unpack_from('<IIII',raw,h+8)
        rows.append((name,vs,va,rs,off))
    return opt,rows

def imports(raw):
    opt,rows=pe_sections(raw)
    def off(addr):
        return next(f+addr-va for _,vs,va,rs,f in rows if va<=addr<va+rs)
    def cstring(addr):
        x=off(addr);return raw[x:raw.index(b'\0',x)].decode('ascii')
    desc,size=struct.unpack_from('<II',raw,opt+120)
    ilt,stamp,chain,dll,iat=struct.unpack_from('<IIIII',raw,off(desc))
    assert stamp==chain==0 and cstring(dll).lower()=='kernel32.dll'
    assert raw[off(desc)+20:off(desc)+40]==bytes(20)
    names={}
    for i in range(32):
        hintname=struct.unpack_from('<Q',raw,off(ilt)+i*8)[0]
        assert hintname==struct.unpack_from('<Q',raw,off(iat)+i*8)[0]
        if hintname==0:break
        names[cstring(hintname+2)]=iat+i*8
    else: raise AssertionError('missing ILT/IAT terminator')
    iat_dir,iat_size=struct.unpack_from('<II',raw,opt+208)
    assert iat_dir==iat and iat_size==(len(names)+1)*8
    return names

def text_info(raw):
    if raw[:4]==b'\x7fELF':
        entry,phoff=struct.unpack_from('<QQ',raw,24)
        count=struct.unpack_from('<H',raw,56)[0]
        for i in range(count):
            typ,flags,off,va,_,fs,ms,_=struct.unpack_from('<IIQQQQQQ',raw,phoff+56*i)
            if typ==1 and va<=entry<va+fs:
                assert flags==5 and off+fs<=len(raw)
                return entry,off+entry-va,fs-(entry-va)
    else:
        opt,rows=pe_sections(raw);entry=u32(raw,opt+16)
        for name,vs,va,rs,off in rows:
            if name==b'.text':
                assert va==entry and off+rs<=len(raw)
                return entry,off,min(vs,rs)
    raise AssertionError('no entry text')

def runtime_exports(raw):
    entry,start,size=text_info(raw)
    assert raw[start]==0xe9
    table=struct.unpack_from('<'+'i'*len(EXPORTS),raw,start+5)
    assert all(not x or 0<x<size for x in table)
    return table

def metadata(target):
    fmt='pe' if target==TARGETS[1] else 'elf'
    local=ROOT/'build/native'/target/'runtime-meta.inc'
    # Windows compiler uses the checked-in textual snapshot. Linux uses
    # freshly generated manifest from GNU tools.
    if not WIN and local.exists():text=local.read_text()
    else:text=(ROOT/'runtime/native_templates.inc').read_text()
    text=text.split('nb_'+fmt+'_link_meta:\n',1)[1]
    lines=[]
    for line in text.splitlines():
        if line.startswith('nb_') or line.startswith('.balign'):break
        if line.lstrip().startswith('.long '):
            lines.append([int(x) for x in line.split('.long ',1)[1].split('#')[0].strip().split(',')])
    np,ne,nr,ni=lines[0]
    assert ne==len(EXPORTS) and ni==len(IMPORTS)
    parts=lines[1:1+np];export_map=[r[0] for r in lines[1+np:1+np+ne]]
    relocs=lines[1+np+ne:1+np+ne+nr]
    assert len(relocs)==nr
    return parts,export_map,relocs

class RuntimeLinking(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup)
        self.d=Path(self.temp.name);self.env={**os.environ,'PATH':''};self.serial=0
    def compile(self, source, target, opt):
        self.serial+=1
        out=self.d/(str(self.serial)+('.exe' if target==TARGETS[1] else ''))
        r=subprocess.run([COMPILER,source,opt,'--target',target,'-o',out],env=self.env,capture_output=True,timeout=20)
        self.assertEqual(r.returncode,0,r.stderr)
        raw=out.read_bytes()
        if target==TARGETS[1]:native_backend.NativeBackend.verify_pe_layout(self,raw)
        return out,raw
    def roots(self,source):
        out=self.d/'output.ir'
        r=subprocess.run([COMPILER,source,'-O1','--emit-ir','-o',out],env=self.env,capture_output=True,timeout=10)
        self.assertEqual(r.returncode,0,r.stderr)
        return set(re.findall(r'\b(bjs_\w+)\b',out.read_text())) & set(EXPORTS)
    def check_link(self,source,target,full,small):
        parts,emap,relocs=metadata(target)
        roots=self.roots(source)
        todo=[0]+[emap[EXPORTS.index(s)] for s in roots]
        live=set();needed=set()
        while todo:
            p=todo.pop()
            if p in live:continue
            live.add(p)
            _,_,_,start,count=parts[p]
            for off,dst in relocs[start:start+count]:
                if dst>=0:todo.append(dst)
                elif dst<-1:needed.add(IMPORTS[-dst-2])
        full_entry,full_off,full_size=text_info(full);entry,off,size=text_info(small)
        self.assertEqual(entry,full_entry)
        full_exports=runtime_exports(full);actual=runtime_exports(small)
        self.assertTrue(all(full_exports))
        packed=bytearray();new={}
        for p,(old,length,alignment,_,_) in enumerate(parts):
            if p not in live:continue
            packed.extend(bytes((-len(packed))%alignment));new[p]=len(packed)
            packed.extend(full[full_off+old:full_off+old+length])
        expected=[full_exports[i]+new[p]-parts[p][0] if p in live else 0 for i,p in enumerate(emap)]
        self.assertEqual(list(actual),expected)
        if target==TARGETS[1]:
            actual_imports=imports(small);self.assertEqual(set(actual_imports),needed)
            self.assertEqual(set(imports(full)),set(IMPORTS))
        else:
            self.assertFalse(needed);actual_imports={}
        # Compare *every* retained byte against independently re-linked full
        # image. This checks all PC32 edges and import/IAT targets, not merely
        # public export addresses or program output.
        for p in live:
            old,length,_,first,count=parts[p]
            for rel,dst in relocs[first:first+count]:
                pos=new[p]+rel
                if dst<-1:disp=actual_imports[IMPORTS[-dst-2]]-(entry+pos+4)
                else:
                    disp=i32(full,full_off+old+rel)+old-new[p]
                    if dst>=0:disp+=new[dst]-parts[dst][0]
                struct.pack_into('<i',packed,pos,disp)
        for i,x in enumerate(expected):struct.pack_into('<i',packed,5+4*i,x)
        self.assertLessEqual(len(packed),size)
        self.assertEqual(small[off:off+len(packed)],packed)
        self.assertFalse(any(small[off+len(packed):off+size]))
        return {name for name,x in zip(EXPORTS,actual) if x},needed,len(live)
    def verify_case(self,source,expected,stdin=None,status=0,must=(),must_not=()):
        for target in TARGETS:
            full_out,full=self.compile(source,target,'-O0')
            small_out,small=self.compile(source,target,'-O1')
            present,needed,n=self.check_link(source,target,full,small)
            self.assertTrue(set(must)<=present,(must,present));self.assertFalse(set(must_not)&present)
            self.assertLess(n,len(metadata(target)[0]))
            # Full Unicode casing can occupy most of the text pages; other
            # functions still disappear even when PE page rounding hides it.
            self.assertLessEqual(len(small),len(full))
            if (target==TARGETS[1])==WIN:
                for executable in (full_out,small_out):
                    r=subprocess.run([executable],env=self.env,input=stdin,capture_output=True,timeout=10)
                    self.assertEqual(r.returncode,status,r.stderr);self.assertEqual(r.stdout,expected)
                    if status:self.assertIn(b'BitJS runtime error:',r.stderr)
    def test_examples(self):
        for suffix in ('','-text','-aggregate','-unicode'):
            with self.subTest(suffix=suffix):
                source=ROOT/'examples'/('runtime-linking'+suffix+'.bjs')
                expected=(ROOT/'examples'/('EXPECTED-RUNTIME-LINKING'+suffix.upper()+'.txt')).read_bytes()
                self.verify_case(source,expected)
    def source(self,text):
        p=self.d/'program.bjs';p.write_text(text,encoding='utf-8');return p
    def test_minimal_excludes_input_heap_and_unicode(self):
        source=ROOT/'examples/runtime-linking.bjs'
        self.verify_case(source,b'42\n',must=('bjs_print_int',),must_not=('bjs_read_int','bjs_array_empty','bjs_record_new','bjs_string_lower','bjs_print_f64','bjs_static_alloc'))
        _,raw=self.compile(source,TARGETS[1],'-O1')
        self.assertEqual(set(imports(raw)),{'ExitProcess','GetStdHandle','WriteFile','GetConsoleMode','MultiByteToWideChar','WriteConsoleW'})
    def test_scalar_io_global_and_float(self):
        self.verify_case(self.source('let g:i64=5; function main():void { print(readInt()+g); print(cast<i64>(readFloat())); print(eof()); }'),b'12\n3\ntrue\n',b'7\n3.75\n',must=('bjs_read_int','bjs_read_float','bjs_static_alloc'),must_not=('bjs_string_lower','bjs_record_new'))
    def test_runtime_traps_survive(self):
        for source,status in (
            ('function main():void { let x=readInt(); print(10/x); }',70),
            ('function main():void { let s=read(); print(s[4]); }',72),
            ('function main():void { let a:i32[]=[1]; print(a[4]); }',80)):
            with self.subTest(status=status):self.verify_case(self.source(source),b'',b'0\n',status)
    def test_unused_emitted_function_conservatively_keeps_casing(self):
        self.verify_case(self.source('function unused(s:string):string { return s.toLowerCase(); } function main():void { print(42); }'),b'42\n',must=('bjs_string_lower',),must_not=('bjs_read_int','bjs_print_f64'))
    def test_default_is_optimized(self):
        src=ROOT/'examples/runtime-linking.bjs';out=self.d/('default.exe' if WIN else 'default')
        r=subprocess.run([COMPILER,src,'-o',out],env=self.env,capture_output=True,timeout=10);self.assertEqual(r.returncode,0,r.stderr)
        _,expected=self.compile(src,TARGETS[int(WIN)],'-O1')
        self.assertEqual(out.read_bytes(),expected)
    def test_all_examples_link_oracle(self):
        paths=sorted((ROOT/'examples').glob('*.bjs'))+[ROOT/'examples/modules/main.bjs']+sorted((ROOT/'benchmarks').glob('*.bjs'))
        for source in paths:
            for target in TARGETS:
                with self.subTest(source=source.name,target=target):
                    _,full=self.compile(source,target,'-O0');_,small=self.compile(source,target,'-O1')
                    self.check_link(source,target,full,small)
if __name__=='__main__':unittest.main()
