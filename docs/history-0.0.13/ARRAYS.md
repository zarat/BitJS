# BitJS 0.0.9 – feste typisierte Arrays T[N]

Dynamische Arrays T[], push/pop und split sind seit 0.0.9 implementiert und in DYNAMIC-ARRAYS.md spezifiziert. Dieses Kapitel beschreibt die unveränderte feste Arraysemantik sowie die gemeinsame Runtime.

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

- **T[N]** ist ein eigenständiger statischer Werttyp. T darf jeder konkrete Werttyp außer void sein, einschließlich deklarierter Structs/Enums und verschachtelter Arrays (seit 0.0.11), seit 0.0.12 auch Klassenreferenzen. N ist ein unsuffigiertes positives Integerliteral (positive Länge innerhalb des darstellbaren Layoutbereichs). Typaliase gelten identisch. Feste T[N] sind nicht verlängerbar und nicht leer; dynamische T[] siehe DYNAMIC-ARRAYS.md. Mehrdimensionale Arrays siehe AGGREGATES.md bzw. Kapitel 19.
- **[e1, e2, ...]** ist ein nichtleeres Arrayliteral. Länge und Elementtyp werden inferiert; die Elemente müssen nach normaler Ausdruckstypisierung genau denselben konkreten Typ haben. Auswertung einmal von links nach rechts. Keine implizite elementweise Promotion oder kontextuelle Narrowing-Bindung des Literals. `let a:i64[2]=[1i64,2i64];` ist gültig; `let a:i64[2]=[1,2];` nicht.
- Zuweisung, Parameter, Rückgabe und bedingte Ausdrücke akzeptieren feste Arrays mit identischem Elementtyp und identischer Länge. Seit 0.0.9 ist T[N] → T[] zulässig, ab 0.0.11 rekursiv in jeder Dimension mit identischem Blatt-Typ. Kein implizites Retyping oder dynamisch → fest. Identitäts-Cast bleibt möglich.
- **a[i]** liefert den Elementtyp. Der Index muss verlustfrei nach i64 konvertierbar sein (normale Regeln). Nullbasiert; i < 0 oder i >= N: Runtime-Fehler Status 80. Auch temporäre Arraywerte und Funktionsresultate sind lesbar. Ein string-Element kann anschließend wie jeder andere String benutzt werden, etwa `names[0].length` oder `names[0][1]`.
- **a[i] = expr;** für benannte mutable Bindungen und ihre verschachtelten Array-/Structpfade, einschließlich Funktionsparameter. Index wird einmal, danach RHS einmal ausgewertet; Bounds-Check vor dem Schreiben, nach RHS-Auswertung. RHS muss zum Elementtyp kompatibel sein (einschließlich normaler erlaubter Literal-Konvertierung). Zulässig auch als for-Update. `const` blockiert Element- wie Ganzarrayzuweisung. Seit 0.0.12 auch Index-Compound und Postfix-Update als Anweisung/for-Update (siehe CLASSES.md).
- **a.length** liefert i64. Kein .byteLength, Array-toString, direkte Ausgabe, Arraygleichheit, Array-Arithmetik, push/pop auf festen Arrays, sort, Slices oder Iteratoren; Elemente lassen sich einzeln ausgeben und vergleichen.
- **sizeof(T[N])** = N * sizeof(T); **alignof(T[N])** = alignof(T). Das ist die logische Größe des Elementbereichs ohne privaten Header, nicht die tatsächliche Größe der lokalen Handle-Bindung. Noch kein öffentlicher Pointer-/FFI-Layoutvertrag.
- Wertsemantik: `let b=a; b[0]=...` verändert a nicht. Parameter werden nach Wert übergeben und können unabhängig verändert werden. Ein zurückgegebenes Array überträgt seinen Wert; wenn Originale noch leben, werden die Daten beim Schreiben getrennt.

## Implementierung

Der Typcode im Frontend ist seit 0.0.11 TARRAY (0x40000000) + Index eines internierten Arraytyps (Element-ID, Länge, logische Größe/Ausrichtung, Tiefe). Elementbreite und Länge werden statisch geprüft. Lokal-/Parameter-Slots bleiben 16 Byte; Arraywerte benutzen den niedrigen 64-Bit-Handle. Neue Parserlogik in src/arrays.s, Integration in symbols.s, expressions.s, statements.s. Die primitive Typ-Promotion bleibt unverändert. Kein AST-Umbau in diesem Release.

Private Runtime-Daten (runtime/array.s), single threaded:

| Offset | Feld |
|---:|---|
| 0 | i64 Referenzzähler (>0) |
| 8 | u64 Länge |
| 16 | u64 kanonischer Storage-Tag |
| 24 | u64 Elementbreite |
| 32 | u64 Kapazität |
| 40 | reserviert |
| 48 | N zusammenhängende aktive Elemente mit natürlicher Elementbreite/Ausrichtung (1/2/4/8/16) |

Die Runtime allocatiert über existierende mmap/munmap (Linux) bzw. VirtualAlloc/VirtualFree (Windows), ausschließlich RW. Beim Auslesen schmaler signed Elemente wird vorzeichenerweitert. i128/u128 werden aus beiden 64-Bit-Worten gelesen bzw. geschrieben. Strings, Structs und Arrays belegen intern einen 64-Bit-Handle pro Zelle. Jede solche Zelle besitzt genau eine Referenz; beim Lesen wird der Wert retained, bevor die temporäre Arrayreferenz released wird. Kein Arrayelement ist uninitialisiert von sicherem BitJS aus zugänglich.

Ein Literal erzeugt alle Werte auf dem Ausdrucksstack, dann eine vollständig initialisierte Arrayallokation; Ownership der Stackwerte wird in die Elemente übertragen. Variable Lesen retained das Array, lokale Initialisierung/Parameter/Rückgabe übernehmen den neuen owned Handle. Scope-Drops, Zuweisung, break/continue/return und verworfene Funktionsresultate releasen Arrays. Bei rc=1 schreibt die Runtime direkt, bei rc>1 erzeugt sie eine unabhängige Kopie (COW), retained dabei verwaltete Zellen und ersetzt nur die Referenz des zugewiesenen Slots. Managed-Elementzuweisung gibt zuerst die alte Zellreferenz frei und übernimmt den bereits ausgewerteten RHS-Handle. Normaler Programmabschluss prüft live_arrays, live_records sowie live_strings; Status 71 bei Verletzung. Kein Exception-Unwinding bei Traps, keine atomaren Referenzen.

Sechs native Array-Runtime-Exporte seit 0.0.8; vier zusätzliche seit 0.0.9 für dynamische Arrays und Split, eingebettete Templates neu erzeugt. Die normale Kompilation startet weiterhin keine externen Buildwerkzeuge oder Interpreter. Der GNU-Legacy-Pfad unterstützt dieselbe Sprachsemantik (Version 0.0.13-dynamic-architecture-legacy).

## Grenzen und Fehler

- Keine feste Elementzahl oder Payload-Kapazität; Adressraum, Elementbreite und Stack für Literale begrenzen die Größe, ohne private Header/OS-Seitenrundung. Stringinhalte sind separat allokiert (weiterhin bis 64 MiB je String).
- Referenzzählung und COW sind private Implementierungsdetails. Kein allgemeiner Heap-Allocator, Pointer, ABI, Slices, Resize fester Arrays, statische globale Arrays. `split()` und dynamisches Resize siehe DYNAMIC-ARRAYS.md.
- Bounds- oder Arrayallokationsfehler: Exitcode 80 und stderr; Array-Ownership-Fehler: 71. Quelltyp-/Längenfehler: Compile-Diagnose. COW kann zusätzliche Speicherallokation benötigen.
- Literal benötigt temporär 16 Byte pro Element auf dem Stack. Maximale Rekursion und kombinierte temporäre Werte bleiben OS-Stack-limitiert; kein Stackoverflow-Recovery.
- Keine Sicherheitszertifizierung. 0.0.7 Linux/Windows und 0.0.8-Funktion vom Anwender bestätigt. Die 0.0.9-Runtime wurde auf Linux, als PE32+-Cross-Build und Win64-Heap-API-Mock geprüft; echte Windows-Ausführung dieser Version offen.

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

Erwartete bytegenaue Ausgabe: examples/EXPECTED-ARRAYS.txt. Weitere Tests: sämtliche 15 Elementtypen mit Mutationen und sizeof/alignof, 6000 Elemente, COW und Selbstzuweisung, String-Ownership, Parameter/rekursive Rückgaben/Discard, Schleifen-Scope-Stress unter 64 MiB RLIMIT_AS (Linux), Input-Auswertungsreihenfolge, negative/große Indizes und Compilefehler. Win64-Heap-Mock prüft ABI/Flags, tatsächliche Allokationsfreigaben und bytegenaue Testausgabe, jedoch nicht den echten Windows-Loader oder echte WinAPI-Semantik.
