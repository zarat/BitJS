# BitJS 0.0.8-arrays – typisierte Arrays

## Sprachvertrag

```typescript
function change(a: i32[3]): i32[3] {
    a[0] = 99;
    return a;
}
function main(): i32 {
    let a: i32[3] = [10, 20, 30];
    let b = change(a);
    print(a[0]); // 10
    print(b[0]); // 99
    print(a.length); // 3
    return 0;
}
```

- **T[N]** ist ein eigenständiger statischer Werttyp. T darf jeder bisherige primitive Werttyp außer void sein (inkl. bool, char, string, f32/f64, i128/u128). N ist ein unsuffigiertes positives Integerliteral (1..4096). Typaliase gelten identisch. Mehrdimensionale, leere und dynamisch verlängerbare Arrays folgen später.
- **[e1, e2, ...]** ist ein nichtleeres Arrayliteral. Länge und Elementtyp werden inferiert; die Elemente müssen nach normaler Ausdruckstypisierung genau denselben primitiven Typ haben. Auswertung einmal von links nach rechts. Keine implizite elementweise Promotion oder kontextuelle Narrowing-Bindung des Literals. `let a:i64[2]=[1i64,2i64];` ist gültig; `let a:i64[2]=[1,2];` nicht.
- Zuweisung, Parameter, Rückgabe und bedingte Ausdrücke akzeptieren Arrays mit identischem Elementtyp und identischer Länge. Kein implizites Retyping, Resizing oder Deep-Cast. Identitäts-Cast bleibt möglich.
- **a[i]** liefert den Elementtyp. Der Index muss verlustfrei nach i64 konvertierbar sein (normale Regeln). Nullbasiert; i < 0 oder i >= N: Runtime-Fehler Status 80. Auch temporäre Arraywerte und Funktionsresultate sind lesbar. Ein string-Element kann anschließend wie jeder andere String benutzt werden, etwa `names[0].length` oder `names[0][1]`.
- **a[i] = expr;** nur für benannte mutable Arraybindungen, einschließlich Funktionsparameter. Index wird einmal, danach RHS einmal ausgewertet; Bounds-Check vor dem Schreiben, nach RHS-Auswertung. RHS muss zum Elementtyp kompatibel sein (einschließlich normaler erlaubter Literal-Konvertierung). Zulässig auch als for-Update. `const` blockiert Element- wie Ganzarrayzuweisung. Index-Compound-Zuweisung und Index-++/-- sind noch nicht implementiert.
- **a.length** liefert i64. Kein .byteLength, Array-toString, direkte Ausgabe, Arraygleichheit, Array-Arithmetik, push/pop, split, sort, Slices oder Iteratoren; Elemente lassen sich einzeln ausgeben und vergleichen.
- **sizeof(T[N])** = N * sizeof(T); **alignof(T[N])** = alignof(T). Das ist die logische Größe des zusammenhängenden Elementbereichs ohne privaten Header, nicht die tatsächliche Größe der lokalen Handle-Bindung. Noch kein öffentlicher Pointer-/FFI-Layoutvertrag.
- Wertsemantik: `let b=a; b[0]=...` verändert a nicht. Parameter werden nach Wert übergeben und können unabhängig verändert werden. Ein zurückgegebenes Array überträgt seinen Wert; wenn Originale noch leben, werden die Daten beim Schreiben getrennt.

## Implementierung

Der Typcode in Frontend/Symboltabelle kodiert TARRAY (0x40000000), N << 8 und skalaren Typcode. Elementbreite und Länge werden statisch geprüft. Lokal-/Parameter-Slots bleiben 16 Byte; Arraywerte benutzen den niedrigen 64-Bit-Handle. Neue Parserlogik in src/arrays.s, Integration in symbols.s, expressions.s, statements.s. Die primitive Typ-Promotion bleibt unverändert. Kein AST-Umbau in diesem Release.

Private Runtime-Daten (runtime/array.s), single threaded:

| Offset | Feld |
|---:|---|
| 0 | i64 Referenzzähler (>0) |
| 8 | u64 Länge |
| 16 | u64 primitiver Typcode |
| 24 | u64 Elementbreite |
| 32 | N zusammenhängende Elemente mit natürlicher Elementbreite/Ausrichtung (1/2/4/8/16) |

Die Runtime allocatiert über existierende mmap/munmap (Linux) bzw. VirtualAlloc/VirtualFree (Windows), ausschließlich RW. Beim Auslesen schmaler signed Elemente wird vorzeichenerweitert. i128/u128 werden aus beiden 64-Bit-Worten gelesen bzw. geschrieben. Strings belegen einen 64-Bit-Handle pro Zelle. Jede Stringzelle besitzt genau eine Referenz; beim Lesen wird der String retained, bevor die temporäre Arrayreferenz released wird. Kein Arrayelement ist uninitialisiert von sicherem BitJS aus zugänglich.

Ein Literal erzeugt alle Werte auf dem Ausdrucksstack, dann eine vollständig initialisierte Arrayallokation; Ownership der Stackwerte wird in die Elemente übertragen. Variable Lesen retained das Array, lokale Initialisierung/Parameter/Rückgabe übernehmen den neuen owned Handle. Scope-Drops, Zuweisung, break/continue/return und verworfene Funktionsresultate releasen Arrays. Bei rc=1 schreibt die Runtime direkt, bei rc>1 erzeugt sie eine unabhängige Kopie (COW), retained dabei Stringzellen und ersetzt nur die Referenz des zugewiesenen Slots. Stringelementzuweisung gibt zuerst die alte Zellreferenz frei und übernimmt den bereits ausgewerteten RHS-Handle. Normaler Programmabschluss prüft live_arrays sowie live_strings; Status 71 bei Verletzung. Kein Exception-Unwinding bei Traps, keine atomaren Referenzen.

Sechs native Runtime-Exporte und zwei zusätzliche feste x86-64-Encodings, eingebettete Templates neu erzeugt. Die normale Kompilation startet weiterhin keine externen Buildwerkzeuge oder Interpreter. Der GNU-Legacy-Pfad unterstützt dieselbe Sprachsemantik (Version 0.0.8-arrays-legacy).

## Grenzen und Fehler

- Max. 4096 Elemente und 65536 Byte elementarer Payload (bei i128/u128), ohne private Header/OS-Seitenrundung. Stringinhalte sind separat allokiert (weiterhin bis 64 MiB je String).
- Referenzzählung und COW sind private Implementierungsdetails. Kein allgemeiner Heap-Allocator, Pointer, ABI, Slices, Resize, Arrays als verschachtelte Elemente oder statische globale Arrays. `split()` benötigt dynamisch lange Arrays und bleibt offen.
- Bounds- oder Arrayallokationsfehler: Exitcode 80 und stderr; Array-Ownership-Fehler: 71. Quelltyp-/Längenfehler: Compile-Diagnose. COW kann zusätzliche Speicherallokation benötigen.
- Literal benötigt temporär 16 Byte pro Element auf dem Stack. Maximale Rekursion und kombinierte temporäre Werte bleiben OS-Stack-limitiert; kein Stackoverflow-Recovery.
- Keine Sicherheitszertifizierung. Die 0.0.7-Grundfunktion wurde vom Anwender für Linux und Windows bestätigt. Die neue Array-Runtime wurde hier nativ auf Linux, als PE32+-Cross-Build und in einem Win64-Heap-API-Mock auf Linux geprüft; 0.0.8 muss auf echtem Windows erneut ausgeführt werden.

## Test

Linux aus vollständigem Source-Archiv:
```sh
./tools/build-native.sh
./bin/bitjs examples/arrays.bjs -o arrays
./arrays
./tests/smoke-native.sh
```

Windows CMD:
```cmd
tools\build-native.cmd
bin\bitjs.exe examples\arrays.bjs -o arrays.exe
arrays.exe
tests\smoke-native.cmd
```

Erwartete bytegenaue Ausgabe: examples/EXPECTED-ARRAYS.txt. Weitere Tests: sämtliche 15 Elementtypen mit Mutationen und sizeof/alignof, 4096 Elemente, COW und Selbstzuweisung, String-Ownership, Parameter/rekursive Rückgaben/Discard, Schleifen-Scope-Stress unter 64 MiB RLIMIT_AS (Linux), Input-Auswertungsreihenfolge, negative/große Indizes und Compilefehler. Win64-Heap-Mock prüft ABI/Flags, tatsächliche Allokationsfreigaben und bytegenaue Testausgabe, jedoch nicht den echten Windows-Loader oder echte WinAPI-Semantik.
