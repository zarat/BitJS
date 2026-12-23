# Testreport – BitJS 0.0.23-typed-ir

Stand 22.12.2026. Linux x86-64. Der Anwender hat 0.0.22 mit Windows-Smoke-Hotfix bestätigt. 0.0.23 wurde unter Linux aus Assembly gebaut; Windows-Compiler und PE-Targets sind crossgebaut, strukturell und per Win64-Host-Mocks getestet. Keine Ausführung unter echtem Windows für diese Releaseversion.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O1 | 383 | 379 | 4 | 0 |
| Native O0 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 35 | 35 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| Typisierte IR | 9 | 9 | 0 | 0 |
| Python CMD-Smoke-Guard | 2 | 2 | 0 | 0 |
| **Summe** | **1244** | **1233** | **11** | **0** |

Zusätzlich 132 vollständige ELF/PE-Imagevergleiche (33 Quellen: 26 Beispielwurzeln, sieben Benchmarks; zwei Optimierungsstufen; zwei Targets) gegen 0.0.22: alle byteidentisch. Linux-Smoke läuft einschließlich Neuem mit leerem Compiler-PATH. 510 unabhängige Integer-Oracle-Ausdrücke in beiden Stufen und 15 gezielt fehlerhafte Records/Anker werden in der IR-Suite geprüft. Die Oracle- und Mutationsfälle sind in den neun Tests enthalten, nicht nochmals zur Summe addiert. Beide CLI-Ausgabemodi, f32-Kontext, Effekte/Ownership, Debug-Dump, Erhalt bereits existierender Ausgabe bei Fehler und unveränderte Benchmarkquellen geprüft.

Die Laufzeit- und Compile-Skalierungsmessungen samt Rohdaten stehen in BENCHMARKS.md und benchmarks/. Byteidentität ist ein starker Nachweis für dieselbe Ausgabe bei den getesteten Programmen, kein allgemeiner Korrektheitsbeweis.

Windows-Abnahme: tools\build-native.cmd, bin\bitjs.exe --version, bin\bitjs.exe examples\typed-ir.bjs -o typed.exe, typed.exe, bin\bitjs.exe --emit-typed-ir examples\typed-ir.bjs -o typed.tir, type typed.tir und tests\smoke-native.cmd. Erwartete Ausgabe in examples/EXPECTED-TYPED-IR.txt.

Logs: test-report.log, o0-test-report.log, legacy-test-report.log, native-standalone.log, windows-host-mock.log, modules-test-report.log, typed-ir-test-report.log, smoke-cmd-test-report.log, smoke-typed-ir.log und examples-cross.log. Historische Protokolle in history-0.0.22; keine Skips als Erfolg gezählt.
