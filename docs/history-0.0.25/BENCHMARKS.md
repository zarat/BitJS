# BitJS 0.0.25 – Benchmarkbericht

Stand 22.12.2026. CPU AMD EPYC 9V74, Linux x86-64, GCC 14.2.0; CPU 0, ein Warmup, neun Läufe pro Variante, rotierend, Median in Millisekunden. Originalquellen, Eingaben und unabhängige Ergebnisprüfungen unverändert. Prozessstart und I/O enthalten, Kompilation ausgeklammert. 0.0.19 ohne Optimierungsstufe; 0.0.24/25 O1. Keine realen Windows-Laufzeitmessungen.

## Sieben Originalbenchmarks

| Fall | Eingabe | 0.0.19 | 0.0.24 O1 | 0.0.25 O1 | 0.0.25 O0 | C O0 | C O2 | Änderung vs 0.0.24 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 188.812 | 149.055 | 149.427 | 186.516 | 85.982 | 23.508 | +0.2% |
| sieve | 5000000 | 205.178 | 43.508 | 34.719 | 217.618 | 22.688 | 9.389 | -20.2% |
| matrix | 256 | 353.690 | 83.738 | 73.130 | 355.323 | 66.203 | 41.991 | -12.7% |
| sort | 300000 | 340.103 | 81.958 | 72.041 | 340.466 | 33.174 | 22.966 | -12.1% |
| mandelbrot | 512 | 194.221 | 188.969 | 194.336 | 184.516 | 147.912 | 56.132 | +2.8% |
| count | 50000000 | 59.167 | 50.046 | 39.311 | 60.460 | 38.349 | 2.161 | -21.5% |
| sum | 50000000 | 101.791 | 83.803 | 57.198 | 102.949 | 57.618 | 17.295 | -31.7% |

Geometrisches Mittel der fünf Hauptfälle: **0.912× Laufzeit vs 0.0.24** (8.8 % weniger, 1.10× Speedup), **0.358× vs 0.0.19** (64.2 % weniger, 2.79× Speedup), 1.530× Laufzeit von C O0 und 3.385× von C O2.

Das konfigurierte 5%-Regressionsgate gegen 0.0.24 besteht in beiden Messläufen; Fibonacci im finalen Lauf +0.2 %, Mandelbrot +2.8 %. Im ersten Messlauf war Mandelbrot 4.4 % schneller: die Differenz ist nicht als stabiler Effekt nachgewiesen. Die Primärfälle Sieb, Matrix, Sortieren und die Zusatzfälle Count/Sum verbessern sich in beiden Läufen. C mit Bounds allein ist kein vollständiges Äquivalent von BitJS-Speicher-/Ownershipsemantik.

| Fall | C O2 + explizite Bounds (ms) | BitJS O1 (ms) |
|---|---:|---:|
| sieve | 9.549 | 34.719 |
| matrix | 41.280 | 73.130 |
| sort | 23.353 | 72.041 |

## Kompilierzeit (O1, fünf alternierende Messungen)

| Lastfall | Anzahl | 0.0.24 (ms) | 0.0.25 (ms) | Änderung |
|---|---:|---:|---:|---:|
| locals | 500 | 5.971 | 6.571 | +10.1% |
| locals | 4500 | 42.013 | 45.053 | +7.2% |
| locals | 8500 | 84.973 | 88.889 | +4.6% |
| locals | 12500 | 111.942 | 125.689 | +12.3% |
| locals | 16000 | 153.543 | 170.402 | +11.0% |
| functions | 500 | 11.922 | 13.255 | +11.2% |
| functions | 1500 | 36.763 | 39.973 | +8.7% |
| functions | 3000 | 74.321 | 74.296 | -0.0% |
| functions | 5000 | 118.293 | 126.141 | +6.6% |

Geometrisches Mittel: 1.079× Compilezeit (+7.9 %). Der spätere Registerpass und die erweiterte Encoder-Tabelle erhöhen den Compileaufwand. Keine Behauptung, dass auch der Compiler selbst schneller geworden ist. Eingaben mit 16.000 Locals und 5.000 Funktionen bleiben lauffähig.

## Codegröße und Identität

35 Quellwurzeln (28 Beispiele inkl. Modulwurzel, sieben Benchmarks), beide Targets und beide Stufen: 140 vollständige Images. **70/70 O0 byteidentisch** gegen 0.0.24. O1: 16/70 byteidentisch, 54/70 absichtlich verändert. Linux O1: 24 kleiner, 8 gleich groß, 3 größer; PE-Dateigrößen bleiben aufgrund Sektionsausrichtung gleich. Keine Runtime-Template-Änderung. Compiler: Linux 246.672 B (240.9 KiB); Windows 245.403 B (239.7 KiB).

Gezielter Frame-Test: 400 aufeinanderfolgende Blöcke mit je zwei Locals plus ein äußerer Local ergeben 12.816 B Frame (O0) und 48 B (O1), identische Ausgabe 80200; Faktor 267. Das ist kein allgemeiner Programmspeicher-Benchmark.

Rohdaten: gate-0.0.25.json/.log, gate-initial-0.0.25.json/.log, compile-scaling-0.0.25.json/.log, images-0.0.25.json/.log. Alle Samples, Mediane, verwendeten Versionen, Ergebnisse und Dateigrößen mitgeliefert.
