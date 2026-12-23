# BitJS 0.0.27 – Benchmarkbericht

Stand 22.12.2026. CPU AMD EPYC 9V74, Linux x86-64, GCC 14.2.0, CPU 0.
Zwei serielle Vergleichsmessungen, je ein Warmup und neun gemessene
Ausführungen pro Variante (rotierende Reihenfolge); Median in ms,
Prozessstart und I/O enthalten, Kompilation nicht enthalten. Die
Originalquellen, Eingaben und unabhängigen Orakel sind unverändert.
Je Lauf 405 gemessene Ausführungen, insgesamt 810, alle mit korrektem
Ergebnis. 0.0.19 ohne O-Stufe; 0.0.26 und 0.0.27 mit O1, sofern nicht
anders bezeichnet. **Keine feste Mindestbeschleunigung.**
Erste Messung am Zwischenstand vor Trennung der XMM-Encoding-Tabelle;
Mandelbrot-Image byteidentisch mit dem finalen Compiler. Zweite Messung
mit finalem Compiler. Keine realen Windows-Laufzeitmessungen.


## Messung 1

| Fall | Eingabe | 0.0.19 | 0.0.26 O1 | 0.0.27 O1 | 0.0.27 O0 | C O0 | C O2 | Änderung vs 0.0.26 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 182.265 | 96.399 | 100.507 | 188.163 | 83.135 | 23.732 | +4.3% |
| sieve | 5000000 | 194.179 | 23.443 | 24.031 | 205.996 | 22.157 | 9.942 | +2.5% |
| matrix | 256 | 333.266 | 60.291 | 59.751 | 352.625 | 63.610 | 39.556 | -0.9% |
| sort | 300000 | 327.435 | 61.399 | 61.410 | 322.710 | 31.286 | 21.276 | +0.0% |
| mandelbrot | 512 | 162.967 | 163.793 | 72.782 | 161.225 | 128.348 | 47.827 | -55.6% |
| count | 50000000 | 56.159 | 29.580 | 31.039 | 57.236 | 35.644 | 2.028 | +4.9% |
| sum | 50000000 | 96.062 | 30.536 | 29.984 | 95.165 | 55.526 | 16.582 | -1.8% |

## Messung 2

| Fall | Eingabe | 0.0.19 | 0.0.26 O1 | 0.0.27 O1 | 0.0.27 O0 | C O0 | C O2 | Änderung vs 0.0.26 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 195.900 | 107.099 | 102.673 | 202.684 | 98.254 | 26.070 | -4.1% |
| sieve | 5000000 | 213.152 | 26.302 | 27.162 | 231.611 | 23.440 | 10.131 | +3.3% |
| matrix | 256 | 347.907 | 58.375 | 66.914 | 357.674 | 70.219 | 41.187 | +14.6% |
| sort | 300000 | 333.399 | 62.880 | 60.657 | 333.487 | 32.515 | 22.202 | -3.5% |
| mandelbrot | 512 | 191.724 | 194.813 | 82.368 | 186.531 | 154.974 | 57.390 | -57.7% |
| count | 50000000 | 58.027 | 33.416 | 33.546 | 58.042 | 38.773 | 2.395 | +0.4% |
| sum | 50000000 | 97.254 | 30.815 | 31.598 | 98.991 | 55.789 | 16.795 | +2.5% |

## Geometrische Mittel der fünf Hauptfälle

| Referenz | Messung 1: Laufzeitverhältnis 0.0.27/Ref | Messung 2 |
|---|---:|---:|
| 0.0.19 | 0.252× | 0.251× |
| 0.0.26 O1 | 0.860× | 0.857× |
| 0.0.27 O0 | 0.246× | 0.246× |
| C O0 | 1.065× | 1.027× |
| C O2 | 2.325× | 2.320× |

Mandelbrot ist der klare Gewinn: 163,793 → 72,782 ms (-55,6 %) in Lauf 1,
194,813 → 82,368 ms (-57,7 %) in Lauf 2. Damit ist der skalare
Float-Loop etwa 2,25–2,37-mal so schnell wie in 0.0.26. C O2 bleibt
schneller. Die Matrixmultiplikation ist im ersten Lauf um 0,9 % schneller,
im zweiten um 14,6 % langsamer. Eine mögliche Regression bleibt offen;
kein nachgewiesener Matrix-Gewinn. Der neue Codepfad verändert nur
einen kleinen Teil ihrer arithmetischen Operationen; Array-Verarbeitung
bleibt unverändert. Ohne isoliertes Profiling ist die Ursache für die
abweichenden Ergebnisse nicht belegt.

Fibonacci, Sieb, Sort, Count und Sum besitzen byteidentische erzeugte
Dateien zur Vorgängerversion. Deren unterschiedliche Zeiten sind keine
durch neuen Maschinencode bewirkten Verbesserungen/Verschlechterungen.
Beim Sieb und bei Quicksort besteht weiterhin ein Abstand zu C O2.
Das geometrische Mittel fasst nur die fünf genannten Hauptfälle zusammen,
nicht alle denkbaren Programme.

| C O2 mit expliziter Grenzprüfung | Messung 1 ms | Messung 2 ms |
|---|---:|---:|
| sieve | 10.485 | 9.872 |
| matrix | 41.318 | 42.715 |
| sort | 22.437 | 22.200 |

C-Grenzprüfungen bilden nicht die gesamte BitJS-Ownership-/COW-Semantik ab.
Kein Hardware-Counter-Profil und keine Aussage über SIMD-Vektorisierung.

## Kompilierzeit, finaler Compiler

Fünf Messungen pro Variante, ein Warmup, alternierende Reihenfolge,
alle erzeugten Programme zusätzlich auf korrekte Ergebnisse geprüft.
Median der reinen Kompilierzeit, Standard-O1.

| Fall | Anzahl | 0.0.26 ms | 0.0.27 ms | Verhältnis alt/neu |
|---|---:|---:|---:|---:|
| locals | 500 | 6.439 | 5.682 | 1.13× |
| locals | 4500 | 40.105 | 40.075 | 1.00× |
| locals | 8500 | 68.782 | 70.156 | 0.98× |
| locals | 12500 | 98.360 | 101.567 | 0.97× |
| locals | 16000 | 136.453 | 136.007 | 1.00× |
| functions | 500 | 12.728 | 11.857 | 1.07× |
| functions | 1500 | 32.896 | 34.156 | 0.96× |
| functions | 3000 | 65.829 | 63.261 | 1.04× |
| functions | 5000 | 103.128 | 107.430 | 0.96× |

Bei diesen synthetischen ganzzahligen Programmen ist kein konsistenter
Kompilierzeitgewinn nachgewiesen. Die größte lokale Eingabe (16.000)
bleibt bei rund 136 ms. Nicht als generelle Skalierungsgarantie lesen.

## Image- und Größenvergleich

148 vollständige Vergleichsdateien über beide Targets und O-Stufen:
74/74 O0 byteidentisch, 66/74 O1 byteidentisch; vier O1-Programme auf
beiden Targets geändert (Mandelbrot, Matrixmultiplikation, Float-Demo,
XMM-Beispiel). Finaler Compiler ELF 255.744 Bytes, PE 252.756 Bytes.
Die Runtime ist weiterhin vollständig eingebettet; keine selektive
Runtime-Einbindung in diesem Release.

## Reproduktion

Nach dem Build aus dem Projektverzeichnis, mit Pfaden zu den vorher
gebauten Compiler-Binärdateien (optional Python und GCC nur für die
Entwickler-Benchmarks):

```sh
python3 benchmarks/run.py --runs 9 --baseline-compiler /pfad/0.0.26/bin/bitjs --second-baseline-compiler /pfad/0.0.19/bin/bitjs --compare-o0 --extra --output result.json
python3 benchmarks/compile_scaling.py --baseline /pfad/0.0.26/bin/bitjs --runs 5 --output scaling.json
python3 benchmarks/compare_images.py --help
```

Windows: passende .exe-Pfade verwenden; Windows-Vergleichsmessung separat
durchführen. Rohdaten im Quellpaket: benchmarks/gate-0.0.27.json,
gate-repeat-0.0.27.json, compile-scaling-0.0.27.json,
images-0.0.27.json und zugehörige .log-Dateien.

