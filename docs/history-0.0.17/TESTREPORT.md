# Testreport – BitJS 0.0.17-interfaces

Datum: 21.12.2026 · x86-64 Linux-Testhost, Windows-Cross-Target und Win64-API-Mocks.
Anwender hat 0.0.14 unter Windows und Linux/WSL aus Quellen gebaut und ausgeführt. Eine echte Windows-Ausführung der neuen Version ist noch erforderlich.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen | 343 bestanden / 347 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 344 bestanden / 347 (3 Skips) |
| Standalone-/PE-Tests | 18/18 bestanden |
| Windows-Host-/Runtime-Mocks unter Linux | 27/27 bestanden |
| Automatisierte Tests gesamt | 732 bestanden / 739 (7 Skips) |
| Vollständige Sprachreferenz-Beispiele | 33/33 ELF und PE kompiliert; Linux ausgeführt, Ausgaben bytegenau |
| Nativer Smoke-Test | bestanden, Compiler-PATH leer |

14 neue Sprachtestmethoden einschließlich zahlreicher Unterfälle: Beispiel, Interface-Diamant und geerbte virtuelle/direkte Implementierungen, managed Argumente und u128, selbstreferenzielle Signaturen, transitive Typzugehörigkeit, Erfolg und Trap 82 von Down-/Interface-Casts, abstrakte/erneut abstrakte Methoden, ausstehende Interfaceverträge, unzulässige Verträge sowie Referenzoperationen, Zyklusguard, 600 Methodenslots und 520 Interfaces, Cross-PE. Alle 333 bisherigen Testmethoden erhalten. Ein bisher negativer expliziter Downcast wird jetzt durch neue Positiv-/Trap-Tests ersetzt. Alter Speichertest benannte die Variable final; wegen des neuen reservierten Worts in last umbenannt, identische Semantik und Sollausgabe.

Ein neuer isolierter Standalone-Test; zwei Win64-Mocks: bytegleiches PE aus Windows-Compilerhost-Mock vs. Linux-Cross, WINDOWS=1 Runtime mit Dispatch, Casts, Arrays und vollständiger OS-Heap-Freigabe. 32 bisherige Handbuchcodeblöcke bytegenau wie 0.0.16, neuer Block geprüft.

Skips betreffen Host-/Backend-spezifische Tests. Kein echter Windows-Loader-Lauf hier; PE-Strukturprüfung und Mocks ersetzen keine Windows-Abnahme. Kein Produktionsreife-, Antivirus- oder vollständiges ABI-Versprechen. GNU Binutils/Shell nur beim Compilerquellbootstrap; normale native Kompilation nachweislich mit leerem PATH.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log, handbook-test.log. Das separat ausgelieferte Prüfprotokoll enthält zusätzlich die Paketprüfung.
