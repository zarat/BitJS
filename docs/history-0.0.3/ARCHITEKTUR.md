# BitJS – Compilerarchitektur 0.0.3-toolchain

## Pipeline
Quelldatei (.bjs) → Python CLI (I/O, UTF-8, Target) → nativer Assembly-Compiler (stdin) → GNU-Assembly-Körper (stdout) → native Assembly-Runtime → GNU as → GNU ld (ELF64 oder PE32+ mit Importbibliothek). Kein C/C++-Compiler, keine JS-Engine, VM oder libc-Pflicht.

Der Bootstrap emittiert beim Parsen und Typprüfen; er besitzt weiterhin keinen vollständigen AST, keine separate IR/SSA, keinen Registerallokator, Optimierer oder Debugger. Der Blueprint für die spätere vollständig modulare Architektur bleibt im historischen ARCHITEKTUR.md (history-0.0.1) und ROADMAP.md erhalten. Keine Mock-Implementierungen.

| Datei | Aufgabe |
|---|---|
| src/core.s | Start, Token-/Typkonstanten, Emission, Quellposition/Diagnose |
| src/lexer.s | UTF-8-Quelltokens, Zahlbasis/Suffix, char, Backtick-Start; Byteoffset |
| src/symbols.s | Funktions-/Local-Tabelle, Typbreiten, sign, kompatible Typen, Literalbereich, Frame-Slots und Drop-/Assignment-Emission |
| src/statements.s | Funktionen, kontrollflussabhängiger Cleanup, For/While/Do, Frames/Rückgabe |
| src/expressions.s | Präzedenzparser, Literalspan, Template-Segmente und verschachtelte Ausdrücke, Cast/sizeof/alignof, toString/Index |
| src/binary.s | gemeinsamer Integer-Typ, native Normalisierung/Arithmetik, signed/unsigned Division/Shift/Vergleich, SSE und Str-Operatoren |
| src/string_methods.s | Tabellenbasierter Member-Parser: Name, Arität, erwartete Typen, Ergebnis, Runtime-Call |
| src/storage.s | Statische Quell-/Ausgabe-/Symbolpuffer und Parserzustand |
| runtime/os.s | native read/write/exit, Linux-Syscalls oder Microsoft-ABI-API-Aufrufe |
| runtime/heap.s | Linux mmap, munmap; Windows VirtualAlloc, VirtualFree, kein libc |
| runtime/program.s | Entry, Ownership-Invariante, Print/char-Encoding, geprüfte Floatcasts, 64-Bit-Potenz |
| runtime/int128.s | Zweiwort-Multiplikation, Vergleich, Shift, Division/Modulo, Potenz, exakte Dezimalkonvertierung |
| runtime/string.s | Header, rc, OS-Allokation, Methoden, Skalar-Decode, Unicode-Casing, Formatierung |
| runtime/unicode15-data.s | generierte reine Unicode-15.0.0-Lookupdaten, reloc-frei |
| runtime/data.s | RW live_strings-Objektzähler (beide BSS) |
| runtime/kernel32.def | Liste echter Windows-KERNEL32-Importe; GNU ld erzeugt PE-Layout |
| tools/*.py | I/O/Binutils-Orchestrierung; Offline-Generator für Unicode-Daten, keine BitJS-Übersetzung |

## Typ-/Frame-Architektur
Alle lokalen Variablen und Parameter belegen jetzt 16-Byte-Slots. Kleinere Typen verwenden nur das niedrige Wort; i128/u128 belegen beide Wörter. Native Ausdrücke liefern RDX:RAX (high:low) bei 128 Bit, RAX bei kleineren Typen. Bei breiten binären Ausdrücken wird links erst high, dann low gepusht; die rechte Seite liegt in RDX:RAX, anschließend wird in RDX:RAX und R8:RCX umgeordnet. 64-Bit-Operanden werden vor Mehrwort-Arithmetik entsprechend ihrer ursprünglichen Signedness erweitert. Kleine Integer werden vorzeichen-/nullerweitert, bool 0/1, char 32-Bit Skalar, float bits in RAX, string owned Handle.

Der Parser akkumuliert Integer-Literale per Zweiwort-Multiplikation mit Radix und Addieren der Ziffer; Carry/Overflow wird geprüft. Unsuffigierte Literale bleiben bis i64. Die Literal-Metadaten bezeichnen ausschließlich unsuffigierte einzelne Integer-Literale (ggf. Klammern/unäres +/-). Nach binären Operationen, Funktions-/Methodenaufrufen, Updates, cast und ?: wird die Markierung gelöscht.

Interne **private Stack-ABI**, Caller pusht Argumente links→rechts als 16-Byte-Paar (high, low); Callee kopiert die Slots, RDX:RAX Rückgabewert bei breiten Typen, RAX bei kleinen; Caller entfernt Argumente. Der Compiler sichert bei return beide Wörter vor String-Cleanup. Frame-Größe pro Funktion = kumulative lokale Slots ×16, maximal 4096 Byte (plus temporärer Stack). .LframeN wird als GAS-Konstante wie bisher nach Funktion definiert. Keine öffentliche C-ABI; logische Ausrichtungsangaben sind noch kein Pointer-/Speicherlayoutvertrag. Runtime/Compiler-Unterprogramme sichern genutzte R12–R15/RBX/RBP; an WinAPI-Grenzen werden Stackalignment und Shadow Space separat hergestellt.

128-Bit-Arithmetik: add/adc, sub/sbb, mul plus Kreuzprodukte modulo 2^128, Paar-Shifts mit Fallunterscheidung 0..63/64..127, Vergleich high signed/unsigned, low unsigned. Restoring-Division mit 128 Schritten und expliziter Prüfung auf Null bzw. signed MIN/−1. Potenzierung per wiederholtem Quadrieren, maximal 128 Iterationen. Dezimaldarstellung per Wort-Division durch 10, danach normales owned string-Handle; kein BigInt, keine Float-Näherung oder Interpreter. 128-Bit↔Float-Casts noch nicht implementiert.

String-Ownership wird an Parser-Grenzen emittiert, kein gesonderter Lifetime-Pass; details in OWNERSHIP.md. Template-Segmente werden parsergesteuert roh gescannt, eingebettete Ausdrücke durch normalen Parser und statische toString-Regel; Segment-Ergebnisse werden als owned handles verkettet. Methodentabelle enthält statischen Namen/Call-Label/Arität/Typen. 

## OS-Grenzen und Binärformate
Linux: read/write/exit sowie mmap/munmap mit Linux x86-64-Syscall-ABI, keine dynamic section. ELF64 executable und -c Ganzprogrammobjekt, kein separater Link von Modulen.

Windows: KERNEL32.dll-Importe GetStdHandle, ReadFile, WriteFile, ExitProcess, GetLastError, VirtualAlloc, VirtualFree, GetConsoleMode, MultiByteToWideChar, WriteConsoleW. OS-Wrapper verwenden Microsoft x64 RCX/RDX/R8/R9 und 32 Byte Shadow Space plus Stackalignment; weitere Argumente ab [rsp+32] vor call. Direkte Console-Handles: 512-Byte-UTF-8-Block, Grenze auf Skalarstart korrigiert, UTF-16-Konvertierung mit Fehlerflag, Teilwrites; Pipe/Datei: rohe UTF-8-Bytes. Separate OS-ABI-Mock-Prüfung unter Linux bildet Argumente und Teilwrites nach.

GNU ld -m i386pep erzeugt PE32+ mit standardmäßigen Sections und Importmetadaten statt manueller Header. GNU as liefert native COFF-Objekte auf Windows bzw. hier ELF-Objekte auf Linux. Linkerflags --subsystem console --entry _start --dynamicbase --nxcompat --no-insert-timestamp. PE-Strukturtest überprüft u.a. Entry in ausführbarem nicht-schreibbarem Bereich, BSS-Zero-Fill, Importdeskriptoren und NX. Kein Beweis tatsächlicher ASLR/Windows-Loader-Kompatibilität: hier RIP-relative Images ohne Base-Relocation-Verzeichnis; keine Unwind-/SEH-/TLS-Metadaten, CFG, Signierung, öffentliche COFF-Objektausgabe oder DLL/.so. Kein FFI aus BitJS; Ziel-ABI SysV/MS bleibt Roadmap.

## Build
GNU as/ld aus PATH. BITJS_ELF_AS und BITJS_ELF_LD für ELF-Zieltoolchain; BITJS_AS, BITJS_LD, BITJS_DLLTOOL und optional BITJS_WINDOWS_IMPORT_LIB für Windows. Importarchiv über dlltool aus runtime/kernel32.def, andernfalls GNU-ld-Importarchiv (temporäre, nicht ausgeführte Exportname-DLL, niemals im Release). Linux→Windows mit geeigneter i386pep-Emulation getestet; Windows→Linux benötigt ELF-Binutils, nicht zwingend WSL. build.py --target all baut beide Compiler aus Assembly.

bitjs.py ruft nativen Host-Kern mit UTF-8-Quelle auf, fügt Zielruntime zusammen, schreibt temporäre Artefakte vor atomarem Ersetzen des Ziels. Compiler-Cache erhält eine Quell-/Versions-Signatur (SHA-256, kein Echtheits-/Sicherheitsnachweis); fehlt sie oder ist sie veraltet, wird der Hostcompiler neu gebaut. Nicht erfolgreich kompilierte Programme beschädigen keinen vorhandenen Output. Sharing Violations haben klaren Fehlertext. Spezifikation und vollständige Testgrenzen in TESTREPORT.md, Windows-Details in WINDOWS.md.

## Nächster Architektur-Meilenstein
Die Zweiwort-Wertdarstellung ist umgesetzt; vor Arrays/Pointer/FFI muss die Layout-/Ownership-Konvention verallgemeinert werden. AST+typisierte IR sollen Lifetime-Aktionen an CFG-Kanten verifizieren. Nächste Phasen: echte Windows-Matrix, AST/typisierte IR entkoppeln, Arrays, sichere Pointer, Layout- und standardisierte ABI-Konventionen. ??/?. benötigen nullable/Option-Semantik. Zielarchitektur: separater Lexer/AST/Scope/Type/Ownership → IR+Verifier → CFG/SSA → optionale Optimierung → ABI-Lowering/Registerallokation → Objekt/Relocations/Debug → Linker. Seed-Baseline bleibt regressionstestbar.
