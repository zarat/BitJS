# BitJS 0.0.29 – Größen- und Laufzeitbericht

Stand: 22.12.2026. **Selektives Runtime-Profil-Linking optimiert Dateigröße, nicht die Algorithmen.**

## Vollständige Dateigrößen (O1)

Alle Werte in Bytes, inklusive Runtime, Formatheadern und Nutzcode. Verglichen gegen denselben optimierten Quellcode mit 0.0.28. Beide Zielsysteme aus demselben Linux-Host kompiliert. Keine Laufzeit aus Bytes abgeleitet.

| Programm | Linux 0.0.28 | Linux 0.0.29 | Ersparnis | Windows 0.0.28 | Windows 0.0.29 | Ersparnis |
|---|---:|---:|---:|---:|---:|---:|
| print(42) | 69667 | 12323 | 82.3% | 68608 | 9216 | 86.6% |
| Text | 69748 | 16500 | 76.3% | 68608 | 13312 | 80.6% |
| Aggregate / COW | 70065 | 20913 | 70.2% | 68608 | 16896 | 75.4% |
| Unicode-Casing | 69754 | 69754 | 0.0% | 68608 | 68608 | 0.0% |
| fib | 69840 | 12496 | 82.1% | 68608 | 9216 | 86.6% |
| sieve | 70133 | 20981 | 70.1% | 68608 | 16896 | 75.4% |
| matrix | 70925 | 21773 | 69.3% | 69632 | 17920 | 74.3% |
| sort | 71253 | 22101 | 69.0% | 70144 | 18432 | 73.7% |
| mandelbrot | 70465 | 13121 | 81.4% | 69120 | 9728 | 85.9% |
| count | 69749 | 12405 | 82.2% | 68608 | 9216 | 86.6% |
| sum | 69783 | 12439 | 82.2% | 68608 | 9216 | 86.6% |

Die Native-Compilerdateien wachsen durch sechs zusätzliche Templates:

| Host | 0.0.28 | 0.0.29 | Zuwachs |
|---|---:|---:|---:|
| Linux | 256984 | 347704 | 35.3% |
| Windows | 255722 | 346346 | 35.4% |

**84/84 O0** vollständige Images identisch, 4/84 O1 identisch (Vollprofil), 80/84 O1 absichtlich geändert. 168 Images getestet (42 Quellen × 2 Ziele × 2 Stufen). Rohdaten: benchmarks/images-0.0.29.json.

## Gepaarte Laufzeitmessung (Linux)

AMD EPYC 9V74, GCC 14.2.0, CPU 0, ein Warmup und neun gemessene Ausführungen je Variante, rotierende Reihenfolge. Median in ms; inklusive Prozessstart, Eingabe und Ausgabe, exklusive Kompilation. Eingaben und Algorithmen unverändert. Alle 405 gemessenen Ausführungen gegen unabhängige Referenzen geprüft. Keine echten Windows-Laufzeitmessungen. Keine feste Mindestbeschleunigung.

| Fall | Eingabe | 0.0.19 | 0.0.28 O1 | 0.0.29 O1 | 0.0.29 O0 | C O0 | C O2 | Änderung vs 0.0.28 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 188.459 | 83.338 | 83.347 | 192.029 | 88.165 | 24.156 | +0.0% |
| sieve | 5000000 | 209.112 | 25.336 | 25.603 | 225.896 | 22.513 | 9.860 | +1.1% |
| matrix | 256 | 342.063 | 60.023 | 60.905 | 349.113 | 67.580 | 42.026 | +1.5% |
| sort | 300000 | 332.738 | 62.168 | 60.789 | 325.400 | 32.091 | 21.990 | -2.2% |
| mandelbrot | 512 | 185.287 | 76.901 | 79.799 | 183.965 | 135.232 | 54.241 | +3.8% |
| count | 50000000 | 58.640 | 31.888 | 30.695 | 56.099 | 36.451 | 2.159 | -3.7% |
| sum | 50000000 | 106.822 | 31.155 | 32.265 | 101.040 | 59.085 | 16.567 | +3.6% |

Geometrische Mittel der fünf Hauptbenchmarks:

- 0.0.29 / 0.0.28: **1.008×** (rund 0,8 % langsamer, praktisch auf demselben Niveau; kein statistischer Signifikanznachweis).
- 0.0.29 / 0.0.19: **0.238×** (rund 4,20× schneller als die alte 0.0.19 im gleichen Messlauf).
- 0.0.29 / C O0: **1.016×**; 0.0.29 / C O2: **2.211×**.
- 0.0.29 / 0.0.29 O0: **0.234×**.

Keine Kausalbehauptung aus kleinen Differenzen: System-/CPU-Messstreuung und geänderte Runtime-Layoutadressen können die Zeiten beeinflussen. Die wesentliche, deterministische Verbesserung sind die kleineren Dateien. Kein allgemeiner Funktions-Linker, kompletter Minimalcode oder Laufzeitgewinn garantiert.

## Reproduzieren

```sh
python benchmarks/compare_images.py --baseline /pfad/zu/0.0.28/bitjs --allow-o1-differences --output images.json
python benchmarks/run.py --runs 9 --extra --compare-o0 --baseline-compiler /pfad/zu/0.0.28/bitjs --second-baseline-compiler /pfad/zu/0.0.19/bitjs --output result.json
```

Python und GCC sind nur optionale Entwicklungswerkzeuge für Benchmarks, keine Abhängigkeiten des Compilers. Vollständige Rohdaten: benchmarks/gate-0.0.29.json und .log, frühere Messungen archiviert.
