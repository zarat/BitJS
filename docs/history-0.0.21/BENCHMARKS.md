# BitJS 0.0.21 – Performance-Vergleich (22.12.2026)

Die ZIP-Datei des Anwenders enthielt sieben unveränderte BitJS/C-Paare und common.h (15 Dateien). Alle Originaldateien sind byteidentisch enthalten. SHA-256 des Original-ZIP: `abf7d476be82f66823155e7c252b261690a2236b98873a41b384b11971618f9e`.

## Abschließende interleaved Messung

AMD EPYC 9V74, Linux x86-64, GCC 14.2.0, logischer CPU-Kern 0; je Variante ein Warmup und neun Messungen (Median), inklusive Prozessstart und I/O, ohne Kompilierzeit. Rotation der Reihenfolge. Unabhängige Python-Referenzberechnungen und Prüfung von stdout, stderr, Exitcode. Alle 297 Messungen (33 Varianten) + 33 Warmups korrekt. C: -std=c17 -ffp-contract=off -O0/-O2; C-O2-Bounds für Arrayfälle mit -DCHECK_BOUNDS, keine vollständige COW-/Ownership-Äquivalenz.

| Benchmark | Eingabe | 0.0.19 | 0.0.20 | 0.0.21 -O0 | 0.0.21 -O1 | C -O0 | C -O2 | C -O2 Bounds | 0.0.19/O1 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 194.087 | 178.974 | 189.608 | 148.986 | 84.152 | 24.204 | – | 1.303× |
| sieve | 5000000 | 195.430 | 197.948 | 205.511 | 41.858 | 22.132 | 9.493 | 9.318 | 4.669× |
| matrix | 256 | 336.260 | 354.696 | 353.190 | 84.573 | 66.207 | 40.330 | 41.177 | 3.976× |
| sort | 300000 | 333.682 | 330.213 | 337.491 | 78.076 | 31.551 | 21.121 | 25.501 | 4.274× |
| mandelbrot | 512 | 168.432 | 167.274 | 165.358 | 170.705 | 129.642 | 51.531 | – | 0.987× |

Alle Zeitangaben in ms. Geometrisches Mittel: 0.0.21 -O1 ist **2.52× schneller als 0.0.19** und **2.51× schneller als 0.0.20**, 2.56× schneller als das eigene -O0. Gegenüber C -O0 beträgt die Laufzeit 1.694×, gegenüber C -O2 3.704×. Mandelbrot war in diesem abschließenden Lauf 1,35 % langsamer als 0.0.19 und 2,05 % langsamer als 0.0.20; keine Behauptung einer generellen Beschleunigung jedes Programms.

**Performance-Gate bestanden**: maximale erlaubte Median-Regression pro Hauptfall 5 % gegenüber 0.0.19. Die Schwelle ist eine bewusst gewählte Testtoleranz, keine Garantie auf jedem Host. Ein früherer Zwischenstand (vor dem zusätzlichen Frame-RHS-Peephole) bestand den Gate nicht: Mandelbrot +5,30 %. Im ersten Zwischenstand-Messlauf war Mandelbrot praktisch gleich schnell. Beide Zwischenstand-Logs/JSON sind enthalten; der abschließende Lauf basiert auf den hier ausgelieferten Binärdateien. Messvariabilität und Code-Layout können skalare Unterschiede beeinflussen; die Ursache kleiner Schwankungen wurde nicht isoliert bewiesen.

## Reproduzieren

Linux, in der Quellversion:
```sh
./tools/build-native.sh
./benchmarks/run.sh --runs 9 --baseline-compiler /pfad/0.0.19/bitjs --second-baseline-compiler /pfad/0.0.20/bitjs --compare-o0 --max-regression 5 --output benchmarks/local.json
```

Windows CMD:
```cmd
tools\build-native.cmd
benchmarks\run.cmd --runs 9 --baseline-compiler C:\pfad\0.0.19\bitjs.exe --second-baseline-compiler C:\pfad\0.0.20\bitjs.exe --compare-o0 --max-regression 5 --output benchmarks\local.json
```

Ohne alte Compiler nur `--runs 9 --compare-o0` verwenden; der Gate benötigt eine Baseline. --quick --extra dient der Funktionskontrolle aller sieben Programme mit kleineren Eingaben, nicht dem Leistungsvergleich. --cpu N pinnt Linux auf einen erlaubten CPU-Kern, Windows ohne Affinity-Pinning. Bei Gate-Fehler werden JSON und Zeiten gespeichert, Exitcode ungleich null.

Optionaler Python/GCC-Runner ist ausschließlich Entwicklerwerkzeug. BitJS selbst kann ohne beide gebaut/benutzt werden (Quellbootstrap: GNU Binutils; fertige Binary: keine externen Buildwerkzeuge). Einzelbenchmark ohne Python:
```cmd
bin\bitjs.exe benchmarks\fib.bjs -O1 -o fib.exe
echo 36|fib.exe
```
Erwartet: 14930352.

## Vergleich der internen Codeausgabe

Fibonacci erzeugte in 0.0.19 und 0.0.20 den gleichen ASM-Body; im Mandebrot-Benchmark änderte sich der Float-Literal-Load. Aus den Messzeiten allein lässt sich keine kausale 0.0.20-Regression ableiten. O1 entfernt bei nachgewiesen nichtmutierenden Index-/RHS-Abschnitten Snapshot/Retain/Release und allgemeine Pfadverwaltung für einfache primitive Zellen, behält Bounds sowie COW. Außerdem exakt lokale Stack-/Immediate-Peepholes. OPTIMIZATION.md spezifiziert die Grenzen.

## Rohdaten

- benchmarks/gate-0.0.21.json und .log (final, Gate bestanden).
- benchmarks/paired-initial-0.0.19-0.0.20-0.0.21.json und .log (Zwischenstand).
- benchmarks/gate-initial-0.0.21.json und .log (Zwischenstand, Gate Mandelbrot +5,30 % fehlgeschlagen).
- benchmarks/quick-seven-0.0.21.json und .log (Funktionsprüfung aller sieben Paare, auch O0).
- Ältere 0.0.19/0.0.20-Messdaten unverändert enthalten.
