# BitJS 0.0.16 – Globale Variablen und Standardwerte

Normativer Sprachvertrag für 0.0.16-global-bindings. Ergänzt die Variablen-, Array-, Struct- und Klassenregeln früherer Releases. Bei widersprüchlichen historischen Aussagen zu Initialisierung gilt dieses Kapitel.

## 1. Deklarationen

`let name: Typ;` ist nun zulässig – lokal oder auf Dateiebene. Die Variable besitzt **sofort einen gültigen Initialwert**; es gibt keinen Zugriff auf uninitialisierten Speicher.
`let name: Typ = Ausdruck;` und `let name = Ausdruck;` bleiben möglich. Ohne Initialisiererausdruck ist eine explizite Typangabe Pflicht.

`const name: Typ = Ausdruck;` oder `const name = Ausdruck;` deklariert eine unveränderliche Bindung, lokal oder global. Ein freies oder lokales const benötigt absichtlich weiterhin einen Initialisierer. Const-Klassenreferenzen erlauben Objektmutation, aber keine Neubindung; const-Structs und Arrays bleiben unveränderliche benannte Wertwurzeln wie bisher. Die vorhandenen readonly-Regeln für Klassenfelder bleiben erhalten.

## 2. Standardwerte

| Typ ohne expliziten Initialisierer | Wert |
|---|---|
| i8/i16/i32/i64/i128, u8/u16/u32/u64/u128 | 0 |
| f32/float, f64/double | +0.0 |
| bool | false |
| char | Unicode U+0000 (NUL), kein Leerzeichen |
| string | leerer String |
| dynamisches T[] | typisiertes leeres Array, Länge 0 |
| festes T[N] | Länge N; jeder Eintrag besitzt den Standardwert von T |
| enum | erste **deklarierte** Variante, unabhängig von Integerwert (auch ungleich 0) |
| struct | jedes Feld erhält rekursiv seinen Standardwert |
| Klasse | expliziter Initialisierer erforderlich; kein null-Objekt und kein implizites new |
| void | kein Variablentyp |

Diese Regeln gelten seit 0.0.16 **einheitlich** für lokale und globale let-Bindungen, Instanzfelder und statische Klassenfelder (einschließlich readonly nach dessen eigener Feldregel). Ein zusammengesetzter Wert kann nur dann automatisch initialisiert werden, wenn jedes erforderliche enthaltene Element initialisierbar ist. Eine Klasse in einem Struct oder nichtleeren festen Array verlangt daher einen expliziten Initialisierer; ein leeres dynamisches Klassenarray ist dagegen zulässig. Explizite Structliterale verlangen weiterhin sämtliche Felder in Deklarationsreihenfolge. Kein Rohspeicher, keine nicht gültigen Enumwerte und keine Nullzeiger werden durch dieses Feature erzeugt.

### Beispiel aus der Anwenderanfrage

```bjs
let i: i32;

function main(): i32 {
    let name: string = "Nadine";
    name += "a";
    print(name);
    print(i);
    return 0;
}
```

Ausgabe:
```text
Nadinea
0
```

## 3. Globale Bindungen, Sichtbarkeit, Lebensdauer

- Freie let/const-Bindungen stehen zwischen Typ- und Funktionsdeklarationen auf Dateiebene. Keine frei stehenden ausführbaren Anweisungen. Seit 0.0.19 sind mehrere Dateien mit Import/Export möglich; keine extern exportierten globalen ABI-Symbole.
- Globale Variablen sind für alle **danach deklarierten** Funktionen, Initialisierer, Klassen und Methoden sichtbar. Die Definition muss vor der ersten Verwendung stehen. Direkte Vorwärtsreferenzen auf spätere Variablen und direkten Selbstbezug des Initialisierers lehnt der Compiler ab. Freie Funktionen sind ab 0.0.22 auch vorwärts aufrufbar; indirekte verfrühte Slotzugriffe führen zu Trap 83. Das ist die bestehende quellreihenfolgebasierte Compilersemantik, kein allgemeines mehrphasiges Modulsystem.
- Ein lokaler Name/Parameter verdeckt die globale Bindung gleichen Namens. Innere lokale Scopes funktionieren unverändert. Zwei globale Bindungen gleichen Namens sind Fehler. Globale Bindungen dürfen außerdem nicht mit freien Funktions- oder Typnamen kollidieren (beide Deklarationsreihenfolgen geprüft). Keine implizite Namensauflösung von Instanzfeldern.
- Globale Variablen und statische Klassenfelder werden **genau einmal vor main** in gemeinsamer Quellreihenfolge initialisiert. Initialisierer können auf frühere globale Variablen und statische Klassenfelder zugreifen und bereits sichtbare Funktionen aufrufen, auch mit Seiteneffekten. Niemals auf unfertige oder spätere Slots. Klassen bleiben in ihren eigenen Feldinitialisierern unsichtbar.
- Lesen, Neubindung, Compound-Zuweisung, Integer-Präfix-/Postfixupdate, Array-/Struct-/Klassenpfade sowie COW und RC folgen denselben Regeln wie bei lokalen Bindungen. Globale const-Bindungen bleiben gegen Neubindung geschützt.
- Bei normalem Programmende werden globale und statische verwaltete Werte in umgekehrter Initialisierungsreihenfolge freigegeben, dann der gemeinsame Speicher. main behält seinen Exitcode. Bei fatalen Runtime-Traps beendet der OS-Prozessabschluss das Programm, kein Exception-Unwinding.
- Lokale Defaults werden bei jedem Erreichen ihrer Deklaration neu konstruiert (z. B. pro Schleifeniteration), Instanzdefaults pro new. Globale Werte sind persistent bis zum Programmende. Keine Thread-Lokalspeicher oder atomare RC.

## 4. Vollständiges Release-Beispiel

```bjs
let counter: i32;
let total: u128;
let greeting: string;
let numbers: i32[];
const increment: i32 = 3;

enum Mode: i8 { Idle = -1, Running = 2 }
struct Point { x: i32; y: i32; label: string; }
struct State { point: Point; values: Point[2]; mode: Mode; }
let state: State;
let matrix: i32[3][2];

class Meter {
    static initial: i32 = counter + increment;
    static increase(): void { counter += increment; }
}

let initial: i32 = Meter.initial;

function main(): i32 {
    print(counter);
    print(total);
    print(greeting.length);
    print(numbers.length);
    print(initial);
    print(state.mode == Mode.Idle);
    print(state.values[1].label.length);
    print(matrix[1][2]);

    Meter.increase();
    numbers.push(counter);
    total += 7u128;
    greeting += "Nadine";
    let name: string;
    name = greeting;
    name += "a";
    print(counter);
    print(numbers[0]);
    print(total);
    print(name);

    let counter: i32; // shadows global
    counter++;
    print(counter);

    let values: Point[2];
    values[0].x = 9;
    values[0].label = "x";
    print(values[1].x);
    print(values[1].label.length);

    return 0;
}
```

Ausgabe:
```text
0
0
0
0
3
true
0
0
3
3
7
Nadinea
1
0
0
```

Gezeigt werden alle wesentlichen neuen Regeln inklusive statischer Initialisierung, typisiertem Leerarray, Enum/Struct-Defaults, mehrdimensionalem Festarray, 128-Bit-Global und lokalem Shadowing. Der Test mit zwei Point-Einträgen zeigt Wertsemantik: Mutation eines Eintrags ändert den anderen nicht.

## 5. Kompilieren und testen

Windows CMD nach Entpacken des Quellcodearchivs:
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\global-bindings.bjs -o globals.exe
globals.exe
tests\smoke-native.cmd
```

Linux:
```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/global-bindings.bjs -o globals
./globals
./tests/smoke-native.sh
```

Im separaten Binärarchiv liegen die Standalone-Compiler direkt im Wurzelverzeichnis; kein Compiler-Quellbootstrap nötig. Normale Kompilation weiterhin ohne Python, GNU-Tools oder externe Runtime-Dateien.

## 6. Implementierung und privates ABI

- src/core.s dispatcht Top-Level let/const an parse_global_binding. Gemeinsamer Initialisierer parse_binding_value in src/statements.s führt Typannotation, Inferenz, explizite Kompatibilität und implizite Defaults zusammen.
- src/symbols.s: find_binding sucht zuerst im lokalen Scope, danach im separaten, dynamischen Globals-Vektor (stabile M_SIZE=64-Records). add_local nutzt weiterhin nur find_local zur lexikalischen Duplikatprüfung. Freie Bindungen benutzen denselben Recordpräfix wie lokale/statische Bindungen (Name +0/+8, Typ +16, Constflag +20, Slot +24, Initialisierer-Label +40). Kein fester Tabellenhöchstwert.
- Prozessslots bleiben 16 Byte breit, negative Compilerkodierung −(Offset+16). Der bestehende geordnete static_fields-Vektor enthält statische Klassenfelder und globale Bindungen; emit_program_entry allokiert RW/NX-OS-Speicher, ruft Initialisierer, main und Rückwärts-Drops auf. Keine neue OS-API, keine neuen DLL-Imports. Globale Records werden erst nach erfolgreicher Typprüfung des Initialisierers veröffentlicht. Lokale Parameterreste aus früheren Funktionen sind beim Kompilieren globaler Initialisierer nicht sichtbar.
- src/records.s emit_default_value konstruiert gültige kanonische Werte, nie bloße Nullhandles. Für Structs wird pro verwendetem defaultfähigen Struct ein privater Initialisierer bedarfsweise einmal emittiert (D-Record +104 speichert LabelID+1); verschachtelte Typen können denselben Helper wiederverwenden. Der bei new verwendete Feldinitialisierer greift auf dieselbe Routine zurück.
- Festarray-Default benötigt nur eine Element-Prototypzelle am Ausdrucksstack, nicht N temporäre Zellen. bjs_array_fill (runtime/array.s) allokiert Länge N im vorhandenen Arraylayout; reine Nullwerte verwenden die OS-Zero-Fill-Garantie. Sonstige Werte werden in die gepackten Zellen übertragen, verwaltete Prototypen werden pro Eintrag retained und die ursprüngliche temporäre Referenz am Ende released. COW stellt unabhängige Wertmutation sicher; keine Klassenprototypen durch implizites new. Ein neuer Runtime-Export; beide nativen Templates aktualisiert.
- Normale RC-Drops, Zuweisung, Scope-Cleanup und Zyklusguard aus 0.0.15 bleiben aktiv. Reale Speicher-/Stack-/Adressgrenzen bleiben bestehen. Der private Slot-/Handle-ABI ist noch kein öffentliches FFI-ABI.

## 7. Offene Arbeit

Allgemeine Vorwärtsauflösung und separate Initialisierungsgraphen (Module seit 0.0.19), Destrukturierung, nullable/Option und selbstreferentielle Typen, Interfaces/abstract/final und sichere dynamische Casts seit 0.0.17: siehe OOP-INTERFACES.md. String-Index bleibt lesend; Float-Literalregeln seit 0.0.20 erweitert. Die Einführung freier Variablen und der sicheren Standardwerte war der vorgezogene Anwenderwunsch; die nächste OOP-Ausbaustufe wird separat versioniert.

## Ergänzung 0.0.19

Exportierte globale let/const-Bindungen sind per Import aliasierbar. Alle Aliase teilen denselben Slot; let bleibt schreibbar, const bleibt unveränderlich. Jede geladene Datei wird nach ihren Abhängigkeiten genau einmal initialisiert; statische Slots in generischen Typen bleiben spezialisierungsbezogen. MODULES.md ist normativ.


**Aktualisierung 0.0.22:** DECLARATIONS.md ist normativ und ersetzt ältere Reihenfolgeregeln für freie Funktionen und reine Struct-/Enum-Typen. Klassen-/Interface-Layouts und direkte globale Bindungen bleiben geordnet.
