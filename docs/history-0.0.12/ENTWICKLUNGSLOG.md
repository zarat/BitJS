# Entwicklungsprotokoll 0.0.12-classes – 20.12.2026

**Ziel:** Weiterführung der Objektorientierung nach 0.0.11. Klassen, Instanzen, new/this, Konstruktoren, Instanzmethoden mit nomineller Typidentität und deterministischer Referenzzählung.

**Entscheidung:** Structs/Arrays bleiben Wertcontainer mit Copy-on-Write; Klassen sind geteilte Ref-Count-Objekte ohne COW, sizeof/alignof 8. Typgraph der Felder muss azyklisch sein; null/weak references und Destruktoren offen. Defaultprimitive 0/false/U+0000, leere Strings/Arrays; andere Felder explizit initialisieren. Feldinitialisierer pro Instanz vor den Konstruktorargumenten, Methoden aller Signaturen vor Körpern erfasst. Kein impliziter Zugriff ohne this. Const-Objektreferenz ist nicht rebindbar, aber Objekt veränderbar. Statisch gebundene Methoden; keine VTable. Klassenreferenzen in Arrays/Structs behalten Identität.

**Änderungen:** Kern/Token und Typen, Records-Parser und Methodensignaturen, Statement-/Call-/Postfix-Parser, Compound-/Postfix-Pfadmutation, Record-Heapflag/Identitätsvergleich, Native-Exports und reproduzierbare Runtime-Templates. 82 Runtime-Exporte und unverändert 106 statische Encoder-Muster. Neue Beispiele und Smoke-Skripte, Sprachvertrag CLASSES.md, aktualisierte Referenz, Status, Roadmap. Kein Python/externe Werkzeuge zur normalen Kompilation.

**Prüfungen:** 292 Regressionen je Backend, 14 Standalone, 15 Win64-Mocks. Zufalls-Aliasmodell (500 Operationen), 1800 Cleanup-Schleifen unter 64 MiB; echte Linux-Ausführung. Windows-PE-Struktur und ABI-Mocks, realer Windows-Lauf offen. Alte Dokumentation archiviert.

**Nächste Schritte:** private/public, static und weiterer Lifetime-Ausbau; danach Vererbung/Dispatch, Interfaces und Generics. Pointer, repr(C), Module und FFI bleiben offen.
