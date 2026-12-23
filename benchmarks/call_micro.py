#!/usr/bin/env python3
"""Independent oracle, paired tiny-call workload; not part of original suite."""
import argparse, json, os, platform, statistics, subprocess, tempfile, time
from pathlib import Path
HERE=Path(__file__).resolve().parent
def squares(n): return n*(n-1)*(2*n-1)//6
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--baseline",required=True,type=Path)
    p.add_argument("--compiler",type=Path,default=HERE.parent/"bin"/("bitjs.exe" if os.name=="nt" else "bitjs"))
    p.add_argument("--runs",type=int,default=9)
    p.add_argument("--n",type=int,default=20000000)
    p.add_argument("--output",required=True,type=Path)
    p.add_argument("--cc",default="gcc")
    a=p.parse_args()
    if a.runs<1 or not 1<=a.n<=100000000:p.error("runs >= 1, n 1..100000000")
    if hasattr(os,"sched_getaffinity"):os.sched_setaffinity(0,{min(os.sched_getaffinity(0))})
    curr,base=a.compiler.resolve(),a.baseline.resolve()
    data={"platform":platform.platform(),"affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None,"n":a.n,"runs":a.runs,
          "versions":[subprocess.check_output([p,"--version"],text=True).strip() for p in (base,curr)],
          "c_version":subprocess.check_output([a.cc,"--version"],text=True).splitlines()[0],
          "warmups":1,"timing":"process start and IO included; compile excluded; rotated order"}
    n=a.n
    expected=f"{n*(n+1)//2+(n//1024)*squares(1024)+squares(n%1024)}\n".encode()
    src=HERE/"micro-calls"/"calls.bjs"; c=src.with_suffix(".c")
    with tempfile.TemporaryDirectory() as d:
        variants=[("BitJS-prev-O1",[base,src,"-O1"]),("BitJS-O1",[curr,src,"-O1"]),("BitJS-O0",[curr,src,"-O0"]),("C-O0",[a.cc,c,"-std=c17","-O0"]),("C-O2",[a.cc,c,"-std=c17","-O2"])]
        bins=[]; results=[]
        for i,(name,cmd) in enumerate(variants):
            f=Path(d)/f"p{i}.exe"
            subprocess.run([*cmd,"-o",f],capture_output=True,check=True,timeout=60)
            bins.append(f); results.append({"variant":name,"bytes":f.stat().st_size,"samples_ms":[]})
        for round in range(a.runs+1):
            start=round%len(bins)
            for i in list(range(start,len(bins)))+list(range(start)):
                t=time.perf_counter_ns()
                r=subprocess.run([bins[i]],input=f"{n}\n".encode(),capture_output=True,timeout=60)
                ms=(time.perf_counter_ns()-t)/1e6
                assert (r.returncode,r.stdout.replace(b"\r\n",b"\n"),r.stderr)==(0,expected,b""),(i,r)
                if round:results[i]["samples_ms"].append(ms)
        for row in results:
            row["median_ms"]=statistics.median(row["samples_ms"])
            print(f"{row['variant']:15s} {row['median_ms']:10.3f} ms  {row['bytes']} bytes",flush=True)
    data["expected"]=expected.decode().strip();data["rows"]=results
    a.output.write_text(json.dumps(data,indent=2)+"\n")
    print("All measured checksums correct:",data["expected"])
if __name__=="__main__":main()
