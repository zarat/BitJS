# Entwicklungsprotokoll 0.0.11-aggregate-types – 20.12.2026

**Anwenderentscheidung:** Vor Klassen sollen auch verschachtelte Structs, Arrays von Structs/Enums, Arrays in Structs, mehrdimensionale Arrays, verkettete Zuweisungen und rekursive Ownership funktionieren. Alle diese Teilziele im aktuellen Milestone umgesetzt; Klassen als nächstes.

**Design:** Typ-ID-Interning statt 8-Bit-Elementcode. Azyklische Typen in Deklarationsreihenfolge, 64 Aggregattiefen, <=64 MiB logische Größe, 8192 Arraytypen. Rekursive Dimensionskonvertierung fest→dynamisch ohne Elementpromotion. Logisches Layout natürlich ausgerichtet, private physische Aggregate-Zellen sind 8-Byte-Handles; kein ABI-Versprechen. Gekettete einfache Mutation an benannter mutable Wurzel; Indizes/RHS einmal, dann aktuelle Root-Bindung. Nested Resize auch als Expression. Read-Snapshot vor Indexauswertung.

**Implementierung:** src/arrays.s, symbols.s, records.s, expressions.s, statements.s, storage.s, string_methods.s und core.s erweitert. Runtime array.s/record.s verwalten rekursive Storage-Tags; path.s neu für Traversierung, detach und Move-up. Zwei Exporte ergänzt, 81 insgesamt; 106 statische Encodings. Win/Linux-Bootstrap, Legacy-Pfade, Fixtures und Smoke aktualisiert; Runtime-Templates erneuert.

**Prüfungen:** 275 Regressionen je Backend, 13 Standalone, 12 Windows-Host-/Runtime-Mocks. Neu: kombinierter Aggregatbeispieltest, 600 randomisierte Pfadoperationen, 1800 Cleanup-Iterationen unter 64 MiB und 64 Ebenen. Realer Windows-Lauf offen. Dokumente früherer Releases erhalten.

**Nächste Schritte:** Klassen (new/this, Instanzen, Konstruktoren und Methoden), Objekt-Ownership/Destruktoren, Vererbung/Dispatch, Interfaces und Generics. Pointer, repr(C), Module und FFI bleiben offen.
