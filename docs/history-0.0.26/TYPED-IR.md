# BitJS – typisierte Hybrid-IR v1 (Basis von v2)

**0.0.23-typed-ir · 22. Dezember 2026**

## Ziel und Abgrenzung

Eine erste echte, strukturierte Zwischenschicht im nativen Assembly-Compiler. Skalare Literale und binäre skalare Operationen werden als binäre Records im Compilerspeicher abgelegt und erst nach vollständiger Körperprüfung und Emission des Programmeinstiegs verifiziert und in die bisherige Maschinen-Assembly-Zwischensprache abgesenkt. Der bestehende x86-64-Encoder verarbeitet dann wie zuvor die Assembly. Compiler und Runtime bleiben Assembly; keine externe Abhängigkeit bei der normalen Verwendung.

Das ist **keine vollständige SSA**, kein AST-Umbau und kein typisierter Kontrollflussgraph. Lokale/globale Lade- und Speicheroperationen, Aufrufe, Ownership, Array-/Feld-/Objektpfade, ternäre Ausdrücke, Kurzschlusslogik, unäre Operatoren, Casts, sizeof/alignof und Default-Initialisierung bleiben im bisherigen Assemblypfad. Auch verwaltete/nominale binäre Operationen verbleiben dort. Der Migrationsumfang ist absichtlich begrenzt; Sprachsyntax, Wertebereich, ABI, Runtime, Trap- und Ownership-Semantik ändern sich nicht.

## Pipeline

1. Quelle und Imports laden, Generic-Lowering, Deklarationen erfassen, Hash-Symbole.
2. Parser prüft Typen und Auswertungsreihenfolge. Für migrierte Instruktionen entstehen Records, nicht deren Assembly-Instruktionen. Operanden-Transfers und übrige Compileremission bleiben rohe Assemblyfragmente.
3. `ir_finish` in `src/typed_ir.s` durchläuft die Hybrid-IR, prüft die Ankerreihenfolge und jeden Record vor dem Lowering. Fehler brechen ab, bevor eine fertige Ausgabedatei veröffentlicht wird.
4. Normale Kompilierung: `ir_lower_const` und `binary_lower_scalar` senken die Records ab; die letztere Routine verwendet die typisierten Metadaten ohne erneute Auswahl des gemeinsamen Typs. Der native O1-Peephole und native Encoder folgen wie bisher. Der GNU-Legacy-Pfad erhält dieselbe abgesenkte Assembly.
5. Mit `--emit-typed-ir` statt Lowering: verifizierter, lesbarer Hybrid-Dump. Mit `--emit-ir`: weiterhin abgesenkte ASM-IR nach der gewählten Optimierungsstufe.

## Interner Record-Vertrag

Dynamischer Vektor mit fester Recordgröße **64 Byte**, little-endian. Alle Offsets sind symbolisch in `src/typed_ir.s` benannt. Ein Record wird über seinen stabilen nullbasierten Index adressiert, nicht über einen beim Wachstum ungültig werdenden Zeiger.

| Byteoffset | Feld | Größe | Bedeutung |
|---:|---|---:|---|
| 0 | IR_KIND | 4 | 1 = BINARY, 2 = CONST |
| 4 | IR_OP | 4 | Operator-Token; bei CONST 0 |
| 8 | IR_LHS | 4 | statischer linker Operandtyp |
| 12 | IR_RHS | 4 | statischer rechter Operandtyp |
| 16 | IR_COMMON | 4 | gemeinsamer Ausführungstyp |
| 20 | IR_RESULT | 4 | Ergebnistyp |
| 24 | IR_BITS | 4 | Breite des Ausführungstyps in Bit |
| 28 | IR_FLAGS | 4 | Kategorie, Signedness, Effekte |
| 32 | IR_LWORDS | 4 | Wortzahl des linken binären Operanden (1 oder 2) |
| 36 | IR_RESERVED | 4 | 0 |
| 40 | IR_SOURCE | 8 | Byteoffset in der intern abgesenkten Quelle |
| 48 | IR_LOW | 8 | CONST: niederwertige Bits |
| 56 | IR_HIGH | 8 | CONST: oberes Wort bei 128 Bit |

Nicht verwendete Felder sind null, mit Ausnahme der für CONST definierten Typ-/Breiten-/Flagfelder. Konstanten enthalten exakte Bitwerte einschließlich des Vorzeichens bei Integers, IEEE-Bitmustern für f32/f64 und beiden Wörtern bei i128/u128; keine Parse-Wiederholung im Lowering. Unicode-char ist ein Skalarwert; bool ist 0/1.

Ein **9-Byte-Anker** (reserviertes Byte 0x1e, dann u64-Index) verbindet die typisierten Records mit den bestehenden Textfragmenten. Die Reihenfolge ist weiterhin die ursprüngliche Auswertungsreihenfolge. Die Records sind kein austauschbares Dateiformat und die Textdarstellung ist kein Compilerinput. Die Koexistenz beider Repräsentationen ist eine Übergangsarchitektur. Der Compilerscratch ist pro Kompilierung; er wird beim Prozessende zurückgewonnen. Die alte Hybrid-Ausgabefläche wird nach der Absenkung freigegeben.

Ein unsuffigiertes, kontextuell f32-gefordertes Literal darf nach seiner ursprünglichen f64-Erfassung exakt neu gerundet werden. `ir_rewind_float` prüft, dass der letzte Record und sein Anker tatsächlich die zuvor gespeicherte f64-Konstante sind, nimmt beide zurück und erlaubt die präzise f32-Ersetzung. Damit bleiben direkte Rundung und Quellreihenfolge erhalten.

### Typen und Effekte

`ir_infer_binary` ist der gemeinsame Vertrag für Parser und Verifier. Integer bis 128 Bit inklusive vorhandener verlustfreier Promotionsregeln; Arithmetik, Bitoperatoren, Vergleiche, Potenz und Shifts gemäß Sprachreferenz. f32/f64-Operationen mit gleichem Typ, bool-Gleichheit/-Ungleichheit und char-Vergleiche. Vergleichsresultat ist bool; die Ausführungsbreite gehört weiterhin zum verglichenen Typ.

| Flag | Wert | Bedeutung |
|---|---:|---|
| IRF_CALL | 1 | Lowering benötigt Runtime-Aufruf |
| IRF_TRAP | 2 | Operation kann einen definierten Laufzeit-Trap auslösen |
| IRF_UNSIGNED | 4 | Integer-Ausführung ohne Vorzeichen |
| IRF_INT | 8 | Integer-Kategorie |
| IRF_FLOAT | 16 | Float-Kategorie |
| IRF_BOOL | 32 | Bool-Kategorie |
| IRF_CHAR | 64 | Char-Kategorie |
| IRF_COMPARE | 128 | Boolesches Vergleichsergebnis |

Effekte sind konservative Markierungen der migrierten Instruktion, **keine vollständige Effektanalyse eines Ausdrucks oder einer Funktion**. Der bestehende O1-Array-Optimierer überspringt korrekt binäre Anker und prüft IRF_CALL statt nach zufälligen Bytefolgen zu suchen. Nicht migrierte Textbereiche werden weiter konservativ bewertet. Bounds-Prüfung, COW und Root-Snapshot-Regeln bleiben unverändert.

## Verifier

- bekannte Recordart/Operatoren/zulässige Operandtypen und Resultate; gemeinsamer Typ, Bitbreite, Flags und linker Stackwortbedarf werden aus dem kanonischen Typvertrag rekonstruiert;
- konstante Werte entsprechen dem skalaren Typ, erforderliche Vorzeichen-/Nullerweiterung und unbenutzte Payloads sind korrekt; bool/Unicode-char werden geprüft;
- reservierte Felder null, Quelloffset innerhalb des internen Quellpuffers;
- Anker vollständig und exakt einmal in aufsteigender Recordreihenfolge, keine fehlenden, doppelten, fremden oder verwaisten Records, auch beim leeren Recordvektor;
- Fehler führen zu einer internen IR-Diagnose und einem Abbruch (kein ungeprüftes Executable).

Grenzen: Der Verifier benutzt denselben Typvertrag wie der Parser und ist keine unabhängige Referenzimplementierung der Semantik. Er prüft nicht die tatsächlichen Produzenten jedes Stackwerts, keine gesamte Def-Use-Kette, Domination oder Kontrollflusskonsistenz, keine allgemeine Speicher-/Lifetime-Analyse der rohen Fragmente. Er schützt vor bestimmten internen Inkonsistenzen, ist kein Beweis der Compilerkorrektheit.

## Benutzung

Windows CMD:
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\typed-ir.bjs -o typed.exe
typed.exe
bin\bitjs.exe --emit-typed-ir examples\typed-ir.bjs -o typed.tir
type typed.tir
bin\bitjs.exe --emit-ir examples\typed-ir.bjs -o typed.ir
tests\smoke-native.cmd
```

Linux:
```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/typed-ir.bjs -o typed
./typed
./bin/bitjs --emit-typed-ir examples/typed-ir.bjs -o typed.tir
cat typed.tir
./bin/bitjs --emit-ir examples/typed-ir.bjs -o typed.ir
./tests/smoke-native.sh
```

Erwartete Programmausgabe: siehe `examples/EXPECTED-TYPED-IR.txt` (7, 12, 18446744073709551617, 1.250000, true, false). `--emit-typed-ir` ohne -o benutzt die Endung .tir. Die Ausgabe enthält sowohl typisierte Records als auch rohe ASM-Zeilen. Zum Beispiel (gekürzt, Quelloffsets beziehen sich auf das konkrete Beispiel):

```text
@0 const low=1 result=i32 bits=32 flags=8 src=177
@1 const low=2 result=i32 bits=32 flags=8 src=181
@2 const low=3 result=i32 bits=32 flags=8 src=185
@3 binary mul lhs=i32 rhs=i32 common=i32 lhs_words=1 result=i32 bits=32 flags=8 src=183
@4 binary add lhs=i32 rhs=i32 common=i32 lhs_words=1 result=i32 bits=32 flags=8 src=179
```

Der Offset ist relativ zur modul-/generic-abgesenkten Quelle, nicht zwangsläufig zur ursprünglichen Quelldatei. Diagnoseausgaben des Parsers bleiben wie bisher.

## Absicherung und nächster Schritt

`tests/test_typed_ir.py`: neun Tests, darunter 510 unabhängige deterministisch erzeugte Integer-Ausdrücke an beiden Optimierungsstufen, f32-Kontext, Effekte/COW, Diagnose/Output-Erhalt, native Verifier-Mutationen mit 15 defekten Record-/Ankerfällen. Windows-Host-Mock und Linux-/Windows-Smoke erweitert; echte 0.0.23-Windows-Ausführung steht aus. `benchmarks/compare_images.py` vergleicht komplette ELF-/PE-Dateien gegen 0.0.22. 132/132 identisch bei 33 Quellwurzeln, zwei Targets und zwei Optimierungsstufen.

0.0.24: konservatives Constant Folding in nachweislich zusammengehörenden typisierten Integer-Regionen, anschließend gezielte Propagation/DCE. Effekte, Laufzeit-Traps, Wrap, signedness und Auswertungsreihenfolge müssen erhalten bleiben. Noch keine allgemeine Registerallokation oder neue Optimierungsstufe in diesem Release.

## Erweiterungen in 0.0.24 / IR v2

Die v1-Felder und Anchorregeln bleiben bestehen; PUSH, UNARY und BRANCH sowie ein verifizierter, regionaler O1-Fold-Pass sind in CONSTANT-FOLDING.md vollständig spezifiziert. --emit-typed-ir zeigt v2 vor dem Fold-Pass. Der hier beschriebene v1-Stand bleibt historische Grundlage.

## 0.0.26: Hybrid-IR und Low-only

Die verifizierten typisierten Records sind weiterhin vor Folding/Lowering
sichtbar. Rohfragmente des O1-Dumps können sich nun auch unabhängig von
Array-Fastpaths durch Low-only lokale Loads/Stores und Argumentkopien von O0
unterscheiden. Der Integrationstest vergleicht daher die typisierten Records
exakt und prüft zusätzlich die beabsichtigte Änderung roher High-Lane-MOVs.
