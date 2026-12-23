# Entwicklungsprotokoll 0.0.17-interfaces – 21.12.2026

**Ausgangspunkt:** Nach globals/defaults (0.0.16) OOP gemäß Roadmap ausbauen.

**Entscheidungen:** Nominale Interface-Referenz als einfacher identischer Objektgriff. Transitive Zuordnung und Methodenverträge im dynamischen Descriptor; mehrere Interfaces, nur eine Basisklasse. Abstrakte Slots ohne Körper, konkrete Klassen vollständig validiert. final verhindert Ableitung/Override. instanceof und fehlersichere explizite Casts mit Status 82, kein null und keine Flow-Typverfeinerung. Interface-Casts stets dynamisch möglich, reine unverwandte Klassen statisch abgelehnt. Keine Defaultmethoden oder Überladung.

**Änderungen:** Lexer, Parser/Typprüfung (core, records, expressions, statements, symbols, binary), Runtime/record, native Exports und beide Templates, Tests und Beispiel. Vorherigen negativen Subfall für expliziten Downcast durch getestete neue Semantik ersetzt. Altstand archiviert. Kein Python bei normaler Compilernutzung.

**Prüfungen:** TESTREPORT.md, OOP-INTERFACES.md. Linux real, Windows PE und Win64-Mocks; Windows-Loader-Abnahme durch Anwender offen.

**Nächster Fokus:** Generics, anschließend Module; weitere Lebensdauer-/Ressourcenmerkmale aus ROADMAP.md.
