# BitJS 0.0.17 – Interfaces, abstrakte und finale Klassen

Normativer Sprachvertrag für 0.0.17-interfaces. Er erweitert OOP-INHERITANCE.md und GLOBAL-BINDINGS.md. Bei widersprüchlichen historischen Aussagen zu Interfaces, Downcasts oder Laufzeit-Typabfragen gilt dieses Kapitel.

## 1. Interfaces und Implementierung

Fünf neue im gesamten Quelltext reservierte Schlüsselwörter: `interface`, `implements`, `abstract`, `final`, `instanceof`. Gleichnamige frühere Variablen, Methoden oder Typen müssen umbenannt werden.

Ein Interface ist ein nominaler Referenztyp: Es beschreibt die öffentlichen Instanzmethoden eines Objekts, nicht seinen Speicheraufbau. Es kann nicht mit new instanziiert werden.

    interface Printable {
        label(): string;
    }
    class Document implements Printable {
        label(): string { return "document"; }
    }

- Signaturen enden mit Semikolon. Kein Methodenrumpf, kein Konstruktor, kein Feld, kein static/private/protected, keine Defaultimplementierung. public ist optional; function vor dem Methodennamen wie bei Klassen optional.
- Ein Interface kann mehrere zuvor deklarierte Interfaces mit extends erben. Eine Klasse hat höchstens eine zuvor deklarierte Basisklasse und beliebig viele zuvor deklarierte Interfaces (durch Kommas getrennt, beschränkt durch darstellbare Größe und Speicher).
- Geerbte Interfaces und deren Vorfahren gelten transitiv. Diamanten werden dedupliziert. Gleichnamige Verträge sind nur bei identischen expliziten Parametertypen (einschließlich Reihenfolge und Anzahl) und Rückgabetypen kompatibel. Nicht kompatible geerbte Interface-Signaturen werden abgelehnt.
- Eine konkrete Klasse muss jede Methode aller Interfaceverträge als öffentliche Instanzmethode exakt implementieren. Geerbte Methoden können einen Vertrag erfüllen; kein besonderes override für erstmalige Interfaceimplementierung notwendig. Bei Überschreibung einer virtuellen Klassenmethode bleibt override erforderlich. Kein structural typing: Die Klasse muss das Interface explizit oder durch ihre Basisklasse implementieren.
- Signaturen eines Interfaces dürfen das eigene Interface als Typ verwenden. Reine Struct-/Enum-Typen dürfen seit 0.0.22 später stehen; andere Klassen-/Interface-Typen müssen schon deklariert sein.
- Ein Interfacewert hat denselben 8-Byte-Objektgriff wie eine Klassenreferenz; sizeof/alignof = 8. Methodenaufrufe lösen anhand der tatsächlichen Klasse dynamisch auf. Ein Interface hat keine sichtbaren Felder, keine statischen Mitglieder. Eine Klassenreferenz sieht nur statisch deklarierte Klassenmethoden; eine abstrakte Klasse, die einen Vertrag noch nicht deklariert, macht dadurch keine zusätzliche aufrufbare Klassenmethode verfügbar.

## 2. Abstrakte und finale Typen

    abstract class Figure implements Printable {
        abstract label(): string;
    }
    final class Square extends Figure {
        final override label(): string { return "Square"; }
    }

- abstract class darf nicht mit new instanziiert werden, darf aber Felder, Konstruktoren, konkrete Methoden und abstrakte Methoden enthalten. Basiskonstruktoren werden wie bisher über super aufgerufen.
- abstract methodName(...): Typ; ist eine körperlose, implizit virtuelle Methode. Nur öffentliche oder geschützte Instanzmethoden in abstrakten Klassen. Eine geerbte virtuelle Methode darf in einer abstrakten Klasse durch abstract override erneut abstrakt werden.
- Konkrete Nachkommen müssen alle geerbten abstrakten Slots und ausstehenden Interfaceverträge erfüllen. Eine abstrakte Klasse darf Verträge noch nicht erfüllen; wenn sie eine gleichnamige Methode bereitstellt, muss diese bereits die Signatur und öffentliche Sichtbarkeit erfüllen.
- super.method() ist für abstrakte Basismethoden unzulässig; es existiert kein direkt aufrufbarer Körper.
- final class darf nicht als Basisklasse verwendet werden. final method bzw. final override verhindert Überschreiben (bei einer nichtvirtuellen Methode ohnehin kein Hiding zulässig).
- abstract final, private abstract/final, static abstract/final und abstract/final constructor sind ungültig. Die früheren Regeln für Memberdeklarationen, Konstruktoren, readonly und Zugriffsschutz bleiben erhalten.

## 3. Polymorphe Referenzen, instanceof und checked cast

Implizite verlustfreie Referenzkonvertierungen: Nachkomme → Basisklasse, Klasse → implementiertes Interface, untergeordnetes Interface → dessen Vorfahren. Der Objektgriff und die dynamische Klasse ändern sich nicht. Bei einer expliziten Konvertierung mit cast<T>(obj) wird eine solche sichere Aufwärtskonvertierung genauso ausgeführt. Eine Abwärts- oder andere plausible Referenzkonvertierung wird anhand der tatsächlichen Objektklasse geprüft.

- obj instanceof Typ ergibt bool, wenn Typ eine deklarierte Klasse oder ein Interface ist. Es prüft die tatsächliche Klasse samt allen Basis- und Interfacebeziehungen. Auch eine unverwandte Klasse darf abgefragt werden (Ergebnis false). Keine Werte, Arrays oder primitiven Typen als Operand/Ziel. Relationale Operatorpräzedenz; keine automatische Typverfeinerung innerhalb von if.
- cast<T>(obj) erlaubt neben Upcasts auch Downcasts in derselben Klassenhierarchie und Konvertierungen mit mindestens einem Interface-Typ. Der Runtime-Check muss die Zielzugehörigkeit bestätigen, andernfalls wird das Programm mit Status 82 und einer Diagnose auf stderr beendet. Keine stillen Nullwerte und keine ungeprüften Casts. Statisch unverwandte reine Klassenkonvertierungen bleiben Typfehler. Interface-Casts, auch solche mit statisch finaler Klasse, werden generell dynamisch geprüft (keine zusätzliche statische Unmöglichkeitsanalyse).
- ==/!= vergleicht Objektidentität bei verwandten Klassen bzw. Referenzpaaren mit mindestens einem Interface. Auch verschiedene Interfaceansichten derselben Instanz sind gleich. Zwei reine unverwandte Klassen bleiben nicht vergleichbar.

## 4. Ownership und Aggregate

Interfaces sind nicht nullable und benötigen wie Klassen explizite Initialisierung. Ein leeres I[] ist gültig; ein nichtleeres festes Interfacearray oder Struct mit obligatorischer Interface-Referenz benötigt explizite Werte. Interface-Referenzen in Parametern, Returns, globals, statischen und Instanzfeldern, Structs und Arrays verwenden die vorhandene RC-Ownership. Die Wertcontainer bleiben COW; mutable Arrays bleiben invariant (B[] ist kein I[]), wohl aber darf ein einzelnes B-Objekt in ein passend typisiertes I[] eingefügt werden. Der Zyklusguard gilt für die tatsächlichen Objektgriffe unabhängig vom statischen Typ. Kein GC, kein automatisches null oder new, keine weak-Referenzen. Normale Funktions-/Scope-/Prozessfreigaben bleiben deterministisch.

## 5. Vollständiges Beispiel

```bjs
interface Printable {
    label(): string;
}
interface Measurable {
    area(): i32;
}
interface Shape extends Printable, Measurable {
    sides(): i32;
}
abstract class Figure implements Shape {
    protected n: i32;
    constructor(n: i32) { this.n = n; }
    abstract label(): string;
    abstract area(): i32;
    abstract sides(): i32;
}
final class Square extends Figure {
    constructor(n: i32) { super(n); }
    override label(): string { return "Square"; }
    final override area(): i32 { return this.n * this.n; }
    override sides(): i32 { return 4; }
}
class Triangle implements Shape {
    label(): string { return "Triangle"; }
    area(): i32 { return 6; }
    sides(): i32 { return 3; }
}
function show(s: Shape): void {
    print(s.label());
    print(s.area());
    print(s.sides());
}
function main(): i32 {
    let a: Shape = new Square(5);
    let b: Shape = new Triangle();
    let shapes: Shape[] = [];
    shapes.push(a);
    shapes.push(b);
    for(let i=0; i<shapes.length; i++) {
        show(shapes[i]);
    }
    print(a instanceof Figure);
    print(a instanceof Printable);
    print(b instanceof Square);
    let square = cast<Square>(a);
    let p: Printable = square;
    print(p == a);
    print(square.area());
    return 0;
}
```

Erwartete Ausgabe:

```text
Square
25
4
Triangle
6
3
true
true
false
true
25
```

Compiler aus Quellen bauen und Programm starten (Windows CMD, im Projektordner):

```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\oop-interfaces.bjs -o oop.exe
oop.exe
tests\smoke-native.cmd
```

Linux:

```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/oop-interfaces.bjs -o oop
./oop
./tests/smoke-native.sh
```

Normales Kompilieren läuft eigenständig ohne Python/Assembler/Linker. Nur zum einmaligen Bootstrap aus den Assembly-Quellen sind GNU Binutils und Shellwerkzeuge nötig. Der Windows-Test auf dem Anwendersystem bleibt erforderlich.

## 6. Private Compiler-/Runtime-Architektur

- Nominale Interface-ID im selben TCLASS-Typraum, aber eigenes Deklarationsflag. D_SIZE=240: +184 Interface-/Abstract-/Final-Flags, dynamischer Interface-Vektor +192/+200 und Anzahl +208; eigener Vertragsmethoden-Vektor +216/+224 und Anzahl +232. F-Record 112 B unverändert, abstract/final-Flags in +88. Transitive Interfacezugehörigkeit wird in Deklarationsreihenfolge dedupliziert. Interfacevertrag-Signaturen besitzen eindeutige globale Funktions-IDs, aber keine emittierten Funktionskörper.
- Klassen-Descriptor: unveränderter 24-B-Header, je Feld 16 B, VTable-Anzahl und relative Slot-Adressen. Neu anschließend u64 Anzahl der Nominaltyp-IDs, diese IDs (Klasse, Basiskette, Interfaceclosure), danach u64 Anzahl der Interfaceeinträge und je Eintrag 16 B (Vertrags-ID, vorzeichenbehafteter descriptorrelativer Offset zum konkreten Methodenlabel). Abstrakte, noch nicht implementierte Slots enthalten 0. Konkrete Klassen dürfen solche Slots nicht besitzen. Kein öffentliches FFI-ABI.
- bjs_interface_call (rcx Vertrags-ID, rdx Argumentanzahl) findet die Implementierung am dynamischen Descriptor und springt per Tail-Jump unter Erhalt des Argument-/Return-Layouts. bjs_type_is konsumiert eine besitzende temporäre Referenz und liefert bool; bjs_type_cast erhält den Griff auf Erfolg, sonst Trap 82. VTable-Dispatch prüft Nullslots. Drei neue Runtime-Exporte, keine neuen DLL-Imports. Linearer Metadaten-Lookup; keine künstliche feste Anzahl der Interfaces oder Slots.
- Die Implementierung ist vollständig x86-64 Assembly. Beide eingebetteten Runtime-Templates werden reproduzierbar regeneriert.

## 7. Offene OOP-Arbeit

Generics seit 0.0.18 (siehe GENERICS.md); Properties/Getter/Setter, allgemeine Forward-Typauflösung, nullable/Option, weak references, Destruktoren/RAII, Module und FFI. Mehrfach-Klassenvererbung ist ausdrücklich nicht Teil des Designs; mehrere Interfaces schon. String-Index bleibt lesend; Float-Literalregeln seit 0.0.20 erweitert. Keine automatische Flow-Typverfeinerung und keine Default-Interfacemethoden. Windows real noch abzunehmen. TESTREPORT.md fasst die durchgeführten Tests zusammen.

Aktualisierung 0.0.31: Details zu Überladung und aktuellen Signaturregeln in OVERLOADS.md. Historische Layoutangaben gelten für den jeweiligen damaligen Stand.
