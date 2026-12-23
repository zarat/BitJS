# BitJS – Compilerarchitektur 0.0.2-ownership

## Pipeline
Quelldatei (.bjs) → Python CLI (I/O, UTF-8, Target) → nativer Assembly-Compiler (stdin) → GNU-Assembly-Körper (stdout) → native Assembly-Runtime/Target-Header → GNU as → Linux ELF-Objekt + ld oder Windows PE32+-Flat-Image + objcopy. Kein C/C++-Compiler, keine JS-Engine, VM oder libc-Pflicht.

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
| runtime/program.s | Entry, Ownership-Invariante, Print/char-Encoding, geprüfte Floatcasts |
| runtime/string.s | Header, rc, OS-Allokation, Methoden, Skalar-Decode, Unicode-Casing, Formatierung |
| runtime/unicode15-data.s | generierte reine Unicode-15.0.0-Lookupdaten, reloc-frei |
| runtime/data.s | RW live_strings-Objektzähler (Linux BSS, Windows data) |
| runtime/pe-header.s, pe-imports.s | PE32+ Layout, getrennte RX/RW-Sections, Kernel32-Importe |
| tools/*.py | I/O/Binutils-Orchestrierung; Offline-Generator für Unicode-Daten, keine BitJS-Übersetzung |

## Typ-/Frame-Architektur
Wertrepräsentation weiterhin ein 64-Bit-Slot; Integer-Breiten über Tabelle bestimmt, signed erweitert/unsigned nullerweitert, bool 0/1, char 32-Bit Skalar, float bits in RAX, string owned Handle. Die Literal-Metadaten bezeichnen ausschließlich unsuffigierte einzelne Integer-Literale (ggf. Klammern/unäres +/-). Nach binären Operationen, Funktions-/Methodenaufrufen und cast wird die Metadatenmarkierung gelöscht; dies verhindert unzulässige Narrowing-Konvertierungen. Typische ABI-Lowering-Tests sind noch nicht möglich, solange extern nicht implementiert ist.

Interne **private Stack-ABI**, Caller pusht Argumente links→rechts, Callee speichert in eigenen Slots, RAX Rückgabewert, Caller entfernt Argumente. Frame-Größe: pro Funktion Anzahl kumulativer lokaler Slots ×8, auf 16 Byte gerundet. GAS-Konstante .LframeN nach Funktion definiert und im Prolog als unmittelbarer Wert genutzt; kein fixer 2048-Byte-Frame mehr. Runtime/Compiler-Unterprogramme sichern genutzte R12–R15/RBX/RBP; private ABI setzt keine allgemeine MS/SysV-Regel für BitJS-Funktionen voraus. Compiler beschränkte Tabellen und Puffer (siehe Referenz).

String-Ownership wird an Parser-Grenzen emittiert, kein gesonderter Lifetime-Pass; details in OWNERSHIP.md. Template-Segmente werden parsergesteuert roh gescannt, eingebettete Ausdrücke durch normalen Parser und statische toString-Regel; Segment-Ergebnisse werden als owned handles verkettet. Methodentabelle enthält statischen Namen/Call-Label/Arität/Typen. 

## OS-Grenzen und Binärformate
Linux: read/write/exit sowie mmap/munmap mit Linux x86-64-Syscall-ABI, keine dynamic section. ELF64 executable und -c Ganzprogrammobjekt, kein separater Link von Modulen. Windows: native KERNEL32.dll-Importe GetStdHandle, ReadFile, WriteFile, ExitProcess, GetLastError, VirtualAlloc, VirtualFree. OS-Wrapper verwenden Microsoft x64 RCX/RDX/R8/R9 und 32 Byte Shadow Space plus Stackalignment; read/write fünftes Argument bei [rsp+32]. Build eines PE32+-Flat-Images über as/objcopy mit eingebetteter Importtabelle, File- und Sectionalignment 4096; zwei Sections RX und RW, NX_COMPAT. Keine ASLR/Relocations, Unwind-/SEH-/TLS-Metadaten, CFG, Signierung, COFF-Objekte, DLL/.so. PE-Strukturen auf Linux getestet, keine Windows-Ausführung. Kein FFI aus BitJS; Ziel-ABI SysV/MS bleibt Roadmap.

## Build
GNU as/ld/objcopy/objdump aus PATH. BITJS_ELF_AS und BITJS_ELF_LD für ELF-Zieltoolchain; BITJS_AS, BITJS_OBJCOPY, BITJS_OBJDUMP für Windows-Flat-Image-Pfad. Windows→Linux benötigt ELF-Binutils, nicht zwingend WSL. build.py --target all baut beide Compiler aus Assembly. bitjs.py ruft nativen Host-Kern mit UTF-8-Quelle auf, fügt Zielruntime zusammen, schreibt temporäre Artefakte vor atomarem Ersetzen des Ziels. Nicht erfolgreich kompilierte Programme beschädigen keinen vorhandenen Output. Spezifikation und vollständige Testgrenzen in TESTREPORT.md.

## Nächster Architektur-Meilenstein
Vor i128/u128 muss die Ein-Slot-Wertdarstellung auf Mehrworttypen erweitert werden; vor Arrays/Pointer/FFI muss die Layout-/Ownership-Konvention verallgemeinert werden. AST+typisierte IR sollen Lifetime-Aktionen an CFG-Kanten verifizieren. Nächste Phasen: echte Windows-Matrix, restliche Kernoperatoren, 128-Bit, Arrays, sichere Pointer und standardisierte ABI. Zielarchitektur: separater Lexer/AST/Scope/Type/Ownership → IR+Verifier → CFG/SSA → optionale Optimierung → ABI-Lowering/Registerallokation → Objekt/Relocations/Debug → Linker. Seed-Baseline bleibt regressionstestbar.
