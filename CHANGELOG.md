# Changelog

## 0.0.31-overloads — 2026-12-22

- Statische Überladungsgruppen für freie Funktionen, Konstruktoren, Instanz-
  und statische Methoden, virtuelle Signaturen, Interface-Verträge und
  exportierte Modulgruppen. Stabile IDs und Kostenauflösung; Argumente genau
  einmal links nach rechts. Rückgabetyp allein unterscheidet keine Signatur.
- Konkrete generische Klassen unterstützt; Überladung generischer freier
  Vorlagen noch nicht. Typisierung und Mehrdeutigkeitsregeln: docs/OVERLOADS.md.
- 19 neue Testgruppen und Linux-/CMD-Smoke-Demo; 168/168 frühere Images
  byteidentisch. Keine Änderung an Runtime oder externer Toolabhängigkeit.
- 0.0.30 reale Windows-/WSL-Abnahme durch Anwender bestätigt. 0.0.31
  Linux real, PE-Cross-Build und Win64-Mocks; Windows-Abnahme offen.

## 0.0.30-function-linking — 2026-12-22

- Native O1 ersetzt vier Runtime-Profile pro Target durch funktions-/dateneinheitenbasierte Reachability und PC32-Relokation; nur ein vollständiges Template plus Manifest pro Target.
- PE-Importverzeichnis und IAT/ILT werden aus tatsächlich benötigten WinAPI-Einstiegen neu erzeugt. ELF/PE-Format und W^X bleiben erhalten; BSS und PE-RVA-Reservierung bleiben konservativ.
- O0 bindet weiterhin die komplette Runtime, nun im fragmentierten Layout. User-IR O0/O1 unverändert; Binärlayout bewusst geändert. Legacy unverändert.
- Unabhängiger Byte-/Relokations-/Importoracle und Test tatsächlicher PE-Maschinencodes mit Win64-API-Mocks auf Linux. Anwender-Abnahme 0.0.29 Windows/WSL vollständig; echte Windows-Abnahme 0.0.30 offen.

## 0.0.29-runtime-linking — 2026-12-22

- Native O1 selektiert vier tatsächlich unterschiedlich große, vorverlinkte Runtime-Profile anhand der verwendeten Exportreferenzen; O0 und Vollprofil bleiben unverändert.
- Kleineres ELF/PE ohne externe Buildwerkzeuge zur Übersetzung; fehlendes Exportziel ist ein interner Fehler, kein ungültiger Output. Unicode-Casing nur im Vollprofil, UTF-8 sonst unverändert.
- Vier neue Beispielprogramme, Profil-/ABI-/Trap-Tests, aktualisierter Windows-Snapshot, CMD-/Linux-Smoke; Compiler selbst wächst. Keine allgemeine globale Funktions-Erreichbarkeit, keine neue Sprachsyntax.
- Anwender-Abnahme 0.0.28 auf Windows und WSL/Linux erfolgreich. 0.0.29 real unter Linux; Windows-Loader-Abnahme offen.

## 0.0.28-call-codegen — 2026-12-22

- O1: ein primitiver skalarer Parameter freier Funktionen in R8; keine 16-Byte-Argumentübergabe und Cleanup für diesen Fall. Argumentkopie nach bestehender Stackprobe, auch bei großen Frames.
- Gezieltes Leaf-Inlining aus vollständig geprüftem abgesenktem Körper; null/ein Integer-/Bool-/Char-Parameter, schmaler Rückgabewert, bis acht zugelassene Instruktionen. Forward-Calls und einmalige Argumentauswertung bleiben korrekt.
- Kein generisches Inlining, keine neue Sprachsyntax, O0/Legacy bleiben Referenz. 0.0.27 auf echtem Windows und WSL/Linux durch Anwender bestätigt. 0.0.28 nach Veröffentlichung vom Anwender auf Windows und WSL erfolgreich getestet.
- Neue Oracle-, ABI-, Cross-Image-, Windows-Mock- und Smoke-Tests; Einzelbenchmark sowie die unveränderten Originalbenchmarks siehe docs/BENCHMARKS.md.

## 0.0.27-xmm-codegen — 2026-12-22

- Native O1: bis zu acht XMM8–XMM15-Homes für float-exklusive lokale Slots, vollständiger Save/Restore und konservative XMM-Transfer-/Arithmetic-Peepholes.
- Dynamische MOVDQU- und feste XMM-Encodings, separate XMM-Tabelle; Integer-Backend und O0 unverändert.
- Keine Sprachänderung, kein Fast-Math, keine SIMD-Vektorisierung. Neue Oracle-/ABI-/Cross-Target-/Win64-Mock-Tests; Windows-Abnahme offen.
- Echte Messungen in docs/BENCHMARKS.md, Details docs/XMM-CODEGEN.md.

## 0.0.26-scalar-codegen — 2026-12-22

- Native O1: Low-only lokale skalare Slots und Parameterkopien; direkte typisierte Vergleichssprünge, Schleifen-Kostenheuristik, Inline-Stackprobe kleiner Frames.
- Sprachsemantik, Bounds, Ownership und Argumentkonvention unverändert; O0-Komplettimages byteidentisch.
- Benchmark-Messung mit 0.0.25 und 0.0.19 ohne festes Performance-Minimum, siehe docs/BENCHMARKS.md.
- Neue Oracle-/Codeform-/Encoder-/Win64-Mock-Tests und O0/O1-Demo; Windows-Smoke 0.0.25 vom Anwender bestätigt, 0.0.26 real Windows offen.

## 0.0.25-register-allocation — 2026-12-22

- Native O1: lexikalische Stack-Slot-Wiederverwendung mit getrenntem Frame-Peak.
- Physische Allokation von bis zu vier Low-Lanes in R12–R15 anhand statischer Referenzhäufigkeit; ABI-Save/Restore im ursprünglichen Frame, High-Lane unverändert.
- Neue differentiell geprüfte Register-/Scope-Demo, Cross-Target-Encoder- und Windows-Host-Mock-Tests. CMD-Cleanup prüft Verzeichnisexistenz und wiederholt bei Bedarf.
- Anwender bestätigt 0.0.24 auf Windows und Linux/WSL vollständig; 0.0.25 reale Windows-Abnahme offen.
- Keine Sprachänderung, O0/Legacy-Referenzpfade unverändert. Grenzen und Messdaten: docs/REGISTER-ALLOCATION.md, docs/BENCHMARKS.md.

## 0.0.24-constant-folding — 2026-12-22

- Typisierte Hybrid-IR v2: PUSH, Integer-/Bool-UNARY und Statement-BRANCH ergänzt; Verifier und Original-O0-Lowering erweitert.
- Native O1: regionlokales Constant Folding und Konstantenweitergabe innerhalb verschachtelter Ausdrücke, trapfreie 8–64-Bit-Division/Modulo/Potenz, breite Integerarithmetik/Bitoperatoren/Vergleiche, konstante Statement-Branches, geradeaus laufende DCE nach direktem Sprung.
- 0.0.23-typed-ir-hotfix1 auf echtem Windows vom Anwender inkl. Smoke bestätigt. Windows-Publish-Härtung, API-Fehlerdiagnosen und eindeutige Smoke-Ausgaben übernommen.
- Keine Sprach-/Runtime-ABI-Änderung. 68/68 O0-Images im Vergleich byteidentisch. Vollständige SSA/CFG/Variablenpropagation und globale DCE bleiben offen.
- Regressionen, Oracle-Tests, Benchmarkrohdaten und neue Dokumentation. Echte 0.0.24-Windows- und Linux/WSL-Abnahme inzwischen vom Anwender bestätigt.


## 0.0.23-typed-ir — 2026-12-22

- Erste strukturierte Hybrid-IR: skalare Konstanten und binäre Integer-/Float-/Bool-/Char-Operationen als typisierte Records, native Prüfung und anschließende Absenkung.
- Neuer CLI-Modus `--emit-typed-ir`; `--emit-ir` bleibt kompatibel. Array-Snapshot-Optimierung berücksichtigt IR-Aufrufeffekte.
- 1244 Testläufe, 1233 bestanden, 11 Skips. 132/132 vollständige ELF-/PE-Images byteidentisch gegen 0.0.22.
- Windows-Smoke-Hotfix aus 0.0.22 übernommen (vom Anwender bestätigt). Neue Version auf echtem Windows noch nicht ausgeführt.
- Keine Sprachänderung, allgemeine Folding-/DCE-Passes und vollständige SSA bleiben offen.
 
## 0.0.22-declarations — 2026-12-22

- Deklarationspass nach Modul-/Generic-Lowering; echte Vorwärtsaufrufe, gegenseitige Rekursion und spätere Struct-/Enum-Layouts inklusive Zyklusdiagnose.
- Hash-Indizes für zentrale Symbole und scope-korrekte Local-Ketten; Funktions-IDs und geordnete Init-/Cleanup-Listen bleiben stabil.
- Laufzeitprüfung der globalen/statischen Initialisierungsgrenze, Exitcode 83. Stackprobe ausgerichtet und kleiner Frame-Pfad vereinfacht.
- Erweiterte Regressionstests, unveränderte Originalbenchmarks plus gepaarte Compiler-Skalierung. Keine neue externe Abhängigkeit bei normaler Benutzung.
- Klassen-/Interface-Layoutpass, generische Vorwärtsvorlagen, vollständige strukturierte IR und allgemeine Optimierungen bleiben offen.



## 0.0.1-seed — 2026-12-19
- Erster nativer, handgeschriebener Assembly-Bootstrap.
- Implementierte Sprach-Teilmenge gemäß docs/SPEZIFIKATION.md.
- ELF64 und PE32+-Ausgabe; vollständiger Linux-Objektmodus und Assembly-Ausgabe.
- Native Linux-Ausführung, Windows PE Cross-Build/Strukturprüfung.
- 67 Regressionstests: 66 bestanden, ein Windows-Laufzeittest übersprungen.
- Normative Seed-Referenz, Ziel-Spezifikation und Phasenplan.

## 0.0.2-ownership — 2026-12-19
- i8/i16/u8/u16/u32/u64, char, Aliase und Integer-Suffixe; Binär/Oktal/Hex.
- Kontextuelle Literalbindung bei Darstellbarkeit; verlustfreie Integer-Erweiterung; geprüfte Float→Integer-/Integer→char-Casts; sizeof/alignof.
- Signed/unsigned-Arithmetik, Vergleiche, Verschiebeoperationen und Dezimalausgabe mit exakter Bitbreite.
- Neuer Stringheader, dynamisches OS-Heap-Backend, Ownership-Transfers in Compiler und Runtime.
- Native Stringmethoden, Skalarindex, Unicode 15.0.0 White_Space und locale-neutrale Casing-Mappings inklusive Final Sigma.
- Template-Literale, verschachtelte Interpolation, .toString() für primitive Werttypen.
- Funktionsspezifische ausgerichtete Frame-Größe; PE32+-Importe VirtualAlloc/VirtualFree.
- 136 Regressionstests (135 bestanden, 1 Windows-Ausführung übersprungen), RLIMIT_AS-Stresstest und 200 randomisierte Unicode-Casing-Vergleiche.
- Bewahrte Seed-Dokumentation. i128/u128, split/c_str, komplexe Operatoren, FFI und übrige Zielmerkmale offen.

## 0.0.3-toolchain — 2026-12-19
- Echte i128/u128-Literale, 16-Byte-Frame-/Argument-Slots, RDX:RAX-Ergebnis, Typ-Promotion und Integer-Casts. Native Mehrwortaddition, Subtraktion, Multiplikation, signed/unsigned Division/Modulo, Vergleiche, Schieben, Bitops, Negation, Potenzierung und exakte Dezimalkonvertierung.
- Integer-Potenzierung ** (rechtsassoziativ), Status 75 bei negativem signed Exponenten. ++/-- prä/post auch in Ausdrücken; Compound-Zuweisungen += -= *= /= %= **= &= |= ^= <<= >>= >>>= in Anweisungen/for; bool-bedingtes ?: (lazy, gleiche Zweigtypen).
- Standard-GNU-PE-Linker statt handkodiertem Flat-Image. Importbibliothek aus kernel32.def, getrennte Linkersektionen, NX-Flag, deterministischer Zeitstempel. Windows-UTF-16-Konsolenausgabe bzw. rohe UTF-8-Umleitung.
- Quell-/Versionssignatur verhindert Wiederverwendung veralteter Compiler; Diagnose für Sharing Violations; keine Umgehung von Endpoint-Schutz. Quellcode-ZIP statt vorkompilierter Binärdateien.
- 181 Tests: 180 bestanden/1 Windows-Skip; 1.920 Oracle-Vergleiche für 128-Bit-Arithmetik, Windows-API-Mock auf Linux, überprüfte Importdeskriptoren und reproduzierbare PE-Ausgabe.
- 128-Bit↔Float-Casts, ?? / ?., generalisierte Lvalues, Arrays/Pointer/FFI/OOP, AST/IR und echte Windows-Abnahme weiterhin offen.

## 0.0.4-input — 2026-12-20
- Native stdin: read() (UTF-8 Zeile), readChar() (Unicode-Skalar), readInt() (signed i64), readFloat() (f64), eof() (nicht verbrauchender, ggf. blockierender EOF-Peek). Null Argumente, typisierte Ausdrücke, Ownership bei String-Resultaten.
- write(expr); ohne LF mit gleicher Formatierung wie print(). read()/write() und weitere Builtin-Namen jetzt reserviert.
- Native Linux-Read-Syscall und Windows ReadConsoleW/WideCharToMultiByte, UTF-16-Surrogatübernahme über Puffergrenzen, umgeleitetes ReadFile/UTF-8, strict Unicode, CRLF/EOF, Fehlercodes 76–79, 1 MiB Zeilenlimit.
- Exakte signed-i64-Eingabe und Dezimal→binary64-Rundung mittels 4096-Bit-Arbeitsarithmetik, inklusive ties-to-even, Subnormals und negativer Null. Bounded: 768 signifikante Ziffern, expliziter Exponent ±1.000.000. Kein libc-Parser und kein Python im Runtimepfad.
- 213 Tests (212 bestanden/1 Windows-Skip), davon 1.522 f64-Bitvergleiche und 303 i64-Eingabewerte; Windows-Eingabemock sowie offene Pipe als Interaktionstest.
- Historische Dokumentation 0.0.3 erhalten, neue Eingabereferenz und Beispiele. Quellcode-Release, keine AV-Freigabe/echte Windows-Abnahme; AST/IR-Umbau bleibt als nächstes geplant.

## 0.0.5-no-python — 2026-12-20
- Produktions-Build und Kompilierung ohne Python: Linux-Shell und Windows-CMD.
- Strikte UTF-8-/NUL-Validierung nativ vor dem Lexer.
- Optionale Test- und Unicode-Pflegewerkzeuge nach tests/; reguläre Tests nutzen produktiven Driver.
- Python-freier Linux-Smoke-Test, Windows-CMD-Smoke-Test bereitgestellt (Windows-Ausführung offen).
- 216 Tests, 215 bestanden, ein Windows-Skip. Externe GNU Binutils und Shell-Driver weiterhin nötig.

## 0.0.6-native — 2026-12-20
- Eigenständige native Compiler-Executables für x86-64 Linux und Windows. Kein Toolprozess, keine externe Runtime-Datei bei normalem Kompilieren.
- Native CLI, zweipassiger x86-64-Encoder für interne ASM-IR, ELF64-/PE32+-Image-Writer, eingebettete Runtime-Templates für beide Targets.
- Exakte f32-/f64-Literal-Konvertierung, direkte f32-Rundung ohne Double-Rounding.
- Einmaliger GNU-Quellbootstrap weiter nötig; Windows-Bootstrap per CMD mit reproduzierbarer Template-Momentaufnahme. Legacy-Driver getrennt, native -S/-c offen.
- 212/216 native Regressionen bestanden, acht neue Standalone-Tests, ein Windows-Host-API-Mock; Legacy 215/216. Native Windows-Ausführung offen.

## 0.0.7-pe-layout — 2026-12-20
- Anwender-Windows-Test: 0.0.6-Compiler unter MinGW64 2.45.1 erfolgreich gebaut und gestartet; erzeugte hello.exe vom Loader abgelehnt.
- Korrektur des belegten PE-Layoutfehlers: .bjs unmittelbar nach letzter Runtime-Sektion statt fester RVA 0x400000. Dynamisch ermittelter Slot, native Adjazenz-/Raw-/Alignment-/SizeOfImage-Prüfung, aktuelle Windows-Template-Momentaufnahme.
- PE-Tests prüfen sämtliche Image-Sektionen, Runtime-main-Rel32 und mehrseitige Code-Region. 9 Standalone-Tests, 2 Win64-Host-Mocks bestanden; 212/216 native und 215/216 Legacy-Regressionen.
- Neuer tests/smoke-native.cmd zur realen Windows-Abnahme. Erneute Windows-Ausführung offen. Kein AV-Freigabe- oder Self-Hosting-Versprechen.


## 0.0.8-arrays — 2026-12-20
- Anwender bestätigt 0.0.7 Linux/Windows-Grundfunktion. Keine vollständige Windows-Suite behauptet.
- Typisierte eindimensionale Arrays T[N], N=1..4096; homogene nichtleere Literale; Index, Indexzuweisung, length, sizeof/alignof. Alle 15 primitiven Werttypen. Exakter Typ/Länge bei Bindung, Funktionsargumenten, Rückgabe und ternärem Ausdruck. Bounds-Trap 80.
- RC/Copy-on-Write mit Wertsemantik, kompakter Elementbereich und String-Ownership; dynamische Array- und Stringobjekte beim normalen Exit geprüft. Neue Runtime-Exporte und Neuaufbau beider eingebetteter Templates, keine zusätzlichen Compiler-Abhängigkeiten.
- 228 Tests: native 224 bestanden/4 Skips, Legacy 227/1; 10 Standalone-Tests, 4 Windows-Host-/Runtime-Mocks, neuer Linux-/Windows-Smoke mit Arrays. Echte Windows-Ausführung der neuen Version noch offen.
- Vollständige Quellen, Sprachreferenz und Byte-Ausgabebeispiele. Dynamische/nested Arrays, split, Arraygleichheit, Index-Compound/Update, Pointer und öffentliche Layout-/FFI-Verträge offen.


## 0.0.9-dynamic-arrays — 2026-12-20
- Anwender meldet 0.0.8 funktionsfähig (Testumfang nicht spezifiziert).
- Dynamische T[] mit Länge 0..4096; [] mit explizitem T[]-Kontext, fixe T[N] implizit nach T[] desselben Elementtyps, cast<T[]> für beide Fälle. push(x) → i64, pop() → T, Ausdruck und Aufrufanweisung, for-Update; nur benannte mutable T[].
- Geometrisches Wachstum, Copy-on-Write und Ownership-Transfer bei Pop; aktiver Elementbereich kompakt, 48-Byte-Header mit Länge/Kapazität. Keine neuen OS-Imports. sizeof/alignof(T[]) = 8.
- string.split(separator): string[], literale nichtüberlappende Suche, leere Felder, Unicode-Skalare bei leerem Separator, Bounds/Leer-/Längentrap Status 80.
- 17 zusätzliche Regressionen incl. 1200 zufällige Arrayoperationen, 200 Unicode-Split-Fälle, 15 Elementtypen, 4096-Grenze, COW und String-Cleanup. 245 Tests je Backend, 11 Standalone, 6 Win64-Host-/Runtime-Mocks. Linux bestanden; neuer echter Windows-Lauf offen.
- Vollständige Quellen, aktualisierte Sprachreferenz und Smoke-Tests. Structs/Enums, Pointer/Slices, verschachtelte Arrays und weitere Collection-Methoden offen.

## 0.0.10-records-enums — 2026-12-20
- Nominale Structs mit explizit vollständigem Feldliteral, natürlichem Payloadlayout, Feldlesen und einfacher Feldzuweisung, sizeof/alignof, temporären Structwerten und COW-Wertsemantik. Alle 15 primitiven Typen und deklarierte Enums als Felder; automatische Freigabe inklusive Strings.
- Nominale Enums mit explizitem Integer-Underlying 8..64 Bit und eindeutigen expliziten Variantenwerten; gleiche Enumtypen vergleichbar per ==/!=, Cast exakt zum underlying Integer. Keine implizite Integer-/Enum-Konvertierung.
- 64 Typdeklarationen, 32 Member je Typ. Private Record-Descriptor und 16-Byte-Heapheader, neue Laufzeitinvariante/Fehlercode 81. 79 Runtime-Exporte, 108 statische Encodings, ELF-/PE-Templates erneuert; weiterhin autonomer Compiler ohne Python oder externe Tools bei .bjs-Kompilation.
- 259 Regressionen (native 255 bestanden/4 Skips; Legacy 258/1 Skip), 12 Standalone- und 9 Win64-Mocktests bestanden. Beispiel records.bjs, beide Smoke-Tests und vollständige Sprachreferenz erweitert.
- OOP ausdrücklich als zentrales Ziel bestätigt und vorgezogen: Klassen/new/this/Konstruktoren/Methoden nächster Meilenstein. Keine Klassen, verschachtelten Structs oder Arrays von nominalen Typen in dieser Version. Echter Windows-Lauf offen.

## 0.0.11-aggregate-types — 2026-12-20
- Internierte Arraytypen mit vollständigen Elementtyp-IDs, nominale Struct-/Enum-Arrays und Arrays in Structs, mehrdimensionale fixe/dynamische oder gemischte Typen, rekursive fixed→dynamic-Konvertierung bei exaktem Blatt-Typ.
- Gekettete Feld-/Indexzuweisung und nested push/pop auch in Ausdrücken, COW-Detachment über alle geteilten Pfade, rekursive RC-Freigabe der managed Kindwerte, Bounds- und const-Prüfungen.
- Natürliches logisches Layout separat von privater physischer Handle-Speicherung, 8192 Arraytypen, 64 Aggregattiefen, max. 64 MiB logische Typgröße. Azyklische Typen vor Verwendung deklarieren; kein FFI-/Inline-Layoutversprechen.
- Neue bjs_path_get/update, 81 Exporte, 106 statische Encodings; aktualisierte ELF/PE-Templates und Buildpfade. Keine Python-/externe Compilerwerkzeuge im normalen .bjs-Pfad.
- 275 Regressionen (native 271 bestanden/4 Skips, Legacy 274/1 Skip), 13 Standalone, 12 Windows-Mocks. Vollständiges aggregates.bjs-Beispiel, Smoke and Sprachreferenz erweitert. Klassen sind nächste Priorität; tatsächlicher Windows-Lauf offen.

## 0.0.12-classes — 2026-12-20
- Nominale Klassenreferenzen, new/this, optionaler Einzelkonstruktor, öffentliche Felder, Field-Defaults/-Initialisierer, direkte Instanzmethoden und zweipassige Signaturen für Forward-/Mutual-Calls; leere Klassen. Methoden mit und ohne function.
- Objektidentität per ==/!=, RC statt COW bei Klassen; Arrays und Structs bleiben COW-Wertcontainer auch mit Klassenreferenzen. Const-Objektbindung nicht rebindbar, Objektfelder mutable. Azyklische Feldtypen, kein null, kein GC.
- Compound-Pfadzuweisungen und Integer-Postfix-Anweisungen auf Feldern/Indizes, auch in for-Updates; Indizes einmal evaluiert. Receiver-/Methodenketten aus temporären Returnwerten.
- 82 Runtime-Exporte (bjs_record_eq), 106 Encodings, ELF/PE-Templates neu erzeugt. Normaler Compiler weiterhin eigenständig.
- 292 Regressionen (native 288 bestanden/4 Skips; Legacy 291/1 Skip), 14 Standalone, 15 Win64-Mocks. 27 vollständige Sprachhandbuchprogramme. Echter Windows-Lauf offen. Sichtbarkeit/static und Vererbung/Polymorphie folgen.

## 0.0.13-dynamic-architecture — 2026-12-20
- Dynamische Compilervektoren und stabile Arena-Records, Quelle/IR/native Image ohne alte feste Puffergrenzen.
- Dynamische Funktionen, Parameter, lokale Bindungen, Typen, Member und Labeltabellen; Stack-Probing beim Funktionsframe.
- 64-Bit-Arraylängen, überprüfte logische Layoutgrößen, 64-Bit-Recorddeskriptoren; COW/RC/Objektidentität erhalten.
- Größenüberlauf/Allokationsfehler geprüft; Windows-Quellbootstrap und Templates zusammen aktualisiert.
- Belastungstests, examples/scaling.bjs, aktualisierte Smoke-Tests und Sprachreferenz. 64 Aggregat- und 128 Parser-Tiefen sowie String-/Input-Grenzen bleiben.
- Kein Python oder GNU Binutils bei normaler Kompilation. Reale Windows-Ausführung bleibt offen.

## 0.0.14-oop-access-static — 2026-12-20
- public/private/protected für Klassenfelder, Methoden und Konstruktoren, Zugriffsschutz beim Kompilieren.
- Statische Felder und Methoden, Empfängerart geprüft, statische Methoden ohne this, gemeinsame Member-Namensräume.
- Statische Felder vor main einmal in Quellreihenfolge initialisiert, beim normalen Ende rückwärts freigegeben; statischer Speicher RW/NX, Klasseninstanzlayout und RC/COW erhalten.
- 4 neue Runtime-Exporte, native movabs rcx,imm64, aktualisierte PE-/ELF-Templates.
- Vorgänger 0.0.13 vom Anwender unter Windows getestet und als funktionierend bestätigt. Für 0.0.14 reale Windows-Abnahme noch offen.
- Neue OOP-Beispiele, Regressionen, Smoke-Skripte, Sprachreferenz und Entwicklervertrag. readonly, Vererbung, Polymorphismus, Interfaces und Generics bleiben nächste Meilensteine.

## 0.0.15-inheritance — 2026-12-20
- Anwender bestätigt 0.0.14 Quellbootstrap und OOP-Beispiel unter Linux/Windows.
- Einfachvererbung, geerbte Felder/Methoden/static-Slots und effektive Konstruktoren, super und protected-Nachkommenzugriff.
- virtual/override mit geprüften Signaturen und dynamischer VTable/echtem Tail-Dispatch; Upcast erhält Identität; Identitätsvergleich verwandter Typen.
- readonly-Felder mit direkter Zuweisung im deklarierenden Konstruktor, Verbot von Mutation eines readonly-Wertpfads.
- Zyklusguard für starke RC-Besitzgraphen; keine GC-Abhängigkeit, keine neuen OS-Imports. Native Templates reproduzierbar aktualisiert.
- Neuer Sprachvertrag, vollständiges Beispiel, Smoke-/Regression-/PE-/Win64-Mock-Tests. Neue Windows-Version real noch nicht ausgeführt.

## 0.0.16-global-bindings — 2026-12-21
- Anwenderwunsch: freie globale let/const, typisiertes let ohne explizite Initialisierung.
- Gemeinsame deterministische Prozessinitialisierung mit static; lokale Shadowing-Regeln, globale Namenskollisionsdiagnosen in beiden Deklarationsreihenfolgen.
- Gemeinsame sichere Defaults für lokale/globale Bindungen und Klassenfelder: primitive Nullwerte, leere Strings/T[], erste Enumvariante, rekursive Struct-/Festarray-Defaults. Klassenreferenz bleibt explizit, const benötigt Initialisierer.
- Bedarfsweise gecachte Struct-Default-Helfer, Festarray-Initialisierung ohne N temporäre Stackwerte; RC/COW-Ownership und neuer Runtime-Export bjs_array_fill.
- Standalone-/Legacy-Pfade und Templates, vollständige Sprachreferenz und Regressions-/PE-/Win64-Mock-Tests. 0.0.16 reale Windows-Abnahme offen.

## 0.0.17-interfaces — 2026-12-21
- Nominale Interfaces mit Mehrfach-Interfacevererbung und class implements.
- Abstract/final für Klassen und Methoden; Pflicht zur Vertragsimplementierung und geprüfte Overrides.
- instanceof, sichere explizite Down- und Interface-Casts (Trap 82), Identitätsvergleich zwischen Interfaceansichten.
- Gemeinsamer Objektgriff und RC/COW-/Zyklusregeln, dynamisch wachsende Compiler- und Dispatch-Metadaten, drei Runtime-Exporte, beide Runtime-Templates reproduzierbar regeneriert.
- Neue positive/negative OOP-Tests und Stress für 600 Methoden/520 Interfaces, Cross-PE und Win64-Mocks; vollständiges Beispiel und Sprachvertrag. Echte Windows-Ausführung offen. Keine Python-Abhängigkeit.
- Migration: interface, implements, abstract, final und instanceof sind nun reservierte Wörter. Gleichnamige frühere Bezeichner umbenennen.

## 0.0.18-generics — 2026-12-21
- Generische Dateiscope-Klassen, Structs, Interfaces und freie Funktionen mit mehreren expliziten Typargumenten und verschachtelten Spezialisierungen.
- Statische nominale Monomorphisierung; normalisierte primitive Aliase und Arraygrößen; separate static-Slots und konkrete Dispatch-/Layout-/Ownership-Semantik.
- Rein native lexerbasierte Vorstufe mit dynamischen Records/Vektoren und Source-Map; keine neuen Runtime-Exporte oder externen Buildwerkzeuge für normales Kompilieren.
- Typprüfen jedes konkreten Typarguments, direkte Rekursion, Diagnose-/Zyklenschutz und generische OOP-/RC-Regressionen. Constraints, Inferenz, allgemeine Forward-Deklaration und Methodentypparameter offen.
- Linux und PE-/Win64-Mock-Tests; Windows real noch offen. Nächster Meilenstein Module/Imports.

## 0.0.19-modules — 2026-12-21

- Nativer Modulgraph mit explizitem import/export, benannten Aliasen, Seiteneffektimports und Dateinamensräumen. Relative .bjs-Pfade, Dateiidentitäts-Deduplizierung, DFS-Initialisierung, Diagnosen für Zyklen/Kollisionen/fehlende Exporte, Quelle-vs-Ausgabe-Guard.
- Exportierbare freie Funktionen, Structs, Enums, Klassen, Interfaces, globale let/const und generische Vorlagen. Kanonische Nominalidentität, modulübergreifende Monomorphisierung mit getrennten Definitions-/Argument-Scope und unverändertem Ownership-/Dispatch-Modell.
- Originaldatei-/Zeile-/Spaltendiagnosen auch für generische Vorlagen; nur Wurzel-main ist Programmeinstieg. Keine Runtime- oder OS-Importänderung; normaler Compiler bleibt standalone in Assembly. GNU-Legacy ohne Modulsyntax.
- 22 neue native Modultests, 1 isolierter Standalone-Test, 2 Win64-Mocks, erweitertes Linux-/CMD-Smoke und dreiteiliges OOP-Beispiel. 794/801 Tests bestanden (7 skips). Windows PE und Mocks bestanden, echter Windows-Lauf offen.
- Dokumentation inkl. MODULES.md und Sprachhandbuch Kapitel 27, historischer Stand 0.0.18 erhalten.

## 0.0.20-quality — 2026-12-21

- Korrigiert signed Integer-Minima bis 128 Bit, alle Literalbasen, unsuffigiertes i64-Minimum und Enums; positive übergroße Werte bleiben Compilefehler.
- Expliziter Arrayzieltyp kontextualisiert neue Literal-Elemente, einschließlich verschachtelter dynamischer Dimensionen und sicheren nominalen Upcasts. Bestehende Arrays bleiben invariant und COW/Ownership unverändert.
- Einzelne unsuffigierte f32-Zielliterale exakt gerundet; beide Compilerpfade verwenden gemeinsamen nativen Dezimalparser und emittieren IEEE-Immediate-Bits ohne double rounding. Spezifische f64→f32-Diagnose und Literalüberlaufposition.
- Wissenschaftliches Ausgabeformat für sehr kleine und große endliche floats/doubles; normale sechsstellige Ausgabe beibehalten, exakte 9/17-stellige Rundung im neuen Pfad.
- Sieben originale Benchmarkpaare mit reproduzierbarem Runner, unabhängigen Referenzen, Sample- und Mediandaten, interleaved Versionsvergleich. Python und GCC nur optionale Entwicklerwerkzeuge.
- 10 neue Regressionstestmethoden, 2 Win64-Mocks, erweitertes Linux-/CMD-Smoke und Beispiel; reproduzierbare Release-Daten. Roadmap auf Compilerqualität und Arrayperformance umgestellt. Keine allgemeine Optimierungsstufe oder Array-Fastpaths in diesem Release.

## 0.0.21-array-fastpath — 2026-12-22

- Native Standardstufe O1, O0 als Referenz. Direkte primitive Array-Reads und einfache Stores unter Erhalt von Bounds, COW und Side-Effect-Snapshot.
- Kleine Peepholes (Immediates, überflüssige PUSH/POP), neue Opcodes und Bounds-Export, aktualisierte PE-Templates.
- Beide Optimierungsstufen gegen alle Sprachregressionen sowie deterministische COW-Oracles und Windows-Mocks geprüft.
- Unveränderte Anwenderbenchmarks, drei Versionsstände plus O0/O1 und C im selben Messlauf; konfigurierbarer Performance-Gate.
- Keine neuen Sprachfeatures oder externe Compiler-Abhängigkeiten; allgemeines Folding/IR/Hash/Decl-Pass offen.
