# Testreport – BitJS 0.0.22-declarations

Stand 22.12.2026. Plattform Linux x86-64, GNU Binutils, GCC 14.2.0. Anwender hat 0.0.21 auf Windows bestätigt. Diese Version wurde unter Linux aus Assembly gebaut; Windows-Compiler und PE-Targets sind crossgebaut, strukturell und per Win64-Host-Mocks getestet. Keine Ausführung unter echtem Windows in dieser Umgebung.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O1 | 383 | 379 | 4 | 0 |
| Native O0 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 34 | 34 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| **Summe** | **1232** | **1221** | **11** | **0** |

Zusätzlich 100 Beispiel-Crosskompilationen (25 Wurzeln × 2 Optimierungsstufen × 2 Targets), Smoke mit leerem Compiler-PATH und erwarteten Ausgaben. Tests umfassen gegenseitige Rekursion, vorwärts referenzierte verschachtelte Typen, Typzyklen, Fehlersignaturen, Modulgrenzen, Generic-Direktiven, Initialisierungstraps bei Read/Write und Hash-Wachstum samt Scope-Rewind.

Laufzeitgate: 15 Messungen pro Variante, 5-%-Toleranz pro Hauptbenchmark vs 0.0.21 bestanden. Die zwei nicht bestandenen Vorstufen, alle JSON-Rohdaten, Compiler-Skalierungsdaten und Reproduktionsbefehle liegen in benchmarks/. Keine Behauptung, dass jede mögliche Anwendung unverändert schnell ist. Keine externe Python-Abhängigkeit im produktiven Compiler; Testwerkzeuge sind optional Python.

Windows-Abnahme: tools\build-native.cmd, bin\bitjs.exe --version, bin\bitjs.exe examples\declarations.bjs -o declarations.exe, declarations.exe (7, 9, true, false, 1). Auch tests\smoke-native.cmd und optional die Python-Tests auf dem realen Windows-Rechner ausführen.

Vollständige Logdateien: test-report.log, o0-test-report.log, legacy-test-report.log, native-standalone.log, windows-host-mock.log, modules-test-report.log, smoke-declarations.log und examples-cross.log; keine Skip-Cases als Erfolg gezählt.
