# BitJS 0.0.26 – Benchmarkbericht

Stand 22.12.2026. CPU AMD EPYC 9V74, Linux x86-64, GCC 14.2.0, CPU 0.
Zwei unabhängige serielle Vergleichsmessungen, je ein Warmup und neun
gemessene Ausführungen pro Variante (rotierende Reihenfolge); Median in ms,
Prozessstart und I/O enthalten, Kompilation nicht enthalten. Die Originalquellen,
Eingaben und unabhängigen Orakel sind unverändert. Je Lauf 405 gemessene
Ausführungen, insgesamt 810, alle korrekte Ergebnisse. **Keine feste
Mindestbeschleunigung und kein künstliches Gate**. 0.0.19 ohne O-Stufe;
0.0.25/26 O1. Keine realen Windows-Laufzeitmessungen.

## Messung 1 (vollständige Tabelle)

| Fall | Eingabe | 0.0.19 | 0.0.25 O1 | 0.0.26 O1 | 0.0.26 O0 | C O0 | C O2 | Änderung vs 0.0.25 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 183.572 | 147.029 | 97.617 | 189.069 | 82.676 | 24.141 | -33.6% |
| sieve | 5000000 | 207.546 | 35.304 | 24.126 | 222.357 | 24.038 | 10.146 | -31.7% |
| matrix | 256 | 354.409 | 78.849 | 58.016 | 363.262 | 66.851 | 42.078 | -26.4% |
| sort | 300000 | 341.292 | 77.634 | 63.966 | 344.242 | 33.847 | 23.348 | -17.6% |
| mandelbrot | 512 | 168.611 | 167.164 | 169.288 | 167.769 | 140.052 | 51.839 | +1.3% |
| count | 50000000 | 58.829 | 36.128 | 36.485 | 59.148 | 37.047 | 2.057 | +1.0% |
| sum | 50000000 | 96.490 | 53.022 | 31.373 | 94.818 | 54.943 | 17.014 | -40.8% |


## Wiederholungsmessung (vollständige Tabelle)

| Fall | Eingabe | 0.0.19 | 0.0.25 O1 | 0.0.26 O1 | 0.0.26 O0 | C O0 | C O2 | Änderung vs 0.0.25 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fib | 36 | 182.936 | 153.109 | 94.876 | 180.736 | 91.529 | 24.503 | -38.0% |
| sieve | 5000000 | 196.690 | 34.768 | 24.069 | 222.471 | 22.928 | 9.928 | -30.8% |
| matrix | 256 | 343.374 | 75.479 | 58.138 | 357.054 | 67.097 | 40.114 | -23.0% |
| sort | 300000 | 322.994 | 67.467 | 59.904 | 326.408 | 31.078 | 21.811 | -11.2% |
| mandelbrot | 512 | 166.842 | 164.123 | 167.266 | 168.317 | 131.516 | 51.313 | +1.9% |
| count | 50000000 | 56.019 | 35.783 | 30.137 | 53.116 | 34.961 | 1.920 | -15.8% |
| sum | 50000000 | 95.589 | 55.957 | 30.210 | 95.099 | 53.674 | 17.021 | -46.0% |

## Geometrische Mittel der fünf Hauptfälle

| Referenz | Messung 1: Laufzeitverhältnis 0.0.26/Ref | Messung 2 |
|---|---:|---:|
| 0.0.19 | 0.286× | 0.288× |
| 0.0.25 O1 | 0.774× | 0.785× |
| 0.0.26 O0 | 0.279× | 0.279× |
| C O0 | 1.186× | 1.182× |
| C O2 | 2.599× | 2.613× |


Fibonacci, Sieb, Matrix, Sortieren und Summe profitieren in beiden Durchläufen.
Mandelbrot ist in beiden leicht langsamer (1,3–1,9 %); die reine Count-Schleife
ist im ersten Lauf praktisch unverändert, im zweiten schneller. Keine
Behauptung einer nachgewiesenen Verbesserung für diese beiden Fälle. Die
floatlastige Mandelbrot-Schleife enthält weiterhin zahlreiche GPR/XMM-
Transfers, temporäre Werte und skalare Speicherzugriffe; ein gezieltes
XMM-Residency-Konzept wäre plausibel, der konkrete Engpass wurde nicht mit
Hardware-Performance-Countern nachgewiesen. C O2 ist in allen sieben Fällen
weiterhin schneller; C O0 wird in Matrix und Summe in beiden Läufen überholt.
C-Bounds sind kein Ersatz für BitJS-COW-/Ownership-Semantik.

| C O2 + explizite Bounds: Fall | Messung 1 ms | Messung 2 ms |
|---|---:|---:|
| sieve | 10.011 | 9.818 |
| matrix | 42.494 | 43.290 |
| sort | 22.995 | 22.524 |


## Kompilierzeit, O1 (separat)

Fünf alternierende Messungen je Fall, ein Warmup; erzeugtes Programm separat
ausgeführt und geprüft. Messung nur Compile-Wall-Time. Homogene Deklarationen
ohne reale komplexe Programmlogik; keine Verallgemeinerung auf alle Projekte.

| Last | Anzahl | 0.0.25 (ms) | 0.0.26 (ms) | Änderung |
|---|---:|---:|---:|---:|
| locals | 500 | 5.991 | 5.492 | -8.3% |
| locals | 4500 | 48.445 | 34.948 | -27.9% |
| locals | 8500 | 100.586 | 75.380 | -25.1% |
| locals | 12500 | 133.206 | 94.716 | -28.9% |
| locals | 16000 | 167.084 | 119.106 | -28.7% |
| functions | 500 | 12.182 | 10.071 | -17.3% |
| functions | 1500 | 35.717 | 29.685 | -16.9% |
| functions | 3000 | 69.405 | 56.598 | -18.5% |
| functions | 5000 | 120.951 | 99.020 | -18.1% |


Die geringere Emissionsmenge schmaler Slots reduziert in diesen Lastfällen
die Kompilierzeit trotz zusätzlicher Kosten für Compare-/Registerpass. Dies
ist eine plausible Erklärung, keine getrennte Profiling-Messung jedes Passes.

## Reproduktion (optionale Entwicklerwerkzeuge)

```sh
python benchmarks/run.py --runs 9 --baseline-compiler PFAD_ZU_0.0.25 \
  --second-baseline-compiler PFAD_ZU_0.0.19 --compare-o0 --extra --output result.json
python benchmarks/compile_scaling.py --baseline PFAD_ZU_0.0.25 --runs 5 --output scaling.json
python benchmarks/compare_images.py --baseline PFAD_ZU_0.0.25 --allow-o1-differences --output images.json
```

Rohdaten: gate-0.0.26.json/.log, gate-repeat-0.0.26.json/.log,
compile-scaling-0.0.26.json/.log, images-0.0.26.json/.log.
Alle Samples, Mediane, Versionen, Ergebniswerte und Größen enthalten.
Compilergrößen: Linux 250.968 Byte, Windows 247.109 Byte. Runtime bleibt
vollständig eingebettet; Summe etwa 69.8 KB (0.0.25 etwa 69.9 KB).
