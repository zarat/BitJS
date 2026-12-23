# BitJS 0.0.16 – Klassen und Referenzsemantik

## 1. Deklaration und Instanziierung

Klassen sind nominale, statisch typisierte Referenztypen. Sie unterscheiden sich ausdrücklich von den wertsemantischen Structs. Das Objekt wird auf dem OS-Heap angelegt, mit Referenzzählung verwaltet und bei der letzten Freigabe mitsamt seinen Feldern zerstört. Kein Garbage Collector, kein Python, kein Interpreter, keine VM.

```bjs
class Counter {
    value: i32;

    constructor(start: i32) {
        this.value = start;
    }

    increment(): void {
        this.value++;
    }

    get(): i32 {
        return this.value;
    }
}

function main(): i32 {
    let a = new Counter(10);
    const b = a;
    b.increment();
    print(a.get());
    print(a == b);
    print(a == new Counter(11));
    return 0;
}
```

Ausgabe: 11, true, false (jeweils eine Zeile).

- Eine Klasse ist eine Top-Level-Deklaration: `class Name { … }`. Felder kommen vor Konstruktor und Methoden. Leere Klassen sind erlaubt.
- Feld: `name: Typ;` oder `name: Typ = Ausdruck;`. Felder sind standardmäßig öffentlich. Seit 0.0.14 sind public/private/protected und static als Modifikatoren erlaubt; siehe OOP-ACCESS-STATIC.md.
- Optionaler, einzelner `constructor(parameter: Typ, …) { … }` an beliebiger Position im **Methodenteil**. Kein Rückgabetyp und kein `return wert;`, wohl aber `return;`. Ohne Konstruktor ist `new Name()` der implizite parameterlose Konstruktor.
- Instanzmethoden: `name(parameter: Typ, …): Rückgabetyp { … }` oder mit vorangestelltem `function`. Methoden sind standardmäßig direkt/statisch aufgelöst; seit 0.0.15 auch virtual/override. Methodenüberladung seit 0.0.31 (OVERLOADS.md). Seit 0.0.14: statische Methoden ohne this, aufgerufen über den Klassennamen.
- Alle Signaturen eines Methodenteils werden vor dessen Körpern erfasst. Eine Methode kann daher eine später deklarierte Methode derselben Klasse aufrufen; auch Konstruktoren und gegenseitige Rekursion. Freie Funktionen sowie reine Struct-/Enum-Typen ab 0.0.22 auch vorwärts auflösbar; Klassen-/Interfaces weiterhin geordnet.
- `this` ist ein eigener, nicht neu zuweisbarer Klassenparameter. Felder/Methoden werden über `this.field` bzw. `this.method(...)` angesprochen. Kein implizites unqualifiziertes Feld oder Methoden-Dispatch. Außerhalb eines Konstruktor-/Instanzmethodenkörpers kein `this`, insbesondere auch nicht in statischen Methoden.
- Die Parameter-/Rückgabetypen von Methoden dürfen die gerade deklarierte Klasse selbst verwenden. Felder haben dagegen nur bereits vollständig deklarierte Typen.
- Alle Klassenidentitäten sind nominal: zwei unterschiedliche Klassen mit identischen Feldern sind inkompatibel. Seit 0.0.15 sind auch sichere Upcasts auf Basisklassen kompatibel; kein strukturelles Typing oder ungeprüfter Downcast. Jede Instanz entsteht ausschließlich mit `new`.

## 2. Initialisierung

Alle Felder eines Objekts sind vor Eintritt in den Konstruktor gültig initialisiert. Initialisierer werden pro Objekt, einmal in Felddeklarationsreihenfolge, **vor Auswertung der expliziten Konstruktorargumente** ausgeführt. Diese Reihenfolge ist bewusst spezifiziert. Feldinitialisierer können Literale, vorher deklarierte Funktionen, andere vorher deklarierte Klassen und beliebige kompatible Ausdrücke verwenden, aber weder `this`, noch Konstruktorparameter, noch lokale Variablen anderer Funktionen.

| Feldtyp ohne expliziten Initialisierer | Anfangswert |
|---|---|
| Integer, einschließlich 128 Bit | 0 |
| f32/f64 | +0.0 |
| bool | false |
| char | U+0000 |
| string | leerer String |
| dynamisches T[] | leeres typisiertes Array |
| Enum | erste deklarierte Variante |
| Struct | rekursive Felddefaults |
| festes Array T[N] | N rekursive Elementdefaults |
| Klasse | expliziter Initialisierer erforderlich (kein null) |

Kein null/uninitialisierter Objektzeiger und kein vorausgesetztes Enum-Nullvariant. Jedes explizite Feld erhält seinen passenden Typ. Initialisierung darf frühere Klassen erzeugen, die Felder bleiben in einem azyklischen Typgraph. Statische Felder werden getrennt von Instanzfeldern einmal vor main initialisiert (seit 0.0.14).

```bjs
struct Location { x: i32; y: i32; }
class Robot {
    label: string = "Robot";
    position: Location = Location { x: 0, y: 0 };
    checkpoints: i32[] = [1, 2];
    move(x: i32): Robot {
        this.position.x += x;
        this.checkpoints.push(this.position.x);
        return this;
    }
}
function main(): i32 {
    let r = new Robot();
    r.move(5).move(2);
    print(r.position.x);
    print(r.checkpoints.length);
    return 0;
}
```

Ausgabe: 7, 4.

## 3. Identität und Lebensdauer

- `let b = a;` bei einer Klasse kopiert die **Referenz**, nicht die Felder. Beide Variablen behalten dieselbe Instanz. `a = new C(...);` bindet nur a neu. `const b` verhindert Neuweisung der Bindung, nicht Objektmutation.
- Klassenwerte in Parametern, Rückgaben, ternären Ausdrücken, Structfeldern, Arrays und anderen Klassenfeldern behalten ihre Identität. Receiver werden vor den Methodenargumenten ausgewertet und behalten eine eigene lebende Referenz.
- `==` und `!=` nur zwischen demselben Klassentyp: Objektidentität, keine Feldgleichheit. Beide Operanden werden owned ausgewertet und nach dem Vergleich freigegeben.
- Structs und Arrays bleiben COW-Wertcontainer. Ein Containercopy ist keine Deep-Clone-Operation für die darin enthaltenen *Klasseninstanzen*. Er übernimmt die Referenzen. Austausch eines Arrayelements bzw. Structfelds trennt den Container wie vorher, Mutation des referenzierten Objekts bleibt geteilt.
- `const` an einer benannten Struct-/Arraywurzel verbietet Pfadzuweisung bzw. Resize; eine darin enthaltene Klassenreferenz kann aber gelesen und eine Methode darauf aufgerufen werden. `const` an einer Klassenwurzel (auch `this`) erlaubt Feldzuweisung, Resize und Methodenaufruf. Seit 0.0.15 kann readonly ein Feld bzw. seinen Wertpfad schützen; siehe OOP-INHERITANCE.md.
- Die Lebensdauer ist deterministisch: behalten beim Lesen, Transfer an Parameter/Resultate/Felder, Freigabe bei Scope-Exit, frühem Return, Break/Continue, Neubindung und ungenutzten owned Resultaten. Beim letzten Release werden alle verwalteten Felder rekursiv freigegeben. Keine benutzerdefinierten Destruktoren oder weak references bisher.
- Klassen dürfen nicht sich selbst oder einen späteren Typ als Feld enthalten, auch nicht verschachtelt über Arrays oder Structs. Diese statische Regel verhindert zyklische Referenzgraphen ohne Garbage Collection. Der Rückgabe-/Parametertyp eigener Methoden darf die Klasse sein.
- Bei normalem Programmende müssen die Live-Zähler für Records (Structs und Objekte), Arrays und dynamische Strings null sein. Status 81 signalisiert Objekt-/Struct-Allokation oder Ownership-Verletzung. Bei fatalen Runtime-Traps kein Exception-Unwinding.

## 4. Felder, Methoden und Pfadupdates

- `obj.field`, `array[i].method()`, `new C().method()`, `obj.method().otherMethod()` und Feld-/Indexlesen aus temporären Rückgaben. Methoden können beliebige bereits unterstützte Typen oder void liefern. Methodenaufrufe und new dürfen als Anweisungen ihr Resultat verwerfen; es wird ggf. freigegeben.
- Benannte Wurzel für Feld-/Indexzuweisung und push/pop weiterhin erforderlich. `obj.method().field = …;` oder `new C().field = …;` ist kein Lvalue in dieser Version. Rückgabewert zuerst binden.
- Neu für alle benannten Aggregate: zusammengesetzte Pfadzuweisungen `+= -= *= /= %= **= &= |= ^= <<= >>= >>>=` mit denselben Binärtypregeln wie vorher; `++`/`--` als **Postfix-Anweisung oder for-Update** auf Integer-Feldern und -Elementen. Keine Präfix- oder Ausdrucksform für Pfadupdates. Normale lokale Integer-Bindungen unterstützen weiterhin beide Formen in Ausdrücken.
- Einfache Pfadzuweisung und Resize: Wurzelsnapshot vor Indexevaluation, Indizes genau einmal von links nach rechts, RHS einmal, dann Freigabe des Snapshots, Traversierung/Mutation der aktuellen Wurzel. Compound/Postfix: vor RHS wird zusätzlich der alte Pfadwert aus dem Snapshot gelesen; beim Schreiben derselbe Indexpfad gegen aktuelle Wurzel, inklusive Bounds-Checks. Kein zweites Ausführen der Indizes. Array-/Struct-COW an wertsemantischen Eltern, kein COW an Objekteltern. Für Klassen-Snapshot gilt Referenz-, nicht tiefe Snapshot-Semantik.

## 5. ABI, Layout und Grenzen

- X86-64, private BitJS-ABI. Klassenreferenz: 8 Byte, `sizeof(Class)` und `alignof(Class)` jeweils 8. Das ist die Referenz-, nicht die Heapobjektgröße; kein öffentliches C-kompatibles Layout. Array- und Structfelder mit Klassentyp speichern diese Referenz.
- Runtime-Recordheader (16 Byte): Referenzzähler + unveränderlicher Deskriptorzeiger. Felder folgen in einem privat ausgerichteten Payload; Strings, Arrays, Structs und Klassen als Handles, primitive Werte kanonisch gepackt.
- Deskriptor: u64 physische Größe, u64 Feldanzahl, u64 Alignment/Flags; Bit 7 der Flags markiert Referenzklasse. Je Feld: u64 physischer Offset, u64 gepackter Storage-Tag/Bytebreite. Leere Objekte besitzen einen eigenen Header ohne Felder. Record-Tag 17 bleibt für Structs und Klassen gemeinsam. `record_unique` prüft das Descriptor-Flag und klont nur Wertstructs.
- Klassen-Typ-ID 0x30000000+Deklarationsindex, Enum 0x10000000+, Struct 0x20000000+, Array 0x40000000+. Der Compiler separiert Methodennamensraum von globalen Funktionen über den Owner in F-Records. Zweipassige Signaturen verwalten auch Typen von Forward-/Mutual-Calls; Methodenkörper nutzen denselben Parser/Codegenerator wie globale Funktionen. Erste Pass überspringt Blöcke einschließlich verschachtelter Templateinterpolation, zweiter Pass validiert alle Körper.
- `new` emittiert zunächst Call des privaten Initialisierungslabels: Feldwerte auswerten, `bjs_record_new` aufrufen. Der erzeugte Handle besitzt eine Referenz; falls Konstruktor vorhanden, retain und eigener versteckter erster Parameter. Der Konstruktor konsumiert diesen beim Funktionsende. Die zweite Referenz ist das Resultat von new. Methoden werden direkt per Label aufgerufen. 16-Byte-Value-Slots auf Stack, Return RDX:RAX.
- Typ-, Member-, Funktions- und Parameterlisten wachsen dynamisch. Verstecktes this belegt einen zusätzlichen Argumentslot. Frame-/Adressbereich, OS-Stack und Speicherkapazität bleiben reale Grenzen. Aggregattiefe 64; Parser-/Scanner-Tiefe 128. Siehe DYNAMIC-COMPILER.md.
- Ein zusätzlicher Runtime-Export: `bjs_record_eq` (82 insgesamt). Keine zusätzlichen Encoder-Instruktionsmuster nötig. Beide Runtime-Templatebytes aus Linux regeneriert; Windows-Bootstrap via tools/build-native.cmd benutzt den Snapshot. Keine externen Werkzeuge bei normaler Programmkompilation.

## 6. Zugriffsschutz und statische Mitglieder

Seit 0.0.14 sind public/private/protected und static für Klassenmember implementiert. Private und geschützte Konstruktoren sind erlaubt; statische Konstruktoren verboten. Der vollständige normative Vertrag steht in OOP-ACCESS-STATIC.md. Die Objektsemantik, Instanzlayout und RC/COW bleiben unverändert.

## 7. Noch offen

Destruktoren/RAII-APIs, null/Option, weak references, rekursive Objektgraphen, Interfaces, checked downcasts, abstrakte Klassen, generische Typen und Modulgraph. Vererbung, virtual/override und readonly seit 0.0.15. Der aktuelle Stand implementiert Klassen, keine voll ausgebaute OOP-Sprache. Kein öffentliches FFI-ABI. Referenzzählung nicht atomar; keine Threads. 0.0.14 auf Windows und Linux vom Anwender bestätigt; echte Windows-Ausführung 0.0.16 steht aus; PE- und Win64-ABI-Mockprüfungen siehe TESTREPORT.md.

## Erweiterung 0.0.15
OOP-INHERITANCE.md beschreibt die aktuelle zusätzliche Semantik und hat bei Abweichungen Vorrang: Vererbungspräfix, geteilte Objektidentität, virtueller Dispatch, readonly, Basisaufrufe, effektive Konstruktoren und Ownership-Zyklusguard.

## Erweiterung 0.0.16
Alle defaultfähigen Typen (inklusive Enum, Struct, festes Array) werden ohne Ausdruck nach GLOBAL-BINDINGS.md initialisiert. Klassenreferenz bleibt explizit. Frühere globale Werte sind in Feldinitialisierern und Methodenkörpern sichtbar; statische Felder und globale Variablen teilen die Quellreihenfolge der Prozessinitialisierung.


**Aktualisierung 0.0.22:** DECLARATIONS.md ist normativ und ersetzt ältere Reihenfolgeregeln für freie Funktionen und reine Struct-/Enum-Typen. Klassen-/Interface-Layouts und direkte globale Bindungen bleiben geordnet.

Aktualisierung 0.0.31: Details zu Überladung und aktuellen Signaturregeln in OVERLOADS.md. Historische Layoutangaben gelten für den jeweiligen damaligen Stand.
