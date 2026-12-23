# Entwicklungsprotokoll 0.0.10-records-enums – 20.12.2026

**Anwenderziel:** Der Nutzer hat ausdrücklich klargestellt, dass die Sprache objektorientiert sein soll (Klassen, Interfaces, Vererbung als zentrales Entwicklungsziel). Daraufhin die frühe OOP-Phase vor den allgemeinen Pointer-/Modul-/FFI-Meilensteinen priorisiert. 0.0.10 implementiert die vorbereitenden nominalen Datentypen; keine Klassen als bereits implementiert darstellen.

**Entscheidung:** Structs sind COW-Werttypen mit natürlichem Layout und expliziter vollständiger, geordneter Feldinitialisierung. Enums nominal mit explizitem 8–64-Bit-Integer-Untertyp und explizit eindeutigen Variantenwerten; nur sicherer Cast zur underlying-Repräsentation. Begrenzung auf flache primitive/Enumfelder verhindert noch nicht spezifizierte rekursive Besitzstrukturen. Layout bleibt privat, keine C-ABI-Zusage. Grenze 64 Typen/32 Member. Klassen später mit eigener Referenzsemantik.

**Implementierung:** src/records.s, runtime/record.s neu. Lexer, Typauflösung, Ausdrucks-/Statementparser, Binäroperatoren, Scope-Drops, Zuweisung, Call-Discard, sizeof/alignof erweitert. Runtime erhält RC-Header, immutable Descriptor im Usercode, Copy-on-Write inkl. String-Ownership und Live-Zähler. Fünf neue Exporte und ein statisches Encoding; ELF-/PE-Templates frisch erzeugt. Bootstrap für Linux und Windows, Legacy-Pfade und Mockfixtures erweitert; keine neuen Produktionsabhängigkeiten.

**Prüfungen:** 259 Regressionen je Backend, 12 Standalone, neun Windows-Host-/Runtime-Mocks. Neuer records.bjs/EXPECTED-RECORDS.txt, Windows-/Linux-Smoke erweitert. Echte Windows-Ausführung 0.0.10 steht aus.

**Nächste Schritte:** Klassen mit new/this/Konstruktoren/Methoden, eigene Objekt-Ownership und Destruktoren, anschließend Vererbung/Polymorphismus und Interfaces/Generics. Weitere Aggregate (nested, Arrays von Structs, Union/Bitfelder), Pointer, Module, Dateisystem und FFI bleiben offen.
