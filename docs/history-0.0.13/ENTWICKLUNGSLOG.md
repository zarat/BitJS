# Entwicklungsprotokoll 0.0.13-dynamic-architecture – 20.12.2026

**Ziel:** Künstliche Kapazitäten aus dem Prototyp entfernen, vor dem weiteren OOP-Ausbau.

**Entscheidung:** Dynamische Vektoren mit geometrischem Wachstum, stabile Arena-Records für langlebige Compilerreferenzen. Bestehende native ABI für Aufrufe, RC und COW erhalten; private Recorddeskriptoren werden inkompatibel erweitert. 64-Bit-Layoutarithmetik mit Fehlerprüfungen, Stack-Probing. Keine neue Implementierungssprache.

**Änderungen:** src/memory.s, storage.s, core.s, native_cli.s, native_backend.s, native_image.s, symbols.s, statements.s, arrays.s, records.s, expressions.s; runtime heap/array/record/path/os, aktualisierte Runtime-Exports und Templates; GNU-Legacy-/Windows-CMD-Bootstrap; Regressionen und Win64-Mocks; Smoke-Beispiel und Referenz.

**Prüfungen:** Siehe TESTREPORT.md und DYNAMIC-COMPILER.md. Release 0.0.12 in docs/history-0.0.12 erhalten.

**Nächste Schritte:** Sichtbarkeit, static und weiterer OOP-Ausbau; langfristig Hash-Tabellen, modulare AST/IR-Architektur, verbesserte Slotverwaltung, Pointer/FFI und Self-Hosting.
