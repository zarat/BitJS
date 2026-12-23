# Entwicklungsprotokoll 0.0.9-dynamic-arrays – 20.12.2026

**Anwendertest:** Nach 0.0.8 meldet Anwender „funktioniert! weiter gehts“. Die genaue Testabdeckung ist nicht angegeben; keine vollständige Windows-Suite behauptet. Historie in history-0.0.8.

**Entscheidung:** Dynamische Arrays vor weiteren Aggregaten, T[]-Syntax aus Roadmap. [] nur in typisiertem Kontext; nichtleere Literale behalten T[N]. Erlaubte fixe → dynamische Konvertierung nur gleicher Elementtyp. Push/Pop sind an benannte mutable T[] gekoppelt; Wertsemantik per COW. Pop leer und Längenüberschreitung Status 80, kein untypisiertes undefined. Geometrisches Wachstum bis 4096, keine automatische Kapazitätsschrumpfung. Split exakt ein Stringseparator, leere Felder und Unicode-Skalar-Modus erhalten; keine Regex/limit. Layout bleibt privat.

**Änderung:** src/core.s, arrays.s, symbols.s, expressions.s, statements.s und string_methods.s um dynamische Typen, kontextuelle leere Literale, Resize-Methoden und Split erweitert. runtime/array.s: gemeinsamer Header 48 Byte inkl. Kapazität, COW-Growth, Ownership-Transfer bei Pop, Split-Builder. Vier neue Exporte und zwei weitere statische Encodings, eingebettete Templates aktualisiert. Normale Kompilierung weiter ohne externe Tools. Legacy-Version angepasst, Smoke-Skripte, Beispiele und Tests erweitert.

**Prüfungen:** 245 Regressionen pro Backend, 11 Standalone-Tests, 6 Win64-Host-/Runtime-Mocks. 17 neue Tests mit 1200 randomisierten Arrayoperationen, 200 Split-Orakelvektoren, Ressourcenstress, sämtlichen 15 primitiven Elementtypen, Bounds/Compilefehlern. Neuer echter Windows-Test steht aus. Keine AV-/ASLR-/Unwind-Freigabe.

**Nächste Schritte:** nominale Structs und Enums, Layout-/Typmodell, sichere Pointer/Slices, Dateioperationen, Module und FFI. Weitere Collection-Methoden und nested Arrays sind offen.
