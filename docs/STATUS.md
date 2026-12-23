# Statusmatrix – 0.0.31-overloads

Ja = implementiert und auf Linux getestet; Teil = echte Teilmenge; Offen = nicht implementiert. Windows PE gebaut/strukturell geprüft ≠ Windows-Laufzeit getestet. Historische Stände 0.0.1, 0.0.2 0.0.3 und 0.0.4 und 0.0.5 bleiben in den history-Verzeichnissen.

| Briefing | Status | Konkret vorhanden / offen |
|---|---|---|
| 1 Native Compiler | Teil | x86-64 Assembly-Compiler, keine VM/GC/libc; Standalone-CLI und direktes ELF/PE-Backend ohne externe Werkzeuge, GNU Binutils nur beim Compiler-Quellbootstrap; Self-Hosting offen; OOP-Teilmenge vorhanden |
| 2 Plattformen | Teil | Linux ELF64 Host/Target nativ ausgeführt; Windows PE32+ Compiler/Target direkt gebaut, Win64-CLI-Mock bestanden, Standard-PE-Linker, Struktur samt Heap-/Unicode-I/O-Imports geprüft; API-Aufruf-Mocks für Ausgabe/Eingabe. 0.0.14 vom Anwender auf Windows und Linux inkl. Quellbootstrap bestätigt; 0.0.21 vom Anwender auf Windows bestätigt; 0.0.22 inklusive Smoke-Hotfix vom Anwender bestätigt; 0.0.23-typed-ir-hotfix1 vom Anwender auf Windows inkl. Smoke bestätigt; 0.0.24 Windows und Linux/WSL mit Smoke vom Anwender bestätigt; 0.0.25 Windows-Smoke vom Anwender bestätigt; 0.0.27 Windows und WSL/Linux einschließlich O0/O1-XMM-Beispiel vom Anwender bestätigt; 0.0.28 vom Anwender auf Windows und WSL/Linux bestätigt; 0.0.29 Windows und WSL/Linux einschließlich Größenvergleich bestätigt; 0.0.30 Windows und WSL/Linux mit vollständigem Smoke und Größenvergleich bestätigt; 0.0.31 Windows-Abnahme offen. Windows 0.0.6-Quellbootstrap erfolgreich; alter PE-Layoutfehler erkannt und korrigiert, 0.0.7-Grundfunktion vom Anwender auf Linux und Windows bestätigt; 0.0.8-Funktion bestätigt; 0.0.12 Klassen real auf Windows noch offen. Cross Windows→Linux real offen. .o Linux Ganzprogramm, .obj/DLL/SO/.a/.lib offen. |
| 3 Typen | Teil | i8/i16/i32/i64/i128, u8/u16/u32/u64/u128, char, alle Basis-Aliase, bool, f32/64, string, void; Inferenz, Casts, sizeof/alignof, nominale Structs, Enums, Klassen- und Interface-Referenzen. 128-Bit↔Float-Casts, null, weitere Aggregate, Pointer, Referenzen, Optionals offen. Generische Klassen/Structs/Interfaces und Funktionen seit 0.0.18. |
| 4 Variablen | Teil | let/const, initialisierte lokale Werte, lexikalische Scopes, Typannotation/-inferenz; statische Klassenfelder seit 0.0.14; readonly seit 0.0.15; freie globale let/const sowie typisierte sichere Standardinitialisierung lokal/global und in Klassenfeldern seit 0.0.16; Destrukturierung offen. |
| 5 Operatoren | Teil | + - * / %, Vergleiche, &&/||/!, Bitoperatoren/Shift, Zuweisung, string + string, Integer **, ++/--, zusammengesetzte Zuweisung, ?:; Float-Potenz, ??, ?., allgemeine Lvalues offen. |
| 6 Kontrollstrukturen | Teil | if/else if/else, klassisches for, while, do/while, break, continue, return, Blöcke; switch, for-of, match offen. |
| 7 Funktionen | Teil | normale Funktionen, direkte Rekursion, dynamische Parameterliste, Typprüfung mit String-/Array-/Struct-Ownership-Transfer; Generische freie Funktionen mit expliziten Typargumenten seit 0.0.18; Konkrete Überladung seit 0.0.31; generische freie Überladungen, Inferenz/Constraints, optional/default/variadic, Lambdas, Closures, Pointer, FFI offen. |
| 8 OOP | Teil | Klassen/Instanzen, Konstruktoren, new/this, Methoden, Forward-/Mutual-Calls, Referenzidentität, deterministische RC-Ownership. public/private/protected und static seit 0.0.14. Einfachvererbung, super, virtual/override, Upcast, protected für Nachkommen und readonly seit 0.0.15; Interfaces/Mehrfachinterfacevererbung, implements, abstract/final, instanceof und checked casts seit 0.0.17; Generische Klassen und Interfaces seit 0.0.18; Methoden-/Konstruktorüberladung, virtuelle Signaturen und Interface-Überladungen seit 0.0.31; Properties, eigene Methodentypparameter, Default-Interfacemethoden und Destruktoren offen. |
| 9 Strings | Teil (stark erweitert) | UTF-8, Escapes, char-Zugriff, Content-Vergleich, dynamische RC, +, multiline Template/Interpolation, length/byteLength/size, charAt, substring/slice, includes/contains, startsWith/endsWith, indexOf/lastIndexOf, replace/replaceAll, trim/trimStart/trimEnd, Unicode default toLowerCase/toUpperCase, repeat/padStart/padEnd/toString. split(separator): string[] implementiert; c_str (Pointer) offen. |
| 10 Arrays/Collections | Teil | feste T[N] mit positivem, darstellbarem N, homogene Literale, Index/Bereichsprüfung, Indexzuweisung, length, sizeof/alignof; Wertsemantik per COW; dynamische T[] ohne feste Elementgrenze mit []-Typkontext, push/pop und COW-Wachstum. Nested Arrays, Struct-/Enum-Elemente und verkettete Zuweisung sowie nested push/pop jetzt implementiert; Slices, weitere Collections/Methoden offen. |
| 11 Systemprogrammierung | Teil | Compiler und Runtime hardware-/OS-nah, sizeof/alignof; Sprach-Pointer/alloc/free/unsafe/inline asm/volatile/atomics/freestanding fehlen. |
| 12 Struct/Union/Enum | Teil | Nominale, verschachtelbare Structs mit COW-Wertsemantik und natürlichem logischem Layout, primitive/Enum-/Array-/Struct-Felder; Enums nominal mit underlying 8..64 Bit. Dynamische Typ-/Membertabellen. Unions, Bitfelder, repr(C), rekursive Typen und öffentliches ABI offen. |
| 13 Module/Includes | Teil | Seit 0.0.19 benannte relative Imports, Aliasnamen, explizite Exporte, Dateinamensräume, DFS-Deduplizierung und Zyklusdiagnosen, Generics über Modulgrenzen. Paket-/Namespace-Imports, getrennte Objektdateien, Re-Exports, Zyklen und Includes offen. |
| 14 Fehlerbehandlung | Teil | Compilerdiagnosen, definierte Runtime-Traps für Division, String, Ownership, Cast, I/O, negative Integer-Potenz sowie Eingabeende/Unicode/Zahl-/Zeilengrenzen. Exceptions, Result/Option, Stacktrace offen. |
| 15 Threads/Async | Offen | native Threads, Synchronisierung, TLS, Future/Task/async/await geplant; RC derzeit nicht atomar. |
| 16 Standardbibliothek | Teil | eingebettete Runtime print/write/read/readChar/readInt/readFloat/eof, Strings, Unicode-Mappings, OS-I/O/Heap; keine std-Module oder öffentliche Dateihandles. |
| 17 Native APIs/FFI | Teil | Runtime ruft Linux-Syscalls bzw. Windows API. BitJS-externe Funktionsdeklaration/Callbacks/ABI-Lowering nicht implementiert. |
| 18 Compilerarchitektur | Teil | Lexer, Parser mit zweipassigen Klassenmethoden-Signaturen, Symbole, Typprüfung, Ownership-Emission, interne ASM-IR, direkter zweipassiger x86-64-Encoder, ELF/PE-Image-Writer, eingebettete Runtime; kleiner O1-Peephole und primitive Array-Fastpaths vorhanden; typisierte Hybrid-IR v1 für skalare Konstanten/Binäroperationen mit Verifier vorhanden; erste physische Allokation und lexikalische Slot-Wiederverwendung; vollständiger AST/CFG/SSA, allgemeine Liveness/Registerallokation, Debug und relocatabler Objektwriter offen. |
| 19 CLI | Teil | Nativer Driver, input.bjs, -o, --target, --emit-ir, -O0/-O1, --version, --help; -S/-c nur Legacy. -O2/3, --debug, --freestanding, Include-/Library-Pfade fehlen. |
| 20 Entwicklungswerkzeuge | Offen | Projektmanager, Buildsystem, Paketmanager, Formatter, Linter, LSP, Debugger, VS-Code später. |
| 21 Qualität | Teil | Aktuelle Suite-Ergebnisse siehe TESTREPORT.md. 1.920 128-Bit-Oracle-Vergleiche, 1.522 f64-Bitvektoren und 303 i64-Eingabewerte; Standard-PE und Windows-API-Mocks. Unicode-Oracle und Speicherstress, Ownership-Invariante, Negativdiagnosen und ZIP/Source/Docs. Unabhängiger Heap-Trace von Sandbox blockiert; Windows-Laufzeit/volle ABI/CI-Matrix noch offen. |

**Einordnung:** 0.0.31 ist ein reales Weiterentwicklungsrelease, nicht die vollständig erreichte v0.1 oder v1.0.

Neu 0.0.20: Literal-/Formatkorrekturen und dokumentierte Performance-Basis. Keine strukturierte IR, Registerallokation, allgemeines Constant Folding, direkte Array-Fastpaths oder neue OOP-Features in diesem Release.

Neu 0.0.21: sichere direkte primitive Array-Reads/-Stores bei konservativem Effektbeweis, COW-Fallback, O1-Peepholes und Performance-Gate. Keine neuen Sprachfeatures, kein allgemeines Folding/DCE, keine typisierte IR.

Neu 0.0.22: Deklarationspass freie Funktionen und reine Typen, Hash-Indizes, Initialisierungs-Trap, Hot-Stackprobe. Vollständiger OOP-Layoutpass und typisierte IR bleiben offen.

Neu 0.0.23: native typisierte Records, Verifier und verzögertes Lowering für skalare Literale und Binäroperationen; übrige Emission noch hybrid, keine zusätzlichen Optimierungspasses.

Neu 0.0.24: native Hybrid-IR v2 mit PUSH/UNARY/BRANCH; O1-Constant-Folding und regionlokale Weitergabe; Branch-Faltung und lokales DCE; keine Variablenpropagation, globale DCE, Registerallokation oder neuen Sprachfeatures.

Neu 0.0.25: lexikalische Stack-Slot-Reuse, native O1 Allokation ausgewählter Low-Lanes in R12–R15, High-Lanes und ABI erhalten. Keine globale SSA/Liveness- oder XMM-Allokation.

Neu 0.0.26: gezielte skalare O1-Absenkung und kleine Frame-Stackprobes; keine neue ABI, kein neues Inlining allgemeiner Funktionen und keine XMM-Registerallokation.

Neu 0.0.27: bis zu acht float-exklusive XMM-Homes, begrenzte skalare Folgeoptimierung. Kein allgemeiner XMM-Spill-Scheduler, kein Inlining oder selektives Runtime-Linking.

Neu 0.0.28: Registerargument für freie Funktionen mit genau einem primitiven schmalen Parameter; geprüftes Tiny-Leaf-Inlining für null/einen ganzzahligen Parameter. Kein allgemeines Inlining/ABI-Redesign für Methoden, breite oder verwaltete Werte. Seit 0.0.29 kann O1 eines von vier Runtime-Profilen auswählen; O0 bindet die volle Runtime ein.

Neu 0.0.29: Profil-Linking erreicht; gemeinsames Exportmanifest,
vier tatsächlich unterschiedlich große Images pro Target. Allgemeiner
Funktions-Linker, DCE unerreichbarer User-Funktionen und einzelne Imports
weiterhin offen. Compiler selbst wächst; Zielgrößen und Laufzeit getrennt
bewertet. Details: RUNTIME-LINKING.md / BENCHMARKS.md.

Neu 0.0.30: funktionsbasierter Runtime-Fragment-Linker für beide Targets,
tatsächliche GNU-Relokationen, transitive Auswahl, selektive API-Imports.
Compiler enthält nur ein vollständiges Image pro Target.
Kein allgemeines Linken fremder Objekte, keine User-DCE, BSS bleibt
konservativ. Linux real, tatsächliche PE-Ausführung im Win64-ABI-Mock
unter Linux; Windows-Loader-Abnahme offen. FUNCTION-LINKING.md.

Neu 0.0.31: konkrete Überladungsgruppen und statische Kostenauflösung in beiden Compilerpfaden, siehe OVERLOADS.md.
