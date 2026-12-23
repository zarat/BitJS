# Entwicklungsprotokoll 0.0.18-generics – 21.12.2026

**Ausgangspunkt:** Anwender wollte nach Interfaces/abstract/final das nächste Release mit Generics beginnen.

**Entscheidungen:** Explizite statische Monomorphisierung statt Erasure/Boxing; Klassen, Structs, Interfaces und freie Funktionen. Lexerbasierte native Vorstufe mit Originalquellen-Abbildung, kanonischen Typargumenten und Cache nach Vorlage + konkreter Typkombination. Körperprüfung bei Instanziierung, keine ungenutzten Maschinencodekopien. Generische Typen invariant; separate static-Slots. Kein Forward-Graph, keine Inferenz/Constraints oder Methodentypparameter. Stackschutz für rekursiv wachsende Spezialisierungen. Arrayindex-/Längentyp i64 unverändert; konkretes List-Beispiel korrigiert die geplante usize-Schreibweise des vorherigen Roadmap-Beispiels.

**Änderungen:** src/generics.s, core (Vorstufe, interne Typprüfung, Diagnose-Mapping), Buildlisten Linux/Windows und Tests, Version, Beispiel/Handbuch/Status/Roadmap. Runtime unverändert; alte Dokumentation archiviert.

**Prüfungen:** TESTREPORT.md. Native und Legacy Linux, PE-Struktur, Win64-Host-/Runtime-Mocks; reale Windows-Ausführung dieses Releases nicht durchgeführt.

**Nächster Fokus:** 0.0.19 Module/Imports, danach Properties, Überladung, Lifetime und erweiterter Kontrollfluss.
