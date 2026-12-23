# BitJS 0.0.24 – Benchmarkbericht

## Originalbenchmarks: Laufzeit-Gate bestanden

AMD EPYC 9V74, Linux x86-64, GCC 14.2.0; CPU 0, ein Warmup, neun Läufe pro Variante, rotierend, Median in Millisekunden. Originalquellen und Eingaben unverändert, Ausgaben gegen unabhängige Referenzen geprüft. Prozessstart und I/O enthalten, Kompilation ausgeklammert. 0.0.19 ohne Optimierungsstufe; 0.0.23-hotfix1 und 0.0.24 standardmäßig O1. Keine realen Windows-Laufzeitmessungen.

| Fall | Eingabe | 0.0.19 | 0.0.23 O1 | 0.0.24 O1 | 0.0.24 O0 | C O0 | C O2 | Änderung vs 0.0.23 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 192.802 | 155.907 | 146.545 | 187.117 | 86.292 | 24.730 | -6.00% |
| sieve | 5000000 | 201.301 | 42.682 | 44.030 | 221.099 | 22.865 | 10.177 | +3.16% |
| matrix | 256 | 335.986 | 85.625 | 83.804 | 353.624 | 65.637 | 40.788 | -2.13% |
| sort | 300000 | 318.115 | 76.348 | 77.578 | 325.307 | 31.121 | 21.824 | +1.61% |
| mandelbrot | 512 | 182.660 | 184.880 | 187.305 | 190.559 | 145.382 | 53.200 | +1.31% |
| count | 50000000 | 55.049 | 46.938 | 45.933 | 55.248 | 38.600 | 2.519 | -2.14% |
| sum | 50000000 | 101.165 | 79.206 | 77.934 | 101.417 | 56.596 | 17.076 | -1.61% |

**5-%-Laufzeitgate bestanden** für alle fünf Hauptfälle. Geometrisches Mittel der fünf: 0,995× gegenüber 0.0.23; 0,401× gegenüber 0.0.19; 0,387× gegenüber aktuellem O0; 1,681× gegenüber C O0 und 3,663× gegenüber C O2.

Sechs der sieben Originalbenchmark-Images bleiben in O1 byteidentisch. Nur Mandelbrot hat im Linux-Code durch lokale DCE einen unerreichbaren Sprung (fünf Byte) weniger. Die Messdifferenzen sind daher nicht als allgemeiner neuer Speedup interpretierbar. Der neue Fold-Pass soll zunächst konstante Ausdrücke beschleunigen, keine nichtkonstanten Algorithmen wie Fibonacci grundlegend verändern.

C O2 mit vergleichbaren expliziten Bounds-Checks (nicht gesamte COW-/Ownership-Semantik):

| Fall | C O2 mit Bounds (ms) | BitJS O1 (ms) |
|---|---:|---:|
| sieve | 10.125 | 44.030 |
| matrix | 42.327 | 83.804 |
| sort | 22.814 | 77.578 |

## Gezielter zusätzlicher Folding-Mikrobenchmark (synthetisch)

Separater Test, kein Ersatz der sieben Originalalgorithmen: 50 Mio. Iterationen mit einem komplexen konstanten i64-Ausdruck im Schleifenkörper und Akkumulation. Alle 36 Messläufe plus Warmups gegen unabhängiges Ergebnis 5650000000 geprüft. Gepaarte Varianten, ein Warmup, neun Messungen je Variante auf CPU 0.

| Compiler | Stufe | Median ms | Image (Byte) |
|---|---|---:|---:|
| 0.0.23-hotfix1 | -O0 | 204.801 | 70030 |
| 0.0.23-hotfix1 | -O1 | 120.935 | 69950 |
| 0.0.24 | -O0 | 202.155 | 70030 |
| 0.0.24 | -O1 | 77.942 | 69866 |

0.0.24 O1 gegenüber 0.0.23 O1: **1.55× schneller**, Laufzeit 35.6% geringer. Gegen eigene O0-Stufe 2.59× schneller. Das ist eine gezielt folding-intensive, synthetische Schleife und keine Aussage über den durchschnittlichen Speedup aller Programme. Quellen: benchmarks/micro-folding/loop.bjs; Messskript: benchmarks/micro_folding.py.

## Vollständiger Image-Vergleich

34 Quellwurzeln (27 Beispielwurzeln und sieben Originalbenchmarks), beide Targets und beide Stufen. Alle **68/68 O0-Images** sind inklusive Header/Runtime byteidentisch zu 0.0.23-hotfix1. O1: 52/68 identisch, 16/68 absichtlich verändert (acht Quellwurzeln, je zwei Targets). Linux-Ausgaben aller acht geänderten Wurzeln kleiner; PE-Size kann trotz weniger Code durch Ausrichtung gleich bleiben. Die genaue Diff-Liste und SHA-256 stehen in images-0.0.24.json. O0-Identitätsgate bestanden.

| Geänderte O1-Wurzel | Linux 0.0.23 (Byte) | Linux 0.0.24 (Byte) |
|---|---:|---:|
| benchmarks/mandelbrot.bjs | 70877 | 70872 |
| examples/array-fastpath.bjs | 75668 | 75664 |
| examples/constant-folding.bjs | 69979 | 69762 |
| examples/demo.bjs | 71000 | 70962 |
| examples/operators.bjs | 70488 | 70432 |
| examples/ownership.bjs | 71202 | 71194 |
| examples/typed-ir.bjs | 69972 | 69906 |
| examples/types.bjs | 69974 | 69973 |

## Compilezeit (gepaarte Skalierung)

Gleiche CPU, fünf Läufe je Variante, abwechselnde Reihenfolge nach Warmup, Median nur Kompilation. Jedes erzeugte Programm wird unabhängig auf richtige Ausgabe geprüft.

| Lastfall | Anzahl | 0.0.23 (ms) | 0.0.24 (ms) | Änderung |
|---|---:|---:|---:|---:|
| locals | 500 | 6.190 | 6.249 | +0.96% |
| locals | 4500 | 51.004 | 46.553 | -8.73% |
| locals | 8500 | 88.183 | 85.531 | -3.01% |
| locals | 12500 | 129.256 | 127.248 | -1.55% |
| locals | 16000 | 168.319 | 173.573 | +3.12% |
| functions | 500 | 13.761 | 13.733 | -0.21% |
| functions | 1500 | 40.565 | 37.453 | -7.67% |
| functions | 3000 | 74.151 | 76.173 | +2.73% |
| functions | 5000 | 123.134 | 122.232 | -0.73% |

Geometrisches Mittel der neun Compilezeit-Mediane 0.982×. Schwankende Einzelwerte, keine allgemeine Compilezeit-Garantie. Der Optimierer kompaktierte in-place, aber die typisierte Migration fügt neue Recordarten und zusätzliche Prüfungen hinzu.

## Compilergröße

Linux 246176 Byte, Windows 242993 Byte (0.0.23-hotfix1: 241520 bzw. 239465). Keine Runtimeänderung.

## Reproduzieren

Python und GCC sind nur optionale Entwicklerwerkzeuge; die fertige BitJS-Datei allein kompiliert Programme.

```sh
python benchmarks/run.py --runs 9 --baseline-compiler /pfad/zu/bitjs-0.0.23 --second-baseline-compiler /pfad/zu/bitjs-0.0.19 --compare-o0 --extra --max-regression 5 --output result.json
python benchmarks/compile_scaling.py --baseline /pfad/zu/bitjs-0.0.23 --runs 5 --output scaling.json
python benchmarks/compare_images.py --baseline /pfad/zu/bitjs-0.0.23 --allow-o1-differences --output images.json
python benchmarks/micro_folding.py --baseline /pfad/zu/bitjs-0.0.23 --output micro.json
```

Rohdaten: gate-0.0.24.json/.log, compile-scaling-0.0.24.json/.log, images-0.0.24.json/.log, micro-folding-0.0.24.json/.log unter benchmarks/.
