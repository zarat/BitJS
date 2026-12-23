# Entwicklungsprotokoll 0.0.14-oop-access-static – 20.12.2026

**Ausgangspunkt:** Anwender bestätigt Windows-Grundfunktion von 0.0.13. Priorität OOP-Ausbau.

**Entscheidung:** Standard public bleibt für Kompatibilität. private/protected prüfen lexikalischen Klassenowner; protected noch ohne Subklassen. Statische Felder als eigene Prozess-Lifetime-Slots, nicht Teil des Objekts; statische Methoden ohne this. Eager Initialisierung vor main, Quellreihenfolge, reverse Drops. Kein statischer Konstruktor, keine eigene Klasse in Feldinitialisierern, keine implizite Memberauflösung. Separate Sichtbarkeits-/Staticflags; bestehende RC-/COW-Semantik und direkte Methodenlabels erhalten.

**Änderungen:** core/lexer/storage, records (Modifiers, Lookup, statische Feld-/Entry-Emission), statements/expressions (Methodenflags, Empfängerart, statische Zugriffe), symbols (negative Slotkodierung), native_backend (movabs rcx), runtime/program und data, Exports/Templates, Version und Tests/Beispiele. 0.0.13-Dokumentation archiviert.

**Prüfungen:** Siehe TESTREPORT.md und OOP-ACCESS-STATIC.md. Kein echter Windows-Lauf für 0.0.14 hier.

**Nächste Schritte:** readonly und Vererbung/geschützter Zugriff in Nachkommen, virtual/override, Interfaces, abstrakte Klassen, Generics.
