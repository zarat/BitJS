# BitJS 0.0.21 – Array-Fastpaths und Optimierungsstufen

Datum: 22.12.2026. **Sprachsemantik unverändert gegenüber 0.0.20.** Die native Übersetzung bleibt vollständig in handgeschriebenem x86-64 Assembly; keine externe Compiler-Infrastruktur, kein Python/GCC im normalen Compilerbetrieb.

## CLI und Umfang

| Option | Wirkung |
|---|---|
| Keine Option / -O1 / -O 1 | Optimierte direkte primitive Array-Zugriffe und kleine Peephole-Passfolge. |
| -O0 / -O 0 | Allgemeiner Referenzpfad wie 0.0.20 ohne die neuen O1-Passes. Nicht zwingend byteidentische Executables zu 0.0.20 (Template/API und Opcode-Tabelle aktualisiert). |
| --emit-ir | Zeigt die interne textuelle ASM-Repräsentation nach den gewählten Passes. |
| -O2 / -O3 | Noch nicht implementiert, Diagnose statt stiller Pseudooption. |

Der getrennte GNU-Legacy-Compiler bleibt Referenz-Backend mit -O0. Beide nativen Ziele ELF64 und PE32+ benutzen denselben O1-Codegenerator. Kein allgemeines Constant Folding, keine DCE, keine neue IR oder Registerallokation in diesem Release.

## Direkter Zugriff: Auswahl und Korrektheit

Ein einfaches benanntes festes oder dynamisches Array mit statisch bekanntem Elementtyp (bool, char, i8..i128, u8..u128, f32/f64 und Enums mit zugrunde liegendem Integer) ist Kandidat für die Spezialisierung. In src/arrays.s bleibt die bisherige Parserlogik für Pfade, Typen und Mutabilität erhalten. Der Compiler sammelt zunächst die vollständige Index-/RHS-Emission mit normalem Snapshot.

Für einen einzelnen Leseindex oder eine einfache **=**-Indexzuweisung untersucht der Compiler den gerade erzeugten ASM-Abschnitt konservativ auf Aufrufe. Nur der nichtmutierende statische Slot-Load, bjs_static_load, ist als Ausnahme zugelassen. Alle anderen Calls (auch solche, die in Wirklichkeit rein sind) verhindern die Snapshot-Elision. Für die heute implementierte Sprache können nur solche Aufrufe oder explizit verwaltete Pfadoperationen die Array-Bindung neu binden/resize auslösen; keine Zeiger, By-Reference-Parameter, Threads oder beliebige Inline-ASM auf Sprachebene. Lokale skalare Prä-/Postinkremente dürfen im Index/RHS vorkommen; ein skalarer Slot kann den Arrayslot nicht aliasen.

Bei erfolgreichem Beweis entfernt der Compiler ausschließlich die zuvor emittierte Snapshot-Sequenz (das übrige Codefragment wird im Ausgabepuffer nach links verschoben; symbolische Labels bleiben erhalten). Index und RHS werden einmal, in ursprünglicher Reihenfolge und mit ursprünglicher Typprüfung, ausgewertet. Fehlerhafte Eingaben erreichen weiterhin dieselben typisierten Diagnosen. Der Root wird nach der Indexauswertung (Lesen) bzw. nach der RHS (Schreiben) geladen, was ohne mögliche Neubindung äquivalent ist. Falls der Beweis nicht gelingt, bleibt der vollständige allgemeine Pfad (Snapshot + Ownership) erhalten: Abruf liest vom alten, vor Indexauswertung gehaltenen Root; Schreiben mutiert den nach der RHS aktuellen Root.

### Schneller Lesezugriff

Bei einem i64-Array erzeugt O1 etwa (hier nach Laden des Roots und Indexes):

```asm
cmp rcx,[rax+8]
jae bjs_array_bounds_error
mov rax,[rax+rcx*8+48]
xor edx,edx
```

Der unsigned Bounds-Vergleich erkennt auch negative Indizes als ungültig. Er vergleicht gegen die **aktuelle** Arraylänge, nicht nur den statisch deklarierten Typ. Nutzdaten beginnen bei Header+48, RC bei +0, Länge bei +8. Breiten 1/2/4/8 werden mit gepackten SIB-/Offset-Operanden gelesen; 128 Bit verwenden einen um 4 verschobenen Index und zwei Qwords. Signed schmale Integer sign-extend, andere schmale Werte zero-extend. Kein generischer Pfad, keine Retain/Release-Kette pro zulässigem skalarem Zugriff.

### Schneller Schreibzugriff

Nach Index- und RHS-Auswertung lädt die Emission den aktuellen Root. Bounds-Prüfung bleibt vor jedem Store. Bei RC exakt 1 erfolgt der gepackte Store direkt (nur unmanaged Elemente); ein geteilter Root fällt auf bjs_array_set zurück, der exakt einen bisherigen Handle konsumiert und einen COW-Klon bzw. gültigen Root zurückgibt. Nur im langsamen Pfad wird der neue Handle in den Rootslot zurückgeschrieben. Fehlerhafte Ownership wird nicht als RC=1 behandelt. Keine in-place Mutation eines tatsächlich geteilten Arrays.

Nicht spezialisiert: verschachtelte oder über Struct-/Klassenfelder erreichte Arrays, string/Record/Klassen-/Array-Elemente, temporäre Array-Ausdrücke, .length/.push/.pop, +=/++/-- auf dem Arrayelement, Index/RHS mit nicht freigegebenen Calls. Alle bleiben funktional über den alten Pfad. Der Effektbeweis muss bei späteren Pointern, Threads, Referenzparametern oder neuer Mutationsemantik neu bewertet werden.

## Kleine, konservative Peephole-Passfolge

src/optimizer.s läuft nur im nativen O1 nach vollständig abgeschlossener Emission, vor IR-Export und zweipassigem Encoder. Der Pass arbeitet an vollständigen Zeilen bzw. exakt benachbarten Instruktionsfolgen, nicht über Labels, Calls oder Daten hinweg.

- Aufeinanderfolgendes push rdx; push rax; pop rax; pop rdx (z.B. Return ohne Ownership-Cleanup) entfällt. Ebenso push rax; pop rax.
- push rax; movabs rax,N; mov rcx,rax; pop rax wird zu mov ecx,N für 32-Bit-Zahlwerte oder movabs rcx,N für größere.
- Ein exakt benachbartes push rax; mov rax,[rbp-N]; mov rdx,[rbp-M]; mov rcx,rax; pop rax wird zu mov rcx,[rbp-N]; mov rdx,[rbp-M]. Der linke Operand in RAX, die obere Spur RDX und die Flags bleiben erhalten.
- Isoliertes movabs rax,N wird bei N <= 2^32-1 zu mov eax,N. Null wird als MOV geladen, nicht XOR (Flags bleiben erhalten).
- Die native Opcode-Tabelle kennt die neuen typenspezifischen Lade-/Store-Instruktionen und jae rel32. Die Runtime exportiert den bisherigen Bounds-Fehlerhandler. Windows-Template wurde aus Quellen neu erzeugt.

Kein allgemeines Constant Folding; bei print(1+2*3) bleiben Multiplikation und Addition erhalten. Kein beliebiges Instruction Scheduling, keine DCE, kein Inlining. Die textbasierte Schnittstelle bleibt eine Vorstufe; später ersetzt eine strukturierte typisierte IR den fragilen Teil der Architektur.

## Tests und Regression-Gate

- O0/O1-Differentialtests für alle zehn Integerbreiten/-vorzeichen: 600 erwartete Werte aus fester Zufallsfolge (300 Writes, je aktueller und alter Alias). Dazu feste Beispiele für f32/f64, bool, char, enum, signed/min, 128-Bit, Globals, COW und explizite Seiteneffekte.
- Negative/out-of-bounds-Traps in beiden Stufen (gleiche Exitcodes, stderr), darunter Schreibzugriff nach RHS-pop auf nun leeres Array.
- ASM-Shape-Tests: O1 direkte Skalarlasten und Unique-Check, O0 allgemeine Runtime; O1-Peepholes mit 32-/64-/128-Bit-Grenzen.
- Windows Compilerhost und Runtime mit Win64-API-Mocks; echte Windows-Ausführung bleibt Anwenderabnahme.
- benchmarks/run.py kennt --compare-o0, --baseline-compiler, --second-baseline-compiler, --max-regression. Die Gate-Option bricht nach Rohdatenspeicherung mit Fehler ab, falls ein Hauptbenchmark den erlaubten Median-Rückschritt überschreitet. Numerische Toleranz ist konfigurierbar, kein universeller Performance-Vertrag; Hostlast, Cache und Scheduling können Ergebnisse beeinflussen.

Alle sieben früheren Benchmark-Quellpaare bleiben unverändert. Messdetails siehe BENCHMARKS.md; vollständige Tests siehe TESTREPORT.md.

## Erweiterung 0.0.24

O1 faltet zusätzlich typisierte skalare konstante Regionen und einfache Statement-Bedingungen, reduziert nicht erreichbare Instruktionspräfixe nach unbedingt direktem JMP. Details, Trap-Schutz und Grenzen siehe CONSTANT-FOLDING.md.

## Erweiterung 0.0.25

O1 nutzt freigegebene lexikalische Frame-Slots erneut und allokiert bis zu vier häufig referenzierte Low-Lanes in physischen Registern. Algorithmus, ABI, Grenzen, Test- und Messverfahren: REGISTER-ALLOCATION.md.

## Erweiterung 0.0.26

Schmale lokale skalare Low-Lanes, direkte Vergleichssprünge aus typisierter IR, Low-only RHS-Peephole, Schleifenheuristik und kleine Stackprobe im Prolog. Keine künstlichen Performance-Mindestwerte. Messwerte und Grenzen in SCALAR-CODEGEN.md und BENCHMARKS.md.

## Erweiterung 0.0.27

Float-exklusive XMM-Homes und konservative XMM-Transfer-Fusion. Keine Änderung der Float-Semantik, kein Fast-Math. Messwerte und Grenzen in XMM-CODEGEN.md und BENCHMARKS.md.


## Erweiterung 0.0.28

Bei genau einem primitiven Parameter freier Funktionen ersetzt die interne
R8-Konvention die Stack-Slot-Argumentübergabe. Der kleine Leaf-Inliner
ersetzt direkte Calls nur nach vollständig bestandener Instruktions- und
Frameprüfung. Siehe CALL-CODEGEN.md und BENCHMARKS.md.

## Erweiterung 0.0.29

O1 wählt automatisch ein vorverlinktes Runtime-Profil aus dem finalen
abgesenkten Instruktionsstrom. Das ist eine Imagegrößenoptimierung, kein
Versprechen schnellerer Algorithmen. O0 bleibt die unveränderte Referenz;
keine starre Mindestlaufzeitänderung. Siehe RUNTIME-LINKING.md.

## Erweiterung 0.0.30

Funktions-/Dateneinheiten-DCE der Runtime statt Profilselektion.
Transitive Abhängigkeiten aus Assembler-Relokationen, selektive WinAPI-Imports.
Keine neue Optimierung des Nutzalgorithmus. O0 vollständige Runtime im
neuen Layout; IR beider Stufen byteidentisch zur Vorversion.
