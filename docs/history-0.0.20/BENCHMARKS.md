# BitJS – Performance-Basis (21.12.2026)

Die ZIP-Datei des Anwenders enthielt 7 unveränderte BitJS/C-Paare (fib, sieve, matrix, sort, mandelbrot, count, sum) und common.h; kein Messskript. Alle 15 Dateien sind unverändert unter benchmarks/ erhalten. SHA-256 des Original-ZIP: `abf7d476be82f66823155e7c252b261690a2236b98873a41b384b11971618f9e`.

## Reproduzieren

Linux (Quellbootstrap, optionaler Entwicklerbenchmark):
```sh
./tools/build-native.sh
./benchmarks/run.sh --runs 9 --output benchmarks/local.json
```

Windows CMD:
```cmd
tools\build-native.cmd
benchmarks\run.cmd --runs 9 --output benchmarks\local.json
```

Der Benchmark-Runner benötigt optional Python 3 und GCC für den C-Vergleich. BitJS selbst und seine Programme nicht. Alternativ ein einzelnes Programm ohne Python oder GCC bauen und starten:

```cmd
bin\bitjs.exe benchmarks\fib.bjs -o fib.exe
echo 36|fib.exe
```

```sh
./bin/bitjs benchmarks/fib.bjs -o fib
printf '36\n' | ./fib
```

`--extra` ergänzt count und sum mit je 50.000.000 Iterationen (C -O2 kann diese trivialen Schleifen teilweise eliminieren); `--quick` verkleinert Eingaben zur Funktionsprüfung, **nicht** für Leistungsurteile. `--baseline-compiler PFAD` ergänzt ältere BitJS-Version, die im selben Lauf abwechselnd gemessen wird. `--cpu N` pinnt unter Linux auf einen verfügbaren logischen Kern; automatisch den kleinsten erlaubten Kern. Unter Windows ohne Affinity-Pinning. Jede Variante erhält 1 Warmup + 9 Messungen; Rotation der Variantenreihenfolge; Median, Minimum, Maximum, Einzeldaten, Kompilierzeit, Dateigröße und Ergebnis werden gespeichert. Zeit inklusive Prozessstart und I/O, ohne Kompilierzeit. Korrektheit wird vorher unabhängig berechnet (Fibonacci iterativ, Sieb per Bytearray, Matrix mit ganzzahliger Zeilen-/Spaltenreduktion, Sortierung mit Python-Sort, Mandelbrot mit IEEE-double-Schritten). In jeder Ausführung werden Exitcode, stdout und stderr geprüft. C: -std=c17 -ffp-contract=off, -O0/-O2; bei Arrayfällen zusätzlich -O2 -DCHECK_BOUNDS. C mit Bounds bildet BitJS-Ownership/COW nicht vollständig ab.

## Abwechselnder Versionsvergleich (gleicher Messlauf)

AMD EPYC 9V74, Linux x86-64, GCC 14.2.0, logischer CPU-Kern 0, Cloud-Ausführungsumgebung. Alle 207 gemessenen Ausführungen plus 23 Warmups ergaben korrekte Ergebnisse. Mediane in ms, kleinere Werte besser:

| Benchmark | Eingabe | 0.0.19 | 0.0.20 | C -O0 | C -O2 | C -O2 Bounds | 0.0.20/0.0.19 |
|---|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 176.366 | 180.147 | 81.385 | 22.945 | – | 1.021× |
| sieve | 5000000 | 205.223 | 203.392 | 23.500 | 9.843 | 10.117 | 0.991× |
| matrix | 256 | 336.158 | 361.905 | 65.043 | 40.907 | 41.418 | 1.077× |
| sort | 300000 | 336.479 | 341.749 | 31.577 | 22.007 | 23.749 | 1.016× |
| mandelbrot | 512 | 167.400 | 167.448 | 130.409 | 50.137 | – | 1.000× |

Geometrisches Mittel 0.0.20/0.0.19: **1.021×** (rund 2,1 % höhere Laufzeit in dieser Messung). Gegenüber C -O0: etwa 4,31×; C -O2: etwa 9,43×. Besonders Matrixmultiplikation zeigte in diesem Durchlauf höhere Laufzeit (+7,7 %); Ergebnisse können durch Host-Last, Code-Layout und Messvariabilität schwanken. Keine belastbare Aussage über Ursache oder allgemeine Beschleunigung. Die Array-Runtime wurde bewusst nicht optimiert; die nächsten Änderungen müssen hier erneut messen. Separater Baseline-Lauf und separater neuer Lauf sind ebenfalls als Rohdaten enthalten, aber der abwechselnde Vergleich ist für Versionsvergleiche vorzuziehen.

Der Anwender maß in eigener Umgebung mit 0.0.19 4,04× zu C -O0 und 8,87× zu C -O2. Die eigene Messung reproduziert die Tendenz, nicht identische Zeitwerte. Die frühe quick-Suite aller sieben Programme ist eine Funktionsprüfung, keine Performance-Aussage.

## Referenzausgaben (Originaleingaben)

| Benchmark | Referenz |
|---|---|
| fib | 14930352 |
| sieve | 348513 |
| matrix | 1660880680 |
| sort | true;29970173369751640 |
| mandelbrot | 14873709 |

## Rohdaten

- benchmarks/baseline-0.0.19.json und .log
- benchmarks/result-0.0.20.json und .log
- benchmarks/paired-0.0.19-0.0.20.json und .log
- benchmarks/quick-seven-0.0.20.json und .log
