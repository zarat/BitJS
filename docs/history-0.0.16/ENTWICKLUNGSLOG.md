# Entwicklungsprotokoll 0.0.16-global-bindings – 21.12.2026

**Ausgangspunkt:** Anwender wollte nach einem konkreten nicht kompilierbaren Beispiel mit globalem let i:i32; sowohl globale Variablen als auch typisierte Deklarationen ohne expliziten Initialisierer.

**Entscheidungen:** Globale let/const in Quellreihenfolge sichtbar; keine Vorwärtsreferenzen oder Selbstinitialisierung. Dateiscope-Bindung kollidiert nicht mit Typ-/Funktionsnamen; lokale Namen dürfen globale verdecken. Prozessslots mit statischen Klassenfeldern geteilt. Typisierte Defaults gelten konsistent auch für Klassenfelder. Enum: erste deklarierte Variante statt stillschweigend ungültigem Nullwert. Kein auto-new/null; const expliziter Initialisierer. Andere Anwenderanfragen zu Float-Literalen und Stringmutation sind noch nicht umgesetzt.

**Änderungen:** core/storage/symbols/statements (globale Bindings, lookup, Initialisierer), expressions (lookup), records (rekursive Defaults, pro Struct gecachte Default-Helper, gemeinsamer Felddefault), runtime/array (Festarray-Fill), Exports/Templates, Version und Tests/Beispiele. Bestehende Default-Verbote für Enum/Struct/Festarray-Klassenfelder bewusst durch gültige Defaults ersetzt; zugehörige Subcases in neue Positivtests überführt. Altstand archiviert.

**Prüfungen:** TESTREPORT.md und GLOBAL-BINDINGS.md. Direkter Linux-Lauf, PE-Strukturprüfung, Win64-Mocks; kein echter Windows-Loader-Lauf dieser Version. Compiler weiterhin standalone.

**Nächster Fokus:** OOP-Interfaces/abstract/final und checked casts in separatem Release; danach weitere Sprachergänzungen.
