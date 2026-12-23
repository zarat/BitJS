# Native Backend: 0.0.30-function-linking

## Ziel und Abgrenzung

Ein einzelnes, bereits gebautes bitjs (ELF) bzw. bitjs.exe (PE) nimmt .bjs-Eingaben und erstellt ein natives Programm für Linux oder Windows, ohne weitere Buildwerkzeuge oder Laufzeitdateien. Es startet keine Unterprozesse. Der Compiler selbst bleibt ein einmalig mit GNU as/ld gebootstrapptes Assembly-Programm. Self-Hosting, allgemeines Linken externer Objektdateien und ein allgemeiner x86-Assembler sind NICHT implementiert.

## Ablauf

1. src/native_cli.s: native argv-/UTF-16-Kommandozeilenverarbeitung, Optionen, Pfade, Datei-I/O und Veröffentlichung. Linux Syscalls; Windows Win64-API-Kommandozeile, Wide-Path-Dateioperationen, Dateihandles. Host-Ziel wählbar.
2. src/core.s plus Lexer/Parser/Typing/Ownership: erzeugt eine Hybrid-IR aus typisierten skalaren Records und roher ASM. src/typed_ir.s verifiziert und senkt sie vor dem Encoder ab. Die daraus entstehende geschlossene interne ASM-IR ist keine externe Datei. --emit-typed-ir zeigt den verifizierten Hybrid-Dump, --emit-ir die bisherige ASM-IR. Siehe TYPED-IR.md.
3. src/native_backend.s: zwei deterministische Passes. Erster Pass definiert Funktions-, Block-, Frame- und nummerierte lokale Labels; zweiter Pass löst alles auf und überprüft dieselbe Layoutgröße. Feste Encodings (src/native_encodings.inc) für 106 exakte Instruktionstexte; variable Operandformen (imm32/64, disp32, rel32, Frame). Keine Shellauswertung, keine frei eingebbaren Assembly-Instruktionen. Stringliteral-Bytefolge, Alignment, konstante Quads/Label-Differenz, exakte f32/f64. Unbekannte interne Form wird als Backendfehler abgelehnt.
4. runtime/native_exports.inc: fest geordnete 82 Runtime-Funktionsreferenzen. Ein fünf Byte langer Sprung in der Runtime-Eintrittsroutine überspringt deren 32-Bit relative Exportoffsets. Der Compiler liest die Tabelle aus den eingebetteten Templatebytes; kein Laden oder Ausführen der Template als Prozess.
5. src/native_image.s: Kopieren des Runtime-Templatepräfixes und Platzieren des user code in eigener RX-Region. Runtime referenziert den Anfang der User-Region; der Encoder schreibt dort einen rel32-Jump zur tatsächlichen main-Funktion. Alle Referenzen zwischen User-Code und Runtime relativ. Datenliterale liegen wie beim alten Backend in RX (unveränderlich), BSS-Heapzustand in RW, kein W+X. Compiler-Scratch selbst nur RW; eingebettete Templates in read-only, non-executable .rodata/.rdata.

## ELF64

Runtime-Template mit user PT_LOAD ab VA 0x800000, GNU_STACK ohne X; Runtime-Code und BSS behalten normale Segmente. User-Datei-/Speichergröße direkt aus Encoder. Alte Symbol-/Section-Header werden entfernt (ELF e_shoff/e_shnum/e_shstrndx null). Loader nutzt Program Header. Keine dynamische Bibliothek und kein Interpreter. Nicht-PIE: fester VA-Layout. Kein DWARF oder Relocatable-Objektmodus.

## PE32+

Template mit regulären PE-Headern, KERNEL32-Importdeskriptoren und .bjs (RX) ab der nächsten SectionAlignment-Grenze nach der letzten Runtime-Sektion (dynamisch ermittelt), ImageBase 0x140000000. Die alte feste Platzierung bei RVA 0x400000 verursachte eine Lücke, die gegen die PE-Spezifikation verstieß. Der Bootstrap ermittelt die Endadresse durch einen lokalen Linker-Probe-Build, linkt neu und verwirft den Probe-Build. Der native Writer prüft aufsteigende und unmittelbar aneinandergrenzende RVAs, Raw-Alignment, Datei-Ausdehnung, finalen .bjs-Abschnitt und SizeOfImage; die relative Runtime-Adresse wird aus der tatsächlichen .bjs-RVA abgeleitet. Nativer Writer aktualisiert VirtualSize, RawSize, SizeOfImage, SizeOfCode; RawSize auf 512, ImageSize auf 4096 gerundet. Veraltete COFF-Symboltabellen-/Checksum-Felder auf null, Nullpadding. Timestamp aus deterministischem Bootstrap null. Import- und BSS-Sektionen bleiben unverändert. RIP-relativer Code; dynamische Base-/NX-Flags wie GNU-Template, tatsächlicher ASLR/Windows-Loader noch nicht abgenommen (keine vollständige Relocation-/Unwind-Garantie). Keine zusätzlichen DLLs außer System-KERNEL32 für Compiler bzw. Programm.

## Grenzen

- ELF hat eine feste User-Region; PE berechnet ihre Position beim Bootstrap. Quelle, Text-IR, Image und alle Label-/Frame-Tabellen wachsen dynamisch. Das native Image bleibt im signed-rel32-Bereich (knapp unter 2 GiB ab Runtime, inklusive Layoutreserve). Siehe DYNAMIC-COMPILER.md.
- Statische Opcode-Tabelle gehört zum Compilerquellcode. Optional tests/generate_native_encodings.py mit GNU as/objcopy/nm zur Pflege; kein Generator beim regulären Bootstrap/Compile. Neue Frontend-Opcodes benötigen neue Backend-Regressionsprüfungen. Nicht allgemeine x86-64-Grammatik.
- Exakte Float-Konvertierung (runtime/input_float.s): gemeinsame Routine bjs_decimal_span für Runtime readFloat und seit 0.0.20 den Compilerkern, mit 23/52 Mantissenbits, getrennten Exponenten-/Subnormal-Grenzen, ties-to-even. Verhindert f64→f32-Doppelrundung. 768 signifikante Ziffern, Exponent ±1.000.000; Überlauf Diagnose, Unterlauf auf Null/Subnormals. Seit 0.0.20 erfolgt Literalüberlauf im Quellparser bzw. bei Kontexttyp-Nachrundung an der Literalposition; beide Encoder erhalten bereits das IEEE-Bitmuster als Immediate.
- Kein Assembly/Objektoutput im nativen v0.0.13, außer --emit-ir. Legacy-Bootstrap explizit separat.
- Windows-CLI: gängige Quotes/Backslashes, UTF-16→UTF-8 und Wide-Datei-APIs; 64 Argumente, 4096 UTF-8-Bytes pro Pfad (Reserve für Temp-Suffix). Keine vollumfängliche Windows-Argv-Kompatibilitäts- oder Langpfad-Abnahme. Zielverzeichnis vorhanden. Source-/Output-Aliascheck per Dateidentität, sofern bestehendes Ziel geöffnet werden kann. Temporäre Datei atomar/standardmäßig veröffentlichen (Windows MoveFileExW, Linux rename), keine Umgehung von Sperren. Kein fsync-basierter Crash-Durability-Nachweis.
- Echte Windows-Ausführung der neuen 0.0.13 sowie detaillierte Windows-Konsolen-/Lock-Tests bleiben offen. Linux-Mock prüft Win64-Aufrufausrichtung und ASCII-Pfade mit Leerzeichen, nicht tatsächliche WinAPI-Semantik.

## Bootstrap

Linux baut aus Assembly-Quellen pro Target ein vollständiges Runtime-Template (ab 0.0.30 mit Relokationsmanifest) per GNU ld, strippt deren Symboltabellen und bettet sie direkt als Daten in beide Compiler ein. Windows-Quellbootstrap aus CMD mit x64-COFF-GNU-Binutils verwendet eine nachvollziehbare textuelle Momentaufnahme runtime/native_templates.inc, erzeugt mit tools/refresh-native-templates.sh (Linux). Diese Daten sind aus denselben Assembly-Quellen erzeugt, keine externen Runtime-Dateien im Betrieb. Windows-Bootstrap 0.0.6 vom Anwender erfolgreich; 0.0.7 auf beiden Plattformen als funktionierend bestätigt; 0.0.8 vom Anwender als funktionierend gemeldet; 0.0.9 erneut zu prüfen. Nach Runtimeänderung die Momentaufnahme erneut generieren. Die eigenständigen Compilerdateien werden separat vom Quellarchiv bereitgestellt.

## Nächste Gates

Priorität bleibt Toolchain: native Windows-Gates, echte ASLR/PE-Unwind-/Loader-Tests, robustere Encoding- und Relocation-Diagnosen, formales Backend-Instruktions-/Layoutverifikationsmodell, nativer Objekt-/Modulmodus und später Self-Hosting. Danach neue Sprachfeatures.

0.0.8: Sechs zusätzliche Array-Exporte (Literal/Retain/Release/Length/Index/Set), zwei feste Encodings, Template-Neugenerierung. Private Runtime-Ownership siehe ARRAYS.md.

0.0.9: vier zusätzliche Runtime-Exporte für Empty/Push/Pop/Split, 107 statische Encodings, Template-Neugenerierung. Private 48-Byte-Arrayheader und Resize-Vertrag: DYNAMIC-ARRAYS.md.

0.0.10: fünf zusätzliche Record-Exporte retain/release/new/get/set, 108 statische Encodings, neue Runtime-Templates. Nominale Struct-Descriptoren in der RX-Usersektion als einzelne .byte Zeilen, RIP-relatives Label, kein neuer Relocationstyp. RECORDS-ENUMS.md beschreibt den privaten Record-ABI.

0.0.11: 81 Runtime-Exporte (bjs_path_get/update neu), 106 statische Encodings. Beide Templates neu gebaut.

0.0.12: 82 Runtime-Exporte, neu bjs_record_eq; 106 statische Encodings unverändert. Klasseninitialisierer und direkte Methodenlabels nutzen bestehende Call-/Label-/Frame-Encodings. Record-Descriptorflag für Referenzklasse, keine OS-Importänderung. Beide Templates aus Quellen neu gebaut. CLASSES.md beschreibt das private Layout.

0.0.13: dynamische Label-, Frame-, IR- und Imagevektoren; neuer bjs_stack_probe-Export (83 Runtime-Exporte), Frame-immediate-Kodierung und numerische .quad-Direktive für verbreiterte Recorddeskriptoren. Templates neu generiert. Native Imagegrenze durch rel32 und PE-/ELF-Layout statt alter 4-MiB-Kapazität.

0.0.14: vier Runtime-Exporte für statische Slots (87 insgesamt), movabs rcx,imm64 als zusätzliche dynamische Instruktionsform, bjs_main kann auf generierten Blocklabel-Wrapper zeigen. Keine neuen System-DLL-Importe. Beide Templates reproduzierbar aktualisiert.

## 0.0.15
Der Backend-Vertrag bleibt: direktes Image ohne externe Prozesse. Virtuelle Tabellen verwenden den bereits vorhandenen .quad Label-Label-Ausdruck und bjs_virtual_call als zusätzlichen Runtime-Export (88 insgesamt). ELF-/PE-Templates neu erzeugt; kein neues OS-Import-Symbol. Siehe OOP-INHERITANCE.md.

## 0.0.16
Global- und Static-Slots benutzen denselben bestehenden Entry-Wrapper und OS-Speicher. Ein neuer Runtime-Export bjs_array_fill (89 insgesamt), beide Templates neu erzeugt; unveränderte native CLI, kein Python / keine neuen produktiven Werkzeugabhängigkeiten. Siehe GLOBAL-BINDINGS.md.

## 0.0.17
Drei zusätzliche Runtime-Exporte für Interface-Dispatch, instanceof und checked cast. Klassen-Metadaten enthalten Typ-ID-Liste und relative Methodenziele; bestehende Relativlabel-Emission und Encoder werden weiter verwendet. Keine neuen OS-Imports. Beide Templates regeneriert; Standalone bleibt vollständig nativ.

## 0.0.18
Generics sind eine vollständig native Compiler-Vorstufe; kein neuer Runtime-Export und keine Änderung der eingebetteten Runtime-Templates. Der Backend-/ABI-/PE-Writer verarbeitet konkrete Spezialisierungen wie normale Deklarationen. Beide Hostcompiler neu gebaut; separate GNU-Legacy-Pfade verwenden dieselbe generische Vorstufe.

## 0.0.19

Die Modul- und Symbolauflösung erfolgt vollständig in Assembly vor bzw. im bestehenden Parser und Generic-Spezialisierer. Der native CLI lädt relative Quellen; der Encoder erhält weiterhin genau ein zusammenhängendes Programm. Keine externen Linkprozesse, keine neuen Backend-Instruktionsformen, keine neuen Runtime- oder OS-Imports. MODULES.md beschreibt den Graphen und die Namensauflösung. GNU-Legacy-STDIN hat keinen Dateikontext für Imports.

Seit 0.0.21 ist -O1 Standard. Der vollständige interne ASM-Body wird vor --emit-ir bzw. nb_assemble durch src/optimizer.s kompaktifiziert; src/arrays.s erzeugt direkte Bounds-geprüfte primitive Array-Operationen. -O0 behält den generischen Pfad. Siehe OPTIMIZATION.md.

## 0.0.24

Der O1-IR-Fold-Pass läuft vor dem Lowering, die lokale DCE nach dem Lowering; O0 und GNU-Legacy bleiben Referenzpfade. Typisierter Dump v2 bleibt ein Vor-Optimierungs-Dump. Windows-Dateiveröffentlichung enthält den bestätigten 0.0.23-Publish-Hotfix (begrenzte Retry/Stage/GetLastError-Diagnose und Schutz des bestehenden Ziels). Siehe CONSTANT-FOLDING.md und HOTFIX-0.0.23-Windows-Publish.md.

## 0.0.25

Native O1: Frame-Peak und Scope-Slot-Reuse im Frontend, physischer Registerpass nach Peepholes. 12 neue feste MOV-Formen, R12–R15 Save/Restore mit disp32. Kein Runtime-Template-/Importwechsel. Siehe REGISTER-ALLOCATION.md.

## 0.0.26

O1 direkte Compare-Branches und kleine Stackprobes. Zusätzliche Encoderformen Jcc (signed/unsigned), UCOMISS/UCOMISD xmm1,xmm0, LEA RDX,[RSP-N], TEST BYTE PTR [RDX],0. Unabhängige Encoding-Checks, O0-Image-Identität; keine Runtime-Layout-/ABI-Änderung. Siehe SCALAR-CODEGEN.md.

## 0.0.27

Neue dynamische MOVDQU-Frame-Save/Restore-Encodings (volle 128 Bit, XMM8–15), feste XMM-MOVQ und SSE-Arithmetikformen. Separater Fixed-Table für XMM-spezifische Mnemoniken. Keine Runtime-/Image-Layout-Änderung.


## 0.0.28

Drei weitere feste MOV-Encodings (R8 als Einzelargument und direkte
RAX/RCX-Loads); Linux und Windows teilen den Codepfad. Keine Änderung der
PE-/ELF-Imagestruktur oder API-Imports. CALL-CODEGEN.md.

## 0.0.29

Pro Zielarchitektur vier immutable Runtime-Images (Skalar/Text/Aggregate/Voll).
Profil-Ermittlung in Pass 1, Auswahlschritt vor Pass 2; Null-Export-Check
und größenrelativer Zweipass-Verifier. Headervalidierung unverändert.
Native O0 und Vollprofil erhalten das Referenz-Image. Keine FFI,
Objektdatei-Linker oder globalen Reachability-Optimierungen. Siehe RUNTIME-LINKING.md.

## 0.0.30

0.0.29-Profile durch echten transitiven Runtime-Fragment-Linker ersetzt.
Nur ein vollständiges Image pro Target. PC32/PLT32-Manifest aus GNU as,
Linkphase zwischen beiden Nutzcode-Encoderpässen;
rekonstruierte PE-Imports, geschrumpfte .text-Raw-Daten, neu gesetzte
Fileoffsets. O0 vollständige Referenzruntime mit neuem Layout, User-IR
unverändert. Kein allgemeiner ELF-/COFF-Objektlinker; Details
FUNCTION-LINKING.md.
