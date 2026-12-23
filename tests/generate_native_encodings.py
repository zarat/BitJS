#!/usr/bin/env python3
"""Developer-only regeneration/check of the reviewed fixed opcode manifest.

The checked-in instruction strings are the manifest. Do NOT scrape E fragments:
hybrid IR diagnostics and dynamically emitted operands are not instructions.
GNU binutils are optional maintenance tools, never called during translation.
For a new fixed instruction add its exact .asciz string and a .byte placeholder
to src/native_encodings.inc, then run this script. Use --check for CI.
"""
import argparse
import pathlib
import re
import subprocess
import tempfile

ROOT=pathlib.Path(__file__).resolve().parents[1]
TABLE=ROOT/'src/native_encodings.inc'

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true",help="verify exact bytes without editing the table")
    args=parser.parse_args()
    text=TABLE.read_text()
    pattern=re.compile(r'^    \.asciz "([^"\n]+)"\n    \.byte ([^\n]+)$',re.M)
    entries=list(pattern.finditer(text))
    assert entries and len({m[1] for m in entries})==len(entries), "duplicate or missing fixed opcode"
    instructions=[m[1] for m in entries]
    with tempfile.TemporaryDirectory() as d:
        p=pathlib.Path(d)
        source='.intel_syntax noprefix\n.text\n'+''.join(
            f'.global op{i}\nop{i}:\n {l}\n' for i,l in enumerate(instructions))+'.global opend\nopend:\n'
        (p/'op.s').write_text(source)
        subprocess.run(['as','--64','-o',p/'op.o',p/'op.s'],check=True)
        subprocess.run(['objcopy','-O','binary','-j','.text',p/'op.o',p/'op.bin'],check=True)
        assert not subprocess.check_output(['nm','-u',p/'op.o']).strip(), 'unresolved symbol in fixed encodings'
        symbols={n:int(a,16) for a,t,n in (l.split() for l in subprocess.check_output(['nm','--defined-only',p/'op.o'],text=True).splitlines())}
        raw=(p/'op.bin').read_bytes()
    output=[]; end=0; mismatches=[]
    for i,m in enumerate(entries):
        b=raw[symbols[f'op{i}']:symbols[f'op{i+1}' if i+1<len(entries) else 'opend']]
        assert 1<=len(b)<=15,(m[1],b)
        expect=[len(b),*b]
        actual=[int(x,0) for x in m[2].split(',')]
        if expect!=actual: mismatches.append(m[1])
        output.append(text[end:m.start()]+f'    .asciz "{m[1]}"\n    .byte '+str(len(b))+','+','.join(hex(x) for x in b))
        end=m.end()
    output.append(text[end:])
    if args.check:
        if mismatches:
            raise SystemExit("Opcode mismatch: "+", ".join(mismatches))
        print(f"{len(entries)} fixed instruction encodings verified against GNU as")
    else:
        TABLE.write_text(''.join(output))
        print(f"{len(entries)} fixed instruction encodings regenerated ({len(mismatches)} changed)")
if __name__=="__main__": main()
