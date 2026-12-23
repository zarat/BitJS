# Testreport – BitJS 0.0.18-generics

Datum: 21.12.2026 · x86-64 Linux-Testhost, Windows-Cross-Target und Win64-API-Mocks.
Anwender hat 0.0.14 unter Windows und Linux/WSL aus Quellen gebaut und ausgeführt. Eine echte Windows-Ausführung der neuen Version ist noch erforderlich.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen | 360 bestanden / 364 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 361 bestanden / 364 (3 Skips) |
| Standalone-/PE-Tests | 19/19 bestanden |
| Windows-Host-/Runtime-Mocks unter Linux | 29/29 bestanden |
| Automatisierte Tests gesamt | 769 bestanden / 776 (7 Skips) |
| Vollständige Sprachreferenz-Beispiele | 34/34 ELF und PE kompiliert; Linux ausgeführt, Ausgaben bytegenau |
| Nativer Smoke-Test | bestanden, Compiler-PATH leer |

17 neue Sprachtestmethoden einschließlich zahlreicher Unterfälle: vollständiges Beispiel, kanonische primitive Aliase/Arraygrößen, separate Statische Slots, Struct-COW mit u128 und Strings, direkte generische Funktionsrekursion, generische Interface-/Klassenvererbung/abstract/final und geprüfte Casts, unterschiedliche Spezialisierungen, verschachtelte Typargumente und Shiftoperatoren, Interpolation einschließlich verschachtelter Templates, konkrete Defaults und Arrays, Selbstreferenzen in Methoden-/Interface-Signaturen, falsche Arity/Typen/Verträge/Template- oder Parameterdeklarationen, nicht auflösbare und rekursiv wachsende Spezialisierungen, 120 konkrete nominale Spezialisierungen, Originalquellen-Diagnose, Kommentare und PE-Cross-Target. Alle 347 bisherigen Testmethoden inhaltlich erhalten.

Ein neuer isolierter Standalone-Test; zwei Win64-Mocks: bytegleiches PE aus Windows-Compilerhost-Mock vs. Linux-Cross, WINDOWS=1 Runtime mit generischen konkreten Klassen/Arrays/Strings und kompletter OS-Heap-Freigabe. 33 bisherige Handbuchcodeblöcke bytegenau wie 0.0.17, neuer Block geprüft.

Skips betreffen Host-/Backend-spezifische Tests. Kein echter Windows-Loader-Lauf hier; PE-Strukturprüfung und Mocks ersetzen keine Windows-Abnahme. Kein Produktionsreife-, Antivirus- oder vollständiges ABI-Versprechen. GNU Binutils/Shell nur beim Compilerquellbootstrap; normale native Kompilation nachweislich mit leerem PATH. Generics-Beschränkungen: GENERICS.md.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log, handbook-test.log. Das separat ausgelieferte Prüfprotokoll enthält zusätzlich die Paketprüfung.
