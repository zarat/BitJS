#!/usr/bin/env python3
"""Compare complete compiler-produced executables against a baseline.

Both target formats and O0/O1; no timing is inferred from hashes.
No execution of cross-target images. The separate runtime gates validate output.
"""
import argparse, hashlib, json, os, subprocess, tempfile
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--baseline",required=True,type=Path)
    p.add_argument("--compiler",type=Path,default=ROOT/"bin"/("bitjs.exe" if os.name=="nt" else "bitjs"))
    p.add_argument("--output",required=True,type=Path)
    p.add_argument("--exclude",action="append",default=[],help="exclude source basename unsupported by baseline")
    p.add_argument("--allow-o1-differences",action="store_true",help="require O0 byte identity, report but allow intentional O1 changes")
    p.add_argument("--allow-layout-differences",action="store_true",help="allow new runtime layout in both O-stages, require byte-identical emitted user IR")
    a=p.parse_args()
    compilers=[a.baseline.resolve(),a.compiler.resolve()]
    env={**os.environ,"PATH":""}
    versions=[subprocess.check_output([c,"--version"],env=env,text=True).strip() for c in compilers]
    sources=sorted((ROOT/"benchmarks").glob("*.bjs"))+sorted((ROOT/"examples").glob("*.bjs"))+[ROOT/"examples/modules/main.bjs"]
    rows=[]
    ir_rows=[]
    with tempfile.TemporaryDirectory() as d:
        for src in sources:
            if src.name in a.exclude: continue
            for opt in ("-O0","-O1"):
                if a.allow_layout_differences:
                    dumps=[]
                    for idx,compiler in enumerate(compilers):
                        out=Path(d)/f"ir{idx}"
                        subprocess.run([compiler,opt,src,"--emit-ir","-o",out],env=env,check=True,capture_output=True,timeout=60)
                        dumps.append(out.read_bytes())
                    ir_rows.append({"source":str(src.relative_to(ROOT)),"opt":opt,"identical":dumps[0]==dumps[1]})
                for target in ("linux-x86_64","windows-x86_64"):
                    images=[]
                    for idx,compiler in enumerate(compilers):
                        out=Path(d)/f"out{idx}"
                        subprocess.run([compiler,opt,src,"--target",target,"-o",out],env=env,check=True,capture_output=True,timeout=60)
                        images.append(out.read_bytes())
                    same=images[0]==images[1]
                    row={"source":str(src.relative_to(ROOT)),"opt":opt,"target":target,
                         "identical":same,"bytes":[len(x) for x in images],
                         "sha256":[hashlib.sha256(x).hexdigest() for x in images]}
                    rows.append(row)
                    print(row["source"],opt,target,"IDENTICAL" if same else "DIFFERENT")
    a.output.write_text(json.dumps({"versions":versions,"rows":rows,"ir_rows":ir_rows},indent=2)+"\n")
    n=sum(r["identical"] for r in rows)
    print(f"{n}/{len(rows)} byte-identical complete images")
    if a.allow_layout_differences:
        count=sum(r["identical"] for r in ir_rows)
        print(f"User IR identity gate: {count}/{len(ir_rows)}")
        if count!=len(ir_rows):raise SystemExit(1)
    elif a.allow_o1_differences:
        o0=[r for r in rows if r["opt"]=="-O0"]
        unchanged=sum(r["identical"] for r in o0)
        print(f"O0 identity gate: {unchanged}/{len(o0)}")
        if unchanged!=len(o0):raise SystemExit(1)
    elif n!=len(rows):raise SystemExit(1)
if __name__=="__main__":main()
