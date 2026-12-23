# BitJS 0.0.22 – Benchmarkbericht

## Laufzeit – unveränderte Originalprogramme

AMD EPYC 9V74, Linux x86-64, GCC 14.2.0; CPU 0, ein Warmup, 15 Messungen pro Variante, rotierend, Median in Millisekunden. 0.0.21 und 0.0.19 jeweils direkt aus den früheren Release-Compilern; Standardstufe O1 (0.0.19 ohne Optimierungsstufe). Gleiche Originalquellen, Eingaben und Referenzprüfungen wie 0.0.21. Zeit inklusive Prozessstart und I/O, ohne Kompilierzeit. Keine realen Windows-Laufzeitmessungen.

| Fall | Eingabe | 0.0.19 | 0.0.21 O1 | 0.0.22 O1 | 0.0.22 O0 | C O0 | C O2 | Änderung vs 0.0.21 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 178.797 | 147.844 | 144.558 | 177.939 | 82.676 | 23.471 | -2.22% |
| sieve | 5000000 | 192.129 | 42.060 | 42.795 | 207.542 | 22.319 | 8.839 | +1.75% |
| matrix | 256 | 324.775 | 82.180 | 81.468 | 342.408 | 65.483 | 40.502 | -0.87% |
| sort | 300000 | 313.049 | 72.539 | 71.461 | 319.678 | 30.977 | 21.699 | -1.49% |
| mandelbrot | 512 | 166.980 | 167.281 | 167.857 | 163.557 | 129.872 | 50.779 | +0.34% |
| count | 50000000 | 54.070 | 44.342 | 45.083 | 53.569 | 35.552 | 2.004 | +1.67% |
| sum | 50000000 | 95.723 | 74.516 | 74.209 | 95.115 | 53.782 | 16.291 | -0.41% |

**Gate bestanden**: maximal +5 % Einzelregression gegenüber 0.0.21 bei den fünf Hauptfällen. Geometrisches Mittel 0.995× Laufzeit vs 0.0.21, 0.401× vs 0.0.19 (ca. 2.49× schneller), 1.656× vs C-O0 und 3.656× vs C-O2. Alle 675 gemessenen Ausführungen plus 45 Warmups bestanden die unabhängige Ergebnisprüfung. Extras count/sum werden mitgemessen, aber nicht für den Hauptgate verwendet. C-O2-Bounds-Messungen und alle Einzelwerte in benchmarks/gate-0.0.22.json.

**Fehlgeschlagene Vorstufen bleiben dokumentiert.** Erster Gate: Fibonacci +8,67 %. Der erzeugte ASM-IR war byteidentisch zu 0.0.21, die Runtime-Funktion bjs_stack_probe durch neuen Runtime-Export/Cold-Code anders positioniert. Gepaarte isolierte Probe-Messungen zeigten reproduzierbare Verlangsamung. 64-Byte-Ausrichtung reduzierte diese; zweiter Gate dennoch Fibonacci +6,80 % (parallel zu Regressionstests). Der direkte kleine Stackprobe-Pfad plus Ausrichtung wurde abschließend ohne parallel gestartete Tests mit 15 Durchläufen je Variante geprüft. Beide abgelehnten Gates und Rohdaten sind enthalten. Ausrichtung ist ein plausibler nachgewiesener Einflussfaktor, nicht der Beweis, dass jede Restschwankung alleine darauf zurückgeht.

## Kompilierzeit – Skalierung

Eigener zusätzlicher Benchmark auf derselben Linux-Maschine CPU 2 (separat von Regressionstests auf CPU 1). Fünf Messungen pro Compiler, abwechselnde Reihenfolge, ein Warmup, frische Programme; Ausgabe jeder erzeugten Datei unabhängig kontrolliert. Zeit beinhaltet Dateilesen, Parsing, Hash-Suche, Codegen, Encoder, Ausgabe; reine Lookup-Zeit wird nicht isoliert gemessen.

| Deklarationsart | Anzahl | 0.0.21 (ms) | 0.0.22 (ms) | Speedup |
|---|---:|---:|---:|---:|
| locals | 500 | 7.497 | 5.799 | 1.29× |
| locals | 4500 | 52.916 | 41.271 | 1.28× |
| locals | 8500 | 124.730 | 71.655 | 1.74× |
| locals | 12500 | 227.352 | 118.174 | 1.92× |
| locals | 16000 | 300.569 | 143.330 | 2.10× |
| functions | 500 | 10.532 | 10.746 | 0.98× |
| functions | 1500 | 32.745 | 32.386 | 1.01× |
| functions | 3000 | 73.293 | 68.061 | 1.08× |
| functions | 5000 | 148.673 | 144.659 | 1.03× |

Die lokale Symbolauflösung gewinnt deutlich bei großen Eingaben (16.000 Locals ca. 2,10×). Funktionstest weniger ausgeprägt: übrige Compilerarbeit, zusätzlicher Deklarationsscan und Encoder bleiben relevant. Keine pauschale Beschleunigung kleiner Programme; 500 Funktionen minimal langsamer in diesem Lauf. Der frühere reine Hash-Zwischenstand und alle Rohmesswerte sind ebenfalls enthalten. Der Test erzeugt 9 Quellen; je 2 Compiler × (1+5) Durchläufe = 108 erfolgreiche, verifizierte Kompilationen und Ausführungen im abschließenden Lauf.

## Reproduzieren

Linux:
```sh
./tools/build-native.sh
python3 benchmarks/run.py --runs 15 --baseline-compiler /pfad/0.0.21/bitjs --second-baseline-compiler /pfad/0.0.19/bitjs --compare-o0 --extra --max-regression 5 --output benchmarks/local.json
python3 benchmarks/compile_scaling.py --baseline /pfad/0.0.21/bitjs --runs 5 --output benchmarks/local-scaling.json
```

Windows CMD:
```cmd
tools\build-native.cmd
python benchmarks\run.py --runs 15 --baseline-compiler C:\pfad\0.0.21\bitjs.exe --second-baseline-compiler C:\pfad\0.0.19\bitjs.exe --compare-o0 --extra --max-regression 5 --output benchmarks\local.json
python benchmarks\compile_scaling.py --baseline C:\pfad\0.0.21\bitjs.exe --runs 5 --output benchmarks\local-scaling.json
```

Python und GCC sind nur für optionale Tests/Benchmarks nötig, nicht zur Benutzung der eigenständigen Compilerdatei. Vergleich auf eigenem Rechner wiederholen; 5 % sind eine Testtoleranz, keine Laufzeitgarantie. Windows-Binärdateien sind crossgebaut, strukturell und per Linux-Host-API-Mock geprüft; keine echte Windows-Messung für 0.0.22.

## Historischer Benchmark 0.0.21

Die vollständige vorherige Messung bleibt unter docs/history-0.0.21/BENCHMARKS.md erhalten.
