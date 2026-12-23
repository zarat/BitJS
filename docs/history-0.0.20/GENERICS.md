# BitJS 0.0.18 – Generics und statische Spezialisierung

Normativer Sprachvertrag für 0.0.18-generics. Er erweitert die bisherigen Regeln für nominale Typen, Funktionen, Arrays, Klassen und Interfaces (OOP-INTERFACES.md). Die neue Syntax ergänzt die Sprache, ohne eine Runtime-VM, Interpreter oder dynamisches Boxing einzuführen.

## 1. Deklarationen und Aufrufe

Auf Dateiebene können Klassen, Structs, Interfaces und freie Funktionen eine nichtleere, kommagetrennte Liste eindeutiger Typparameter nach ihrem Namen deklarieren:

    class Box<T> {
        private value: T;
        constructor(value: T) { this.value = value; }
        get(): T { return this.value; }
        set(value: T): void { this.value = value; }
    }

    struct Pair<K,V> {
        key: K;
        value: V;
    }

    interface Readable<T> {
        get(): T;
    }

    function identity<T>(value: T): T {
        return value;
    }

Verwendung:

    let a: Box<i32> = new Box<i32>(42);
    let b = new Box<string>("Nadine");
    let pair = Pair<string,i32>{ key: "a", value: 7 };
    print(identity<i32>(42));
    print(identity<string>("BitJS"));

- Eine Generics-Deklaration ist eine Vorlage, keine direkt instanziierbare oder aufrufbare Entität. Jeder Verweis benötigt explizit alle Typargumente. Keine Inferenz der Typargumente aus Funktionsargumenten, Konstruktoren oder erwarteten Typen. Die bisherige Inferenz lokaler Bindungen aus dem vollständigen Ausdruck bleibt erhalten.
- Typparameter sind Bezeichner (keine reservierten Schlüsselwörter), eindeutig innerhalb der Vorlage und nicht identisch mit ihrem Vorlagennamen. Sie sind im Vorlagenrumpf Typplatzhalter, keine Variablen oder Membernamen. Vorlagennamen bezeichnen freie nominale Typen bzw. Funktionen; sie dürfen nicht mit anderen globalen Deklarationen kollidieren. Im Quelltext ab der Deklaration darf für freie Verwendung eines Vorlagennamens kein gleichnamiger Wert verwendet werden (z.B. kein lokales Box, das anschließend in einem Vergleich Box < n vorkommt). Ausdrucks-Memberzugriff mit Punkt gehört weiterhin zum gewöhnlichen Membernamensraum.
- Typargumente sind konkrete bereits verfügbare nicht-void Werttypen: primitive Typen, Strings, nominale Structs/Enums/Klassen/Interfaces, dynamische und feste Arrays sowie andere konkrete Spezialisierungen. Keine Wert-/Konstanten-Typparameter. Mehrere Parameter und verschachtelte Typargumentlisten (etwa Box<Pair<string,i32>>) sind möglich. Schließende spitze Klammern werden im Typargument-Kontext einzeln verarbeitet; die Shiftoperatoren bleiben in normalen Ausdrücken unverändert.
- Parameter sind im gesamten Rumpf der Vorlage als Typplatzhalter verfügbar, auch in Konstruktoren/Methoden, Feldern, lokalen Typannotationen, Casts, sizeof/alignof, new-Ausdrücken mit einem konkreten Klassentyp und anderen Spezialisierungen. Die üblichen Typ- und Besitzregeln werden nach Spezialisierung angewandt. Nicht jede mögliche Typkombination muss gültig sein (etwa numerische Arithmetik mit T=string).
- Templates sind in Quellreihenfolge sichtbar; ihre Körper werden bei der ersten Verwendung einer konkreten Argumentkombination vollständig geparst und typgeprüft. Nicht verwendete Vorlagen werden lexikalisch und auf Parameterliste/Klammerstruktur geprüft, aber ihre Körper nicht vollständig semantisch geprüft. Namensauflösung nutzt die bis zum Instanziierungspunkt verfügbaren Deklarationen. Der Instanziierungspunkt ist vor der umgebenden Dateiscope-Deklaration (siehe Abschnitt 5); innerhalb derselben umgebenden Deklaration neu eingeführte Typen sind dabei noch nicht verfügbar.
- Direkt rekursive generische Funktionen mit denselben Typargumenten sind erlaubt. Selbstreferenzen in generischen Methoden-/Interface-Signaturen sind wie bei normalen Klassen/Interfaces möglich (z.B. I<T>.id(): I<T>). Zyklische oder gegenseitig abhängige Spezialisierungen, die Vorwärtsdeklarationen benötigen, sind noch nicht unterstützt. Eine immer weiter wachsende rekursive Spezialisierung wird durch eine Tiefenprüfung abgelehnt.

## 2. Typidentität, Layout und Ownership

Statische Monomorphisierung: Eine Vorlagendeklaration und eine normalisierte, geordnete Liste von Typargumenten identifizieren eine konkrete Spezialisierung. Wiederholte Anfragen derselben Kombination verwenden dieselbe Deklaration, denselben Nominaltyp bzw. dieselbe Funktion. Primitive Aliase werden normalisiert (z.B. int = i32, usize = u64); feste Arraylängen werden auf ihre numerische Schreibweise normalisiert (i32[0x2] = int[2]). Verschiedene Typkombinationen sind nominal verschieden, also beispielsweise Box<i32> und Box<string>.

- Klassen behalten Referenzidentität und Referenzzählung; Structs behalten Wertsemantik (COW). Ein generischer Struct enthält die konkreten Feldtypen, mit den üblichen Größen-/Alignmentregeln. Klassen-/Interfacegriffe sind wie bisher 8 Byte. Keine erzwungene Umwandlung in einen einheitlichen dynamischen Werttyp.
- Jeder konkret spezialisierte Typ hat seine eigenen static-Feldslots. Sie werden bei regulärem Prozessstart/Ende nach denselben Regeln wie normale Klassenfelder initialisiert/freigegeben. Initialisierungsposition: vor der umgebenden Dateiscope-Deklaration der ersten Spezialisierungsverwendung, generische Abhängigkeiten jeweils zuerst.
- Generische Arrays, Arrays generischer Werte und generische Felder funktionieren mit den bisherigen festen/dynamischen Arraytypen, COW, Bounds-Checks und Zyklusguard. Typisierte Defaults gelten für die konkreten Feldtypen. Ein erforderlicher Klassen-/Interfacewert braucht weiterhin einen expliziten Initialisierer; ein leeres dynamisches Array braucht keinen.
- Mutable Arrays und generische nominale Typen sind invariant: Box<Derived> ist nicht automatisch Box<Base>. Kompatibilität ergibt sich nur aus den tatsächlich deklarierten, konkreten extends-/implements-Beziehungen.
- Speicher wird durch die bisherigen Owner-/Drop-Routinen freigegeben. Es gibt keine neuen Runtime-Exports und keine neue generische Laufzeitrepräsentation.

## 3. Generische OOP

class Box<T> implements Readable<T> bzw. class Child<T> extends Base<T> verwenden die jeweils konkret spezialisierten Eltern-/Interface-Typen. Abstract/final, virtual/override, public/private/protected, readonly, static, instanceof und cast gelten unverändert. Mehrere generische Interfaces sind möglich. Verträge prüfen die exakten spezialiserten Parametertypen und Returns. Generische Methoden in einer generischen Klasse dürfen deren Typparameter verwenden; eigene Methodentypparameter wie method<U>(...) sind noch nicht unterstützt.

Die bisherigen numerischen Konvertierungsregeln bleiben unverändert. Insbesondere Arrayindizes und Array-length verwenden i64 (nicht usize/u64): ein i64-Index ist mit dem vorigen Arrayvertrag kompatibel. Ein usize-Index benötigt bei Bedarf eine explizite geprüfte Konvertierung; Beispiele verwenden i64.

## 4. Vollständiges Beispiel

```bjs
interface Value<T> {
    get(): T;
}
class Box<T> implements Value<T> {
    private value: T;
    constructor(value: T) { this.value = value; }
    get(): T { return this.value; }
    set(value: T): void { this.value = value; }
}
struct Pair<K,V> {
    key: K;
    value: V;
}
function identity<T>(value: T): T {
    return value;
}
class List<T> {
    private items: T[] = [];
    push(value: T): void { this.items.push(value); }
    get(index: i64): T { return this.items[index]; }
    count(): i64 { return this.items.length; }
}
function main(): void {
    let a = new Box<i32>(42);
    let b = new Box<string>("Nadine");
    let v: Value<string> = b;
    print(a.get());
    print(v.get());
    b.set("Manuel");
    print(v.get());
    let p = Pair<string,i32>{ key: "points", value: 3 };
    print(`${p.key}: ${p.value}`);
    let list = new List<Box<string>>();
    list.push(b);
    print(list.get(0).get());
    print(list.count());
    print(identity<i32>(7));
    print(identity<string>("BitJS"));
}
```

Erwartete Ausgabe:

```text
42
Nadine
Manuel
points: 3
Manuel
1
7
BitJS
```

Compiler aus Quellen bauen und testen (Windows CMD im Projektordner):

```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\generics.bjs -o generics.exe
generics.exe
tests\smoke-native.cmd
```

Linux:

```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/generics.bjs -o generics
./generics
./tests/smoke-native.sh
```

Normales Kompilieren läuft eigenständig ohne Python/Assembler/Linker. Nur beim einmaligen Compiler-Quellbootstrap sind GNU Binutils und Shellwerkzeuge erforderlich. Linux real geprüft, Windows-PE und Win64-Mocks geprüft; tatsächliche Windows-Ausführung der neuen Version noch offen.

## 5. Private Compilerarchitektur

src/generics.s ist eine vollständig in x86-64 Assembly implementierte, lexerbasierte Vorstufe des bestehenden Parsers. Es wird keine externe Präprozessor-Datei geschrieben oder ein fremder Prozess gestartet. Bei Quellen ohne Generic-Deklaration nutzt der Compiler den normalen Parser direkt (schneller roher Kandidatenscan; ein falsch positiver Treffer ohne echte Vorlage wird verworfen).

- Originalquelle bleibt unverändert. Top-Level-Vorlagen werden in Quellreihenfolge registriert. Die Vorstufe erkennt Deklarationsgrenzen mit dem bestehenden Lexer/Brace-Scanner, zählt Parameter und verwaltet stabile Arena-Records. Vor jeder gewöhnlichen Dateiscope-Deklaration werden die benötigten konkreten Vorlagen expandiert, Abhängigkeiten vor ihrem Verbraucher. Kommentare und Stringliterale werden nicht ersetzt; in Template-Strings werden nur tatsächliche Interpolationsausdrücke durchlaufen. Generische Vorlagen selbst werden nicht als Runtime-Typen erzeugt.
- Der Spezialisierungsschlüssel basiert auf Vorlagenidentität und kanonischen Typtext-Paaren. GT_SIZE=80, GS_SIZE=48; Typtexte stabil in Compilerarena. Die erzeugten eindeutigen internen Namen beginnen mit __bjs_g_; diese Vorsilbe ist in Generic-Quellen reserviert. Spezialisierungen in active/done-Zustand verhindern doppelte Emission bzw. rekursive Zyklen. Ein aktiver direkter Selbstverweis löst denselben Namen auf. Typverschachtelung maximal 128, Kette gleichzeitig aktiver Spezialisierungen maximal 64 als Stack-/Terminierungsschutz, keine künstliche feste Anzahl der Spezialisierungen oder Typparameter.
- Der private Lowering-Puffer benutzt dynamische Byte- und Source-Map-Vektoren (GB_SIZE=48, GM_SIZE=32). Originalabschnitte besitzen lineare Abbildung auf die Ursprungsposition; generierte Token sind an ihrem ursprünglichen Bezeichner bzw. ihrer Verwendung verankert. Fehlerdiagnosen referenzieren daher die Originalquelle, bei synthetischen Argumentprüfungen deren Verwendung. Es gibt noch keinen vollständigen generischen Instantiation-Backtrace.
- Eine interne Typvalidierungsdirektive prüft jeden konkreten Parameter mit dem vorhandenen parse_type, auch wenn ihn die Vorlage nicht benutzt. Sie erzeugt keinen Programmcode. Der bisherige Parser registriert alle konkreten Typen/Funktionen, prüft Layout/Ownership und emittiert deren normalen statisch typisierten Code. Kein neuer Runtime-Export, keine neuen DLL-Imports; eingebettete Runtime-Templates bleiben unverändert. Spezialisierungen werden deterministisch in Nutzungsreihenfolge erzeugt; Namens-/Cachelookup aktuell linear. 
- Native und GNU-Legacy-Compiler verwenden dieselbe Vorstufe. Separate Typ-/AST-Phase und allgemeiner graphbasierter Instanziierer sind späterer Architekturarbeit vorbehalten.

## 6. Noch offen

Automatische Typinferenz bei generischen Aufrufen, Typconstraints (extends/where auf Parametern), Default-Typargumente, eigene Methodentypparameter, Typalias-Deklarationen, partielle/volle manuelle Spezialisierungen, Higher-Kinded-/Const-Generics, Forward-Deklarationen und allgemeine zyklische Typgraphen. Vorlagenkörper werden bei konkreter Verwendung geprüft; unbenutzte Vorlagen werden noch nicht vollständig semantisch validiert. Kein generischer Enum. Eine Dateiscope-Deklaration, die erstmalig eine Spezialisierung benutzt, muss die Argumenttypen und deren Abhängigkeiten vorher verfügbar machen. Modulübergreifende Instanziierung exportierter Vorlagen seit 0.0.19: MODULES.md. Die vorliegende List<T> ist ein Beispiel, keine bereits eingebaute Standardbibliothek.

## Ergänzung 0.0.19

Der Spezialisierungscache unterscheidet Vorlagen/Argumenttypen anhand ihrer Modulidentität. Verschiedene Aliase desselben Nominaltyps erzeugen keine neue Spezialisierung; gleichnamige Typen aus verschiedenen Dateien sind unabhängig. Der Vorlagenkörper behält den Definition-Scope, Typargumente werden am Aufrufort aufgelöst. Die bestehenden Generic-Grenzen gelten unverändert.
