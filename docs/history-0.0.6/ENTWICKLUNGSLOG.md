# Entwicklungsprotokoll 0.0.6-native – 20.12.2026

Auftrag: Eigenständiger nativer Compiler ist oberste Priorität. 0.0.5 hatte zwar keine Python-Abhängigkeit, benötigte aber noch Shell und GNU Binutils pro Programmkompilation. Der Nutzer wollte diesen Architekturunterschied nicht.

- Nativer CLI-Driver für Linux und Windows, direkte Datei-I/O, Output-Publishing und Quellalias-Schutz.
- Geschlossene, zweipassige x86-64-Encoding-Stufe über die vorhandene interne Assembly-IR; 103 statische Opcode-Einträge und explizite variable Formen, Label-/Frame-Auflösung sowie Runtime-Rel32.
- Gemeinsame exakte Dezimalkonvertierung für f32/f64 Literale und bestehende f64-Eingabe. Keine Double-Rounding bei f32.
- GNU-Bootstrap erstellt beide Runtime-Templates einmalig. Runtime-Offsets, user section, nativ aktualisierte ELF- und PE-Header. Kein Tool-Prozess zur Programmkompilation, keine Runtime-Nebendatei.
- Windows-Quellbootstrap mit reproduzierbarer, textueller Runtime-Momentaufnahme; direkte Ausführung noch offen. Legacy-Skripte umbenannt, damit sie nicht als neuer Compiler erscheinen.
- Quellarchiv und separates Standalone-Binärarchiv. Historische 0.0.5-Dokumentation archiviert.
- 216 native Regressionstests: 212 pass, vier Skips; acht zusätzliche Standalone-Tests pass, ein Win64-Host-Mock pass; 216 Legacy-Tests: 215 pass, ein Skip. Windows native Ausführung und AV-Freigabe nicht bestätigt.
- Architekturgrenzen: fester Template-Layout, kein allgemeiner Assembler/Linker, kein Self-Hosting, native -S/-c fehlen. Toolchain-Gates behalten Vorrang.

Details: NATIVE-BACKEND.md und TESTREPORT.md.
