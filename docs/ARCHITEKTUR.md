# BitJS – Compilerarchitektur 0.0.31-overloads

## Pipeline
Quelldatei (.bjs) → nativer Assembly-CLI/Datei-I/O → Modul-/Generic-Lowering → Deklarationssuche und Hash-Indizes → Lexer/Parser/Typprüfung → typisierte Hybrid-IR (skalare Records + rohe ASM-Fragmente) → O1-IR-Regionfaltung (verifiziert) → IR-Verifier/Lowering → interne ASM-IR → nativer zweipassiger Maschinenencoder → ELF-/PE-Image mit eingebetteter Runtime. Kein externer Toolprozess für BitJS-Programme. GNU as/ld nur einmaliger Compiler-Quellbootstrap. Details in NATIVE-BACKEND.md.

Der Bootstrap erzeugt beim Parsen eine Hybrid-IR; migrierte skalare Instruktionen werden erst im späteren Lowering in ASM umgesetzt. Er besitzt weiterhin keinen vollständigen AST, keine vollständige typisierte SSA/CFG, keinen allgemeinen Registerallokator oder Debugger. Bestehende Spezialoptimierungen und Peepholes bleiben erhalten. Siehe TYPED-IR.md. Der Blueprint für die spätere vollständig modulare Architektur bleibt im historischen ARCHITEKTUR.md (history-0.0.1) und ROADMAP.md erhalten. Keine Mock-Implementierungen.

| Datei | Aufgabe |
|---|---|
| src/core.s | Start, Token-/Typkonstanten, Emission, Quellposition/Diagnose |
| src/lexer.s | UTF-8-Quelltokens, Zahlbasis/Suffix, char, Backtick-Start; Byteoffset |
| src/declarations.s, src/hash.s | Top-Level-Deklarationspass, bedarfsgesteuerte Signaturen und reine Layouts, Hash-Indizes und Scope-Rewind |
| src/symbols.s | Funktions-/Local-Tabelle, Typbreiten, sign, kompatible Typen, Literalbereich, Frame-Slots und Drop-/Assignment-Emission |
| src/overloads.s | Signaturgruppen, statische Typ-/Konversionskostenwahl, Argumentstaging |
| src/statements.s | Funktionen, kontrollflussabhängiger Cleanup, For/While/Do, Frames/Rückgabe |
| src/expressions.s | Präzedenzparser, Literalspan, Template-Segmente und verschachtelte Ausdrücke, Cast/sizeof/alignof, toString/Index |
| src/ir_optimizer.s, src/optimizer.s | Native O1 verifizierte Region-Kompaktierung, Integer-Folding und Statement-Branches; lokales DCE/Peephole nach Lowering |
| src/typed_ir.s | Symbolische 64-Byte-Records, skalarer Typvertrag, Verifier, verzögertes Lowering, Dump |
| src/binary.s | gemeinsamer Integer-Typ, native Normalisierung/Arithmetik, signed/unsigned Division/Shift/Vergleich, SSE und Str-Operatoren |
| src/string_methods.s | Tabellenbasierter Member-Parser: Name, Arität, erwartete Typen, Ergebnis, Runtime-Call |
| src/storage.s | Statische Quell-/Ausgabe-/Symbolpuffer und Parserzustand |
| src/native_cli.s | Direkter nativer Kommandozeilen-/Datei-Driver |
| src/native_backend.s, native_encodings.inc | Zweipassige Instruktionskodierung, Label-/Frame-Auflösung |
| src/native_image.s | ELF64-/PE32+-Image-Erzeugung, Templateeinbindung |
| runtime/native_exports.inc, native_templates.inc | Runtime-Exports und nachvollziehbare Windows-Bootstrap-Template-Daten |
| runtime/os.s | native read/write/exit, Linux-Syscalls oder Microsoft-ABI-API-Aufrufe |
| runtime/heap.s | Linux mmap, munmap; Windows VirtualAlloc, VirtualFree, kein libc |
| runtime/program.s | Entry, Ownership-Invariante, Print/char-Encoding, geprüfte Floatcasts, 64-Bit-Potenz |
| runtime/input.s | Puffer/EOF, UTF-8-Skalare, Zeilen, i64-Eingabe und nativer WinAPI/Linux-Eingabepfad |
| runtime/input_float.s | Bounded ganzzahlige Dezimal-zu-f64-Konvertierung mit exakt gerundeten Bits |
| runtime/int128.s | Zweiwort-Multiplikation, Vergleich, Shift, Division/Modulo, Potenz, exakte Dezimalkonvertierung |
| runtime/string.s | Header, rc, OS-Allokation, Methoden, Skalar-Decode, Unicode-Casing, Formatierung |
| runtime/unicode15-data.s | generierte reine Unicode-15.0.0-Lookupdaten, reloc-frei |
| runtime/data.s | RW live_strings, Prozesseingabepuffer und Float-Arbeitsbereiche (BSS) |
| runtime/kernel32.def | Liste echter Windows-KERNEL32-Importe; GNU ld erzeugt PE-Layout |
| tools/*.py | I/O/Binutils-Orchestrierung; Offline-Generator für Unicode-Daten, keine BitJS-Übersetzung |

## Typ-/Frame-Architektur
Alle lokalen Variablen und Parameter belegen jetzt 16-Byte-Slots. Kleinere Typen verwenden nur das niedrige Wort; i128/u128 belegen beide Wörter. Native Ausdrücke liefern RDX:RAX (high:low) bei 128 Bit, RAX bei kleineren Typen. Bei breiten binären Ausdrücken wird links erst high, dann low gepusht; die rechte Seite liegt in RDX:RAX, anschließend wird in RDX:RAX und R8:RCX umgeordnet. 64-Bit-Operanden werden vor Mehrwort-Arithmetik entsprechend ihrer ursprünglichen Signedness erweitert. Kleine Integer werden vorzeichen-/nullerweitert, bool 0/1, char 32-Bit Skalar, float bits in RAX, string owned Handle.

Der Parser akkumuliert Integer-Literale per Zweiwort-Multiplikation mit Radix und Addieren der Ziffer; Carry/Overflow wird geprüft. Unsuffigierte Literale bleiben bis i64. Die Literal-Metadaten bezeichnen ausschließlich unsuffigierte einzelne Integer-Literale (ggf. Klammern/unäres +/-). Nach binären Operationen, Funktions-/Methodenaufrufen, Updates, cast und ?: wird die Markierung gelöscht.

Interne **private Aufrufkonvention**: im Referenzpfad pusht der Caller Argumente links→rechts als 16-Byte-Paar (high, low); Callee kopiert die Slots, RDX:RAX Rückgabewert bei breiten Typen, RAX bei kleinen; Caller entfernt Argumente. Seit 0.0.28 übergibt O1 freie Funktionen mit genau einem primitiven schmalen Parameter in R8 statt Stack-Paar (CALL-CODEGEN.md); kleine geeignete Leaf-Calls können entfallen. Der Compiler sichert bei return beide Wörter vor String-Cleanup. Frame-Größe pro Funktion = bei O1 Maximum aktiver lokaler Slots, sonst kumulative Slots, jeweils ×16, begrenzt durch signiertes x86-64-Frame-Displacement und OS-Stack (plus temporärer Stack); seitenweises Stack-Probing. .LframeN wird als GAS-Konstante wie bisher nach Funktion definiert. Keine öffentliche C-ABI; logische Ausrichtungsangaben sind noch kein Pointer-/Speicherlayoutvertrag. Runtime/Compiler-Unterprogramme sichern genutzte R12–R15/RBX/RBP; an WinAPI-Grenzen werden Stackalignment und Shadow Space separat hergestellt.

128-Bit-Arithmetik: add/adc, sub/sbb, mul plus Kreuzprodukte modulo 2^128, Paar-Shifts mit Fallunterscheidung 0..63/64..127, Vergleich high signed/unsigned, low unsigned. Restoring-Division mit 128 Schritten und expliziter Prüfung auf Null bzw. signed MIN/−1. Potenzierung per wiederholtem Quadrieren, maximal 128 Iterationen. Dezimaldarstellung per Wort-Division durch 10, danach normales owned string-Handle; kein BigInt, keine Float-Näherung oder Interpreter. 128-Bit↔Float-Casts noch nicht implementiert.

String-Ownership wird an Parser-Grenzen emittiert, kein gesonderter Lifetime-Pass; details in OWNERSHIP.md. Template-Segmente werden parsergesteuert roh gescannt, eingebettete Ausdrücke durch normalen Parser und statische toString-Regel; Segment-Ergebnisse werden als owned handles verkettet. Methodentabelle enthält statischen Namen/Call-Label/Arität/Typen. 

## OS-Grenzen und Binärformate
Linux: read/write/exit sowie mmap/munmap mit Linux x86-64-Syscall-ABI, keine dynamic section. ELF64 executable und -c Ganzprogrammobjekt, kein separater Link von Modulen.

Windows: KERNEL32.dll-Importe GetStdHandle, ReadFile, WriteFile, ExitProcess, GetLastError, VirtualAlloc, VirtualFree, GetConsoleMode, MultiByteToWideChar, WriteConsoleW; Programme zusätzlich ReadConsoleW, WideCharToMultiByte. OS-Wrapper verwenden Microsoft x64 RCX/RDX/R8/R9 und 32 Byte Shadow Space plus Stackalignment; weitere Argumente ab [rsp+32] vor call. Direkte Console-Handles: 512-Byte-UTF-8-Block, Grenze auf Skalarstart korrigiert, UTF-16-Konvertierung mit Fehlerflag, Teilwrites; Pipe/Datei: rohe UTF-8-Bytes. Separate OS-ABI-Mock-Prüfung unter Linux bildet Argumente und Teilwrites nach.

GNU ld -m i386pep erzeugt PE32+ mit standardmäßigen Sections und Importmetadaten statt manueller Header. GNU as liefert native COFF-Objekte auf Windows bzw. hier ELF-Objekte auf Linux. Linkerflags --subsystem console --entry _start --dynamicbase --nxcompat --no-insert-timestamp. PE-Strukturtest überprüft u.a. Entry in ausführbarem nicht-schreibbarem Bereich, BSS-Zero-Fill, Importdeskriptoren und NX. Kein Beweis tatsächlicher ASLR/Windows-Loader-Kompatibilität: hier RIP-relative Images ohne Base-Relocation-Verzeichnis; keine Unwind-/SEH-/TLS-Metadaten, CFG, Signierung, öffentliche COFF-Objektausgabe oder DLL/.so. Kein FFI aus BitJS; Ziel-ABI SysV/MS bleibt Roadmap.

## Native Programmeingabe (0.0.4)

Der bisherige Compiler-Quellleser bleibt Whole-Input-I/O. Programme verwenden input_fill (ein Read), input_peek/input_take (Byte-Read-ahead), input_scalar (strict UTF-8), input_line_span (validierte Zeile) und die fünf typisierten Builtins. read() kopiert die Zeile in ein normales owned Stringobjekt; readInt()/readFloat() arbeiten direkt auf dem temporären validierten Span. eof() schaut nur auf das nächste Byte. write() verwendet die vorhandene Formatierungs- und Ownership-Semantik; der native Stringwriter konsumiert das Handle ohne LF.

Windows-Console-Pfad: ReadConsoleW liest maximal 512 UTF-16-Codeunits, ein High-Surrogat am Blockende wird bis zum nächsten Read zwischengespeichert. WideCharToMultiByte konvertiert vollständige Sequenzen in UTF-8 mit WC_ERR_INVALID_CHARS. Datei/Pipe: ReadFile in 4096-Byte-Puffer, ERROR_BROKEN_PIPE bzw. ERROR_HANDLE_EOF als EOF. Linux: read-Syscall, EINTR-Retry. Keine Eingabemodus- oder Codepage-Änderung. Der Input-Mock unter Linux überprüft die native MS-x64-Argumentbelegung (inkl. Parameter 5–8), Puffergrenzen und Surrogat-Übernahme; Windows-Ausführung noch nicht bestätigt.

Exakter Float-Parser: Zähler und Nenner als je 64 u64-Limbs (4096 Bit, BSS). Ziffern werden mit mul/adc akkumuliert. Nach Dezimalordnungsprüfung werden die Zehnerpotenzen exakt in einem Operanden aufgebaut; Bitlängen und Shifts normalisieren das Verhältnis auf [1,2), danach exakte Mantissenextraktion durch Vergleich/Subtraktion. Der exakte Rest entscheidet Rundung ties-to-even. Bei Subnormals werden weniger Bits extrahiert; Exponenten-/Significand-Rundungsgrenzen und signed zero werden explizit behandelt. Die maximale Denominator-Magnitude bei 768 signifikanten Ziffern und gültiger Dezimalordnung ist 10^1091, passt in 4096 Bit. Kein libc strtod oder SSE-basierte Näherung. Python dient allein als unabhängige Testreferenz. Die öffentliche Schnittstelle bleibt f64, keine allgemeine BigInt-Bibliothek.

Die Puffer sind pro Prozess statisch und nicht reentrant: 4 KiB Read-ahead, 1 MiB Line-Scratch (+4 Bytes), 1 KiB Float-Arbeitsdaten, bei Windows 1 KiB UTF-16-Scratch. Sie bleiben BSS (kein gleich großer Binärdatei-Payload). OS-Input und Owned-String-Copy sind getrennt. Kein Threading in dieser Version.

## Native Toolchain
0.0.6-Native-Driver und Encoder arbeiten im selben Prozess. Runtime-Templates werden als schreib- und ausführgeschützte Daten (read-only, NX) eingebettet, beim Kompilieren in RW-Dateipuffer kopiert und mit User-Code sowie aktualisierten Formatheadern veröffentlicht. Details, Grenzen und Bootstrap: NATIVE-BACKEND.md, TOOLCHAIN.md. Der frühere GNU-Pfad bleibt als bitjs-legacy / bitjs-legacy.cmd für -S/-c und Vergleichstests erhalten.

## Nächster Architektur-Meilenstein
Die Zweiwort-Wertdarstellung ist umgesetzt; vor weiteren Arrays/Pointer/FFI muss die Layout-/Ownership-Konvention verallgemeinert werden. AST+typisierte IR sollen Lifetime-Aktionen an CFG-Kanten verifizieren. Nächste Phasen (Toolchain-Priorität): echte Windows-Matrix, native Objekt-/Reloc-Ausgabe, dann AST/typisierte IR entkoppeln, weitere Array-/Slice-Typen, sichere Pointer, Layout- und standardisierte ABI-Konventionen. ??/?. benötigen nullable/Option-Semantik. Zielarchitektur: separater Lexer/AST/Scope/Type/Ownership → IR+Verifier → CFG/SSA → optionale Optimierung → ABI-Lowering/Registerallokation → Objekt/Relocations/Debug → Linker. Seed-Baseline bleibt regressionstestbar.

## 0.0.8 – Arrays
Typkodierung, gepacktes Arraylayout, Copy-on-Write, Array-/String-Referenztransfer und ABI der neuen Runtime-Helfer siehe ARRAYS.md. src/arrays.s und runtime/array.s erweitern bestehende direkte Emission, kein AST-Umbau. Nutzerbestätigung 0.0.7 Linux/Windows dokumentiert, neue 0.0.8 real Windows noch offen.

## 0.0.9 – Dynamische Arrays und Split
T[]-Typkodierung, []-Typkontext, Kapazitätsheader, COW-Resize, Push/Pop-Ownership und Split-Lifetime: DYNAMIC-ARRAYS.md. Kein AST-Umbau. 0.0.8-Funktion durch Anwender bestätigt; erneute reale Windows-Ausführung 0.0.9 offen.

## 0.0.10 – Nominale Typen und Record-Layout

src/records.s ergänzt die globale Typ-/Membertabelle, Structliteral/Feld-Parser, Enum-Konstanten und natürlich ausgerichtete Payloads. runtime/record.s implementiert RC/COW-Structwerte mit 16-Byte-Header und read-only Compilerdescriptor; Stringfelder besitzen jeweils eine Referenz. 64 Typen, 32 Member, flache Felder. Fünf neue Exporte. Alle Details, Layout und ABI: RECORDS-ENUMS.md. Die kommende Klasse benötigt bewusst andere Referenzsemantik als der Wertstruct; dynamischer Dispatch und this sind noch nicht implementiert.

## 0.0.11 – rekursive Typen und Pfadmutationen

Internierte Arraytyp-Tabelle, logisches vs. physisches Recordlayout, verwaltete Tags für Struct-/Array-Unterwerte und rekursive COW-Pfadtraversierung. Details AGGREGATES.md.

## 0.0.12 – Klassen

Keine neue Implementierungssprache. src/records.s erweitert Nominaltyp-ID um TCLASS, emittiert einen privaten Feldinitialisierer und Descriptorflag, registriert alle Methodensignaturen in einer ersten Passage, überspringt dabei lexikalische Blöcke samt Templateinterpolation, und kompiliert im zweiten Durchlauf Methodenkörper. src/statements.s nutzt bestehende Funktionsrecords mit Owner (+72) und Konstruktorflag (+80); Klassenname + Methodenname bilden den Namensraum. Versteckter owned this-Parameter im ersten 16-Byte-Argumentslot. Methoden werden statisch direkt aufgerufen. Klasseninitialisierer sind .LB-Labels ohne öffentliche Signatur; Konstruktorpointer +88 und Initialisierungslabel +96 im Deklarationsrecord. src/expressions.s verarbeitet new/this und verkettete Methoden/temporäre Ergebnisse. src/arrays.s und runtime/path.s unterstützen Pfadaufruf und Compound-/Postfix-Updates mit read-peek und genau einmal ausgewerteten Indizes. runtime/record.s verwendet markierten Record-Descriptor, bei Klasse kein detach, verwaltete Felder weiterhin RC. bjs_record_eq vergleicht Identität und konsumiert Operanden. Klassenfelder/Typgraph azyklisch, sizeof/alignof Referenz je 8. 82 Runtime-Exporte, 106 statische Encodings, alter ABI-Owner-/Record-Tag bleibt privat. Keine Änderung an externen OS-Imports. Siehe CLASSES.md.

## 0.0.13 – dynamische Compilerarchitektur
Dynamische Vektoren und stabile Arena-Records, dynamische IR/Code-/Labelpuffer und 64-Bit-Layoutgrößen. Details zu jeder Struktur, Speicherbesitz und verbleibenden Grenzen: DYNAMIC-COMPILER.md.

## 0.0.14 – access control und static
Memberflags im M-/F-Record, deklarierende Klasse für Zugriffskontrolle, statischer Membervektor in stabilem D-Record. Getrennte Prozess-Lifetime-Slotallokation mit bjs_static_alloc/load/store/free, generierter Entry-Wrapper für Initialisierung und Ownership-Drops. Statische Methoden ohne this. OOP-ACCESS-STATIC.md enthält den vollständigen Vertrag.

## 0.0.15 – Vererbung und virtuelle Methoden
D=184 B, F=112 B, M=64 B; Basispointer und dynamische VTable im D-Record, Slot+1 im F-Record, Owner im M-Record. Kopiertes Basisfeldpräfix, Initialisiererroutine pro Feld, ein einziger dynamischer Objektdescriptor. Klassen-Metadaten nach den Field-Descriptoreinträgen mit descriptorrelativen VTable-Offsets, die der vorhandene Label-Difference-Encoder erzeugt. Ein Runtime-Export bjs_virtual_call mit Tail-Jump zum tatsächlichen Methodenlabel. super ruft direkt, Upcast ändert keine Runtime-Daten. Zyklusguard in runtime/path.s und runtime/record.s. Vollständiges Layout und ABI: OOP-INHERITANCE.md.

## 0.0.16 – globale Bindungen und sichere Defaults
Dateiscope erhält stabilen Globals-Vektor. find_binding: lokal vor global; gemeinsamer Prozessslot-Vektor für globals und static in Quellreihenfolge. Initialisierer-Label pro Slot, bestehender bjs_main-Wrapper. parse_binding_value vereinigt lokale/globale Regeln, emit_default_value konstruiert Defaultwerte; Struct-Helfer einmal pro Typ, Festarrays über bjs_array_fill aus einem Elementprototyp. Kein uninitialisierter Speicherwert. Ein Runtime-Export, keine neuen OS-Imports. Vollständige ABI-Details: GLOBAL-BINDINGS.md.

## 0.0.17 – Interfaces und nominale Laufzeit-Typprüfung
D=240 B, F/M unverändert, dynamischer Interfaceabschluss und Methodenverträge. Jede Klasse erhält hinter der VTable Mitgliedschaftsliste und Interface-Dispatch-Tabelle mit relativen Offsets. Keine zweite Objektreferenz und keine Veränderung der Record-Payload. Abstrakte Slots ohne Code; Compiler validiert konkrete Klassen. Neue Runtime-Exporte bjs_interface_call, bjs_type_is, bjs_type_cast. Vollständiges Layout siehe OOP-INTERFACES.md.

## 0.0.18 – Generics
src/generics.s: lexerbasierte Monomorphisierung vor dem Parser, stabile Vorlagen- und Spezialisierungsrecords, kanonische Typargumente, dynamische Lowering-Puffer und positionsgenaue Originalquellen-Abbildung. Interne Typprüfdirektive erzeugt keinen Runtime-Code. Konkrete Deklarationen nutzen den vorhandenen Parser, IR, Encoder und Runtime. Keine externen Werkzeuge; keine Runtime-ABI-Änderung. Spezialisierungs- und Namenslookup linear, AST-/Modulgraph-Ausbau offen. Vertrag und Layout: GENERICS.md.

## 0.0.19 – Native Module

src/modules.s: native Dateilader, dynamische Modul- und Symbolrecords, DFS mit aktiver Zyklusmarkierung und Dateiidentität, Pfadauflösung relativ zum Importer. Der Compiler behält Originalquellen + Pfade und erstellt eine abhängigkeitssortierte syntaktische Quellansicht, deren Importanweisungen und Exportpräfixe mit Leerraum ersetzt werden. Die kontextuelle Symbolauflösung verwendet kanonische interne Modulidentitäten. Typen, freie Funktionen und globale Bindungen werden im bisherigen Core registriert; Lokale und Member behalten ihre eigene Auflösung. Der Modul-Quellmap wird der Generic-Quellmap nachgeschaltet, um die richtigen Originaldateien zu diagnostizieren. Vorlagen- und Argumentidentität in src/generics.s werden getrennt kanonisiert. Der Entry-Wrapper initialisiert Slots wie bisher. Keine Runtime-/Encoderänderung, kein neuer OS-Import. Siehe MODULES.md.

## 0.0.20 Qualitätskorrekturen
Lexer: INTMINLIT kennzeichnet die einzige zusätzliche positive Magnitude 2^(width−1) bzw. 2^63 ohne Suffix, die erst als Direktoperand von unary Minus einen gültigen signed Wert ergibt. Parser materialisiert ihn unmittelbar als kanonischen low/high Wert. Enum-Deklarationspass prüft Sondertoken ebenfalls.

Contextual array literal: parse_expected_expr setzt einen einmaligen Hint auf Arrayzieltyp. parse_primary konsumiert und löscht ihn; gruppierte Literale reichen den Hint weiter. parse_array_literal typisiert jedes neue Element mit regulärer compatible()-Routine. Das Array erhält den festen Typ mit tatsächlicher Elementzahl; der übliche fixed→dynamic-Pfad ändert keine Runtime-Repräsentation. Kontext für ternäre Zweige und allgemeine Operator-Promotion bleibt offen.

Float: literal_valid=2 markiert genau einen unsuffigierten f64-Literal-Ausdruck. Unäres Minus toggelt Vorzeichenmetadaten, Operatoren/Casts/Postfix/Calls invalidieren. Die Dezimalroutine aus runtime/input_float.s ist nun auch Teil des gemeinsamen Compilerkerns; beide Encoder bekommen direkt IEEE-Bitmuster als Immediate. Beim f32-Zielkontext rollt compatible ausschließlich die pure Literal-Emission auf einen Offset im dynamischen Ausgabepuffer zurück und kodiert die unveränderte Dezimalspanne neu. Diagnostik verweist auf Original-Literalspalte. Diese Übergangslösung ersetzt **keine typisierte IR**.

Scientific-Formatter in runtime/string.s: verwendet zwei lokale 4096-Bit-Limbfelder, exakte Zweierpotenz-Rationaldarstellung, dezimales Normalisieren, Ziffernextraktion, ties-to-even und Exponentenformatierung. Verwaltet resultierenden String über bestehendes Ownership-Protokoll. Kein OS-Import und keine C-Runtime. Feste Ausgabe bleibt unverändert. Windows-Template nach Runtime-Änderung regeneriert.

Performancebasis: benchmarks/ enthält sieben Original-Quellpaare und einen unabhängigen, optionalen Runner. Allgemeine Arraypfade noch unverändert; erste Fastpaths als nächster Schwerpunkt.

## Native O1-Optimierung (0.0.21)

Die Pfademission in src/arrays.s spezialisiert statisch bekannte primitive Zellen, wenn der im emittierten ASM-Fragment konservativ geprüfte Effektbeweis den Root-Snapshot überflüssig macht. Direkte Loads/Stores behalten Bounds und RC==1/COW-Fallback. Nach kompletter Emission kompaktifiziert src/optimizer.s exakt benachbarte MOV-/PUSH-/POP-Sequenzen vor dem 2-Pass-Encoder. O0 deaktiviert beide neuen Passes. OPTIMIZATION.md dokumentiert Invarianten und die noch bewusst textuelle Schnittstelle.

## Deklarationspass 0.0.22

Siehe DECLARATIONS.md: Funktions-IDs werden reserviert, reine Typen bei Bedarf aufgelöst, Hash-Indizes zusätzlich zu bestehenden geordneten Vektoren geführt. Die strukturelle Entkopplung ist ein erster Schritt, noch keine typisierte IR.

Seit 0.0.24: zusätzliche PUSH/UNARY/BRANCH-Records, kompaktierende Faltung nach abgeschlossener Typprüfung, vor Lowering; lokale DCE nach direktem Sprung. Kontrollflussgraph und allgemeine Datenflussanalyse bleiben offen. Siehe CONSTANT-FOLDING.md.

## 0.0.25 – Erste Registerallokation und Slot-Reuse

Scope-Stack-Allocator mit next_slot/frame_peak; späte native Allokation häufig verwendeter Frame-Low-Lanes in R12–R15. Zwei Qwords pro Slot, High-Lane bleibt im Frame; gesicherte nonvolatile Register nutzen den alten Low-Slot. Pass nach Folding/Lowering/Peepholes und vor nativem Encoder. Siehe REGISTER-ALLOCATION.md.

## 0.0.26 – Skalare Codegenerierung

Typbasierte Low-only Slot-Emission in symbols.s/statements.s; ir_finish fusioniert unmittelbar benachbarte verifizierte Compare-/Branch-Records (compare_branch.s); optimizer.s kürzt den Low-only-Frame-RHS; register_allocator.s nutzt Backedge-Heuristik und integriert kleine Frame-Probes. Encoder ergänzt signierte/unsignierte Jcc, UCOMI mit umgekehrten Operanden, LEA/Test. Keine CFG-/ABI-Umstellung. Siehe SCALAR-CODEGEN.md.

## 0.0.27 – XMM-Codegenerierung

F-Slottypmasken, XMM8–XMM15-Homes in register_allocator.s, voller MOVDQU-Save/Restore; xmm_optimizer.s begrenzte Folgeoptimierung. Separater Encoder-Untertable für neue XMM-Mnemoniken. Kein vollständiger CFG-/SSA-Allocator.


## 0.0.28 – Call-Codegenerierung

Der Frontend-Caller und Prolog wählen die gleiche Signaturregel
fast_single_arg, auch bei bereits reservierten Forward-Signaturen.
Die bestehende Hybrid-IR wird wie bisher verifiziert und abgesenkt.
native_peephole → native_inline_leaves → native_allocate_registers →
native_xmm_peephole → nativer Encoder. Das Inlining arbeitet ausschließlich
auf geprüften, vollständigen kleinen Leaf-Spans des unveränderlichen
abgesenkten ASM-Stroms, mit getrenntem Ausgabepuffer. F-Records speichern
temporäre Span-Grenzen und Flags (F_SIZE=160, Begin +136, End +144, Flags +152). Keine neue IR-Version. Siehe CALL-CODEGEN.md.

## 0.0.29 – Runtime-Profil-Linker

Der erste native Encoder-Pass bestimmt die höchste erforderliche Exportgruppe
aus dem gemeinsamen Exportmanifest. Vor dem zweiten Pass wird das kleinste
passende ELF-/PE-Template gewählt. Alle Nutzlabels sind relativ zur
Nutzsection, Runtime-Referenzen werden im zweiten Pass gegen deren konkrete
Adressen neu aufgelöst. Nicht vorhandene Exporte sind Null und führen zu
einem internen Fehler; die Nutzcodegröße muss zwischen den Pässen gleich
bleiben. Profilgrenzen werden beim Bootstrap durch bedingte Assembly
und vollständiges GNU-Linken aufgelöst. Details: RUNTIME-LINKING.md.

## 0.0.30 – Funktionsbasierte Runtime-Linkphase

GNU-Assembler-Fragmente und tatsächliche PC32/PLT32-Relokationen werden
beim Bootstrap in ein geprüftes kompaktes Manifest konvertiert. Native
Pass 1 ermittelt Exportwurzeln, die Linkphase berechnet den transitiven
Abschluss, packt Fragmente, passt ELF/PE-Filelayout und PE-ILT/IAT an und
reloziert die Kanten. Pass 2 encodiert Nutzcode gegen die neue Exportmap.
Ein vollständiges Image pro Target, kein Profilduplikat. BSS und andere
virtuelle Reservierungen bleiben konservativ; keine allgemeine User-DCE
oder fremder Objektlinker. Siehe FUNCTION-LINKING.md.

## Ab 0.0.31: Überladungsgruppen

F_NEXT und F_BASE_GROUP erweitern die stabilen Funktionsrecords auf 176 Bytes. Hash-Key bleibt kanonischer Name plus Owner. Headeridentität trennt Deklarationen in den Pässen. Ein per Aufruf dynamischer Typ-/Literalvektor ermöglicht einmalige Argumentauswertung und spätere statische Signaturwahl. Unüberladene Calls bleiben auf dem vorherigen Pfad. Siehe OVERLOADS.md.
