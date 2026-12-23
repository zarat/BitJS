#!/usr/bin/env python3
"""Developer-only synthetic folding microbenchmark; not general workload."""
import argparse, json, os, platform, statistics, subprocess, tempfile, time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--baseline",type=Path,required=True)
    p.add_argument("--compiler",type=Path,default=ROOT/"bin"/("bitjs.exe" if os.name=="nt" else "bitjs"))
    p.add_argument("--runs",type=int,default=9)
    p.add_argument("--output",type=Path,required=True)
    a=p.parse_args()
    if a.runs<1:p.error("runs must be positive")
    affinity=None
    if hasattr(os,"sched_getaffinity"):
        cpu=min(os.sched_getaffinity(0));os.sched_setaffinity(0,{cpu});affinity=[cpu]
    compilers=[a.baseline.resolve(),a.compiler.resolve()]
    env={**os.environ,"PATH":""}
    expected=str(50000000*((1+2*3)*(4+5)-6+(7<<3))).encode()+b"\n"
    rows=[]
    with tempfile.TemporaryDirectory() as d:
        variants=[]
        for i,c in enumerate(compilers):
            for level in ("-O0","-O1"):
                exe=Path(d)/f"out{i}{level}{'.exe' if os.name=='nt' else ''}"
                subprocess.run([c,level,ROOT/"benchmarks/micro-folding/loop.bjs","-o",exe],check=True,capture_output=True,env=env)
                row={"version":subprocess.check_output([c,"--version"],env=env,text=True).strip(),"opt":level,"bytes":exe.stat().st_size,"samples_ms":[]}
                rows.append(row);variants.append((exe,row))
        for round in range(a.runs+1):
            order=variants[round%len(variants):]+variants[:round%len(variants)]
            for exe,row in order:
                t=time.perf_counter_ns()
                r=subprocess.run([exe],capture_output=True,timeout=30)
                elapsed=(time.perf_counter_ns()-t)/1e6
                if (r.returncode,r.stdout.replace(b"\r\n",b"\n"),r.stderr)!=(0,expected,b""):
                    raise RuntimeError((r.returncode,r.stdout,r.stderr))
                if round:row["samples_ms"].append(elapsed)
        for row in rows:
            row["median_ms"]=statistics.median(row["samples_ms"])
            print(row["version"],row["opt"],f'{row["median_ms"]:.3f} ms',row["bytes"],"bytes")
    a.output.write_text(json.dumps({"platform":platform.platform(),"affinity":affinity,"runs":a.runs,"warmups":1,"expected":expected.decode().strip(),"rows":rows},indent=2)+"\n")
if __name__=="__main__":main()
