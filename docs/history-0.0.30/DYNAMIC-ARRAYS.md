# BitJS 0.0.9-dynamic-arrays – dynamische Arrays und String-Split

## Sprachvertrag

```typescript
function main(): i32 {
    let a: i32[] = [];
    print(a.length);   // 0
    print(a.push(10)); // 1 (neue Länge)
    a.push(20);
    let b = a;
    print(b.pop());   // 20 (entferntes Element)
    print(a.length);  // 2
    print(b.length);  // 1
    return 0;
}
```

- **T[]** ist ein dynamisch langer Werttyp. T ist ein konkreter Werttyp außer void, einschließlich Structs, Enums und Arrays (seit 0.0.11), seit 0.0.12 auch Klassenreferenzen. Länge ab 0, begrenzt durch Speicher und darstellbare Allokationsgröße. Feste **T[N]** (positive Länge innerhalb des darstellbaren Layoutbereichs) behalten alle Regeln der Version 0.0.8.
- Ein nichtleerer Literalwert [e1,...,eN] hat einen festen Typ T[N], mit erwartetem Elementtyp seit 0.0.20 oder sonst inferiert. Implizite Konvertierung T[N] → T[] ist verlustfrei und erlaubt, ab 0.0.11 rekursiv bei exakt gleichem Blatt-Typ. Umgekehrte Konvertierung oder Promotion bereits bestehender Arrays ist nicht erlaubt. `let a:i64[]=[1,2];` ist dank Literal-Kontext gültig.
- **[]** ist ein untypisiertes leeres Literal, das erst in einem erwarteten T[]-Kontext typisiert und allokiert wird: Initialisierung, Ganzarray-Zuweisung, Parameter, Rückgabe oder expliziter Cast. `let a:i32[]=[];` sowie `let a=cast<i32[]>([]);` funktionieren. `let a=[];`, `let a:i32[1]=[];`, direkte Ausgabe/Indexierung von [] bleiben Fehler. Beide ternären Zweige müssen weiterhin denselben statischen Typ haben; deshalb bei gemischten festen/dynamischen Zweigen ggf. cast<T[]> nutzen. Ein ternärer Ausdruck mit zweimal [] kann im T[]-Kontext typisiert werden.
- **cast<T[]>(fixed)** ist zusätzlich möglich (gleicher Elementtyp). cast<T[]>([]) konstruiert ein leeres dynamisches Array. Typgleichheit von T[N] und T[] bleibt falsch; kein Cast von dynamisch nach fest.
- **a.length** liefert i64, aktuelle Länge. Indexlesen, einfache Indexzuweisung, Parameter, Rückgabe, Ganzarrayzuweisung und automatische Speicherverwaltung verhalten sich wie bei festen Arrays. Index erwartet i64 oder einen nach den normalen Regeln verlustfrei konvertierbaren Integer, gültiger Bereich 0 bis length-1.
- **a.push(expr)** erwartet genau ein kompatibles Element, hängt es hinten an und liefert die neue Länge (i64).
- **a.pop()** erwartet null Argumente, entfernt das letzte Element und liefert dessen Wert (T). Bei leerem Array: Laufzeitfehler 80, kein untypisiertes undefined/null.
- push/pop sind Ausdrücke oder eigenständige Aufrufanweisungen (auch als for-Update). Mutation benötigt eine benannte mutable Wurzelbindung (Variable oder Parameter) mit dynamischem Array am Ende des Pfads; const, feste T[N], temporäre Werte und Rückgabewerte als mutierende Receiver werden abgelehnt. Beispielsweise `let b=a; b.push(1);` ändert a nicht. Bei `a.push(expr)` wird expr einmal ausgewertet, dann der aktuelle Wert der benannten Bindung geladen und verändert; `a.push(a.pop())` ist damit definiert.
- **sizeof(T[]) == 8**, **alignof(T[]) == 8** (logische Handle-Größe/Ausrichtung auf x86-64, keine dynamische Speichergrößenabfrage). Feste T[N] behalten sizeof=N*sizeof(T), alignof=alignof(T). Kein öffentlicher Pointer-/FFI-Layoutvertrag.
- Keine direkte Ausgabe, Arraygleichheit/Arithmetik, toString, insert/remove/clear/find/map/filter/reduce/sort/join, reserve/capacity-API, automatische Schrumpfung oder Slices in dieser Version.

## String-Split

```typescript
function main(): i32 {
    let fields = "Anna;Béla;🌍;;".split(";");
    print(fields.length); // 5
    for (let i = 0; i < fields.length; i++) {
        print(`[${fields[i]}]`);
    }
    let scalars = "a🌍ä".split("");
    print(scalars.length); // 3
    print(scalars[1]); // 🌍
    return 0;
}
```

**s.split(separator: string): string[]**: genau ein Argument. Nichtleerer Separator wird bytegenau, nicht überlappend von links nach rechts an Unicode-Skalargrenzen gesucht. Alle Felder bleiben erhalten, auch leere Felder am Anfang/Ende oder zwischen benachbarten Separatoren. `"".split(",")` enthält genau einen leeren String. Leerer Separator teilt in Unicode-Skalare (nicht UTF-16-Codeunits, nicht Grapheme); `"".split("")` liefert ein leeres dynamisches Array. Eingebettete NUL-Bytes sind gewöhnliche Zeichen. Kein Regex, kein optionaler limit-Parameter, keine automatische Unicode-Normalisierung.

Alle Resultate sind eigene verwaltete Strings in einem dynamischen Array. `split(...)[i]` und `split(...).length` dürfen direkt gelesen werden; zum push/pop zunächst in einer mutable Bindung speichern. Keine feste Feld-/Skalarzahl; bei Allokations- oder Größenfehler Status 80. Literale Suche ist naiv und kann O(n*m) benötigen. Kein allgemeines Laufzeit-/DoS-Versprechen.

## Private Implementierung

- Frontend: internierte TARRAY+Index-Typen; Länge 0 dynamisch, sonst fest (seit 0.0.11). Pseudotyp TEMPTYARRAY für [] ist kein speicherbarer Werttyp; kompatible T[]-Konvertierung emittiert Allokation. Nichtleere Literale bleiben statisch typisiert. Die Benutzersicht ist Wertsemantik, die private Darstellung ist ein Handle.
- Der gemeinsame Arrayheader wächst von 32 B (0.0.8) auf 48 B. Offsets: rc=0, len=8, elementType=16, elementWidth=24, cap=32, reserved=40, Payload=48. Alle Felder sind qwords. Payload enthält natürlich ausgerichtete kompakte Elemente. Speicher für cap*elementWidth+48 über OS. len<=cap; cap*elementWidth+48 muss als positive signed-64-Bit-Größe darstellbar sein. 0<=len für dynamische bzw. len=N für feste Werte. Nur aktive Zellen [0,len) besitzen Werte, nicht reservierte Kapazität.
- Feste Literale beginnen mit Kapazität N; [] mit 0. Wachstum bei voller Kapazität: max(4,2*cap), mit Überlaufprüfung und exakter Mindestkapazität nahe der Adressgrenze. Einzige Referenz und freie Kapazität: push schreibt in vorhandenen Speicher. Bei Bedarf wird ein neuer Bereich angelegt; bei geteiltem Array werden aktive Zellen unabhängig kopiert, verwaltete Kindreferenzen retained. Pop verringert Länge und überträgt Ownership des entfernten Elements an den Aufrufer; keine Schrumpfung, keine doppelte Freigabe. Alte inaktive Zellen werden nicht gelesen oder gedroppt. Bei einem geteilten Array trennt Pop die Werte zunächst per COW. Array-Freigabe verwendet Kapazitätsgröße, droppt aber nur aktive Zellen.
- Compiler lädt die benannte Slot-Referenz erst nach Push-Argumentauswertung; der Slot überträgt Ownership an Runtime und nimmt anschließend den aktualisierten Handle auf. Push-Rückgabewert i64 und Pop-Rückgabewert T werden getrennt vom Handle übertragen. Verworfenes verwaltetes Pop wird freigegeben. Normales Programmende prüft weiterhin live_arrays/live_records/live_strings.
- Split baut ein Array mit demselben geometrischen Wachstum auf, kopiert Felder über vorhandenen UTF-8-Span-Helfer, transferiert String-Ownership in jede Zelle und gibt Quelle/Separator frei. Kein libc, kein Interpreter, keine zusätzlichen OS-Imports.
- Native Exporte: bjs_array_empty, bjs_array_push, bjs_array_pop, bjs_string_split. Private Instruktionstabelle und Runtime-Templates aktualisiert. Der Standalone-Compiler bleibt eine einzelne native Datei, ohne Python oder externe Buildwerkzeuge im normalen Betrieb.

## Fehler und Grenzen

| Fall | Diagnose |
|---|---|
| Leeres Array ohne Typkontext | Compilefehler |
| Falscher Elementtyp, dynamisch → fest, const-Resize, feste Resize-Operation | Compilefehler |
| Index außerhalb [0,len) | Runtime 80 |
| Pop auf leerem Array | Runtime 80 |
| Push/Split: Allokations- oder darstellbarer Größenfehler | Runtime 80 |
| Arrayallokation fehlgeschlagen | Runtime 80 |
| Ownership-/Free-Invariante verletzt | Runtime 71 |

Dynamischer Elementbereich nach Speicherverfügbarkeit und geprüfter Größenarithmetik, Stringinhalte separat bis 64 MiB pro String. Push geometrisch amortisiert bei einzigartiger Ownership, bei COW ggf. O(n) Kopie. Kapazität bleibt nach Pop erhalten. Kein Threading, keine atomaren Referenzen, kein Exception-Unwinding, kein Stackoverflow-Recovery. Keine Produktions-/AV-Freigabe.

## Plattform- und Teststatus

Der Anwender hat am 20.12.2026 nach Auslieferung von 0.0.8 gemeldet, dass die Version funktioniert. Umfang des konkreten Tests nicht angegeben; dies ergänzt die Linux-/Windows-Bestätigung von 0.0.7. 0.0.9 wurde nativ unter Linux, per PE-Cross-Build und Windows-Host-/Runtime-Mocks unter Linux geprüft; erneute reale Windows-Ausführung der neuen Version noch offen.

Beispiel: examples/dynamic-arrays.bjs; bytegenaue Ausgabe examples/EXPECTED-DYNAMIC-ARRAYS.txt. Linux: ./tools/build-native.sh, ./tests/smoke-native.sh. Windows CMD: tools\build-native.cmd, tests\smoke-native.cmd. Details: TESTREPORT.md.
