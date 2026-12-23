# BitJS – Ziel-Spezifikation und Implementierungsplan

Dies ist der verbindliche Entwicklungsrahmen für das Gesamtprojekt. Die Sprachreferenz 0.0.31-overloads (SPEZIFIKATION.md) ist die ausführbare normative Baseline. Die nachfolgenden Zielentscheidungen sind designseitig festgelegt, aber **nicht** als aktuelle Implementierung zu verstehen. Detail-ABIs neuer Features werden vor deren Implementierung jeweils spezifiziert, getestet und versioniert. Die Nummern sind Meilensteine, keine Zeitversprechen.

## A. Sprachentscheidungen

### Typen, Layout, Werte
BitJS ist statisch typisiert, Typinferenz wo eindeutig, keine implizite Konvertierung mit Informationsverlust.

| Typ | Nominelle Breite | Ziel-Alias |
|---|---:|---|
| i8 / u8 | 8 | byte = u8 |
| i16 / u16 | 16 | short = i16 |
| i32 / u32 | 32 | int = i32, uint = u32 |
| i64 / u64 | 64 | long = i64, ulong = u64 |
| i128 / u128 | 128 | – |
| usize / isize | Pointerbreite (x64: 64) | architekturabhängig, nicht OS-abhängig |
| f32 / f64 | IEEE binary32 / binary64 | float / double |
| bool | 8 (0 oder 1 gespeichert) | – |
| char | Unicode-Skalarwert | 32 |
| string | UTF-8, verwalteter unveränderlicher Wert | keine C-String-Identität |

Integer: signed Zweierkomplement; Addition/Subtraktion/Multiplikation/Bitoperationen behalten die definierte Wrapping-Semantik des Seeds. Division durch Null/MIN÷−1 ist Laufzeitfehler. Explizite checked-Varianten sollen zusätzlich angeboten werden. Sichere implizite Konvertierung ist nur bei vollständiger Darstellbarkeit aller Quellwerte erlaubt; signed/unsigned-Regeln und Literal-Typisierung sind vor Erweiterung der Integer-Palette zu testen. IEEE-754-Arithmetik bleibt nativ; f32/f64 sind verschiedene Typen. `sizeof(T)` und `alignof(T)` liefern usize; void ist nicht speicherbar.

`null` nur bei ausdrücklich nullable Typen (`T?` oder Option), nicht als allgemeiner impliziter Nullwert. Tuples, structs und Arrays besitzen Wertsemantik; Klasseninstanzen sind referenzartige, besitzende Objekte. Typ-Aliase sind keine neuen nominalen Typen; enums sind nominal mit explizitem underlying Integer. Interfaces geben Verträge statt konkreter Speicherlayouts vor. Generics werden statisch monomorphisiert, soweit möglich; Einschränkungen über Interfaces. Keine unbeabsichtigte Änderung vorhandener Operator- und Typregeln.

Normale structs: Reihenfolge wie deklariert, natürliche Ausrichtung; Padding nach Layoutberechnung, Gesamtgröße wird auf maximale Ausrichtung gerundet; packed opt-in. Unions teilen Speicher; Lesen eines nicht aktiven Members in unsafe. Bitfelder definieren Reihenfolge, Speichereinheit und Endianness ausdrücklich. Statische Arrays T[N] sind aufeinanderfolgende T-Elemente. Slices enthalten Pointer und Elementzahl, nicht Besitz. `repr(C)`-Layout für kompatible Typen wird als gesonderter ABI-Vertrag spezifiziert und gegen beide Plattformen getestet.

### Gültigkeit, Variablen und Funktionen
let veränderliche, const unveränderliche Bindung; readonly kontrolliert Schreibbarkeit von Feldern/Referenzzugriffen, static statische Lebensdauer; globale Deklarationen mit deterministischer Initialisierungsordnung. Destrukturierung von Tupeln/Records. Lexikalische Scopes. Alle sicheren Pfade prüfen definite assignment.
Funktionen: statische Parametertypen, Aufrufargumente von links nach rechts; Überladung nach Parametertypen, nicht ausschließlich Rückgabetyp; Generics, Default-/optionale Parameter, Variadics (typisiert; C-varargs nur explizites FFI), lambdas und closures mit festgelegten capture-/ownership-Regeln. Externe Aufrufe deklariert und ABI-konform. Standardwerte dürfen keine uninitialisierten Ressourcen erzeugen.

### Operatoren und Kontrollfluss
Seed-Präzedenz und Assoziativität bleiben. Ergänzungen: ** (rechtsassoziativ), ++/-- (einmalige Lvalue-Auswertung), += -= *= /= %= &= |= ^= <<= >>= >>>= (Lvalue einmal auswerten), ternär ?: (rechtsassoziativ), ?? (nullable coalescing), ?. (optionaler Zugriff). && || ?? ?. werten bedingt aus. Vergleich liefert bool, keine JavaScript-Truthiness. switch/case/default erhält kontrollierten, dokumentierten Fallthrough (kein impliziter Fallthrough als bevorzugtes Design); for-of basiert auf statisch typisierter Iteration; match prüft erschöpfbare Fälle bei enums/Option/Result. Alle Scope-Exits führen erforderliche Drops aus.

### Objektorientierung und Ressourcen
Klassen mit public/private/protected/internal, static/readonly, abstract/final, virtual/override, extends/implements; eine Basisklasse, mehrere Interfaces. Klassenobjekte besitzen Header (finales ABI festzulegen), Basisanteil, Felder, virtuelle Methodentabelle; Interfaces: seit 0.0.17 derselbe Objektgriff, Dispatch über dynamische Descriptor-Metadaten. Keine Mehrfach-Klassenvererbung. Überschreiben erfordert kompatible Signatur und explizites override. Abstract nicht instanzierbar, final nicht ableit-/überschreibbar. Seit 0.0.15 werden alle Basisfelder vor eigenen Feldern initialisiert, anschließend Konstruktorkörper von Basis zu Nachkomme (siehe OOP-INHERITANCE.md); Destruktor in umgekehrter Reihenfolge ist Ziel. Getter/Setter sind typisierte Accessoren; this/super statisch aufgelöst.
new erzeugt besitzenden Heap-Wert. delete konsumiert Besitz, ist nicht idempotent; im sicheren Modus ist danach Zugriff verboten. RAII für Ressourcen, deterministische Destruktoren und Drop auf normalen/exceptionalen Abgängen. Vor v1 wird Move-/Borrow-Regel formalisiert; keine verpflichtende tracing GC. Explizite shared/weak Referenzen für geteilte Objekte, Zyklen dürfen nicht unbemerkt als garantiert automatisch freigebbar angegeben werden.

### Strings und Collections
Zielrepräsentation string: unveränderlicher UTF-8-Buffer mit Bytezahl, optional gecachter Skalarzahl, atomarer oder thread-lokaler deterministischer Referenzzählung (je nach definierter Thread-Übergabe), statische Literale als immortal. Bei Ownership-Übergabe, Zuweisung, temporären Werten, Rückgabe und Scope-Ende sorgen Compiler-Lifetime-Aktionen für retain/release; kein manuelles free für normale Strings. move kann überflüssige Referenzzählung eliminieren.
length = Unicode-Skalarzahl, byteLength / size() = Bytezahl (ohne NUL), charAt/Indexzugriff nach Skalarindex mit Bounds-Checking. substring/slice schneiden an Skalargrenzen. Vergleich bytegenau; Unicode-Normalisierung optional explizit (kein stiller Fold). String-Interpolation und + erzeugen normalen verwalteten String. c_str() liefert einen lifetime-gebundenen Pointer auf NUL-terminierte Daten; eingebettetes NUL darf nicht still als vollständiger C-String behandelt werden. Konversion aus C-String erfordert validierte UTF-8-Daten/definierte Länge.
Methoden-Ziel: length, byteLength, size(), charAt(), substring(), slice(), includes()/contains(), startsWith(), endsWith(), indexOf(), lastIndexOf(), replace(), replaceAll(), split(), trim(), trimStart(), trimEnd(), toLowerCase(), toUpperCase(), repeat(), padStart(), padEnd(), c_str(), toString(). Unicode-Casing und Whitespace verwenden versionierte Unicode-Daten, keine naive ASCII-Behandlung als vollständiges Unicode ausgeben.
T[] ist dynamisches Array mit Länge/Kapazität, typisiert; T[N] statisch. Mehrdimensionale Arrays, slices und bounds checks im sicheren Modus. Unchecked Zugriff nur innerhalb unsafe. push/pop/insert/remove/clear/find/map/filter/reduce/sort/reverse/length; Listen, Maps, Sets, Queues, Stacks. Reserven/Kapazität deterministisch und Overflow geprüft; Element-Drops, Copy/Move, Iterator-Invalidierung dokumentieren.

### Systemsprache und FFI
Sicherer Default-Modus erzwingt Typen, Lebensdauer, Bounds und Initialisierung; unsafe erlaubt rohe Pointer-Dereferenzierung/arithmetic, packed/union-Reinterpretation, manuelle Speicheroperation, inline asm und MMIO. `*T`, `&value`, `*ptr`, Pointer-auf-Pointer, typisierte Referenzen, Funktionspointer; `alloc` und `free` explizit und unsafe. Pointerarithmetik skaliert mit sizeof(T), Alignment explizit, volatile ist keine Synchronisierung. Atomare Ordnung relaxed/acquire/release/acq_rel/seq_cst; Fence- und DatRace-Regeln. Inline Assembly mit Input-/Output-/Clobber-Verträgen; keine automatisch sichere beliebige Assembly.
ABI: System V AMD64 (Linux) und Microsoft x64 (Windows) für `extern` mit annotierter Calling Convention, einschließlich Aggregat/Float-Klassifikation, Shadow Space, Stackausrichtung, nonvolatile Register, Callback und Symbolimport/-export. Freestanding-Modus ohne automatische OS-Runtime, eigener Einstieg des Anwendungsprogramms, kein OS/Kern-Projekt. DLL/SO sowie statische Bibliotheken und Objektdateien, getrennte Compilation. Keine Pflicht zu libc.

### Module und Fehlerbehandlung
`import { Name } from "std.io"`, relative/absolute Pfade, Modul-Aliase, export, package, namespace; Sichtbarkeit pro Modul/Paket, standardmäßig intern. Auflösung in spezifizierter Reihenfolge (Projekt, Include-/Library-Pfade, std); Include als textuelle opt-in Erweiterung mit include-once/Guards und Zyklusdiagnosen. Module erhalten separate Signatur-/Objektdateien; Import von Typen kann Zyklen erlauben, Initialisierungszyklen nicht ohne klaren Mechanismus. Include und Import sind unterschiedliche Mechanismen.
Exceptions: try/catch/finally/throw, typisierte Exception-Hierarchie, Unwind mit korrekten Destruktoren und Stacktrace, plattformspezifische Unwindinfos. Result<T,E> / Option<T> für explizite Fehler ohne Exception, auch Freestanding. Result/Option mit match. Null, Fehler, Exceptions nicht verwechseln.

### Nebenläufigkeit
Native OS-Threads, Mutex, Semaphore, TLS, Threadpool, Tasks/Futures, async/await (Compiler-State-Machine). Ownership-Transfer zwischen Threads muss statisch kontrolliert werden; gesicherte atomare Referenzzählung für geteilte Strings. Datenrennen in sicherem Code verhindern; unsafe ermöglicht bewusst systemnahe Operationen. Cancellation/Drop von Futures, definierte Synchronisationspunkte und Speicherordnungen werden vor async-Freigabe festgelegt.

### Standardbibliothek
Einheitliche Signaturen, plattformabhängiger Backendadapter. Geplante Module:
- std.io, std.fs, std.console: Streams, Dateien, Pfade, Terminal; Binär/Text getrennt.
- std.math: IEEE-754-Funktionen, definierte Domainfehler.
- std.string, std.collections: String- und Containeroperationen.
- std.memory: Allokation/Alignment/Allocator, Pointeroperationen.
- std.process, std.system: Prozesse, Umgebung und Plattforminformationen.
- std.thread, std.time: Threads, Synchronisation, monotone/Wallclock-Zeit.
- std.random, std.crypto: getrennt nichtkryptografisch/kryptografische Zufallsquellen; geprüfte native Kryptobibliotheken/System-APIs statt selbst erfundener Algorithmen.
- std.net, std.http: Socket/TLS/HTTP; TLS via geprüfte Bibliothek.
- std.json, std.regex: Parser, Serializer, Regex mit Ressourcenlimits.
Keine Bibliothek wird als vorhanden bezeichnet, bevor ihre öffentliche API und Tests existieren.

## B. Implementierungsphasen und Abnahmekriterien

| Phase | Ergebnis | Verbindliches Abnahme-Gate |
|---|---|---|
| 0 – 0.0.1-seed (erreicht) | Assembly-Bootstrap, native Programme, Grundsyntax, ausgewählte Zahlen, bool, statische Strings, Funktionen, Kontrollfluss, Linux ELF und Windows PE Aufbau | Linux Laufzeittests, Negativtests, real erzeugte und strukturell geprüfte PE-Dateien. Windows-Laufzeit noch offen. |
| 0.0.2-ownership (erreicht) | signed/unsigned Integer bis 64 Bit, char, Casts und sizeof/alignof; dynamische UTF-8-Strings mit RC, zahlreiche Methoden, Unicode 15.0.0, Templates und dynamische Frames | Linux-Tests, PE32+-Cross-Build und Strukturprüfung; Windows-Laufzeit bleibt offenes Gate. |
| 0.0.3-toolchain (erreicht, Windows-Gate offen) | Standard-PE-Linker, automatische Unicode-Konsolenausgabe, Mehrwort-i128/u128, **, ++/--, Compound-Zuweisung, ?: | Linux-Regression/Oracle, standardisierte PE-Importprüfung, API-Mock bestanden. Echter Windows-Host/Target-Test und Cross Windows→Linux weiterhin offen. |
| 0.0.4-input (Windows-Gate offen) | Native stdin-/stdout-Builtins: read, readChar, readInt, readFloat, eof, write; Unicode, genaue numerische Eingabe, EOF-/Fehlerregeln | Linux-Laufzeit, offene Pipe, exakte Float-Bits, negative Eingabetests, PE-Importe und Win32-Eingabemock bestanden; echte Windows-Abnahme offen. |
| 0.0.5-no-python | Python aus Build, CLI und Quellvalidierung entfernt; native UTF-8-Prüfung | Linux mit Python-freiem PATH bestanden; CMD-Treiber implementiert, echte Windows-Abnahme offen. Shell und GNU Binutils noch erforderlich. |
| 0.0.6-native | Nativer CLI-Driver, geschlossener x86-64-Encoder, direkte ELF64/PE32+-Erzeugung, integrierte Runtime-Templates | Linux ohne PATH/Projektdateien und PE-Struktur bestanden; Win64-Host-Mock erfolgreich; echter Windows-Host/Loader offen. |
| 0.0.7-pe-layout (Grundfunktion bestätigt) | Windows-PE-Sektionslücke behoben, Runtime-Layoutprüfung und mehrseitiger PE-Test | Windows 0.0.6-Quellbootstrap bestätigt; erzeugtes hello.exe wurde abgelehnt; 0.0.7-Strukturtests bestanden, Anwender bestätigt Grundfunktion Linux/Windows. |
| 0.0.8-arrays (Funktion bestätigt) | Feste T[N] mit Wertsemantik, homogene Literale, Index, Mutation, length, sizeof/alignof, RC/COW | Linux und PE-Struktur, Win64-Heap-Mock und Regressionen bestanden; Anwender meldet Version funktioniert. |
| 0.0.9-dynamic-arrays | T[] mit 0..4096, []-Typkontext, push/pop, T[N]→T[], string.split, COW-Wachstum | Linux, PE-Struktur, Win64-Mocks und Regressionen bestanden; reale Windows-Ausführung nicht bestätigt. |
| 0.0.10-records-enums | Nominale Structs, natürliche Feldlayouts, Wertsemantik; nominale Enums mit underlying Integer | Linux/nativer und Legacy-Pfad, PE-Struktur, Win64-Mocks bestanden; Windows real offen. |
| 0.0.11-aggregate-types (erreicht) | Verschachtelte Structs, Struct-/Enum-/Arrayelemente, multidimensionale Arrays, verkettete Pfade, rekursive COW-Ownership | Linux, PE-Struktur, Win64-Mocks und Regressionen bestanden; echtes Windows offen. |
| 0.0.12-classes | Klassen, Instanzen, new/this, Konstruktoren, Methoden und Referenzidentität; Compound-/Postfix-Pfadanweisungen | Linux, PE-Struktur, Win64-Mocks und Regressionen bestanden; echtes Windows offen. |
| 0.0.13-dynamic-architecture | Dynamisch wachsende Compiler-Tabellen, IR/Code/Quelle, Arrays und erweiterte Deskriptoren | Linux und PE-/Win64-Mock-Regressionen; Windows-Grundfunktion vom Anwender bestätigt. |
| 0.0.14-oop-access-static | public/private/protected, statische Felder/Methoden, private Konstruktoren, Prozess-Lifetime | Linux-, PE- und Win64-Mock-Regressionen; auf Anwendersystem Linux und Windows bestätigt. |
| 0.0.15-inheritance | readonly, Klassenvererbung und Polymorphismus | Vererbungs-, Dispatch- und Ownership-Tests, Linux real, Windows PE/Mocks; echte Windows-Abnahme offen. |
| 0.0.16-global-bindings | Globale Variablen, sichere Standardwerte lokaler/globaler Bindungen und Klassenfelder | Globale Initialisierungs-, Ownership- und Default-Tests. |
| 0.0.17-interfaces | Interfaces/implements, abstract/final, instanceof, sichere dynamische Casts | Vertrags-, Dispatch-, Ownership- und Cross-Target-Tests; echte Windows-Abnahme offen. |
| 0.0.18-generics (erreicht) | Generische Klassen, Structs, Interfaces, freie Funktionen | Explizite Typen, Monomorphisierung; Tests für Layout, Dispatch, Alias-/Typidentität, RC/COW, Diagnose und PE. Constraints/Inferenz/eigene Methodentypparameter offen. |
| 0.0.19-modules (erreicht) | Module und Imports | Dateinamensräume, relative benannte Imports/Export/Alias, Dateiidentität, azyklischer Graph, Generics, direkte native Ganzprogrammausgabe. Separate Objektlinks und Pakete offen. |
| 0.0.20-quality (erreicht) | Stabilisierung, Literaltypen, Ausgabe, reproduzierbare Differentialtests und Benchmark-Basis | Positive/negative Grenzwert-, Cross-Target- und Oracle-Tests; Nutzerbenchmarks als unveränderte Quellpaare. |
| 0.0.21-array-fastpath (erreicht) | Spezialisierte, direkte primitive Arrayzugriffe und reduzierte Retain/Release-Kosten | Bounds, COW, Auswertungsreihenfolge, Aliasing und Benchmarks nachgewiesen; einfache O1-Peepholes und optionales Gate implementiert. |
| 0.0.22 (erreicht, Teilumfang) | Deklarationspass für freie Funktionen und reine Struct-/Enum-Typen, zentrale Hash-Indizes und erste symbolische Layoutkonstanten | Mehrdateien-, Scope-, Lasttests; vollständiger Klassen-/Interface-Layoutpass und restliche Offsets folgen. |
| 0.0.23 (erreicht, Teilumfang) | Typisierte Hybrid-IR und IR-Verifier für skalare Konstanten/binäre Operationen | Verzögertes Lowering, 132 byteidentische Images; vollständige CFG/SSA, Speicher-/Ownership-IR fehlen noch. |
| 0.0.24 (erreicht, Teilumfang) | Constant Folding, regionlokale Propagation, konstante Statement-Branches, begrenzte DCE | O0-Identitätsgate, Oracle-/Trap-/Ownership-Tests; globale Propagation und CFG-DCE offen. |
| 0.0.25 (erreicht, Teilumfang) | Lexikalische Stack-Slot-Reuse, Allokation von bis zu vier Frame-Low-Lanes in R12–R15 | Differential-/ABI-/Scope-Tests und Laufzeitgate; vollständige CFG/Liveness, Spill-Scheduler, XMM offen. |
| 0.0.26 (erreicht, gezielter Teilumfang) | Schmale Slots, direkte Compare-Branches, Schleifenheuristik, Inline-Stackprobe | O0-Identitätsvergleich, unabhängige Oracle-/ABI-/Stack-Tests und gepaarte Messungen ohne starre Mindestbeschleunigung. Neue Calling Convention, allgemeines Funktions-Inlining und XMM-Allokation offen. |
| 0.0.27 (erreicht, gezielter Teilumfang) | XMM-Homes und Gleitkomma-Peepholes | Typmasken, volle Register-Sicherung, unabhängige Oracle-Prüfungen und Vergleichsmessung. |
| 0.0.28 (erreicht, gezielter Teilumfang) | Registerübergabe einzelner schmaler primitiver Parameter, Tiny-Leaf-Inlining | O0-Identitätsvergleich, rekursive/Forward-/Ownership-/Stack-/Win64-Mock-Tests; allgemeine ABI/Liveness/Inlining und Methodenoptimierung offen. |
| 0.0.29 (erreicht, gezielter Teilumfang) | Selektive Runtime-Profile für ELF/PE | Exportmanifest, echte kleinere Templates, O0-Identitätsgate, Profil-/Trap-/Loaderstruktur-/Host-Mock-Tests. Globale Funktions-Erreichbarkeit und freies Linken bleiben offen. |
| 0.0.30 (erreicht) | Funktionsbasierter nativer Runtime-Linker, Relokationen, selektive PE-Imports | Zwei vollständige Templates statt acht; Graph-/Byte-/Loaderstruktur-/ABI-Mocks. Fremdobjektlinking und User-DCE offen. |
| 0.0.31 (erreicht, Teilumfang) | Funktions-, Methoden- und Konstruktorüberladung | Statische Signaturauflösung, Mehrdeutigkeitsdiagnosen, virtuelle Slots, Interface-/Modulgruppen. Generische freie Überladungen offen. |
| 0.0.32 (geplant) | Properties, Getter und Setter | Semantik, Negativtests. |
| 0.0.33 (geplant) | Standardparameter und benannte Argumente | Auflösung und Auswertungsreihenfolge. |
| 0.0.34 (geplant) | Destruktoren und RAII | Ownership und Cleanup. |
| 0.0.35 (geplant) | Pointer und Referenzen | Layout und Sicherheitsvertrag. |
| 0.0.36 (geplant) | Native C-Interoperabilität | FFI und ABI-Tests. |
| 0.0.37 (geplant) | Statische und dynamische Bibliotheken | Objektformat- und Linktests. |
| Nach Stabilisierung | Properties, Standardparameter, RAII, weak/nullable, weitere Kontrollstrukturen | Getrennte versionierte Sprachreleases. |
| 0.1 – erste vollständige Nutzversion | Vollständige primitive Integer-/Float-/bool-/char-Typen und Aliase, sizeof/alignof, volle Kernoperatoren, Kontrollstrukturen; native Strings mit dynamischer RC, concat/interpolation und allen vereinbarten Methoden | Unicode-Testvektoren inkl. Mehrbyte/NUL/Fehler; Ownership-, Leak-, Lifetime-, Overflow- und ABI-Tests; Linux/Windows CI. |
| 0.2 | AST, separate Symbol- und Typprüfung, typisierte IR/CFG, robuste Namen und Funktionssignaturen | AST-/IR-Snapshot/Verifier, Diffs zu Seed-Ergebnissen, reproduzierbare Compiler-Builds. |
| 0.3 | Pointer, Referenzen, Arrays/slices, unsafe, structs/unions/enums, Layout/Alignment, Freestanding, Atomics, Inline ASM | Layout-Tests gegen dokumentiertes SysV/MS-ABI, Bounds-/Alignment-/Safety-Tests, keine Runtime in freestanding. |
| 0.4 | Objektdateien, FFI und Module/Includes, COFF/ELF, shared/static libs, C-kompatible Calls und Callbacks | Linux und Windows native Bibliotheken von und nach BitJS, Cross-Builds, Linking, Symbol- und Relocation-Tests. |
| 0.5 | Klassen/OOP, Interfaces, Polymorphismus, Generics, Closures, RAII | Konstruktor-/Destruktor-/Dispatch- und Ownership-Regressionen, generische Instanziierungen, keine Leaks in definierten Lebensdauern. |
| 0.6 | Result/Option, match, exceptions, unwinding, sichere Collections | Unwind auf beiden ABIs, Drop-Reihenfolge, negative exhaustiveness- und Bounds-Tests. |
| 0.7 | Standardbibliothek, native Threads, atomare Speicherordnungen, Futures/async | OS-Tests, Race-/Stress-Tests, IO-Fehler, Cancellation, geprüfte Crypto-Abhängigkeiten. |
| 0.8 | Optimierung O1–O3, Registerallokation, Debug/Release, DWARF/CodeView | Vergleich O0/O1/O2/O3, Debugger-Smoke-Tests, Codegen/ABI-Regressionsprüfungen. |
| 0.9 | Compiler in BitJS, stage1–stage3, eigenes Objekt-Backend als Option | BitJS-Compiler durch Seed-Nachfolger kompiliert, stage2/3 reproduzierbar, kompletter Testkorpus; keine C/C++-Compilerimplementierung. |
| 1.0 | Stabilisierung, API/ABI-Versionierung und Werkzeuge | Formatter/Linter/LSP/VS-Code, Paket-/Build-/Projektmanager, Releasepolitik, Dokumentation und vollständige reproduzierbare Archive. |

Phasen schränken die Ziel-Spezifikation nicht ein; bei Abhängigkeiten können einzelne definierte Teilprojekte vorgezogen werden. Die erste volle Nutzversion 0.1 ist ausdrücklich **nicht erreicht**. In 0.0.2 vorgezogen: Integer bis 64 Bit, char, sizeof/alignof, dynamische RC-Strings mit UTF-8-Methoden und Interpolation. In 0.0.3 umgesetzt: i128/u128 und weitere Operatoren sowie PE-Linker und Unicode-Konsole. In 0.0.4 auf Anwenderwunsch vorgezogen: interaktive native Eingabe und write(). In 0.0.5 wurden die produktiven Python-Aufrufe entfernt. 0.0.6 liefert den nativen, eigenständigen CLI-Driver und direkten Image-Encoder, nicht allgemeine Objekt-/Modul-Ausgabe. Toolchain-Abnahme (vor allem Windows) bleibt oberste Priorität. Auf ausdrücklichen Anwenderwunsch ist die Objektorientierung ein zentrales Ziel und wird vorgezogen: Klassen, new/this, Konstruktoren und Methoden wurden in 0.0.12 nach den vervollständigten Aggregaten in 0.0.11 umgesetzt; Sichtbarkeit und statische Mitglieder sind seit 0.0.14 implementiert. Seit 0.0.15: readonly, Einfachvererbung, virtual/override, Zyklusguard. Auf Anwenderwunsch in 0.0.16 vorgezogen: freie globale Variablen und sichere Standardinitialisierung lokaler/globaler Bindungen und Klassenfelder. Seit 0.0.17: Interfaces, abstrakte/finale Klassen und Methoden, instanceof und checked casts. Seit 0.0.18: statische Generics (GENERICS.md). Seit 0.0.19: native Module/Imports (MODULES.md). Seit 0.0.22: Deklarationspass für freie Funktionen/reine Typen und zentrale Hash-Symboltabellen. Seit 0.0.23: erste typisierte Hybrid-IR und Verifier. Seit 0.0.24: konservatives Constant Folding, regionlokale Propagation und begrenzte DCE. Seit 0.0.25: lexikalische Slot-Reuse und konservative physische Registerallokation. Seit 0.0.26: gezielte skalare Codegenerierung; nächste Optimierungsschritte nach Messbedarf (XMM-Residency, ABI/Inlining, selektives Runtime-Linking), keine künstlichen Laufzeitvorgaben; Überladung ist seit 0.0.31 umgesetzt, Properties folgen. Parallel bleiben AST/IR-Entkopplung, erweiterte Layouts, Slices und Pointerregeln Zielaufgaben; c_str, nullable Operatoren und umfassende Windows-Laufzeitgates bleiben offen. Feste eindimensionale Arrays wurden in 0.0.8, dynamische T[]/push/pop/split in 0.0.9, flache nominale Structs und Enums in 0.0.10, verschachtelte Aggregate und rekursive Ownership in 0.0.11 vorgezogen. Der Seed wird separat versioniert, damit keine Anforderung stillschweigend als „fertig“ gilt.

## C. Qualitätsregeln / Release-Gates

- Jede Funktion benötigt positive und negative Tests, Grenzwerte, Cross-Platform-Matrix wo relevant.
- Tests bauen aus Quellen; mitgelieferte Binärdateien sind keine ausreichende Verifikation.
- Linux/Windows Host × Linux/Windows Target × Debug/Release, sobald die Modi implementiert sind.
- Keine stillen Regressionen; dokumentierte Sprach-/ABI-Änderung nur mit neuer Versionsentscheidung und Migration.
- Fehlermeldung filename:line:column und möglichst Quellbereich.
- Vor Produktionsfreigabe: Fuzzing des Parsers, Speicher-/Stack-/Overflow-Tests, ABI-Testvektoren, PE-Loader/ASLR/Unwind-Härtung, Code-Review.
- Jedes Release: vollständiger Source, Buildskripte, Beispiele, Sprachreferenz, Statusmatrix, Testreport inkl. Skips und ZIP.
- Kein vorgetäuschtes Feature. Keine Erweiterung zu einem eigenen Kernel oder Betriebssystem.

0.0.27 priorisiert Gleitkomma-Codegenerierung vor Runtime-Linking; bei späteren Optimierungsstufen werden O2/O3/Os erst angeboten, wenn die entsprechenden Passes wirklich implementiert sind. Keine festen Mindestbeschleunigungen.

0.0.30 implementiert funktionsbasiertes Runtime-Linking. 0.0.31 implementiert konkrete Funktions-, Methoden- und Konstruktorüberladung. Nächster geplanter Sprachmeilenstein: 0.0.32 Properties/Getter/Setter. Globale User-Erreichbarkeit und Fremdobjektlinking bleiben offen.
