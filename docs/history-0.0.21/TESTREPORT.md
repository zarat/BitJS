# Testreport – BitJS 0.0.21-array-fastpath

Datum 22.12.2026. Linux x86-64 real; Windows PE32+ Cross-Build und Windows-API-/Runtime-Mocks, keine echte Windows-Laufzeitabnahme in dieser Umgebung.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen -O1 | 370/374 (4 Skips) |
| Native Sprachregressionen -O0 (derselbe Korpus) | 370/374 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 371/374 (3 Skips) |
| Standalone-/PE-Tests | 25/25 |
| Windows-Host-/Runtime-Mocks | 34/34 |
| Native Modultests | 22/22 |
| Insgesamt gezählte Testausführungen | 1192/1203 (11 Skips, 0 Fehler) |
| Native Smoke (beide Stufen, leerer Compiler-PATH) | bestanden |

Der 0.0.20-Korpus wird unverändert in beiden nativen Stufen ausgeführt. Fünf neue Standalone-Methoden plus ein Win64-Mock: direkter ASM-Shape, O0/O1-Flags und PE-Validierung, COW, alle primitiven Typen, Seiteneffekte durch Global-Rebinding und lokales pop, Grenzfehler einschließlich RHS-pop, exact-peephole für Immediate-Grenzen und direkte Frame-RHS-Loads, insgesamt 600 unabhängige Integer-/Alias-Oracleresultate pro Stufe (300 deterministische Updates). Windows-Runtime-Mock prüft beide Optimierungsstufen einschließlich Heap-Bilanz; Host-Mock erzeugt byteidentisches PE zum Linux-Cross-Compiler. Keine echten Windows-Loader-/WinAPI-Tests.

Benchmark-Ausgaben und Exitcodes werden unabhängig verifiziert und Rohdaten einschließlich Einzelläufen gespeichert. Linux/Windows Compiler und Programme benötigen keine Python-/GCC-Laufzeit; nur optionale Entwickler-Tests/Benchmarks und einmaliger GNU-Binutils-Bootstrap. Die normale Compilerverwendung wird mit leerem PATH getestet.

Siehe OPTIMIZATION.md für den genauen Anwendungsbereich und BENCHMARKS.md für Zeiten und Testbedingungen. Historische Berichte sind in history-0.0.20/ archiviert.

Performance-Gate: final alle 5 Hauptfälle innerhalb der 5-%-Toleranz gegenüber 0.0.19, 297 korrekte Messungen + 33 Warmups; ein vorheriger Zwischenstand verfehlte die Toleranz bei Mandelbrot. Alle sieben Paare im Quick-Test (inkl. O0) korrekt. Rohdaten siehe BENCHMARKS.md.
