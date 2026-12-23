# BitJS 0.0.15 – Vererbung, Polymorphismus und readonly

**0.0.17-Erweiterung:** Interfaces, abstract/final, instanceof und checked casts siehe OOP-INTERFACES.md; überschreibt die entsprechenden historischen Einschränkungen.

**0.0.16-Erweiterung:** Die Felddefaults sowie globale Bindungen sind in GLOBAL-BINDINGS.md normiert. Vererbungs- und Dispatch-Semantik bleibt erhalten.

Normativer Vertrag für 0.0.15-inheritance. Er erweitert CLASSES.md und OOP-ACCESS-STATIC.md; bei Widersprüchen gilt dieses Kapitel. Die bisherige Syntax bleibt bis auf die fünf neuen reservierten Wörter extends, super, virtual, override und readonly erhalten.

## 1. Vererbung und Referenztypen

`class B extends A { ... }` deklariert genau eine Basisklasse. A muss eine bereits vollständig deklarierte Klasse sein. Damit sind zirkuläre Vererbungsbeziehungen ausgeschlossen. Leere und mehrstufig abgeleitete Klassen sind erlaubt. Keine Mehrfach-Klassenvererbung. Instanzen sind weiterhin RC-Referenzen mit sizeof/alignof von 8 Byte; Structs und Arrays bleiben COW-Wertcontainer.

- Eine B-Instanz enthält alle Instanzfelder von A samt privaten Feldern, danach ihre eigenen Felder; die Basisfeldindizes und physischen Offsets bleiben identisch.
- Basismethoden arbeiten auf demselben Objekt, nicht auf einer abgeschnittenen Kopie. Zuweisung B → A, Argument, Return, Structfeld, Arrayelement und expliziter `cast<A>(b)` behalten Identität und dynamischen Typ.
- Kein impliziter oder ungeprüfter expliziter Downcast. Gleichheit/Ungleichheit zwischen statisch direkt oder indirekt verwandten Klassentypen vergleicht Objektidentität; unverwandte Typen sind ein Typfehler. Laufzeit-Typabfragen und checked casts seit 0.0.17 gemäß OOP-INTERFACES.md.
- Mutable Arrays bleiben invariant: B[] wird nicht A[]. Ein neu konstruiertes, explizit typisiertes A[]-Literal darf seit 0.0.20 B-Objekte über den gewöhnlichen sicheren Upcast enthalten (z.B. `let a:A[]=[new B()];`). Die Invarianz bereits bestehender Arrays und der bedingte Ausdruck bleiben unverändert.
- Felder und Methodennamen dürfen nicht verdeckt werden (auch keine privaten oder statischen geerbten Namen). Seit 0.0.31 ergänzen andere Parametersignaturen geerbte Methodengruppen; dieselbe Signatur erfordert korrektes override. Konstruktoren besitzen einen Sondernamensraum. Überladung seit 0.0.31 (OVERLOADS.md).

## 2. Konstruktoren und Initialisierung

Alle Basisfeldinitialisierer laufen vor den eigenen Feldinitialisierern, jeweils in Deklarationsfolge und genau einmal pro new. Es entsteht genau ein Objekt mit dynamischem Klassen-Descriptor. Wie seit 0.0.12 werden sämtliche Felder vor Auswertung der Konstruktorargumente und vor den Konstruktorkörpern initialisiert. Statische Felder sind davon unabhängig und laufen vor main einmal in Quellreihenfolge.

- Eigener Konstruktor: `constructor(n: i32) { super(n); ... }`. Ein explizites super(...) muss die erste Anweisung sein und ruft genau einmal den effektiven Basiskonstruktor auf. Bei einem Basiskonstruktor mit Argumenten ist dieser Aufruf Pflicht.
- Hat die Basis einen parameterlosen Konstruktor, wird er ohne explizites super() vor dem abgeleiteten Konstruktorkörper automatisch aufgerufen. Ist kein Basiskonstruktor vorhanden, ist ein explizites super() ein leerer Aufruf; super mit Argumenten ist dann ungültig.
- Fehlt ein eigener Konstruktor, übernimmt die abgeleitete Klasse die Signatur und Sichtbarkeit des nächsten vorhandenen Basiskonstruktors. Hat keine Klasse der Kette einen Konstruktor, gilt new B(). Die eigenen Felder werden trotzdem vollständig initialisiert.
- Konstruktoren sind nicht virtuell, nicht static und nicht readonly. Ein privater effektiver Basiskonstruktor verhindert extends; protected erlaubt die Verwendung durch Nachkommen, aber nicht new von außen, sofern die abgeleitete Klasse keinen öffentlichen Konstruktor deklariert.
- Bewusste Semantik: sämtliche Felder sind bei virtuellen Aufrufen aus Basiskonstruktoren bereits initialisiert; diese Aufrufe dispatchen zum tatsächlichen abgeleiteten Typ. Konstruktorlogik weiterer Klassen ist dabei noch nicht gelaufen. Die Sprache garantiert keine Invarianten, die erst im abgeleiteten Konstruktorkörper hergestellt werden.

## 3. Methoden und dynamischer Dispatch

`virtual f(n:i32):i32 { ... }` führt einen neuen virtuellen Slot ein. `override f(n:i32):i32 { ... }` ersetzt den geerbten Slot. Die Signaturen müssen abgesehen vom versteckten this exakt übereinstimmen: Parameterzahl, Parametertypen, Rückgabetyp. Die Sichtbarkeit darf nicht reduziert werden. Private und statische Methoden und Konstruktoren können weder virtual noch override sein. virtual+override ist unzulässig; override bleibt für weitere Nachkommen virtuell. Ohne virtual ist ein normaler Methodenaufruf direkt.

`super.f(...)` innerhalb einer abgeleiteten Instanzmethode oder eines Konstruktors ruft die nächste geerbte Implementierung **direkt** auf, ohne virtuellen Dispatch; Zugriffs- und Typsicherheit bleiben erhalten. super ist kein eigener Objektwert. Für geerbte Felder wird this.feld verwendet. Kein super in einer statischen Methode oder freien Funktion. Ein normaler virtueller Aufruf über this, eine Basistypvariable, einen Funktionsparameter, ein temporäres Ergebnis oder einen Container verwendet hingegen stets die dynamische Methode. Der deklarierte Typ bestimmt dabei, welche Namen und Signaturen sichtbar sind.

## 4. Zugriffsschutz und readonly

- public (auch ohne Modifikator): überall. private: nur die deklarierende Klasse. protected: auch deren direkte und indirekte Nachkommen, unabhängig vom dynamischen Typ des Receivers; die Regel ist lexikalisch, nicht die strengere C++-Receiver-Regel.
- Statische Mitglieder werden geerbt, aber nicht dupliziert. B.count und A.count bezeichnen denselben Prozess-Slot; nur über den Klassennamen zugänglich. Methoden ohne eigenen Namen werden entlang der Basiskette gefunden.
- readonly ist nur für Felder erlaubt. Instanzfeld: Initialisierung in der Deklaration (oder Default), direkte einfache Zuweisung an this.feld im eigenen deklarierenden Konstruktor ist ebenfalls erlaubt; auch mehrmals im selben Konstruktorkörper. Aliase, geerbte readonly-Felder, Compound-/Increment-Updates, Setter über andere Methoden und Zuweisung von außen sind verboten. Statische readonly-Felder werden ausschließlich im Feldinitialisierer gesetzt.
- readonly sperrt auch Mutationen in enthaltenen Wert-Structs und Arrays (Index, push/pop). Sobald eine Instanzreferenz verfolgt wird, entscheidet deren jeweilige Feldregel: Ein readonly Klassenfeld kann nicht neu gebunden werden, aber öffentliche veränderliche Felder oder Methoden des referenzierten Objekts bleiben benutzbar. Die bestehende const-Regel für benannte Wertcontainer gilt weiterhin.

## 5. Vollständiges Beispiel

```bjs
class Account {
    protected balance: i32;
    readonly currency: string = "EUR";
    private code: string = "internal";
    public static count: i32;
    constructor(start: i32) {
        this.balance = start;
        Account.count++;
    }
    virtual fee(): i32 { return 5; }
    total(): i32 { return this.balance - this.fee(); }
}
class PremiumAccount extends Account {
    private discount: i32 = 3;
    constructor(start: i32) {
        super(start);
    }
    override fee(): i32 { return super.fee() - this.discount; }
    deposit(amount: i32): void { this.balance += amount; }
}
class VIPAccount extends PremiumAccount {
    override fee(): i32 { return 0; }
}
function show(a: Account): void {
    print(a.total());
    print(a.currency);
}
function main(): i32 {
    let normal = new Account(100);
    let premium = new PremiumAccount(100);
    let vip = new VIPAccount(100);
    premium.deposit(20);
    let base: Account = premium;
    print(base == premium);
    show(normal);
    show(base);
    show(vip);
    print(PremiumAccount.count);
    let accounts: Account[] = [];
    accounts.push(normal);
    accounts.push(premium);
    accounts.push(vip);
    for(let i=0; i<accounts.length; i++) {
        print(accounts[i].fee());
    }
    return 0;
}
```

Ausgabe:
```text
true
95
EUR
118
EUR
100
EUR
3
5
2
0
```

Die Referenz base bleibt auf der PremiumAccount-Instanz. Account.total() ist direkt, ruft aber virtuell this.fee() auf; 118 ergibt sich aus 120 minus der überschriebenen Gebühr 2. VIPAccount erbt den Konstruktor und überschreibt die Gebühr erneut. Im Account[] werden alle drei dynamischen Klassen ohne Objektkopie verwendet.

Windows (CMD):
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\oop-inheritance.bjs -o oop.exe
oop.exe
tests\smoke-native.cmd
```

Linux:
```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/oop-inheritance.bjs -o oop
./oop
./tests/smoke-native.sh
```

Bei Verwendung des Binärarchivs entfallen die Buildskripte; bitjs.exe bzw. ./bitjs liegt direkt im entpackten Verzeichnis. Python oder externe Tools sind bei normaler .bjs-Kompilation nicht erforderlich.

## 6. Ownership und Zyklen

Upcasts behalten dieselbe owned Referenz ohne Konvertierungsallokation, Slicing oder zusätzlichen Refcount. Jeder neue Eigentümer erhält genau die bisherige RC-Transfer-/Retain-Regel. Wegen der Untertypbeziehungen kann ein vormals azyklischer Feldtypgraph tatsächlich zyklische Referenzen aufnehmen. Ein Runtime-Guard verhindert deshalb das Bilden starker Besitzzyklen: Bei Zuweisung/Array-Push eines Aggregats entlang eines Klassenpfades sucht die Runtime im RHS-Graphen nach einem Klassenobjekt dieses Pfades. Bei Treffer Abbruch mit Status 81 und "cyclic class ownership is not supported", bevor die neue Kante eingefügt wird. Shared DAGs bleiben zulässig. Keine Weak References, kein GC und keine null-Referenz. Fehlerschluss räumt der normale OS-Prozessabschluss auf, keine Ausnahmebehandlung.

Die Suche traversiert Records und Arrays rekursiv, markiert besuchte Knoten vorübergehend im ungenutzten Signbit des positiven RC-Zählers und löscht die Markierungen bei einer zweiten Traversierung. Es gibt keine Benutzeraufrufe und keine Heap-Allokation während dieser Markierung. Pro Prüfung linear in erreichbaren Knoten/Kanten; Prüfen mehrerer Klassen-Vorfahren kann denselben Graphen mehrfach besuchen. Tatsächlicher Stack und Speicher begrenzen tiefe Graphen (wie auch rekursive Freigabe); noch kein iterativer Release/GC und keine Threads. Feldtypen müssen weiterhin vorher deklariert sein, d.h. direkte Self-Typen und gegenseitige Vorwärtsdeklarationen sind noch nicht verfügbar.

## 7. Implementierungsdetails (privates ABI)

- src/core.s / lexer.s: fünf reservierte Schlüsselwörter; Flags virtual=16, override=32, readonly=64 zusätzlich zu bisherigen Visibility/Static-Bits.
- D_SIZE=184: Basisdeklarationspointer +152; virtuelle Tabelle als dynamischer Vektor +160/+168, Slotanzahl +176. Basisklasse erhält keine Änderungen beim Ableiten. Felder werden als M_SIZE=64-Präfix kopiert, deklarierender Owner +48 und Feldinitialisierer-Label +40 bleiben erhalten. Initialisierer werden jetzt pro Feld als getrennte interne Routinen generiert, vom Klassenallocator in Basis→abgeleitet-Reihenfolge aufgerufen; danach bjs_record_new wie bisher.
- F_SIZE=112: Slotnummer **plus eins** an +96 (0 = direkter Call). Zweipassige Signaturregistrierung prüft overrides vor Emission des Descriptors und kompiliert anschließend die Bodies. this hat weiterhin den ersten 16-Byte-Argumentslot. Memberlookup und Subtypprüfung traversieren die Basiskette; Vektoren wachsen dynamisch.
- Runtime-Descriptor einer Klasse: bisheriger 24-B-Header (Payloadgröße, Feldzahl, Alignment/Bit7), anschließend pro Instanzfeld 16 B (Offset, Storage-Tag/Breite); neu danach u64 VTable-Slotzahl und pro Slot ein vorzeichenbehafteter 64-Bit-Offset vom Descriptor zur Methodenadresse. Keine Zeigerrelocation beim Laden nötig. Structdescriptor unverändert. Dieses Layout ist kein öffentliches FFI-ABI.
- Der Compiler setzt rcx=Slotindex, rdx=Gesamtargumentzahl und call bjs_virtual_call. Die Runtime liest den Receiver aus dem Stack, holt dessen dynamischen Descriptor und springt per indirektem Tail-Jump auf die Implementierung; das ursprüngliche Call-Return und alle Argumente bleiben unverändert. super.method nutzt den normalen direkten .LF-Aufruf. Ein neuer Runtime-Export, beide Runtime-Templates reproduzierbar aktualisiert.
- src/arrays.s und runtime/path.s prüfen readonly-Pfade und transportieren den RHS-Storage-Tag im oberen Byte der Path-Flags zur Zyklusprüfung; RC/COW-Lifetime und normale statische Felder unverändert. Runtime-DFS in runtime/record.s.
- Alle neuen produktiven Routinen in handgeschriebenem x86-64 Assembly, keine neuen DLL-Imports, kein Python, kein externer Assembler/Linker beim Übersetzen von Programmen.

## 8. Verbleibende OOP-Arbeit

Seit 0.0.17 umgesetzt: Interfaces/implements, abstract/final, Laufzeit-Typprüfung und sichere Downcasts. Offen: Properties/Getter/Setter, Generics, forward/self-Referenzen, null/Option, weak/GC oder anderes ausgebautes Lifetime-Modell, Destruktoren sowie Modul-/FFI-ABI. Keine vollständige C++-/Java-/C#-Semantik behauptet. Tests und Plattformabnahme siehe TESTREPORT.md.

Aktualisierung 0.0.31: Details zu Überladung und aktuellen Signaturregeln in OVERLOADS.md. Historische Layoutangaben gelten für den jeweiligen damaligen Stand.
