# BitJS 0.0.31 – Größen- und Laufzeitbericht

Stand: 22.12.2026. **Sprachrelease, keine zusätzliche allgemeine Optimierung.**

## Stärkster Regressionstest: Byteidentität

168/168 komplette Ausgaben für 42 bisherige Quellen, ELF64 und PE32+,
O0 und O1, sind gegenüber 0.0.30 byteidentisch. Die neue overloads.bjs
ist für diesen Vergleich ausgeschlossen, da 0.0.30 die Syntax nicht
unterstützt. Es gibt keine Änderung der bisherigen ausführbaren Images
im geprüften Korpus. Das gilt auch für die sieben Benchmarkprogramme.
Für neue Überladungsaufrufe wird keine bestimmte Geschwindigkeitssteigerung
behauptet.

## Interleavierter Laufzeitvergleich

AMD EPYC 9V74, Linux x86-64, GCC 14.2.0, logischer CPU-Kern 0, ein
Aufwärmlauf und neun Messläufe je Variante, Median in Millisekunden
inklusive Start und I/O, ohne Kompilierzeit. Alle Ausgaben mit
unabhängigen Referenzen abgeglichen. Die sieben Quellpaare unverändert.

| Benchmark | 0.0.30 O1 | 0.0.31 O1 | C -O0 | C -O2 |
|---|---:|---:|---:|---:|
| Fibonacci | 86,466 | 84,424 | 87,930 | 24,532 |
| Primzahlsieb | 25,660 | 26,354 | 24,710 | 11,012 |
| Matrixmultiplikation | 62,470 | 61,170 | 68,151 | 41,894 |
| Quicksort | 69,122 | 67,952 | 32,087 | 22,531 |
| Mandelbrot | 77,925 | 80,331 | 135,656 | 53,380 |
| Count | 33,550 | 32,652 | 37,433 | 2,152 |
| Sum | 32,444 | 33,068 | 57,805 | 17,220 |

Geometrisches Mittel der fünf Hauptbenchmarks: 0.0.31/0.0.30 = 0,999×,
BitJS/C-O0 = 1,029×, BitJS/C-O2 = 2,225×. Da alle betreffenden
Binärdateien byteidentisch sind, sind die Laufzeitabweichungen
Messstreuung und **kein Nachweis einer Optimierung oder Regression**.
C realisiert nicht die vollständige BitJS-Speichersemantik.

Compilerdateien (Linux-Quellbootstrap): 0.0.31 ELF 277408 Bytes,
PE 277239 Bytes. print(42) unverändert: ELF O0 69677 / O1 8227
Bytes, PE O0 68608 / O1 4608 Bytes. Die Anwenderabnahme hat diese
Programmgrößen für 0.0.30 real unter Windows und WSL bestätigt.

Rohdaten: benchmarks/gate-0.0.31.json und .log,
benchmarks/images-0.0.31.json und .log.

---

## Historischer Größen- und Laufzeitbericht 0.0.30


Stand: 22.12.2026. **Funktionsbasierte Runtime-Linkphase, keine neue Algorithmus-/User-Codeoptimierung.**

## Vollständige Dateigrößen (O1)

Bytes inklusive Runtime, Formatheader und Nutzcode. Verglichen gegen denselben optimierten Quellcode mit 0.0.29. Beide Targets aus Linux gebaut.

| Programm | Linux 0.0.29 | Linux 0.0.30 | Ersparnis | Windows 0.0.29 | Windows 0.0.30 | Ersparnis |
|---|---:|---:|---:|---:|---:|---:|
| print(42) | 12323 | 8227 | 33.2% | 9216 | 4608 | 50.0% |
| Text | 16500 | 8308 | 49.6% | 13312 | 5120 | 61.5% |
| Aggregate / COW | 20913 | 8625 | 58.8% | 16896 | 7680 | 54.5% |
| Unicode-Casing | 69754 | 57466 | 17.6% | 68608 | 56832 | 17.2% |
| fib | 12496 | 8400 | 32.8% | 9216 | 6144 | 33.3% |
| sieve | 20981 | 8693 | 58.6% | 16896 | 7680 | 54.5% |
| matrix | 21773 | 9485 | 56.4% | 17920 | 8704 | 51.4% |
| sort | 22101 | 9813 | 55.6% | 18432 | 9728 | 47.2% |
| mandelbrot | 13121 | 9025 | 31.2% | 9728 | 6656 | 31.6% |
| count | 12405 | 8309 | 33.0% | 9216 | 6144 | 33.3% |
| sum | 12439 | 8343 | 32.9% | 9216 | 6144 | 33.3% |

## Compilerdatei (Bytes)

| Host | 0.0.28 | 0.0.29 | 0.0.30 | Ersparnis vs 0.0.29 |
|---|---:|---:|---:|---:|
| Linux | 256984 | 347704 | 276976 | 20.3% |
| Windows | 255722 | 346346 | 274825 | 20.7% |

Die Compiler sind gegenüber der Vorversion wieder deutlich kleiner; die zusätzliche Linkphase und Manifeste benötigen jedoch Platz, sodass sie noch nicht kleiner als 0.0.28 sind. Die alte achtteilige Profilredundanz ist entfernt.

**Alle 84/84 User-IR-Dumps (42 Quellen × 2 Stufen)** sind identisch zu 0.0.29. 0/168 vollständige Images identisch aufgrund des neuen Layouts auch in O0. Rohdaten: benchmarks/images-0.0.30.json.

## Gepaarte Laufzeitmessungen (Linux)

AMD EPYC 9V74, GCC 14.2.0, CPU 0. Je Messung ein Warmup, neun Läufe pro Variante, rotierend. Median in ms; inklusive Start und I/O, exklusive Kompilation. Alle Algorithmen/Eingaben unverändert. Zwei separate Serien, je 405 gemessene Ausführungen gegen unabhängige Referenzen validiert, insgesamt 810 korrekte Ergebnisse. Keine Windows-Laufzeitmessung, keine Mindestbeschleunigung.

### Messung 1

| Fall | Eingabe | 0.0.19 | 0.0.29 O1 | 0.0.30 O1 | 0.0.30 O0 | C O0 | C O2 | Änderung vs 0.0.29 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 212.379 | 91.237 | 93.389 | 205.864 | 97.766 | 25.793 | +2.4% |
| sieve | 5000000 | 225.725 | 26.977 | 29.162 | 223.577 | 26.320 | 10.781 | +8.1% |
| matrix | 256 | 406.636 | 69.658 | 70.026 | 392.141 | 77.171 | 48.169 | +0.5% |
| sort | 300000 | 388.888 | 72.170 | 82.516 | 376.725 | 40.232 | 26.481 | +14.3% |
| mandelbrot | 512 | 195.194 | 82.743 | 81.237 | 188.794 | 154.035 | 64.756 | -1.8% |
| count | 50000000 | 73.222 | 39.275 | 40.503 | 70.177 | 45.936 | 2.646 | +3.1% |
| sum | 50000000 | 121.345 | 39.873 | 37.392 | 115.913 | 63.218 | 19.217 | -6.2% |

Geometrische Mittel der Hauptbenchmarks:

- Primary five geometric mean BitJS/C-O0: 1.008x
- Primary five geometric mean BitJS/C-O2: 2.234x
- Primary five geometric mean current/baseline: 1.045x
- Primary five geometric mean current/BitJS-second-baseline: 0.244x
- Primary five geometric mean current/BitJS-O0: 0.251x

### Messung 2

| Fall | Eingabe | 0.0.19 | 0.0.29 O1 | 0.0.30 O1 | 0.0.30 O0 | C O0 | C O2 | Änderung vs 0.0.29 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 203.150 | 93.273 | 88.945 | 199.783 | 92.917 | 26.147 | -4.6% |
| sieve | 5000000 | 227.445 | 28.073 | 28.116 | 217.486 | 26.879 | 11.030 | +0.1% |
| matrix | 256 | 373.567 | 65.820 | 68.674 | 371.417 | 75.390 | 45.875 | +4.3% |
| sort | 300000 | 382.320 | 73.339 | 77.072 | 363.202 | 37.063 | 26.504 | +5.1% |
| mandelbrot | 512 | 206.162 | 86.984 | 87.401 | 201.406 | 150.143 | 59.168 | +0.5% |
| count | 50000000 | 63.408 | 33.512 | 34.751 | 61.663 | 39.331 | 2.349 | +3.7% |
| sum | 50000000 | 112.902 | 38.598 | 38.026 | 124.582 | 66.207 | 19.465 | -1.5% |

Geometrische Mittel der Hauptbenchmarks:

- Primary five geometric mean BitJS/C-O0: 1.020x
- Primary five geometric mean BitJS/C-O2: 2.235x
- Primary five geometric mean current/baseline: 1.010x
- Primary five geometric mean current/BitJS-second-baseline: 0.243x
- Primary five geometric mean current/BitJS-O0: 0.250x

## Bewertung

Der reproduzierbare Gewinn ist die Dateigröße und die Entfernung der redundanten Templates. O1 gegen 0.0.29 liegt in den zwei Messreihen bei 1.045× bzw. 1.010× Laufzeit (rund 4,5% bzw. 1,0% langsamer). Quicksort ist in beiden Reihen langsamer; keine Beschleunigung behauptet. Unveränderte User-IR schließt nicht alle Auswirkungen anderer Runtime-Instruktionsadressen, Cache-/Branch-Layouts und Messstreuung aus. Ein Signifikanznachweis oder eine isolierte Ursache ist nicht hergestellt.

## Reproduktion

```sh
python benchmarks/compare_images.py --baseline /pfad/zu/0.0.29/bitjs --allow-layout-differences --output images.json
python benchmarks/run.py --runs 9 --extra --compare-o0 --baseline-compiler /pfad/zu/0.0.29/bitjs --second-baseline-compiler /pfad/zu/0.0.19/bitjs --output result.json
```

Python/GCC sind nur optionale Entwicklungswerkzeuge. Vollständige Rohdaten: benchmarks/gate-0.0.30.json, gate-repeat-0.0.30.json sowie .log-Dateien; alle historischen Messungen archiviert.
