# Entwicklungsprotokoll 0.0.8-arrays – 20.12.2026

**Plattformstatus:** Anwender: „funktioniert, linux und windows“. Bezieht sich auf 0.0.7 nach PE-Layoutfix. Keine Angabe zum Umfang der Testfälle. Bisherige Historie in history-0.0.7.

**Entscheidung:** Typisierte Arrays als nächster fachlicher Meilenstein, vor dynamischen Arrays/Structs/Pointer. Nach Roadmap Wertsemantik und zusammenhängender Elementbereich. Für bestehende 16-Byte-Slots private RC/Copy-on-Write-Handles; T[N] 1..4096 mit homogenen nichtleeren Literalen. Keine implizite elementweise Konvertierung; kein öffentliches FFI-Layout; Indexzuweisung nur einfaches "=" an mutable Arraynamen. Kein neuer Interpreter, keine zusätzlichen Produktionswerkzeuge.

**Geänderte Komponenten:** src/arrays.s (Typ-/Literal-/Indexzuweisungsparser), core.s (Typcode), symbols.s (Typgröße/Ownership), expressions.s (Literal/Index/length/retain/alignof), statements.s (Index-Lvalues/Discard), runtime/array.s (packed payload/RC/COW/Bereichsprüfung), program.s/data.s (Invariante), native_exports.inc/native_encodings.inc/native_templates.inc regeneriert. Linux und Windows Bootstrap-/Legacy-Skripte sowie Testfixtures aktualisiert. Neue Compiler-Version 0.0.8-arrays; Legacy 0.0.8-arrays-legacy. Alle Beispiele und Produktions-Buildskripte im vollständigen Quellpaket.

**Prüfungen:** 228 Tests pro Backend, 10 Standalone-Tests und 4 Win64-Host-/Runtime-Mocks. Einzelheiten TESTREPORT.md. Echte Windows-Ausführung 0.0.8 bleibt Anwender-Gate. Keine AV-Freigabe/ASLR-/Unwind-Zertifizierung.

**Nächste Schritte:** dynamische Arrays (inkl. split), strukturiertes Typ-/Layoutmodell für Structs/Enums, Pointer/Slices mit Lifetime- und Boundskonzept, Modul- und FFI-Pfad. Keine davon als fertig ausgegeben.
