# Testreport – BitJS 0.0.24-constant-folding

Stand 22.12.2026. Linux x86-64, GNU Binutils und GCC 14.2.0. Anwender hat 0.0.23-typed-ir-hotfix1 inkl. echtem Windows-CMD-Smoke erfolgreich ausgeführt. 0.0.24 Windows PE-Compiler und PE-Targets crossgebaut, strukturell und per Win64-Host-Mocks überprüft, noch nicht real unter Windows ausgeführt.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O1 | 383 | 379 | 4 | 0 |
| Native O0 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 42 | 42 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| Typisierte IR v2 | 9 | 9 | 0 | 0 |
| CMD-Smoke-Guard | 3 | 3 | 0 | 0 |
| Constant Folding / DCE | 10 | 10 | 0 | 0 |
| **Summe** | **1262** | **1251** | **11** | **0** |

Zusätzlich Linux-Smoke mit leerem Compiler-PATH einschließlich O0/O1-Folding und ASM-Prüfung. 136 vollständige ELF/PE-Vergleiche, davon 68/68 O0 byteidentisch; 52/68 O1 unverändert, 16 absichtlich geändert. Originalbenchmarkgate bestanden, separates synthetisches Folding-Mikrobenchmark und Compile-Skalierung bestanden. Rohdaten siehe BENCHMARKS.md.

Die bisherigen 510 Integerorakel und 15 Verifier-Mutationen sind beibehalten; sechs neue Mutationen für PUSH/UNARY/BRANCH ergänzt. Zusätzliche 640 verschachtelte Zufallsbäume sowie 420 Mixed-Width- und 576 Division-/Power-Orakelausdrücke je O0/O1 (in zehn Testmethoden enthalten, nicht zusätzlich im Zähler). Trap-Differentialsuite, Short-Circuit, COW, Float, Bool/Char, Codeform, Typdiagnosen auch im toten Code.

Zwei anfängliche Testfehler betrafen legitime Größenreduktion durch DCE/Folding bei konstant falschen Bedingungen im großen Encoder-/Windows-Mock-Test. Beide Testquellen wurden so geändert, dass die Bedingung sowie Dividenden aus lokalen Bindungen geladen werden. Die geforderten Imagegrößen >4 MiB und >1 MiB und der ursprüngliche Testzweck blieben unverändert; erneute vollständige Suites oben bestanden. Historische Zwischenlogs initial-stress-O1.log / initial-stress-winmock.log mitgeliefert.

Windows-Abnahme: tools\build-native.cmd, bin\bitjs.exe --version, tests\smoke-native.cmd. Neue Folding-Demo in examples/constant-folding.bjs (beide Stufen), Erwartung in EXPECTED-CONSTANT-FOLDING.txt. CMD-Smoke behält sämtliche Korrekturen und getrennte Ausgaben pro Stufe. Optional tests\windows-publish.ps1 auf echtem Windows für die Dateisperrenveröffentlichung; hier nicht ausgeführt.

Keine Behauptung vollständiger formaler Verifikation oder allgemeiner Performancegarantien. Testwerkzeuge sind optional Python und nicht Teil des produktiven Compilers.
