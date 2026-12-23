#!/usr/bin/env python3
"""Developer-only benchmark runner. No dependency of the standalone compiler.
Checks all results against independent references; includes start+I/O, excludes compile."""
import argparse, json, math, os, platform, statistics, subprocess, tempfile, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
WIN = os.name == 'nt'
PRIMARY = dict(fib=36, sieve=5_000_000, matrix=256, sort=300_000, mandelbrot=512)
EXTRA = dict(count=50_000_000, sum=50_000_000)
QUICK = dict(fib=20, sieve=10_000, matrix=16, sort=1000, mandelbrot=32, count=10_000, sum=10_000)

def reference(name, n):
    if name == 'count': return f"{n}\n"
    if name == 'sum': return f"{n*(n-1)//2}\n"
    if name == 'fib':
        a,b=0,1
        for _ in range(n): a,b=b,a+b
        return f"{a}\n"
    if name == 'sieve':
        composite=bytearray(n+1)
        for p in range(2,math.isqrt(n)+1):
            if not composite[p]:
                composite[p*p:n+1:p]=b'\1'*((n-p*p)//p+1)
        return f"{n-1-sum(composite)}\n"
    if name == 'sort':
        s=1; a=[]
        for _ in range(n):
            s=s*48271%2147483647; a.append(s%1000000)
        a.sort()
        return f"true\n{sum((i+1)*v for i,v in enumerate(a))}\n"
    if name == 'matrix':
        # All input values are multiples of 1/8; integer arithmetic is exact.
        a=[(t*13+7)%19 for t in range(n*n)]
        b=[(t*17+3)%23 for t in range(n*n)]
        # Sum over the product: independent O(n^2) row/column reduction.
        return f"{sum(sum(a[i*n+k] for i in range(n))*sum(b[k*n+j] for j in range(n)) for k in range(n))}\n"
    if name == 'mandelbrot':
        checksum=0
        for y in range(n):
            cy=-1.25+2.5*y/n
            for x in range(n):
                cx=-2.0+3.0*x/n; zx=zy=0.0; itr=0
                while itr<256:
                    xx=zx*zx; yy=zy*zy
                    if xx+yy>4.0: break
                    xy=zx*zy; zx=xx-yy+cx; zy=xy*2.0+cy; itr+=1
                checksum+=itr
        return f"{checksum}\n"
    raise ValueError(name)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    name='bitjs.exe' if WIN else 'bitjs'
    default_compiler=HERE.parent/'bin'/name
    if not default_compiler.is_file(): default_compiler=HERE.parent/name
    p.add_argument('--compiler',type=Path,default=default_compiler)
    p.add_argument('--cc',default='gcc')
    p.add_argument('--baseline-compiler',type=Path,help='optional previous compiler; run interleaved with current release')
    p.add_argument('--second-baseline-compiler',type=Path,help='optional second historical compiler')
    p.add_argument('--compare-o0',action='store_true',help='also compile current BitJS with -O0')
    p.add_argument('--max-regression',type=float,help='fail after saving results if current median exceeds baseline by this percentage (each primary case)')
    p.add_argument('--runs',type=int,default=9)
    p.add_argument('--quick',action='store_true')
    p.add_argument('--extra',action='store_true')
    p.add_argument('--output',type=Path)
    p.add_argument('--cpu',type=int,help='pin runner and child processes to this CPU on Linux')
    args=p.parse_args()
    if args.runs<1: p.error('--runs must be positive')
    if args.cpu is not None:
        if not hasattr(os,'sched_setaffinity'): p.error('--cpu requires Linux')
        os.sched_setaffinity(0,{args.cpu})
    elif hasattr(os,'sched_getaffinity'):
        os.sched_setaffinity(0,{min(os.sched_getaffinity(0))})
    cases={**PRIMARY,**(EXTRA if args.extra else {})}
    if args.quick: cases={name:QUICK[name] for name in cases}
    compiler=str(args.compiler.resolve())
    version=subprocess.check_output([compiler,'--version'],text=True).strip()
    ccver=subprocess.check_output([args.cc,'--version'],text=True).splitlines()[0]
    baseline=str(args.baseline_compiler.resolve()) if args.baseline_compiler else None
    second=str(args.second_baseline_compiler.resolve()) if args.second_baseline_compiler else None
    if args.max_regression is not None and (not baseline or not math.isfinite(args.max_regression) or args.max_regression<0 or args.quick): p.error('--max-regression requires a baseline, finite nonnegative percent and full-size inputs')
    cpu=platform.processor()
    if Path('/proc/cpuinfo').is_file():
        for line in Path('/proc/cpuinfo').read_text(errors='replace').splitlines():
            if line.startswith('model name'):
                cpu=line.split(':',1)[1].strip()
                break
    meta={'compiler':version,'cc':ccver,'system':platform.platform(),'cpu':cpu,'runs':args.runs,
          'baseline':subprocess.check_output([baseline,'--version'],text=True).strip() if baseline else None,
          'second_baseline':subprocess.check_output([second,'--version'],text=True).strip() if second else None,
          'compare_o0':args.compare_o0,'max_regression_percent':args.max_regression,
          'affinity':sorted(os.sched_getaffinity(0)) if hasattr(os,'sched_getaffinity') else None,
          'inputs':cases,'warmups':1,'timing':'wall time, process launch + stdin/stdout, no compile',
          'c_flags':'-std=c17 -ffp-contract=off -O0/-O2; checked: -O2 -DCHECK_BOUNDS'}
    print(json.dumps(meta,ensure_ascii=False),flush=True)
    rows=[]
    with tempfile.TemporaryDirectory(prefix='bitjs-bench-') as tmp:
        tmp=Path(tmp)
        for name,n in cases.items():
            expected=reference(name,n)
            variants=[('BitJS', [compiler,str(HERE/(name+'.bjs'))]),
                      ('C-O0',[args.cc,'-std=c17','-ffp-contract=off','-O0',str(HERE/(name+'.c'))]),
                      ('C-O2',[args.cc,'-std=c17','-ffp-contract=off','-O2',str(HERE/(name+'.c'))])]
            if baseline:
                variants.append(('BitJS-baseline',[baseline,str(HERE/(name+'.bjs'))]))
            if second:
                variants.append(('BitJS-second-baseline',[second,str(HERE/(name+'.bjs'))]))
            if args.compare_o0:
                variants.append(('BitJS-O0',[compiler,'-O0',str(HERE/(name+'.bjs'))]))
            if name in ('matrix','sieve','sort'):
                variants.append(('C-O2-bounds',[args.cc,'-std=c17','-ffp-contract=off','-O2','-DCHECK_BOUNDS',str(HERE/(name+'.c'))]))
            builds=[]
            for variant,cmd in variants:
                out=tmp/(name+'-'+variant+('.exe' if WIN else ''))
                start=time.perf_counter_ns()
                subprocess.run([*cmd,'-o',str(out)],check=True,timeout=120,capture_output=True)
                compile_ms=(time.perf_counter_ns()-start)/1e6
                builds.append((variant,out,compile_ms,[]))
            # Rotate execution order to reduce systematic warmup/drift bias.
            for run in range(args.runs+1):
                for variant,out,compile_ms,timings in builds[run%len(builds):]+builds[:run%len(builds)]:
                    start=time.perf_counter_ns()
                    r=subprocess.run([str(out)],input=f'{n}\n',text=True,capture_output=True,timeout=120)
                    elapsed=(time.perf_counter_ns()-start)/1e6
                    if r.returncode or r.stdout!=expected or r.stderr:
                        raise RuntimeError(f'{name} {variant}: {r.returncode}, {r.stdout!r}, {r.stderr!r}; expected {expected!r}')
                    if run: timings.append(elapsed)
            for variant,out,compile_ms,timings in builds:
                row=dict(case=name,variant=variant,input=n,median_ms=statistics.median(timings),
                         min_ms=min(timings),max_ms=max(timings),compile_ms=compile_ms,
                         bytes=out.stat().st_size,expected=expected.strip().replace('\n',';'),samples_ms=timings)
                rows.append(row)
                print(f"{name:12} {variant:12} {row['median_ms']:9.3f} ms  {row['bytes']:8} bytes  {row['expected']}",flush=True)
    for variant in ('C-O0','C-O2'):
        ratios=[next(r['median_ms'] for r in rows if r['case']==name and r['variant']=='BitJS')/
                next(r['median_ms'] for r in rows if r['case']==name and r['variant']==variant) for name in PRIMARY]
        print(f'Primary five geometric mean BitJS/{variant}: {math.exp(statistics.mean(map(math.log,ratios))):.3f}x')
    if baseline:
        ratios=[next(r['median_ms'] for r in rows if r['case']==name and r['variant']=='BitJS')/
                next(r['median_ms'] for r in rows if r['case']==name and r['variant']=='BitJS-baseline') for name in PRIMARY]
        print(f'Primary five geometric mean current/baseline: {math.exp(statistics.mean(map(math.log,ratios))):.3f}x')
    for variant in ('BitJS-second-baseline','BitJS-O0'):
        if any(r['variant']==variant for r in rows):
            ratios=[next(r['median_ms'] for r in rows if r['case']==name and r['variant']=='BitJS')/
                    next(r['median_ms'] for r in rows if r['case']==name and r['variant']==variant) for name in PRIMARY]
            print(f'Primary five geometric mean current/{variant}: {math.exp(statistics.mean(map(math.log,ratios))):.3f}x')
    if args.output:
        args.output.write_text(json.dumps({'metadata':meta,'rows':rows},indent=2)+'\n',encoding='utf-8')
    if args.max_regression is not None:
        regressions=[]
        for name in PRIMARY:
            current=next(r['median_ms'] for r in rows if r['case']==name and r['variant']=='BitJS')
            prior=next(r['median_ms'] for r in rows if r['case']==name and r['variant']=='BitJS-baseline')
            if current > prior*(1+args.max_regression/100):
                regressions.append(f'{name}: {(current/prior-1)*100:.2f}%')
        if regressions:
            raise SystemExit('Performance regression threshold exceeded: '+', '.join(regressions))
        print(f'Performance gate passed (maximum {args.max_regression:g}% regression per primary case).')
if __name__=='__main__': main()
