# BitJS 0.0.28 – Benchmarkbericht

Stand 22.12.2026. CPU AMD EPYC 9V74, Linux x86-64, GCC 14.2.0, CPU 0.
Zwei serielle Vergleichsmessungen, je ein Warmup und neun gemessene
Ausführungen pro Variante (rotierende Reihenfolge); Median in ms,
Prozessstart und I/O enthalten, Kompilation nicht enthalten. Die
Originalquellen, Eingaben und unabhängigen Orakel sind unverändert.
Je Lauf 405 gemessene Ausführungen, insgesamt 810, alle mit korrektem
Ergebnis. 0.0.19 ohne O-Stufe; 0.0.27 und 0.0.28 mit O1, sofern nicht
anders bezeichnet. **Keine feste Mindestbeschleunigung.** Keine realen
Windows-Laufzeitmessungen. Separate gezielte Call-Mikromessung unten.


## Messung 1

| Fall | Eingabe | 0.0.19 | 0.0.27 O1 | 0.0.28 O1 | 0.0.28 O0 | C O0 | C O2 | Änderung vs 0.0.27 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 206.858 | 104.630 | 90.043 | 202.963 | 94.471 | 28.184 | -13.9% |
| sieve | 5000000 | 219.876 | 27.473 | 26.350 | 243.521 | 24.508 | 11.744 | -4.1% |
| matrix | 256 | 398.229 | 69.380 | 65.758 | 389.401 | 74.982 | 45.377 | -5.2% |
| sort | 300000 | 347.740 | 65.810 | 63.415 | 347.435 | 34.001 | 22.153 | -3.6% |
| mandelbrot | 512 | 186.795 | 77.229 | 78.472 | 181.417 | 133.326 | 51.750 | +1.6% |
| count | 50000000 | 57.430 | 33.096 | 32.864 | 55.427 | 39.666 | 2.207 | -0.7% |
| sum | 50000000 | 96.022 | 30.679 | 30.000 | 96.914 | 55.605 | 16.296 | -2.2% |

## Messung 2

| Fall | Eingabe | 0.0.19 | 0.0.27 O1 | 0.0.28 O1 | 0.0.28 O0 | C O0 | C O2 | Änderung vs 0.0.27 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 185.624 | 95.088 | 82.747 | 187.817 | 85.381 | 24.257 | -13.0% |
| sieve | 5000000 | 206.059 | 25.183 | 25.501 | 217.524 | 23.081 | 9.256 | +1.3% |
| matrix | 256 | 357.780 | 66.321 | 64.366 | 368.719 | 73.176 | 46.907 | -2.9% |
| sort | 300000 | 359.329 | 67.816 | 71.294 | 363.363 | 36.552 | 23.105 | +5.1% |
| mandelbrot | 512 | 193.095 | 82.556 | 80.952 | 192.030 | 145.010 | 56.757 | -1.9% |
| count | 50000000 | 57.604 | 33.601 | 31.773 | 56.569 | 38.756 | 1.237 | -5.4% |
| sum | 50000000 | 104.292 | 33.081 | 33.411 | 100.044 | 55.920 | 17.680 | +1.0% |

## Geometrische Mittel der fünf Hauptfälle

| Referenz | Messung 1: Laufzeitverhältnis 0.0.28/Ref | Messung 2 |
|---|---:|---:|
| 0.0.19 | 0.231× | 0.242× |
| 0.0.27 O1 | 0.948× | 0.975× |
| 0.0.28 O0 | 0.230× | 0.237× |
| C O0 | 0.997× | 1.005× |
| C O2 | 2.142× | 2.243× |

Fibonacci gewinnt in beiden Durchläufen: 104,630 → 90,043 ms (-13,9 %),
95,088 → 82,747 ms (-13,0 %). Die neue interne Registerübergabe ist bei
dieser rekursiven Funktion aktiv; sie ist ausdrücklich kein Inline-
Kandidat. Die übrigen sechs Originalfälle (Sieb, Matrix, Sort, Mandelbrot,
Count, Sum) erzeugen gegenüber 0.0.27 byteidentischen Maschinencode.
Abweichungen in deren Zeiten dürfen daher nicht als neuer Codegenerierungs-
Gewinn oder neue Code-Regression ausgegeben werden. Die Hauptfälle
liegen in beiden Läufen im geometrischen Mittel nahe C O0; C O2 bleibt
deutlich schneller. Für Aussagen über andere Programme reicht diese
Suite nicht.

| C O2 mit expliziter Grenzprüfung | Messung 1 ms | Messung 2 ms |
|---|---:|---:|
| sieve | 11.273 | 10.049 |
| matrix | 43.407 | 44.987 |
| sort | 24.111 | 25.749 |

C-Grenzprüfungen bilden nicht die gesamte BitJS-Ownership-/COW-Semantik ab.
Kein Hardware-Counter-Profil.

## Separater gezielter Call-Microbenchmark

Das neue Quellpaar benchmarks/micro-calls/calls.bjs/.c summiert über
20.000.000 Iterationen inc(i) + square(i & 1023), also 40.000.000
potenzielle kleine Funktionsaufrufe. Unabhängige geschlossene Formel
für Prüfsumme 206980196212224. Ein Warmup und neun Messungen pro
Variante, rotierende Reihenfolge, CPU 0/Start und I/O enthalten.
Dieser Test ist absichtlich auf die neue Optimierung ausgerichtet und
wird **nicht** zum Mittel der fünf Hauptfälle hinzugerechnet.

| Variante | Median ms | Image Bytes |
|---|---:|---:|
| BitJS-prev-O1 | 102.212 | 69966 |
| BitJS-O1 | 31.763 | 69954 |
| BitJS-O0 | 170.720 | 70144 |
| C-O0 | 57.357 | 16072 |
| C-O2 | 13.479 | 16008 |

Der Microbenchmark gewinnt 3.22× gegenüber 0.0.27
(68.9 % weniger Laufzeit); 45/45 gemessene Ausführungen
lieferten die erwartete Prüfsumme. C O2 ist in derselben Messung weiter
schneller. Keine Übertragung dieses Gewinns auf allgemeine Anwendungen.

## Kompilierzeit, finaler Compiler

Fünf Messungen pro Variante, ein Warmup, alternierende Reihenfolge,
alle erzeugten Programme zusätzlich auf korrekte Ergebnisse geprüft.
Median der reinen Kompilierzeit, Standard-O1.

| Fall | Anzahl | 0.0.27 ms | 0.0.28 ms | Verhältnis alt/neu |
|---|---:|---:|---:|---:|
| locals | 500 | 6.581 | 5.949 | 1.11× |
| locals | 4500 | 44.023 | 41.374 | 1.06× |
| locals | 8500 | 71.616 | 69.166 | 1.04× |
| locals | 12500 | 99.202 | 104.855 | 0.95× |
| locals | 16000 | 126.408 | 134.097 | 0.94× |
| functions | 500 | 10.322 | 11.737 | 0.88× |
| functions | 1500 | 28.869 | 31.231 | 0.92× |
| functions | 3000 | 64.604 | 66.661 | 0.97× |
| functions | 5000 | 113.416 | 112.354 | 1.01× |

Kein konsistenter Kompilierzeitgewinn nachgewiesen. Kleinere
Funktionslastfälle (500/1500) sind in dieser Messung langsamer, und der
größte lokale Lastfall 126,408 → 134,097 ms. Der zusätzliche Inliner
scannt den ASM-Strom und prüft Kandidaten; Kompilierzeit hängt außerdem
von der Hostlast ab. Kein Nachweis einer generell beschleunigten oder
verschlechterten Skalierung.

## Image- und Größenvergleich

152 vollständige Vergleichsdateien über beide Targets und O-Stufen:
76/76 O0 byteidentisch, 62/76 O1 byteidentisch; sieben Programme auf
beiden Targets geändert (fib, call-codegen, control, declarations,
demo, generics, scalar-codegen). Finaler Compiler ELF 256.984 Bytes,
PE 255.722 Bytes. Gegenüber 0.0.27 leicht größer; gesamte Runtime
weiterhin eingebettet. Funktionskörper bleiben trotz Inlining im Image.
Kein selektives Runtime-Linking in diesem Release.

## Reproduktion

Nach dem Build aus dem Projektverzeichnis, mit Pfaden zu den vorher
gebauten Compiler-Binärdateien (optional Python und GCC nur für die
Entwickler-Benchmarks):

```sh
python3 benchmarks/run.py --runs 9 --baseline-compiler /pfad/0.0.27/bin/bitjs --second-baseline-compiler /pfad/0.0.19/bin/bitjs --compare-o0 --extra --output result.json
python3 benchmarks/call_micro.py --baseline /pfad/0.0.27/bin/bitjs --runs 9 --output calls.json
python3 benchmarks/compile_scaling.py --baseline /pfad/0.0.27/bin/bitjs --runs 5 --output scaling.json
python3 benchmarks/compare_images.py --help
```

Windows: passende .exe-Pfade verwenden; Windows-Vergleichsmessung separat
durchführen. Rohdaten im Quellpaket: benchmarks/gate-0.0.28.json,
gate-repeat-0.0.28.json, call-micro-0.0.28.json, compile-scaling-0.0.28.json,
images-0.0.28.json und zugehörige .log-Dateien.

