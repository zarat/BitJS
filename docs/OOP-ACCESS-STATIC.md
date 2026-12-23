# BitJS 0.0.14 – Zugriffsschutz und statische Klassenmitglieder

**0.0.16-Erweiterung:** Globale Variablen teilen die statischen Slots und Initialisierungsreihenfolge; Defaultregeln für Enums, Structs und feste Arrays wurden erweitert. Siehe GLOBAL-BINDINGS.md. Angaben zum älteren Featurestand sind historisch.

**Historischer Vertrag 0.0.14**, in 0.0.15 durch OOP-INHERITANCE.md erweitert. protected umfasst jetzt Nachkommen; geerbte static-Member werden geteilt. Die folgenden Aussagen, die Vererbung oder readonly noch als offen bezeichnen, gelten nur für 0.0.14. Beide Plattformen für 0.0.14 vom Anwender bestätigt.

## 1. Neue Sprachfunktionalität

Klassen erhalten die Schlüsselwörter public, private, protected und static. Sie sind im gesamten Quelltext reserviert. Member ohne Sichtbarkeitsmodifikator bleiben wie bisher public. Structs, Enums und freie Funktionen erhalten keine Klassenmodifikatoren.

| Deklaration | Bedeutung |
|---|---|
| public | Zugriff aus jedem Kontext |
| private | Zugriff ausschließlich aus Instanz- oder statischen Methoden bzw. Konstruktoren derselben deklarierenden Klasse |
| protected | Derzeit dieselbe Zugriffskontrolle wie private; Nachkommenzugriff folgt mit Vererbung |
| static | Klassenweiter Speicher bzw. Methode ohne versteckten this-Parameter |

Sichtbarkeit und static sind kombinierbar und dürfen in beliebiger Reihenfolge stehen; höchstens ein Sichtbarkeitsmodifikator und ein static. Doppelte und widersprüchliche Modifikatoren sind Compilefehler. Feld- und Methodennamen teilen einen Namensraum innerhalb der Klasse; derselbe Name kann nicht zugleich ein statischer und ein Instanzmember sein. Überladung seit 0.0.31 (OVERLOADS.md). Felder bleiben vor Methoden/Konstruktoren zu deklarieren. Namen lokaler Bindungen verdecken wie bisher nominale Typnamen.

## 2. Instanz- und Klassenzugriff

- Instanzfelder und Instanzmethoden werden über obj.field / obj.method(...) angesprochen. Statische Member ausschließlich über ClassName.field / ClassName.method(...). Falsche Empfängerart ist ein Compilefehler, nicht stillschweigende Umleitung. 
- Der Zugriffsschutz wird beim Kompilieren aller Feldpfade und Aufrufe geprüft, auch bei temporären Objekten, Array-/Structpfaden, +=, ++, push/pop, Konstruktion, statischem Zugriff und Zugriff aus einer fremden Klasse.
- Die deklarierende Klasse darf private/protected Member **auch auf anderen Instanzen dieser Klasse** verwenden. Statische Methoden derselben Klasse dürfen private Instanzmember über eine explizite Instanz und private statische Member über den Klassennamen nutzen.
- Private und geschützte Konstruktoren erlauben kontrollierte Fabrikmethoden. new ClassName(...) außerhalb der deklarierenden Klasse wird abgelehnt. Kein statischer Konstruktor; ein nicht deklarierter Konstruktor bleibt öffentlich und parameterlos.
- Eine statische Methode erhält kein this. Jeder Zugriff auf this in einer statischen Methode ist ein Fehler. Statische Methoden nehmen typisierte Argumente und besitzen dieselben Rückgabe-, Ownership- und Kontrollflussregeln wie normale Funktionen. Signaturen aller Klassenmethoden werden vor ihren Körpern registriert, daher auch gegenseitige Aufrufe und direkte Rekursion.
- Keine implizite Namensauflösung auf Klassenmember: auch innerhalb einer Klasse ist ClassName.member oder this.member bzw. ein expliziter Objektwert nötig.

## 3. Statische Felder und Initialisierung

Statische Felder besitzen jeweils einen Prozess-Lifetime-Slot, unabhängig von der Anzahl der Instanzen. Ihr Typ ist ein konkreter, nicht-void Typ. Defaultwerte entsprechen Instanzfeld-Defaults: Integer/Float/Bool/Char nullwertig, string leer, dynamisches Array leer. Enum/Struct/festes Array/Klassenreferenz benötigen einen expliziten Initialisierer. Die bereits bestehenden nominalen Typregeln gelten auch hier.

Alle statischen Felder aller Klassen werden **genau einmal vor main**, in Quelltext-Deklarationsreihenfolge initialisiert, auch wenn niemals eine Instanz der Klasse erstellt wird. Instanzfelder werden wie zuvor erst bei new in Instanzfeldreihenfolge ausgewertet; die statischen Initialisierer werden dabei übersprungen. Statische Felder sind mutabel. Lesen, Zuweisung, Compound- und direkte Präfix-/Postfixupdates, Array-/Structpfade, push/pop und Klassenreferenzen nutzen die bestehenden Typ-, Ownership- und COW-Regeln.

Initialisierer dürfen vorher deklarierte Funktionen und Klassen verwenden. Die gerade deklarierte Klasse wird erst nach Abschluss ihrer Felddeklarationen sichtbar. Daher sind eigene Klassentypen/Fabrikmethoden und Zugriffe auf eigene statische Felder in Feldinitialisierern **noch nicht** erlaubt; in Methodenkörpern sind diese Zugriffe möglich. Dies hält die Initialisierungsabhängigkeiten azyklisch, bis eine gesonderte mehrphasige Modul-/Typinitialisierung implementiert ist. Ebenso bleiben nicht vollständig deklarierte Typen in Feldern unzulässig.

Beim normalen Programmende werden statische owned Werte in umgekehrter Deklarationsreihenfolge freigegeben, danach der statische Speicher. Der Rückgabewert von main bleibt erhalten. Die bestehenden Live-Zähler prüfen anschließend leere managed Heaps. Kein Exception-Unwinding bei fatalen Runtimefehlern. Allgemeine freie globale Variablen oder thread-lokale Statics sind nicht neu eingeführt.

## 4. Beispiel: gekapseltes Konto und Fabrikmethode

```bjs
class Account {
    private balance: i64;
    private static opened: i64;
    public static history: string[] = ["start"];

    private constructor(initial: i64) {
        this.balance = initial;
        Account.opened++;
        Account.history.push("opened");
    }

    public static open(initial: i64): Account {
        return new Account(initial);
    }

    public deposit(amount: i64): void {
        this.balance += amount;
    }

    public getBalance(): i64 {
        return this.balance;
    }

    public static count(): i64 {
        return Account.opened;
    }
}

function main(): i32 {
    let a = Account.open(100);
    let b = Account.open(50);
    a.deposit(25);
    print(a.getBalance());
    print(b.getBalance());
    print(Account.count());
    print(Account.history.length);
    let snapshot = Account.history;
    Account.history[0] = "changed";
    print(snapshot[0]);
    print(Account.history[0]);
    return 0;
}
```

Erwartete Ausgabe: 125, 50, 2, 3, start, changed (jeweils eine Zeile).

Folgende Ausdrücke sind außerhalb der Klasse Compilefehler: a.balance, Account.opened, new Account(5), a.count(), Account.getBalance(). Das öffentliche history-Array dagegen hat Wertsemantik; das Kopieren und Ändern trennt den Wertcontainer per COW.

## 5. Private Compiler-/Runtime-ABI

- Lexer: vier neue Keyword-Tokens. Memberflags: private 1, protected 2, static 4, explicit public 8; Null = öffentlich. Zugriff im Frontend anhand current_class und des deklarierenden Owners geprüft. Leer bei gewöhnlichen Structs/Enums.
- D record jetzt 160 B (vorher 128), weiterhin stabil in der Compiler-Arena. +128/+136: Vektor stabiler Static-Member-Pointer, +144 Anzahl. Instanz-Membervektor bleibt separat; M record 64 B (vorher 32), +32 Flags. F record (96 B) +88 Flags; bei statischen Methoden kein versteckter this-Slot.
- Static-Memberrecord enthält Typ +16, negative Slotkodierung +24 (−(Byteoffset+16)), Flags +32 und Initialisierungslabel +40. Die +20 Const-Eigenschaft ist null. Ein globaler dynamischer Vektor referenziert die stabilen Static-Records in Quellreihenfolge. Gewöhnliche Local-Frame-Slots sind positiv; gemeinsame Compileremitter load_slot/store_slot verzweigen bei negativen Slots auf neue statische Runtime-Helfer. Damit auch Compound- und COW-Pfadoperationen unverändert.
- Pro statischem Feld wird eine Initialisierungsroutine ausgegeben. Ein Sprung überspringt diese Routine im Instanz-Feldinitialisierer. Hat ein Programm statische Felder, verweist bjs_main auf einen generierten Wrapper. Er allokiert die statischen Slots, ruft Initialisierer, dann die eigentliche main auf, speichert deren Ergebnis, droppt managed Slots rückwärts und gibt den Speicher frei. Ohne statische Felder bleibt bjs_main direkt auf der eigentlichen main.
- Die Runtime hält Pointer und Größe in BSS; statische Werte liegen in eigener RW/NX-OS-Allokation mit 16 Bytes pro Slot (beide ABI-Wörter, breite Integer eingeschlossen). bjs_static_alloc/load/store/free sind vier neue Runtime-Exporte (87 insgesamt), Speicherfehler Status 81. x86-64 Encoder: neues movabs rcx,imm64; Slotoffset als checked 64-Bit-Wert. PE-/ELF-Runtime mit normaler NX-Speicherverwaltung. Klassendeskriptoren und die Objekt-/Arrayheader bleiben unverändert; Statics werden nicht in die Instanzpayload aufgenommen. Runtime-Templates wurden neu erzeugt.
- Keine neue Implementierungssprache, keine externen Buildwerkzeuge oder Python zur gewöhnlichen Kompilation. Quellbootstrap weiterhin GNU Binutils.

## 6. Build und Test

Windows CMD:
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\oop-access-static.bjs -o oop.exe
oop.exe
tests\smoke-native.cmd
```

Linux:
```bash
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/oop-access-static.bjs -o oop
./oop
./tests/smoke-native.sh
```

Das Binärpaket benötigt für gewöhnliche Kompilation keine Build-Werkzeuge. Erwartete Ausgabe im Projekt: examples/EXPECTED-OOP-ACCESS-STATIC.txt.

## 7. Nächste OOP-Meilensteine

readonly, Basisklassen/extends, geschützter Zugriff in Nachkommen, virtuelle/override-Methoden und dynamischer Dispatch; anschließend Interfaces, abstrakte Klassen, Generics, weiterer Objekt-Lifetime-Ausbau. Kein Mehrfacherbe, kein GC, keine zyklischen Heap-Objektgraphen in diesem Release. Keine reale Windows-Abnahme der neuen Version im Testsystem. Windows-Grundfunktion von 0.0.13 wurde vom Anwender am 20.12.2026 bestätigt.


**Aktualisierung 0.0.22:** DECLARATIONS.md ist normativ und ersetzt ältere Reihenfolgeregeln für freie Funktionen und reine Struct-/Enum-Typen. Klassen-/Interface-Layouts und direkte globale Bindungen bleiben geordnet.

Aktualisierung 0.0.31: Details zu Überladung und aktuellen Signaturregeln in OVERLOADS.md. Historische Layoutangaben gelten für den jeweiligen damaligen Stand.
