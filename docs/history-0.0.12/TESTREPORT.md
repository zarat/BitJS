# Testreport – BitJS 0.0.12-classes

20.12.2026 · Linux x86-64. Python nur für optionale Tests/Referenzorakel, nicht im Compiler/Bootstrap.

| Suite | Gesamt | Bestanden | Skips | Fehler |
|---|---:|---:|---:|---:|
| Native Backend | 292 | 288 | 4 | 0 |
| Legacy Backend | 292 | 291 | 1 | 0 |
| Standalone | 14 | 14 | 0 | 0 |
| Windows-Host-/Runtime-Mocks auf Linux | 15 | 15 | 0 | 0 |

Native Skips: echter Windows-Lauf, Legacy-Objektmodus -c, Legacy-Cache, Legacy-externer-Assembler-Ausfall. Legacy Skip: echter Windows-Lauf.

17 neue Regressionstestmethoden mit Unterfällen: vollständiges Klassenbeispiel; leere Klasse und Default-/explizite Initialisierung; Referenzidentität, Rebinding und const; Forward-/Mutual-Methoden inklusive verschachtelter Templateinterpolation, Namespaces und nominale Inkompatibilität; managed Argumente, wide Resultate, Receiver- und Argumentauswertungsreihenfolge; verschachtelte Struct-/Array-/Klassenkombinationen; sieben explizite Argumente; negative Initialisierungs-/Zyklus-/Aufruf-/Typprüfungen; Compound-/Postfix-Pfadanweisungen; frühe Konstruktorrückgabe; 500 zufallsgenerierte Alias-/Rebind-/Mutationsoperationen mit Python-Referenzmodell; 1800 Cleanup-Iterationen unter 64 MiB RLIMIT_AS (Linux); PE-Cross-Target.

275 vorherige Regressionstestmethoden erhalten, bislang negative Compound-/Postfix-Pfadtests durch weiterhin fehlerhafte Typkombinationen ersetzt. 1 neuer Standalone-Test ohne Projektdateien bzw. Compiler-PATH; drei zusätzliche Windows-Host-/Runtime-Mocks: Win64-Host erzeugt ELF, WINDOWS=1 Runtime mit API-Doubles führt reale User-IR als Linux-ELF aus, PE-Snapshot bytegleich zum Linux-Cross-Build.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log. Vollständige Paketprüfung im ausgelieferten Prüfprotokoll. Kein echter Windows-Lauf für 0.0.12 im Testsystem.
