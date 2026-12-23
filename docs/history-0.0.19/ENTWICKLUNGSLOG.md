# Entwicklungsprotokoll 0.0.19-modules – 21.12.2026

**Ausgangspunkt:** Nach 0.0.18-Generics sollte das nächste Release Module und Imports implementieren.

**Entscheidungen:** Benannte ES-/TS-ähnliche Imports und Deklarationsexporte, explizite relative Dateipfade statt Paketauflösung, ein vollständiger nativer Programm-Imagebuild statt separater Objektmodule. Definition-Scope bei Templates, Nutzungs-Scope für Argumenttypen; keine semantische Capture durch gleichnamige Modul-Typen. DFS, Dateiidentität und aktive Zyklusmarkierung; 128 Ebenen Stackschutz. Echte Dateiscope-Isolation durch kanonische Symbolidentitäten, Rückabbildung auf Originaldateien. Kein Re-Export, keine Zyklen oder allgemeine Forward-Deklarationen. Linux lehnt FIFOs nichtblockierend ab; Windows verwendet vorhandene Wide-Path-/Dateiidentitäts-APIs. Vorhandenes globales Initialisierungs- und Ownership-Modell weiterverwendet.

**Änderungen:** src/modules.s, Lexer/Core/Namespaces/Generics/CLI, Buildlisten Linux/Windows/Legacy, Version, Tests, Beispiele, Smoke-Skripte, Sprachhandbuch, normativer Vertrag MODULES.md, Status und Roadmap. Runtime/Templates semantisch unverändert. Archivierte 0.0.18-Dokumentation.

**Prüfungen:** TESTREPORT.md. Native und Legacy Linux, PE-Struktur, Win64-Host-/Runtime-Mock; echte Windows-Ausführung nicht durchgeführt.

**Nächster Fokus:** 0.0.20 Properties/Getter/Setter, Überladung und Standardparameter (geplant); danach Lifetime und erweiterter Kontrollfluss.
