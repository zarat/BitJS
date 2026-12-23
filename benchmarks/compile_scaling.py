#!/usr/bin/env python3
"""Developer-only paired compiler scaling benchmark, with execution validation."""
import argparse, json, os, platform, statistics, subprocess, tempfile, time
from pathlib import Path

def source(kind, n):
    if kind == "locals":
        return ("function main():void{\n" + "".join(f"let v{i}:i32={i};\n" for i in range(n))
                + f"print(v0+v{n-1});\n}}\n")
    if kind == "functions":
        return ("".join(f"function fn{i}():i32{{return {i};}}\n" for i in range(n))
                + f"function main():void{{print(fn0()+fn{n-1}());}}\n")
    raise ValueError(kind)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--compiler", type=Path, default=Path(__file__).resolve().parents[1]/"bin"/("bitjs.exe" if os.name=="nt" else "bitjs"))
    parser.add_argument("--runs",type=int,default=5)
    parser.add_argument("--cpu",type=int)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    if args.runs<1: parser.error("--runs must be positive")
    affinity=None
    if hasattr(os,"sched_getaffinity"):
        cpu=args.cpu if args.cpu is not None else min(os.sched_getaffinity(0))
        os.sched_setaffinity(0,{cpu}); affinity=[cpu]
    elif args.cpu is not None: parser.error("--cpu requires Linux affinity")
    compilers=[args.baseline.resolve(),args.compiler.resolve()]
    env={**os.environ,"PATH":""}
    versions=[subprocess.check_output([p,"--version"],env=env,text=True).strip() for p in compilers]
    result={"platform":platform.platform(),"affinity":affinity,"versions":versions,"runs":args.runs,
            "timing":"compile wall time only (-O1/default); one warmup, alternating order; every executable checked independently",
            "results":[]}
    with tempfile.TemporaryDirectory() as d:
        path=Path(d)/"generated.bjs"
        for kind,sizes in (("locals",(500,4500,8500,12500,16000)),("functions",(500,1500,3000,5000))):
            for n in sizes:
                path.write_text(source(kind,n),encoding="utf-8")
                samples=[[],[]]
                for round in range(args.runs+1):
                    for i in ((0,1) if round%2==0 else (1,0)):
                        exe=Path(d)/(f"out{i}.exe" if os.name=="nt" else f"out{i}")
                        t=time.perf_counter_ns()
                        p=subprocess.run([compilers[i],path,"-o",exe],capture_output=True,env=env,timeout=120)
                        ms=(time.perf_counter_ns()-t)/1e6
                        if p.returncode: raise RuntimeError(p.stderr.decode(errors="replace"))
                        run=subprocess.run([exe],capture_output=True,timeout=10)
                        expected=f"{n-1}\n".encode()
                        if (run.returncode,run.stdout.replace(b"\r\n",b"\n"),run.stderr)!=(0,expected,b""):
                            raise RuntimeError((kind,n,i,run.returncode,run.stdout,run.stderr))
                        if round: samples[i].append(ms)
                med=[statistics.median(v) for v in samples]
                row={"kind":kind,"count":n,"baseline_ms":med[0],"current_ms":med[1],
                     "speedup":med[0]/med[1],"samples_ms":samples}
                result["results"].append(row)
                print(f"{kind:9} {n:6}  {med[0]:10.3f} ms  {med[1]:10.3f} ms  {med[0]/med[1]:6.2f}x",flush=True)
    args.output.write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
if __name__=="__main__": main()
