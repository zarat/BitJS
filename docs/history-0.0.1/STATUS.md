# Statusmatrix – 0.0.1-seed

**Legende:** Ja = ausführbar implementiert und im Linux-Test abgedeckt. Teil = tatsächliche, beschriebene Teilmenge. Offen = nicht implementiert. „PE gebaut“ ist keine Windows-Laufzeitfreigabe.

| Briefing | Status | Konkret vorhanden / offen |
|---|---|---|
| 1 Native Compiler | Teil | x86-64 Assembly-Compiler, keine VM/GC/libc; Self-Hosting offen; prozedural ja, OOP/systemnah offen |
| 2 Plattformen | Teil | Linux ELF64 Host/Target ausgeführt; Windows PE32+ Compiler/Target gebaut und strukturell geprüft. Windows Host/Target Runtime und Windows→Linux Cross-Test offen. .o Linux Ganzprogramm, .obj/DLL/SO/.a/.lib offen. |
| 3 Typen | Teil | i32/i64, int/long, bool, f32/64, float/double, statische string, void; Typinferenz, eingeschränkte Casts, Overflow-Regeln. i8/i16/i128, unsigned, übrige Aliase, char/null, Aggregate, Pointer, Referenzen, Generics/Optionals, sizeof/alignof offen. |
| 4 Variablen | Teil | let/const, initialisierte lokale Werte, lexikalische Scopes, Typannotation/-inferenz; static/readonly/global/Destrukturierung offen. |
| 5 Operatoren | Teil | + - * / %, == != < > <= >=, && || !, & \| ^ ~ << >> >>>, einfache Zuweisung; **, ++/--, zusammengesetzte Zuweisungen, ?: ?? ?. offen. |
| 6 Kontrollstrukturen | Teil | if/else if/else, klassisches for, while, do/while, break, continue, return, Blöcke; switch, for-of, match offen. |
| 7 Funktionen | Teil | normale Funktionen, direkte Rekursion, bis 8 Parameter, statische Typprüfung; Überladung, Generics, optionale/Default-/Variadic-Parameter, Lambdas, Closures, Pointer, FFI offen. |
| 8 OOP | Offen | sämtliche Klassen-/Interface-/RAII-Features geplant. |
| 9 Strings | Teil | UTF-8, Escapes, Content-Vergleich, length/byteLength, Ausgabe und statische Lebensdauer. Dynamische Strings, Verkettung, Interpolation, Mehrzeiler, Index, vollständige Methoden und RC offen. |
| 10 Arrays/Collections | Offen | statisch/dynamisch, Slices, Bounds, Collections und Methoden in Roadmap. |
| 11 Systemprogrammierung | Teil | Compiler und Runtime selbst hardware-/OS-nah; Sprachfeatures Pointer/alloc/free/unsafe/inline asm/volatile/atomics/freestanding fehlen. |
| 12 Struct/Union/Enum | Offen | Layout-/ABI-Regeln im Zielentwurf. |
| 13 Module/Includes | Offen | eine Quelldatei pro Kompilation; Modul-/Includegraph/-sichtbarkeit geplant. |
| 14 Fehlerbehandlung | Teil | Compilerdiagnosen, definierter Laufzeitfehler bei ungültiger Integer-Division. Exceptions, Result/Option, Stacktrace offen. |
| 15 Threads/Async | Offen | native Threads, Synchronisierung, TLS, Future/Task/async/await geplant. |
| 16 Standardbibliothek | Teil | eingebettete Runtime print + Stringvergleich/-länge, OS-I/O. Keine std-Module implementiert. |
| 17 Native APIs/FFI | Teil | Runtime ruft Linux-Syscalls bzw. Windows API. BitJS-externe Funktionsdeklaration/Callbacks/ABI-Lowering nicht implementiert. |
| 18 Compilerarchitektur | Teil | Lexer, einpassiger Parser, Symbole, Typprüfung, x86-64-Assembly-Codegen, Binärformat-Build, Ziel-Runtime; AST/IR/Optimizer/Registerallokation/Debug/Objektwriter offen. |
| 19 CLI | Teil | input.bjs, -o, --target, -S, Linux -c (Ganzprogramm), -O0, --version, --help. -O1/2/3, --debug, --freestanding, Include-/Library-Pfade fehlen. |
| 20 Entwicklungswerkzeuge | Offen | Projektmanager, Buildsystem, Paketmanager, Formatter, Linter, LSP, Debugger, VS-Code später. |
| 21 Qualität | Teil | automatisierte Tests, Negativtests, Diagnoseposition, ZIP/Source/Docs, Linux-Tests, PE-Strukturprüfung. Windows-Ausführung, Heap-Leak-/vollständige ABI-Tests, CI-Matrix offen. |

**Einordnung:** 0.0.1-seed ist der kompiliert ausführbare Bootstrap-Schritt; die im Briefing verlangte erste volle Nutzversion darf erst nach Phase 0.1 so bezeichnet werden. Das Ziel bleibt vollständige Sprache gemäß Dokument und Self-Hosting.
