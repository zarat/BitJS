# Testreport – BitJS 0.0.20-quality

Datum: 21.12.2026. Linux x86-64, Windows-Cross-Target und Win64-API-Mocks. Der Anwender hat 0.0.14 real unter Windows und Linux/WSL getestet. Windows-Ausführung 0.0.20 steht aus.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen | 370/374 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 371/374 (3 Skips) |
| Standalone-/PE-Tests | 20/20 |
| Windows-Host-/Runtime-Mocks | 33/33 |
| Native Modultests | 22/22 |
| Gesamt | 816/823 (7 Skips) |
| Nativer Smoke-Test (inkl. quality.bjs, leerer Compiler-PATH) | bestanden |

10 neue Methoden (zusätzlich zu den 364 alten) prüfen signed Integer-Minima und Überläufe aller Breiten/Radices, Enum-Minimum, sämtliche Typkontexte für Arrays, COW, sichere polymorphe Literale, negative Inputs und exakte f32-Mittelpunktrundung. Unabhängige deterministisch generierte Differentialtests: 320 wissenschaftlich ausgegebene IEEE-Werte (160 f32 und 160 f64), 500 Integerergebnisse (Addition/Multiplikation über fünf signed Breiten), 150 Array-COW-Ergebnisse. Zwei neue Windows-Mocks prüfen Windows-Compilerhost PE gegen Linux-Cross und WINDOWS=1 Runtime-Ausgabe mit bilanzierter Heap-Freigabe. Linux und Windows Smoke-Skripte um quality.bjs erweitert; echte Windows-Ausführung nicht bestätigt.

Benchmark-Basis: sieben Paare, 5 Hauptprogramme mit Originaleingaben und 9 Messungen plus Warmup pro Variante, inkl. C mit Bounds; zusätzlicher abwechselnder Versionsvergleich. Alle Ergebnisse stimmen mit unabhängiger Python-Referenz überein. Details BENCHMARKS.md und JSON-Dateien unter benchmarks/. Das optionale Testwerkzeug ist **keine** Abhängigkeit des nativen Compilers oder erzeugter Programme.

Quellbootstrap aus Assembly-GNU-Binutils; kein Python oder externer Assembler/Linker im normalen Compilerbetrieb. Win64-API-Mocks und PE-Strukturprüfung ersetzen echte Windows-Abnahme nicht. Kein AV-/Produktionsreife-Versprechen. Skips betreffen plattform-/backendabhängige Tests. Kein allgemeiner Optimierer in diesem Release.
