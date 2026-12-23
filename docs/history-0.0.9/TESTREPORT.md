# Testreport – BitJS 0.0.9-dynamic-arrays

20.12.2026 · Linux x86-64. Python nur für optionale Tests/Referenzorakel, nicht im Compiler/Bootstrap.

| Suite | Gesamt | Bestanden | Skips | Fehler |
|---|---:|---:|---:|---:|
| Native Backend | 245 | 241 | 4 | 0 |
| Legacy Backend | 245 | 244 | 1 | 0 |
| Standalone | 11 | 11 | 0 | 0 |
| Windows-Host-/Runtime-Mocks auf Linux | 6 | 6 | 0 | 0 |

Native Skips: echter Windows-Lauf, Legacy-Objektmodus -c, Legacy-Cache, Legacy-externer-Assembler-Ausfall. Legacy Skip: echter Windows-Lauf.

17 zusätzliche Tests: 15 Elementtypen mit Push/Pop und Wertkopien, kontextuelles [], fixe → dynamische Typbindung, Shared-Empty/COW, Pop-Discard und Ownership, rekursive Parameter/Rückgaben, Auswertungsreihenfolge (auch Push mit Pop-Argument), for-Updates, 4096-Grenze, 2500 Schleifendurchläufe inkl. String-Cleanup (64 MiB RLIMIT_AS Linux), 1200 randomisierte Push/Pop/Copy/Set/Get/Length-Vergleiche mit Python-Wertorakel, Split-Leerfälle/Unicode/NUL, nonoverlap, 4096-Grenze, 200 randomisierte Split-Vergleiche, Typfehler und Laufzeittraps, PE-Cross-Target. Neuer isolierter Standalone-Dynamic-Test mit leerem PATH, PE-Struktur und tatsächlicher Host-Ausgabe. Zwei neue Win64-Host/Runtime-Mocks: Compiler mit COFF-Template-Snapshot baut ELF, WINDOWS=1 Runtime linkt IR als Linux-ELF mit Win64-API-Doubles; Heap-Flags, Aufrufkonvention, Allokationsbilanz, bytegenaue Beispielausgabe. Keine echte WinAPI-/PE-Laufzeitabnahme.

Vorhandene Tests 0.0.8 vollständig erhalten. Logdateien test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log. Vollständiger frischer Paketbau und isolierte Binärarchivprüfung im separaten Prüfprotokoll. Nutzerbestätigung 0.0.7 Linux/Windows und 0.0.8-Funktion protokolliert; neue 0.0.9 real auf Windows erneut testen.
