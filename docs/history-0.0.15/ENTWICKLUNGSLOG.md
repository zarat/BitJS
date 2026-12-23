# Entwicklungsprotokoll 0.0.15-inheritance – 20.12.2026

**Ausgangspunkt:** Anwender bestätigt 0.0.14 auf beiden Plattformen (Compiler-Build, Versionsausgabe, Konto-Beispiel mit sechs korrekten Zeilen).

**Entscheidungen:** Einfachvererbung mit kopiertem Layoutpräfix; statische Typauflösung und virtuelle Laufzeit-VTable getrennt. Geerbte statische Felder teilen Slot. Keine verdeckten Membernamen. Alle Feldinitialisierer vor Konstruktorkörpern, dadurch definierte Feldwerte auch bei Dispatch aus Basis-ctor. Eigener ctor ruft Basis explizit oder parameterlos implizit; fehlender ctor erbt effektive Signatur. readonly direkte Zuweisung im deklarierenden ctor; keine ungeprüften Downcasts.

**Änderungen:** lexer/core/storage, records (Layout, Lookup, Slots, Konstruktoren/Initialisierer, super, access), statements/expressions (Signaturprüfung, Dispatch, super), symbols/binary (Upcast/Identitätsvergleich), arrays/path (readonly und Zyklusguard), runtime/record (Dispatch und DFS), Exports/Templates, Version, Beispiele und Tests. Vorversion archiviert.

**Prüfungen und Grenzen:** TESTREPORT.md und OOP-INHERITANCE.md. Kein echter Windows-Lauf für 0.0.15 hier. Noch keine zyklischen starken Besitzgraphen, keine Interfaces und kein GC. Initialer Vererbungs-Layoutfehler durch nicht definiertes ZF nach imul im Compiler behoben; Regression für großes Memberpräfix und viele Vererbungsstufen.

**Nächster Fokus:** Interfaces/implements, abstract/final, checked downcasts und weiterer Lifetime-Ausbau.
