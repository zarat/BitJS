# Testreport – BitJS 0.0.13-dynamic-architecture

Datum: 20.12.2026 · x86-64 Linux-Testhost, Windows-Cross-Target und Win64-API-Mocks.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen | 294 bestanden / 298 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 295 bestanden / 298 (3 Skips) |
| Standalone-/PE-Tests | 14/14 bestanden |
| Windows-Host-/Runtime-Mocks unter Linux | 17/17 bestanden |
| Vollständige Sprachreferenz-Beispiele | 28/28 ELF und PE kompiliert; Linux ausgeführt |
| Python-freier Smoke-Test | bestanden, Compiler-PATH leer |

Sechs zusätzliche Regressionstestmethoden sowie aktualisierte frühere Kapazitätstests: Nutzung von >128 Funktionen, >8 Parametern inklusive Klassenmethoden, >256 Lokalbindungen, >64 nominalen Typen, >32 Feldern einschließlich Payload >65535 Bytes, >8192 Arraytypen, >4096 Arrayelementen (Literal, Push, Copy-on-Write, Split), >256 KiB Quelle, >4 MiB Code, >262144 benannten/numerischen Labels, sizeof >4 GiB. Kompilation bei erzwungenem Speichermangel bricht kontrolliert ab, vorhandene Ausgabedatei bleibt bytegenau unverändert. Logisches Layout mit signed-64-Bit-Überlauf wird zurückgewiesen. Zusätzlich zwei neue Win64-Mocks: Compilerhost mit wachsendem Source-/IR-/Image-Puffer und >1 MiB PE-Publikation (bytegleich zu Linux-Cross-Build), Runtime mit 20000 Arrayelementen, Klassenmethode und 64-Bit-sizeof.

Skips: Tests, die nur für einen Backend-/Hosttyp oder echte Windows-Ausführung gelten. Kein realer Windows-Lauf in diesem Testsystem. PE-Strukturprüfung und Mocking ersetzen keine Windows-Loader-/WinAPI-Abnahme, antivirale Freigabe oder Produktionszertifizierung. Die Architektur besitzt weiterhin die in DYNAMIC-COMPILER.md dokumentierten Schutz- und Plattformgrenzen.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log, handbook-test.log. Das separat ausgelieferte Prüfprotokoll enthält die Paketprüfung.
