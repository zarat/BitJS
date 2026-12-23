# Testreport – BitJS 0.0.8-arrays

20.12.2026, Linux x86-64. Python nur als optionale Referenz-/Testorchestrierung, nicht im Compiler oder Bootstrap.

| Suite | Gesamt | Bestanden | Skips | Fehler |
|---|---:|---:|---:|---:|
| Native Backend | 228 | 224 | 4 | 0 |
| Legacy Backend | 228 | 227 | 1 | 0 |
| Standalone | 10 | 10 | 0 | 0 |
| Windows-Host-/Runtime-API-Mocks auf Linux | 4 | 4 | 0 | 0 |

Native Skips: echter Windows-Lauf, Legacy-Objektmodus -c, Legacy-Cache, Legacy-externer-Assembler-Ausfall. Legacy Skip: echter Windows-Lauf.

12 zusätzliche Array-Regressionen mit diversen Subtests: alle 15 primitiven Elementtypen (je COW, Lesen, Schreiben, sizeof/alignof), Copy/Selbstzuweisung, Stringzellen, rekursive Parameter/Rückgabe/Discard, 1500 Schleifendurchläufe inkl. Scope-Cleanup (64 MiB RLIMIT_AS unter Linux), Auswertungsreihenfolge inkl. Input, for-Update und Narrowing, 4096 Elemente, 6 Bounds-Traps, zahlreiche Syntax-/Typ-/Operation-Negativtests, PE Cross-Target. Neuer Standalone-Test kopiert Compiler isoliert, beide Targets bei leerem PATH, verifiziert PE-Layout und Host-Ausgabe. Neuer Win64-Compiler-Host-Mock kompiliert Array-Beispiel zu ELF und führt es aus; neuer Win64-Runtime-Mock linkt generierte IR plus WINDOWS=1 Runtime als Linux-ELF, prüft Windows-API-Aufrufkonvention, VirtualAlloc/VirtualFree-Argumente, ausgeglichene Allokationen und bytegenau stdout. Kein tatsächlicher PE-Loader/WinAPI-Test.

Vollständige Logdateien: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log. Vorversionen im history-Verzeichnis. Frischer vollständiger Source-Bootstrap/isolierter Binärpaket-Test im separaten Prüfprotokoll.

Anwender bestätigt 0.0.7 Linux/Windows-Grundfunktion, 0.0.8 neue Array-Runtime noch nicht unter echtem Windows gestartet. Keine Freigabe für AV, ASLR, Unwind oder nichtvertrauenswürdige Produktionsquellen.
