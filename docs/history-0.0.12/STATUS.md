# Statusmatrix – 0.0.12-classes

Ja = implementiert und auf Linux getestet; Teil = echte Teilmenge; Offen = nicht implementiert. Windows PE gebaut/strukturell geprüft ≠ Windows-Laufzeit getestet. Historische Stände 0.0.1, 0.0.2 0.0.3 und 0.0.4 und 0.0.5 bleiben in den history-Verzeichnissen.

| Briefing | Status | Konkret vorhanden / offen |
|---|---|---|
| 1 Native Compiler | Teil | x86-64 Assembly-Compiler, keine VM/GC/libc; Standalone-CLI und direktes ELF/PE-Backend ohne externe Werkzeuge, GNU Binutils nur beim Compiler-Quellbootstrap; Self-Hosting offen; OOP-Teilmenge vorhanden |
| 2 Plattformen | Teil | Linux ELF64 Host/Target nativ ausgeführt; Windows PE32+ Compiler/Target direkt gebaut, Win64-CLI-Mock bestanden, Standard-PE-Linker, Struktur samt Heap-/Unicode-I/O-Imports geprüft; API-Aufruf-Mocks für Ausgabe/Eingabe. Windows 0.0.6-Quellbootstrap erfolgreich; alter PE-Layoutfehler erkannt und korrigiert, 0.0.7-Grundfunktion vom Anwender auf Linux und Windows bestätigt; 0.0.8-Funktion bestätigt; 0.0.12 Klassen real auf Windows noch offen. Cross Windows→Linux real offen. .o Linux Ganzprogramm, .obj/DLL/SO/.a/.lib offen. |
| 3 Typen | Teil | i8/i16/i32/i64/i128, u8/u16/u32/u64/u128, char, alle Basis-Aliase, bool, f32/64, string, void; Inferenz, Casts, sizeof/alignof, nominale Structs, Enums und Klassenreferenzen. 128-Bit↔Float-Casts, null, weitere Aggregate, Pointer, Referenzen, Generics/Optionals offen. |
| 4 Variablen | Teil | let/const, initialisierte lokale Werte, lexikalische Scopes, Typannotation/-inferenz; static/readonly/global/Destrukturierung offen. |
| 5 Operatoren | Teil | + - * / %, Vergleiche, &&/||/!, Bitoperatoren/Shift, Zuweisung, string + string, Integer **, ++/--, zusammengesetzte Zuweisung, ?:; Float-Potenz, ??, ?., allgemeine Lvalues offen. |
| 6 Kontrollstrukturen | Teil | if/else if/else, klassisches for, while, do/while, break, continue, return, Blöcke; switch, for-of, match offen. |
| 7 Funktionen | Teil | normale Funktionen, direkte Rekursion, 8 Parameter, Typprüfung mit String-/Array-/Struct-Ownership-Transfer; Überladung, Generics, optional/default/variadic, Lambdas, Closures, Pointer, FFI offen. |
| 8 OOP | Teil | Klassen/Instanzen, Konstruktoren, new/this, Methoden, Forward-/Mutual-Calls, Referenzidentität, deterministische RC-Ownership. Sichtbarkeit, static, Vererbung/Polymorphie, Interfaces, Destruktoren und Generics offen. |
| 9 Strings | Teil (stark erweitert) | UTF-8, Escapes, char-Zugriff, Content-Vergleich, dynamische RC, +, multiline Template/Interpolation, length/byteLength/size, charAt, substring/slice, includes/contains, startsWith/endsWith, indexOf/lastIndexOf, replace/replaceAll, trim/trimStart/trimEnd, Unicode default toLowerCase/toUpperCase, repeat/padStart/padEnd/toString. split(separator): string[] implementiert; c_str (Pointer) offen. |
| 10 Arrays/Collections | Teil | feste T[N] mit 1..4096 Elementen, homogene Literale, Index/Bereichsprüfung, Indexzuweisung, length, sizeof/alignof; Wertsemantik per COW; dynamische T[] (0..4096) mit []-Typkontext, push/pop und COW-Wachstum. Nested Arrays, Struct-/Enum-Elemente und verkettete Zuweisung sowie nested push/pop jetzt implementiert; Slices, weitere Collections/Methoden offen. |
| 11 Systemprogrammierung | Teil | Compiler und Runtime hardware-/OS-nah, sizeof/alignof; Sprach-Pointer/alloc/free/unsafe/inline asm/volatile/atomics/freestanding fehlen. |
| 12 Struct/Union/Enum | Teil | Nominale, verschachtelbare Structs mit COW-Wertsemantik und natürlichem logischem Layout, primitive/Enum-/Array-/Struct-Felder; Enums nominal mit underlying 8..64 Bit. 64 Typen/32 Member. Unions, Bitfelder, repr(C), rekursive Typen und öffentliches ABI offen. |
| 13 Module/Includes | Offen | eine Quelldatei pro Kompilation; Modul-/Includegraph geplant. |
| 14 Fehlerbehandlung | Teil | Compilerdiagnosen, definierte Runtime-Traps für Division, String, Ownership, Cast, I/O, negative Integer-Potenz sowie Eingabeende/Unicode/Zahl-/Zeilengrenzen. Exceptions, Result/Option, Stacktrace offen. |
| 15 Threads/Async | Offen | native Threads, Synchronisierung, TLS, Future/Task/async/await geplant; RC derzeit nicht atomar. |
| 16 Standardbibliothek | Teil | eingebettete Runtime print/write/read/readChar/readInt/readFloat/eof, Strings, Unicode-Mappings, OS-I/O/Heap; keine std-Module oder öffentliche Dateihandles. |
| 17 Native APIs/FFI | Teil | Runtime ruft Linux-Syscalls bzw. Windows API. BitJS-externe Funktionsdeklaration/Callbacks/ABI-Lowering nicht implementiert. |
| 18 Compilerarchitektur | Teil | Lexer, Parser mit zweipassigen Klassenmethoden-Signaturen, Symbole, Typprüfung, Ownership-Emission, interne ASM-IR, direkter zweipassiger x86-64-Encoder, ELF/PE-Image-Writer, eingebettete Runtime; typisierte AST/IR/Optimizer/Registerallokation/Debug/relocatabler Objektwriter offen. |
| 19 CLI | Teil | Nativer Driver, input.bjs, -o, --target, --emit-ir, -O0, --version, --help; -S/-c nur Legacy. -O1/2/3, --debug, --freestanding, Include-/Library-Pfade fehlen. |
| 20 Entwicklungswerkzeuge | Offen | Projektmanager, Buildsystem, Paketmanager, Formatter, Linter, LSP, Debugger, VS-Code später. |
| 21 Qualität | Teil | 292 native Tests: 288 bestanden, 4 Skips; 14 Standalone-Tests und 15 Win64-Host-/Runtime-Mocks bestanden; 292 Legacy-Tests: 291 bestanden, 1 Windows-Skip. 1.920 128-Bit-Oracle-Vergleiche, 1.522 f64-Bitvektoren und 303 i64-Eingabewerte; Standard-PE und Windows-API-Mocks. Unicode-Oracle und Speicherstress, Ownership-Invariante, Negativdiagnosen und ZIP/Source/Docs. Unabhängiger Heap-Trace von Sandbox blockiert; Windows-Laufzeit/volle ABI/CI-Matrix noch offen. |

**Einordnung:** 0.0.12 ist ein reales Weiterentwicklungsrelease, nicht die vollständig erreichte v0.1 oder v1.0.
