# Testreport – BitJS 0.0.14-oop-access-static

Datum: 20.12.2026 · x86-64 Linux-Testhost, Windows-Cross-Target und Win64-API-Mocks.
Anwender meldete: 0.0.13 unter Windows getestet, funktioniert. Das gilt für das Vorgängerrelease. Die neue 0.0.14 benötigt die erneute reale Windows-Abnahme.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen | 304 bestanden / 308 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 305 bestanden / 308 (3 Skips) |
| Standalone-/PE-Tests | 15/15 bestanden |
| Windows-Host-/Runtime-Mocks unter Linux | 20/20 bestanden |
| Vollständige Sprachreferenz-Beispiele | 29/29 ELF und PE kompiliert; Linux ausgeführt |
| Python-freier Smoke-Test | bestanden, Compiler-PATH leer |

Zehn neue Regressionstestmethoden mit Unterfällen: vollständiges Konto-Beispiel, private/protected Zugriff aus derselben Klasse (auch auf fremde Instanz), Zugriff von außen und aus anderer Klasse abgelehnt, private Konstruktoren, Feld-/Array-/Struct-Pfadmutation, temporäre Receiver, Static-/Instanz-Empfänger-Mismatch, this in statischer Methode, doppelte/widersprüchliche Modifikatoren und Namen, statische Initialisierung in Quellreihenfolge inklusive nicht erzeugter Klasse, Instanzinitialisierung pro Objekt, Factory-/Forward-/Mutual-Calls, managed Rückgaben, wide i128/u128-Slots, Compound-/Präfix-/Postfixupdates und for-Update, COW und RC-Klassenreferenzen in Statics, 750 statische Felder (dynamische Tabelle), 2000 Push-/Pop-/String-Ersetzungen, main-Rückgabewert bei Cleanup, PE-Cross-Target.
Ein zusätzlicher Standalone-Test für das OOP-Beispiel (isolierter Compiler, beide Targets); drei weitere Win64-API-Mocks: bytegleiches PE aus Windows-Compilerhost-Mock vs. Linux-Cross, reale generierte IR mit WINDOWS=1 Runtime und ausgeglichener OS-Heap-Bilanz, abgelehnter privater Zugriff erhält vorhandene EXE bytegenau.

Sämtliche 298 Regressionsmethoden aus 0.0.13 erhalten, einschließlich der Architektur-Belastungstests. Bei 28 vorherigen Handbuchbeispielen identische Linux-Ausgabe; das neue Kapitelbeispiel hat exakt die erwartete Ausgabe.

Skips: Tests, die nur für einen Backend-/Hosttyp oder echte Windows-Ausführung gelten. Keine reale Windows-Ausführung der neuen Version in diesem Testsystem. PE-Strukturprüfung und Mocking ersetzen keine Windows-Loader-/WinAPI-Abnahme, antivirale Freigabe oder Produktionszertifizierung.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log, handbook-test.log. Das separat ausgelieferte Prüfprotokoll enthält die Paketprüfung.
