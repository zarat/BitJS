# BitJS 0.0.23 – Benchmarkbericht

## Stärkster Nachweis: unveränderter Maschinencode

132 von 132 vollständigen Executables byteidentisch zwischen 0.0.22 und 0.0.23, inklusive ELF/PE-Header, Runtime und Code. Sieben Originalbenchmarks plus 26 Beispielwurzeln, je -O0/-O1 und Linux/Windows-Target. Für diese Programme kann die neue IR keinen direkten Unterschied im erzeugten Maschinencode verursachen. Die Dateihashes sind in benchmarks/images-0.0.23.json dokumentiert. Das ist kein Beweis für alle denkbaren Programme.

## Laufzeit – unveränderte Originalprogramme

AMD EPYC 9V74, Linux x86-64, GCC 14.2.0; CPU 0, ein Warmup, neun Messungen pro Variante, rotierend, Median in Millisekunden. Gleiche Originalquellen, Eingaben und Referenzprüfungen wie 0.0.22; Zeit inklusive Prozessstart und I/O, ohne Kompilierzeit. 0.0.19 ohne Optimierungsstufe, 0.0.22/0.0.23 standardmäßig O1. Keine realen Windows-Laufzeitmessungen.

| Fall | Eingabe | 0.0.19 | 0.0.22 O1 | 0.0.23 O1 | 0.0.23 O0 | C O0 | C O2 | Änderung vs 0.0.22 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 198.495 | 154.987 | 156.924 | 202.088 | 91.400 | 24.826 | +1.25% |
| sieve | 5000000 | 214.979 | 48.274 | 47.569 | 234.253 | 23.759 | 10.183 | -1.46% |
| matrix | 256 | 360.069 | 87.123 | 88.540 | 379.601 | 70.732 | 42.396 | +1.63% |
| sort | 300000 | 335.057 | 80.075 | 78.375 | 340.440 | 33.452 | 22.999 | -2.12% |
| mandelbrot | 512 | 184.916 | 198.668 | 193.123 | 198.147 | 153.261 | 56.142 | -2.79% |
| count | 50000000 | 61.856 | 52.456 | 45.468 | 57.209 | 37.754 | 2.157 | -13.32% |
| sum | 50000000 | 104.603 | 83.356 | 80.873 | 103.407 | 60.308 | 18.255 | -2.98% |

**5-%-Laufzeitgate bestanden** für alle fünf Hauptfälle. Geometrisches Mittel (fib, sieve, matrix, sort, mandelbrot): 0,993× gegenüber 0.0.22; 0,402× gegenüber 0.0.19; 0,383× gegenüber aktuellem O0; 1,663× gegenüber C O0; 3,731× gegenüber C O2. Da die Images identisch sind, werden geringe Timingunterschiede nicht als neue Maschinenoptimierung ausgelegt.

C O2 mit vergleichbaren expliziten Bounds-Checks (nicht gesamte COW-/Ownership-Semantik):

| Fall | C O2 mit Bounds (ms) | BitJS O1 (ms) |
|---|---:|---:|
| sieve | 10.511 | 47.569 |
| matrix | 44.122 | 88.540 |
| sort | 23.795 | 78.375 |

## Kompilierzeit – gepaarte Compiler-Skalierung

Gleiche CPU, fünf Läufe je Variante, abwechselnde Reihenfolge nach einem Warmup; Median, nur Kompilation. Jedes erzeugte Programm wird unabhängig auf richtige Ausgabe geprüft. Die Werte sind keine Garantie für andere Quellformen. Es gibt messbare Schwankungen; einzelne Fälle sind langsamer, andere schneller. Kein separater harter Compilezeit-Gate in diesem Release.

| Lastfall | Anzahl | 0.0.22 (ms) | 0.0.23 (ms) | Änderung |
|---|---:|---:|---:|---:|
| locals | 500 | 5.902 | 5.608 | -4.97% |
| locals | 4500 | 40.677 | 44.620 | +9.69% |
| locals | 8500 | 82.201 | 89.271 | +8.60% |
| locals | 12500 | 132.452 | 115.296 | -12.95% |
| locals | 16000 | 134.871 | 143.101 | +6.10% |
| functions | 500 | 11.745 | 12.665 | +7.83% |
| functions | 1500 | 36.706 | 36.897 | +0.52% |
| functions | 3000 | 71.010 | 73.163 | +3.03% |
| functions | 5000 | 116.852 | 118.507 | +1.42% |

Geometrisches Mittel der neun Compilezeit-Mediane: 1.019× der bisherigen Zeit. Insbesondere die 4500/8500-Local-Lastfälle zeigen in diesem Messlauf höheren Aufwand; 12500 Locals dagegen schneller. Der zusätzliche Recordvektor benötigt pro migrierter Instruktion 64 Byte plus 9-Byte-Anker; temporär leben Hybrid- und abgesenkter Puffer nebeneinander. Weitere Untersuchungen mit umfangreichen realen Körpern und Speicherprofiling folgen. Kein kausaler Speedup allein aus den schwankenden Messungen ableitbar.

## Compilergröße

Linux: 241520 statt 235912 Byte (+5608); Windows: 238815 statt 234628 Byte (+4187). Runtime und ausgegebene Images im Vergleich unverändert.

## Reproduzieren

Python und GCC sind nur optionale Entwicklungs-/Vergleichswerkzeuge, keine normalen Compilerabhängigkeiten. Die zwei älteren Compilerpfade müssen entsprechend lokal gesetzt werden.

```sh
python benchmarks/run.py --runs 9 --baseline-compiler /pfad/zu/bitjs-0.0.22 --second-baseline-compiler /pfad/zu/bitjs-0.0.19 --compare-o0 --extra --max-regression 5 --output result.json
python benchmarks/compile_scaling.py --baseline /pfad/zu/bitjs-0.0.22 --runs 5 --output scaling.json
python benchmarks/compare_images.py --baseline /pfad/zu/bitjs-0.0.22 --output images.json
```

Rohdaten: gate-0.0.23.json/.log, compile-scaling-0.0.23.json/.log, images-0.0.23.json/.log unter benchmarks/. Vorherige Berichte und Rohdaten sind enthalten.
