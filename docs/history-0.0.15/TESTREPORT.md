# Testreport – BitJS 0.0.15-inheritance

Datum: 20.12.2026 · x86-64 Linux-Testhost, Windows-Cross-Target und Win64-API-Mocks.
Anwender hat 0.0.14 unter Windows CMD und Linux/WSL aus Quellen gebaut, --version geprüft und examples/oop-access-static.bjs mit den sechs exakt erwarteten Ausgabezeilen ausgeführt. Die neue 0.0.15 benötigt die erneute reale Windows-Abnahme.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen | 317 bestanden / 321 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 318 bestanden / 321 (3 Skips) |
| Standalone-/PE-Tests | 16/16 bestanden |
| Windows-Host-/Runtime-Mocks unter Linux | 23/23 bestanden |
| Gesamt automatisierte Tests | 674 bestanden / 681 (7 Skips) |
| Vollständige Sprachreferenz-Beispiele | 30/30 ELF und PE kompiliert; Linux ausgeführt |
| Python-freier Smoke-Test | bestanden, Compiler-PATH leer |

13 neue Sprachtestmethoden einschließlich zahlreicher Unterfälle: Beispiel; Basis-/eigene Feldinitialisierung und Konstruktorreihenfolge; automatische und explizite super-Aufrufe; dynamischer Aufruf aus Basiskonstruktor; protected/private/static, direkter super-Aufruf, Upcast in Parametern, Rückgaben, Structs und Arrays; virtuelle Methoden mit String-, i128/u128- und Arrayargumenten; mehrere Slots, mehrere Geschwister-Unterklassen, Identitätsvergleich; readonly inklusive direkte Konstruktorzuweisung, Wertpfad und Referenzsemantik; abgelehnte Downcasts, invariant bleibende Arrays, falsche override-Signaturen, Sichtbarkeitsreduktion und unzulässige Konstruktoren; 80 Vererbungsstufen mit 90 Feldern/Slots; 600 virtuelle Methoden plus weiterer Slot im Kind; direkte und indirekte Besitzzyklen, gemeinsam besessene DAGs; PE-Cross-Target.

Ein weiterer isolierter Standalone-Test für das Vererbungsbeispiel (beide Targets). Drei zusätzliche Win64-API-Mocks: bytegleiches PE aus Windows-Compilerhost-Mock vs. Linux-Cross, dynamisch generierte IR mit WINDOWS=1 Runtime und ausgeglichener OS-Heap-Bilanz für Vererbung, sowie Zyklusguard mit mehrfach geteiltem Objekt und vollständiger Freigabe. Alle 308 alten Regressionsmethoden erhalten. Die 29 vorherigen Handbuchbeispiele liefern bytegenau dieselbe Linux-Ausgabe; das neue Kapitelbeispiel liefert die dokumentierte Ausgabe. Kein Windows-Loader-Lauf hier. Skips betreffen Host-/Backend-spezifische Tests.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log, handbook-test.log. Das separat ausgelieferte Prüfprotokoll enthält zusätzlich die Paketprüfung.
