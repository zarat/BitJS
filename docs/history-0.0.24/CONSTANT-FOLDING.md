# BitJS 0.0.24 – Constant Folding und lokale DCE

**Stand 22. Dezember 2026.**

## Ziel und Abgrenzung

Die neue native Standardoptimierungsstufe -O1 verwendet die typisierte Hybrid-IR für echte, semantisch sichere konstante Auswertungen. -O0 bleibt der Referenzpfad ohne diese neuen Optimierungen. GNU-Legacy bleibt unoptimiert. Keine Änderung der Sprache, des Runtime-Vertrags, der Programmausgabe oder der normalen Tool-Abhängigkeiten. Der Compiler und der Optimierer sind x86-64 Assembly. Die vom Anwender am 22.12.2026 bestätigte Windows-Smoke-Abnahme von 0.0.23-typed-ir-hotfix1 ist die Basis; alle Publish- und CMD-Korrekturen bleiben enthalten.

Das Release ist bewusst **keine allgemeine SSA-Optimierung**. Es propagiert konstante Zwischenergebnisse innerhalb zusammenhängender typisierter Ausdrucksregionen. Variablen-/Funktionsübergreifende Konstantenpropagation, ein CFG, globales DCE, Registerallokation und Stack-Slot-Wiederverwendung sind weitere Aufgaben.

## Beispiel und Befehle

```typescript
function main(): void {
    print(1 + 2 * 3);
}
```

O0 (gekürzt):

```asm
    movabs rax,1
    push rax
    movabs rax,2
    push rax
    movabs rax,3
    mov rcx,rax
    pop rax
    imul rax,rcx
    movsxd rax,eax
    mov rcx,rax
    pop rax
    add rax,rcx
    movsxd rax,eax
    call bjs_print_int
```

O1 (tatsächliche abgesenkte und peephole-optimierte Ausgabe):

```asm
    mov eax,7
    call bjs_print_int
```

Runtime, Prolog/Epilog und Stackprobe bleiben wie zuvor; der Review-Ausdruck schrumpft von dreizehn Arithmetik-/Operandinstruktionen auf einen Load, der Print-Aufruf bleibt bestehen.

Windows CMD (Quellarchiv):
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\constant-folding.bjs -O0 -o fold-O0.exe
bin\bitjs.exe examples\constant-folding.bjs -O1 -o fold-O1.exe
fold-O0.exe
fold-O1.exe
bin\bitjs.exe examples\constant-folding.bjs -O0 --emit-ir -o fold-O0.ir
bin\bitjs.exe examples\constant-folding.bjs -O1 --emit-ir -o fold-O1.ir
bin\bitjs.exe examples\constant-folding.bjs --emit-typed-ir -o fold.tir
type fold-O1.ir
tests\smoke-native.cmd
```

Linux:
```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/constant-folding.bjs -O0 -o fold-O0
./bin/bitjs examples/constant-folding.bjs -O1 -o fold-O1
./fold-O0
./fold-O1
./bin/bitjs examples/constant-folding.bjs -O0 --emit-ir -o fold-O0.ir
./bin/bitjs examples/constant-folding.bjs -O1 --emit-ir -o fold-O1.ir
./bin/bitjs examples/constant-folding.bjs --emit-typed-ir -o fold.tir
diff -u fold-O0.ir fold-O1.ir
./tests/smoke-native.sh
```

Beide Programme liefern: 7, −128, −15, 1267650600228229401496703205379, 1024, true, 42 (jeweils eigene Zeile). Originale exakte Ausgabedatei: examples/EXPECTED-CONSTANT-FOLDING.txt. `--emit-typed-ir` ist weiterhin der verifizierte **Vor-Optimierungs-Dump**, jetzt Version 2. `--emit-ir -O1` zeigt den optimierten Maschinen-ASM-Body.

## Implementierte Folds

| Opcode-/Typgruppe | Umfang |
|---|---|
| Integer 8/16/32/64, signed/unsigned | +, -, *, &, \|, ^, <<, >>, >>>, Vergleiche, unary -/~; /, %, ** wenn nachweislich trapfrei |
| Integer 128, signed/unsigned | +, -, *, &, \|, ^, <<, >>, >>>, Vergleiche, unary -/~ |
| Bool | !, ==, !=; statement-Bedingung |
| Char | alle bisher zulässigen Vergleiche |
| f32/f64 | keine neue Float-Faltung; unveränderte exakte Literal-Bitkodierung/Runtimearithmetik |
| i128/u128 /, %, ** | unverändert zur Laufzeit, inklusive aller Traps |
| Managed-/nominale Operationen, Casts, Loads/Stores, Calls, sizeof/alignof | nicht migriert bzw. nicht gefaltet |

Ergebnistyp und Operandpromotion stammen aus dem schon verifizierten ursprünglichen Record. Es gelten weiterhin Wrap in der exakten Zielbreite, Vorzeichenerweiterung, signed/unsigned-Vergleich (bei 128 Bit high signed/unsigned, low unsigned), modulo Bitbreite maskierte Shiftcounts und Trunkierung der Division gegen null. Logischer Right Shift nullerweitert zuerst auf die gemeinsame Breite. Die direkte Division wird niemals bei Null oder signed MIN/-1 ausgeführt (auch bei narrow i8/i16/i32, auch für Modulo). Ein negativer signed Exponent bleibt Runtime-Trap. Sogar negative Exponenten im abgekürzten Zweig dürfen erst dann ausgewertet werden, wenn der Zweig erreicht wird. 64-Bit-Potenzierung nutzt höchstens 64 Quadrierungsschritte; keinen Quell-Ausdruck als Compiler-Code ausführen.

## Hybrid-IR v2, zusätzliche Recordarten

Das 64-Byte-Layout, Anchor-Format und die Felder aus TYPED-IR.md bleiben erhalten. Für die neu migrierten Instruktionen sind zusätzliche Verträge definiert:

- IR_PUSH = 3: typisierter Save des linken skalaren Ausdrucksoperanden. OP=0, LHS/RHS=0, COMMON/RESULT sind der gespeicherte skalare Typ, BITS/FLAGS gemäß ir_const_type; LWORDS=1 oder 2, LOW/HIGH=0. Lowering erzeugt wie bisher push rax bzw. push rdx; push rax. Nichtskalare Saves bleiben raw.
- IR_UNARY = 4: OP=45 (neg), 126 (~), 33 (!); LHS/RHS=0, COMMON/RESULT=Typ, BITS/FLAGS wie CONST, LWORDS=0, Payload null. Typprüfung: neg/~ nur Integer; ! nur bool. Float-Plus/Minus und andere Altpfade bleiben raw.
- IR_BRANCH = 5: Statement-Condition aus if/while/for/do-while. COMMON/RESULT=bool, BITS=1, FLAGS=IRF_BOOL, LHS/RHS/LWORDS/HIGH=0, LOW=Blocklabel-ID im gültigen Bereich. OP=0 jz, 1 jnz, 2 erwiesen genommen, 3 erwiesen Fallthrough; Parser erzeugt nur 0/1, der Optimierer nur nach Prüfung 2/3. Der Bool-Wert ist für diese Statement-Kanten nicht live. Short-circuit und ternärer Ausdruck sind nicht solche Branch-Records; ihre bestehenden Wert-/Kontrollflussverträge bleiben unberührt.

src/typed_ir.s prüft alle Recordarten und senkt sie ab. Dump zeigt push, unary und branch mit lesbaren Feldern. Quelle und Record-IDs werden nicht als öffentliche Importformate spezifiziert.

## Passreihenfolge und Sicherheitsgrenzen

1. Parsing, Typprüfung, Ownership- und Array-Fastpath-Entscheidungen für **alle** Quellblöcke, auch tote. Ursprüngliche Records/Anker werden vollständig erzeugt.
2. Native O1 und nicht --emit-typed-ir: ir_fold_regions (src/ir_optimizer.s) prüft jeden Originalanker und -record vor dem Verschieben. In-place Kompaktierung der ursprünglichen Hybridbytes sowie des vorhandenen Recordvektors: read index monoton, write index nie größer als read, keine neue Vektorallokation. Raw-Spans unterbrechen die Region, nie Analyse über ASM-Barrieren. IDs werden dicht neu geschrieben.
3. Nur folgende unmittelbar benachbarte, validierte Sequenzen werden ersetzt:
   - CONST, UNARY → CONST
   - CONST, PUSH, CONST, BINARY → CONST (linker/rechter Typ und Anzahl der PUSH-Wörter müssen mit dem BINARY-Record übereinstimmen)
   - CONST(bool), BRANCH → BRANCH (JMP oder leerer Fallthrough)
   Durch die Kompaktierung können innere gefaltete Werte sofort als Operanden des äußeren Ausdrucks dienen. Kein Konstante-Folding über Stores, Loads, calls oder rohe Fragmente hinweg. Syntheserecord erhält die Quellposition des Operators, wird direkt verifiziert.
4. Normales ir_finish prüft erneut die kompaktierte Ankerfolge und alle verbliebenen Records, dann Lowering. O0 und typisierter Dump überspringen den Fold-Pass, nicht den Verifier.
5. Native O1 Peephole (src/optimizer.s): nach einem exakt erkannten unbedingten direkten `jmp .LB<Ziffern>` werden ausschließlich folgende eingerückte Instruktionszeilen ohne Label (Doppelpunkt) bis zu einer möglichen Einsprungmarke, Direktive oder unbekanntem Layout entfernt. Kein Entfernen von Labels oder Daten, kein CFG-weites Entfernen von Blöcken oder Branches, keine Analyse dynamischer Sprungziele. Der gewöhnliche DCE-Fall ist der geradeaus laufende, nie betretbare then-/while-Präfix einer als falsch erwiesenen Bedingung. Ein verschachteltes totes Teilstück mit eigenem Label kann weiterhin in der Datei vorhanden sein. Dynamische Branches und Short-Circuit-Bedingungen bleiben korrekt.

Alle Laufzeit-Nebenwirkungen, Trap-Pfade, ABI-Werte in ihrem definierten Live-Bereich, Bounds und COW bleiben erhalten. Optimierungen dürfen nur bereits unbedenklich ausgewertete skalare Produzenten entfernen bzw. erwiesen unerreichbare Instruktionen verwerfen. Der Parser prüft auch unerreichbaren Code semantisch; Optimierung kann keine Typfehler verstecken.

## Verifikation und Grenzen

- 510 unabhängige Integer-Ausdrucksorakel aus der vorherigen IR-Suite, 640 verschachtelte Zufallsbäume und zusätzliche Mixed-Width-/Division-/Power-Fälle in beiden Stufen.
- Trap-Differentialsuite für Null, MIN/-1 und negative Potenzen; unveränderte Float- und 128-Bit-Divisions-/Potenz-Runtime; bool-/char-Vergleiche, Seiteneffekte, COW und DCE-Sentinels. Größe und ASM-Form des Review-Ausdrucks werden ausdrücklich getestet.
- Verifier-Mutationen der zusätzlichen Recordarten Push/Unary/Branch mit sechs neuen Negativfällen.
- Alte große Encoder-Stresstests wurden von konstant falschen Bedingungen und Konstantendivisionen auf dynamisch geladene lokale Werte umgestellt, damit sie weiterhin unverändert die ursprünglich geforderten Imagegrößen und Labeltabellen prüfen. Die Größenassertion blieb unverändert.
- Beide Smoke-Varianten verwenden getrennte Ausgabedateien, der Windows-Publish-Hotfix ist erhalten. Die echte Windows-Ausführung dieser neuen Version ist noch offen.

Siehe TESTREPORT.md und BENCHMARKS.md. Keine Behauptung, dass alle Programme schneller werden; durch die zusätzliche strukturierte Migration kann insbesondere die Compilezeit bzw. temporärer Speicher wachsen. Keine Registerallokation, keine globale Def-Use-Analyse, kein allgemeines CSE, keine interprozeduralen Optimierungen.
