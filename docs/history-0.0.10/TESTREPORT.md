# Testreport – BitJS 0.0.10-records-enums

20.12.2026 · Linux x86-64. Python nur für optionale Tests/Referenzorakel, nicht im Compiler/Bootstrap.

| Suite | Gesamt | Bestanden | Skips | Fehler |
|---|---:|---:|---:|---:|
| Native Backend | 259 | 255 | 4 | 0 |
| Legacy Backend | 259 | 258 | 1 | 0 |
| Standalone | 12 | 12 | 0 | 0 |
| Windows-Host-/Runtime-Mocks auf Linux | 9 | 9 | 0 | 0 |

Native Skips: echter Windows-Lauf, Legacy-Objektmodus -c, Legacy-Cache, Legacy-externer-Assembler-Ausfall. Legacy Skip: echter Windows-Lauf.

14 neue Regressionstestmethoden (mit Unterfällen): Beispiel; alle 15 primitiven Feldtypen; signierte/unsignierte Min-/Max-Grenzen der acht Enum-Underlying-Typen; automatische Payload-Ausrichtung 1/2/4/8/16; String-Cleanup, Kopien, Discard, temporäre Feldwerte, rekursive Funktionsparameter/Rückgaben, Scope/continue/break; 350 randomisierte Struct-Operationen mit Wertorakel; nominale Typfehler, unvollständige/falsche Initialisierung, const, ungültige Casts und Operatoren, Duplikat- und Grenzdiagnosen; maximale 64 Typen, 32 Felder, 512 Byte Payload; Windows-PE-Cross-Target.

Ein neuer isolierter Standalone-Test ohne Projektdateien und mit leerem PATH für beide Ziele. Drei neue Windows-Mocks: Compilerhost erzeugt ELF, Windows-Heap-/Output-API-Modell linkt WINDOWS=1 Runtime mit realer User-IR als Linux-ELF, PE-Snapshot bytegleich zum Linux-Cross-Build. Mocks sind keine tatsächliche Windows-Loader-/WinAPI-Ausführung.

Alle 245 Regressionen der Vorversion erhalten. Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log. Vollständige Paketprüfung im ausgelieferten Prüfprotokoll. Kein echter Windows-Lauf für 0.0.10 im Testsystem.
