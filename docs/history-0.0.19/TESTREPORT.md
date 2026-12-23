# Testreport – BitJS 0.0.19-modules

Datum: 21.12.2026 · x86-64 Linux-Testhost, Windows-Cross-Target und Win64-API-Mocks.
Anwender hat 0.0.14 unter Windows und Linux/WSL aus Quellen gebaut und ausgeführt. Eine echte Windows-Ausführung der neuen Version ist noch erforderlich.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen | 360 bestanden / 364 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 361 bestanden / 364 (3 Skips) |
| Standalone-/PE-Tests | 20/20 bestanden |
| Windows-Host-/Runtime-Mocks unter Linux | 31/31 bestanden |
| Neue native Modultests | 22/22 bestanden |
| Automatisierte Tests gesamt | 794 bestanden / 801 (7 Skips) |
| Vollständige Sprachreferenz-Beispiele | 35/35 ELF und PE kompiliert; Linux ausgeführt, Ausgaben bytegenau |
| Nativer Smoke-Test | bestanden, Compiler-PATH leer |

22 neue Testmethoden mit Unterfällen: dreiteiliges OOP-Beispiel, Exporte aller Deklarationsarten, Module mit gleichen privaten Namen, Nominalidentität, Generics über Module und Aliasgrenzen, generische Interface-/Vererbung und sichere Casts, Definition-Scope und private Typen, Diamantgraph und Initialisierungsreihenfolge, let/const, ungültige Imports/Exporte, fehlende Dateien und Zyklen, Originalquellendiagnosen inkl. generischer Fehler, Pfade mit Unicode/Leerzeichen und relatives Verzeichnis, Hardlink/Symlink/FIFO, Quelldatei-/Ausgabeschutz, 150 Module, leere/große/ungültige UTF-8-Dateien, reproduzierbares ELF und PE. Alle 364 bisherigen Sprachtestmethoden erhalten.

Zusätzlich isoliertes dreiteiliges Beispiel mit kopiertem Standalone-Compiler, leerem PATH und beiden Zielformaten. Windows-Compilerhost-Mock erzeugt für dasselbe Modulprojekt ein zur Linux-Cross-Ausgabe bytegleiches PE; WINDOWS=1 Runtime-Mock prüft genaue Ausgabe und vollständige Heap-Freigabe. Linux-/Windows-Smoke-Skripte enthalten das Projekt. 34 alte Handbuchbeispiele und das neue Modulprojekt werden separat geprüft.

Skips betreffen Host-/Backend-spezifische Tests. Kein echter Windows-Loader-Lauf hier; PE-Strukturprüfung und Mocks ersetzen keine Windows-Abnahme. Kein Produktionsreife-, Antivirus- oder vollständiges ABI-Versprechen. GNU Binutils/Shell nur beim Compilerquellbootstrap; normale native Kompilation mit leerem PATH nachgewiesen. Modulbeschränkungen: MODULES.md.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log, modules-test-report.log, handbook-test.log. Das separat ausgelieferte Prüfprotokoll enthält zusätzlich die Paketprüfung.
