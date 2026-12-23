# BitJS – Compilerarchitektur
Version 0.0.1-seed

## Ist-Architektur
```text
main.bjs
   │  CLI: Dateien öffnen, UTF-8 validieren, Ziel wählen
   ▼
bitjs-core (nativer Prozess, stdin)
   ├─ lexer.s           Token, Quellposition
   ├─ statements.s      rekursiver Abstieg: Funktionen, Blöcke, Anweisungen
   ├─ expressions.s     Präzedenzparser, Typen der Teilausdrücke
   ├─ symbols.s         Funktionssignaturen, lexikalische Symbole, Stackslots
   └─ binary.s          semantische Operatorregeln + Codeerzeugung
   │  stdout: GNU-Assembly des Programmkörpers
   ▼
CLI + Ziel-Runtime (Assembly)
   ├─ Linux: GNU as → ELF64-Objekt → GNU ld → ELF64 Executable
   └─ Windows: PE32+-Header + Imports (Assembly) → as → objcopy flat PE32+
```

Der Kern verwendet keine C/C++-Implementierung, JavaScript-Engine, VM, libc oder Garbage Collection. Python startet die Prozesse, liest Dateibytes und fügt Ziel-Assembly zusammen. Es implementiert keine BitJS-Syntax, Semantik oder Befehlsübersetzung. Das erzeugte Programm braucht Python oder Assembler nicht zur Ausführung.

Noch **nicht** vorhanden: vollständiger AST, isolierter semantischer Pass, IR/SSA, Optimierer, Registerallokator, eigenes universelles Objektdatei-Backend, Linker oder Debugger-Unterstützung. Der Seed emittiert während des Parsens; er besteht deshalb aus einem gekoppelten Parser-/Typprüfungs-/Codegen-Pass (keine Behauptung einer fertigen 14-Phasen-Architektur).

### Regeln und Datenstrukturen

- Lexing: Token-ID/Quellspanne/optional Literalwert; Zeile und Byte-Spalte werden bei Fehlern aus dem Quelloffset berechnet.
- Funktionssystem: lineare Signaturtabelle mit Name, Rückgabetyp, Parameterzahl und Parametertypen. Registrierung vor dem Körper ermöglicht direkte Rekursion.
- Lokale Symbole: Tabelle mit Name, Typ, const-Flag, Frame-Offset und Scopetiefe; Rückwärtssuche; Blockende setzt die aktive Anzahl zurück.
- Ausdrücke: precedence climbing, Rückgabe des statischen Typs aus jeder Compiler-Parser-Funktion. Native Werte in RAX, temporäre linke Operanden auf dem Maschinenstack; SSE/SSE2 für Float-Arithmetik.
- Kontrollfluss: eindeutige Labels, direkte bedingte Sprünge, Loop-Start/-Ende für break/continue.
- String-Literale: eingebettete ROM-Daten mit Länge und Bytes, über die der Code springt.
- Speicher: statische, beschränkte Tabellen und Quell-/Ausgabepuffer, keine Heap-Allokationen im Compiler oder generierten Seed-Programmen. Kein AST-Leak, da kein AST angelegt wird; dies ist keine allgemeine Speicherleck-Zertifizierung.
- Ausgabe: Compiler schreibt den Buffer erst nach erfolgreicher vollständiger Übersetzung. CLI baut in temporärer Datei und ersetzt das Ziel erst nach erfolgreichem Build.

### Aufrufkonventionen und OS-Grenze

BitJS-intern gibt es eine private Stackkonvention, **nicht** System V AMD64 oder Microsoft x64 für BitJS-Funktionen: Argumente werden links→rechts gepusht. Der Callee setzt RBP, reserviert derzeit 2048 Byte für bis zu 256 Werte, liest Argumente vom Caller-Frame, legt sie in lokale Slots; RAX enthält den Rückgabewert. Caller entfernt Argumente. Der Compiler verwendet eine eigene Registerkonvention, bei der R12–R15, RBX und RBP in Unterroutinen bei Bedarf gesichert werden. Die Runtime darf volatile Register überschreiben.

Linux: native x86-64-Systemaufrufe (read=0, write=1, exit=60) mit Linux-Syscall-ABI, kein libc. Wiederholung bei EINTR. Ausgabe behandelt Partial Writes.

Windows: KERNEL32.dll-Importe GetStdHandle, ReadFile, WriteFile, ExitProcess und GetLastError. Die OS-Wrapper verwenden Microsoft x64-Registerargumente RCX/RDX/R8/R9 mit 32 Byte Shadow Space und 16-Byte-Stackausrichtung vor API-Aufrufen. Die fünfte ReadFile-/WriteFile-Argumentposition liegt bei [rsp+32]. Fehler bzw. Broken Pipe werden berücksichtigt. Die Beachtung dieser Regeln ist per Quellreview/Stukturprüfung belegt, nicht durch Windows-Ausführung. Keine Windows-Unwind-/SEH-Metadaten.

Die portable öffentliche C-FFI und native Funktionssignaturen für BitJS-Programme sind spätere Phasen. Dann werden separate, explizite System-V-/Microsoft-ABI-Marshal-Routinen, Register-/Stack-Tests, Aggregatklassifikation, Callback-Trampoline und Unwind-Metadaten benötigt.

### Binärformate

Linux: GNU as/ld erzeugen ELF64 mit x86-64-Maschinencode. Das Objekt `-c` ist ein vollständiges Programmobjekt, kein Modul. Die Programme besitzen keinen Dynamic Loader und keine libc-Imports. Stack nicht-executable.

Windows: Ein in Assembly beschriebener PE32+-Container wird vom Assembler als eine auf 4096 Byte ausgerichtete, reloc-freie Rohsequenz gebaut; objcopy extrahiert die Bytes. Im fertigen PE trennt die Section-Tabelle Code (RX) und Daten/Importe (RW); NX_COMPAT ist gesetzt. Entry RVA 0x1000, bevorzugte Basis 0x140000000. ImageBase-Relocations/ASLR, Signierung, CFG, TLS und Unwindtabellen fehlen. Dieses Minimalformat ist ein Bootstrapping-Experiment, kein gehärtetes Produktions-Binary. Es nutzt native Windows-API-Imports, keinen Emulator. Die PE-Importtabelle und Abschnittsgrenzen werden von Tests geprüft.

### Build-Konfiguration

Standardmäßig werden `as`, `ld`, `objcopy` und `objdump` aus PATH verwendet. Unter Windows muss GNU Binutils verfügbar sein; unter Linux ist GNU Binutils Voraussetzung. ELF-Ziele verwenden `BITJS_ELF_AS` und `BITJS_ELF_LD`, falls gesetzt, ansonsten PATH. Für PE-Flat-Image-Builds können `BITJS_AS`, `BITJS_OBJCOPY` und `BITJS_OBJDUMP` gesetzt werden. Absolute Pfade zu den jeweiligen ausführbaren Tools sind erlaubt. Cross-Compilation von Windows nach Linux erfordert eine ELF-Toolchain für x86-64 (nicht zwingend WSL). Umgekehrt wird PE direkt aus reloc-freiem Assembly gebaut.

## Zielarchitektur und Abhängigkeiten

```text
Quellmanager → Lexer → Parser/AST → Modul-/Namensauflösung
       → semantische Analyse/Typprüfung + Ownership
       → typisierte IR → CFG/SSA → optionale Optimierung
       → ABI-Lowering → Registerallokation/Spill
       → x86-64-Maschinencode + Relocations + Debug-Information
       → ELF/COFF Objekt → Systemlinker → ELF/PE/DLL/.so/.a/.lib
```

1. **Quellmanager**: normalisierte Datei-IDs, UTF-8-Offsets, Quellbereiche, Diagnosen und Wiederherstellung.
2. **Lexer/Parser**: vollständige Token und AST-Knoten; keine unmittelbare Assembly-Ausgabe.
3. **Symbole/Module**: Vorwärtsdeklarationen, Scopes, Signaturen, Importgraph mit Zyklenanalyse und Sichtbarkeit.
4. **Typ-/Ownership-Pass**: exakte Größen, Konvertierungen, Layoutregeln, Definiteness, Lvalue/Rvalue, sichere/unsichere Operationen. Explizite Lifetime-Aktionen an jedem Exit.
5. **IR**: typisierte SSA-Werte, Basic Blocks, Phi-Knoten, Loads/Stores, Calls, Return/Branch, explizite Drops. Serialisierbarer IR-Dump, Verifier vor Optimierung und Codegen.
6. **Optimierung**: O0 korrekt ohne optionale Transformation; O1 konstante Ausdrücke/DCE; O2 CFG-/Inlining-/Alias-gestützte Optimierung; O3 zusätzliche aggressivere Transformation nur bei nachweislich erhaltener Semantik.
7. **Backend**: gemeinsamer ISA-Emitter; plattformspezifische ABI und Prologe/Epiloge, Registerallokation und Stackmaps; ELF64/COFF-Writer, Relocations, Symbole, Debug DWARF/CodeView.
8. **Linking**: etablierte Linker am Anfang; stabile Bibliotheks-/Objekt-ABI vor eigenem Linker. Separate Compilation und Definitionen/Exporte.
9. **Runtime/Stdlib**: OS-spezifische private Implementierung hinter identischen BitJS-Signaturen. Kein impliziter libc-Zwang; optionale native Bibliotheken für FFI und geprüfte Kryptografie.
10. **Self-Hosting**: seed → compiler in BitJS → second compiler build from BitJS → reproduzierbarer third-stage build (Normalisierung von Buildmetadata), vollständiger Testgraph.

**Architektur-Gates:** Jede Stufe muss den vorherigen Testkorpus bestehen. Erst nach echter Windows-Ausführung dürfen Windows-Funktionen als runtime-getestet gelten; PE-/COFF-Parsing allein genügt nicht. Vor Standard-ABI-/FFI-Freigabe sind Programme aus mindestens zwei Toolchains beider Richtungen (native Bibliothek aufrufen und Native Host ruft BitJS) nötig.
