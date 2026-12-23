# Testreport – BitJS 0.0.11-aggregate-types

20.12.2026 · Linux x86-64. Python nur für optionale Tests/Referenzorakel, nicht im Compiler/Bootstrap.

| Suite | Gesamt | Bestanden | Skips | Fehler |
|---|---:|---:|---:|---:|
| Native Backend | 275 | 271 | 4 | 0 |
| Legacy Backend | 275 | 274 | 1 | 0 |
| Standalone | 13 | 13 | 0 | 0 |
| Windows-Host-/Runtime-Mocks auf Linux | 12 | 12 | 0 | 0 |

Native Skips: echter Windows-Lauf, Legacy-Objektmodus -c, Legacy-Cache, Legacy-externer-Assembler-Ausfall. Legacy Skip: echter Windows-Lauf.

16 neue Regressionstestmethoden (mit Unterfällen): kombiniertes Beispiel, verschachtelte Structs, feste/dynamische Structarrays, Enumarrays mit sämtlichen acht underlying-Typen und Grenzwerten, rekursive Arraykonvertierung/feste/dynamische Dimensionen, Index- und RHS-Auswertungsreihenfolge, logisches vs. physisches Layout, 128-Bit-Pop/Push und Strings, rekursive Funktionswerte/Discard, 600 randomisierte verschachtelte COW-Operationen mit Wertorakel, 64 Ebenen Tiefe und fehlerhafte Typgröße, zyklische/unbekannte Typen, nominale Typfehler und const- sowie Bounds-Diagnosen, 1800 Iterationen verschachtelter Allokations-/Cleanup-Stress unter 64 MiB RLIMIT_AS (Linux), PE-Cross-Target.

259 vorherige Testmethoden erhalten; alte Negativfälle für jetzt zulässige nested Typen durch weiterhin unzulässige heterogene/inkompatible Typen ersetzt. 1 neuer isolierter Standalone-Test ohne Projektdateien/Compiler-PATH, drei zusätzliche Windows-Host-/Runtime-Mocks: Win64-Host erzeugt ELF, WINDOWS=1 Runtime mit API-Doubles führt reale User-IR als Linux-ELF aus, PE-Snapshot bytegleich zum Linux-Cross-Build. Mocks sind keine tatsächliche Windows-Loader-/WinAPI-Ausführung.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log. Vollständige Paketprüfung im ausgelieferten Prüfprotokoll. Kein echter Windows-Lauf für 0.0.11 im Testsystem.
