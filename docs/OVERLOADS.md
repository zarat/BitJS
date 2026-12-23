# BitJS 0.0.31 – Funktions-, Methoden- und Konstruktorüberladung

Stand 22.12.2026. Normative Ergänzung der Sprachspezifikation und des
Sprachhandbuchs. Die native CLI, die beiden Zielformate und der bisherige
Ownership-Vertrag bleiben bestehen. Die explizite Funktion main() bleibt Pflicht.

## Deklaration und statische Auswahl

Mehrere freie nicht-generische Funktionen im gleichen Modul, Methoden eines
Typs und Konstruktoren einer Klasse dürfen denselben Namen mit unterschiedlichen
Folgen konkreter Parametertypen besitzen. Die Zahl der Parameter darf variieren.
Parameternamen, Rückgabetyp, Typaliasnamen und Sichtbarkeit unterscheiden keine
Signaturen. Zwei Deklarationen gleicher Signatur sind Fehler, auch wenn sie
verschiedene Rückgabetypen haben. Statische Methoden und Instanzmethoden mit
demselben Namen dürfen nicht gemischt werden. Feld-/Methoden-Namenskollisionen
bleiben verboten. main des Eingabemoduls ist nicht überladbar.

```typescript
function add(a: i32, b: i32): i32 { return a + b; }
function add(a: f64, b: f64): f64 { return a + b; }
function add(a: string, b: string): string { return a + b; }

function main(): void {
    print(add(10, 20));       // 30
    print(add(1.5, 2.5));     // 4.000000
    print(add("Bit", "JS"));  // BitJS
}
```

Freie konkrete Funktionen dürfen weiterhin vor ihrer Deklaration aufgerufen
werden. Alle Körper werden weiterhin geprüft, auch wenn sie nicht aufgerufen
werden. Eine Gruppe exportierter Funktionen ist über benannten Modulimport
einschließlich Alias als Ganzes verfügbar. Die Deklarationen müssen demselben
Modul gehören und einheitlich exportiert oder nicht exportiert sein; kollidierende
Imports bilden nicht automatisch eine neue Gruppe.

### Auflösung von Aufrufen

Ein einziger verfügbarer Funktionsrecord ohne geerbte Gruppe benutzt den
bisherigen Aufrufpfad mit kontextueller Literaltypisierung.
Bei einer Überladungsgruppe werden die Argumente ohne formalen Zieltyp genau
einmal, von links nach rechts, ausgewertet. Für die Kandidaten mit passender
Arität bewertet der Compiler die statischen Typen:

| Kosten pro Argument | Zulässige Konversion |
|---:|---|
| 0 | Identischer Typ, einschließlich Alias auf identischen Typ |
| 1 | Verlustfreie Integer-Erweiterung, zulässige Klassen-/Interface-Upcasts, kompatible feste → dynamische Arraytypen |
| 2 | Repräsentierbare, nicht explizit suffixierte vorzeichenbehaftete Integer-Literale (i32/i64-Literalmetadaten), wenn reguläre Konversion nicht möglich |
| ausgeschlossen | Andere Konversionen, unpassende Arität oder Literal außerhalb des Zielbereichs |

Kosten werden **summiert**. Genau ein Kandidat mit den geringsten Gesamtkosten
ist erforderlich. Bei Gleichstand ist der Aufruf mehrdeutig; die
Deklarationsreihenfolge, der erwartete Rückgabetyp und die Laufzeitklasse der
Argumente entscheiden nicht. Es gibt keine zusätzliche Rangfolge anhand der
Distanz in der Vererbung oder des Abstandes der Integer-Breiten. Beispiel:
f(i64) und f(i128) sind für das Literal 1 gleichwertig, weil 1 zunächst i32 ist.
f(1i64) wählt f(i64). Existiert f(i32), hat diese Signatur Vorrang für f(1).
Zugriffsrechte werden bei der gewählten Signatur geprüft; ein privater Treffer
wird nicht zugunsten einer schlechteren öffentlichen Signatur übersprungen.

Bei mehreren Signaturen müssen Array- und Floatargumente zunächst selbst
typisierbar sein. Ein unsuffigiertes Floatliteral erhält f64; für f32 ein
explizit typisiertes Argument, den f-Suffix oder cast<f32> benutzen. Ein leeres
Arrayliteral benötigt eine typisierte Bindung, z. B. let a: u8[] = []; f(a).
Ein nichtleeres Arrayliteral wird zunächst wie ein eigenständiges Literal
typisiert; für ein u8[]-Argument ist daher ggf. eine typisierte Bindung nötig.
Die bisherige kontextuelle Typisierung beim einzelnen Kandidaten bleibt erhalten.

## Klassen, Konstruktoren und Interfaces

```typescript
class Person {
    private name: string;
    private age: i32;

    constructor(name: string) {
        this.name = name;
    }

    constructor(name: string, age: i32) {
        this.name = name;
        this.age = age;
    }

    public describe(): string {
        return this.name;
    }

    public describe(prefix: string): string {
        return prefix + this.name;
    }
}

function main(): void {
    let a = new Person("Nadine");
    let b = new Person("Manuel", 42);
    print(a.describe());
    print(b.describe("Hallo "));
}
```

Die Standardinitialisierung der Felder bleibt unverändert. new und super(...)
wählen den passenden Konstruktor; ein impliziter Basiskonstruktor benötigt
weiterhin eine zugängliche parameterlose Signatur. Konstruktoren werden nicht
vererbt. Instanz- und statische Methoden dürfen unterschiedliche Signaturen
des gleichen Namens innerhalb ihrer jeweiligen Kategorie besitzen.
Eine neue Signatur in der abgeleiteten Klasse ergänzt die geerbte Gruppe,
eine identische Signatur muss die bisherigen override-Regeln erfüllen.
Ein neuer virtueller Methodenkandidat erhält einen eigenen Slot; ein gültiges
override benutzt den Slot der exakt passenden Signatur. Aufrufe über Basistypen
wählen nur die diesem statischen Typ bekannten Kandidaten. Dynamischer
Dispatch findet erst nach dieser statischen Wahl statt. super.method(...)
benutzt die gewählte Implementierung der Basisklasse.

Interfaces dürfen mehrere Vertragsmethoden gleichen Namens, aber verschiedener
Signatur enthalten. Die Klasse muss jede geforderte Signatur mit passender
Sichtbarkeit und passendem Rückgabetyp implementieren (oder den bisherigen
Regeln für abstrakte Klassen entsprechen). Ein geerbter Interface-Vertrag aus
einer kompatiblen Gruppe funktioniert. Mehrere unterschiedliche gleichnamige
Vertragsgruppen verschiedener Elterninterfaces werden noch nicht automatisch
vereinigt; Konflikte werden abgelehnt, sofern das Kind sie nicht vollständig
und kompatibel deklariert.

Generische Klassen können Methoden/Konstruktoren überladen. Nach konkreter
Spezialisierung gelten die gleichen Signatur- und Duplikatregeln. Mehrere
generische freie Funktionsvorlagen gleichen Namens sind nicht implementiert.
Auch optionale/benannte Parameter, Defaultparameter, Variadics, Überladung
eigener Methodentypparameter und automatische Generic-Inferenz bleiben offen.

## Implementierung

- Die bestehende Hash-Tabelle verweist pro kanonischem Namen/Owner auf einen
  stabilen Gruppenrecord. F_NEXT verkettet weitere Records, F_BASE_GROUP die
  Basisklassengruppe; F_SIZE beträgt 176 Bytes. Die Quellheaderidentität
  unterscheidet Deklarationen in beiden Parserpässen.
- src/overloads.s implementiert Gruppen, Signaturvergleich, verlustfreie
  Typrelationen, Kostenwahl und Aufrufargument-Vektor; src/declarations.s,
  statements.s, expressions.s, records.s und modules.s integrieren die
  Auflösung in vorhandene Deklarations-, Call-, OOP- und Modulpfade.
- Die Argumente werden im bestehenden ABI-Format gestaged; das neue
  Compiler-Vector hält die statischen Typen und Integerliteralmetadaten.
  Widening auf 128 Bit wird bei Auswahl im vorhandenen Argumentbereich
  korrigiert (zusätzliche rsp+disp32-Encodings).
- Überladene freie Aufrufe erzeugen die konkrete Funktions-ID als Callziel;
  Methoden verwenden die alte direkte/virtuelle/Interface-Aufrufkonvention.
  Einparameter-O1-Registercalls entnehmen den bereits einmal ausgewerteten
  Wert aus dem Staging. Keine Runtime-Signaturtabellen oder Runtime-Suche.
  Dies bedeutet nicht, dass jeder neue Call dieselbe Instruktionszahl wie ein
  nicht überladener Call hat. Die bisherigen Sicherheits- und Ownershipregeln
  gelten unverändert.
- Keine Änderung am Runtime-Linker, kein neues Laufzeitprofil, kein Python
  oder externer Assembler/Linker zur normalen Übersetzung.

## Reproduktion

Windows CMD:
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
tests\smoke-native.cmd
bin\bitjs.exe examples\overloads.bjs -O0 -o overloads-O0.exe
bin\bitjs.exe examples\overloads.bjs -O1 -o overloads-O1.exe
overloads-O0.exe
overloads-O1.exe
```

Linux x86-64:
```sh
chmod +x tools/*.sh tests/*.sh
./tools/build-native.sh
./bin/bitjs --version
./tests/smoke-native.sh
./bin/bitjs examples/overloads.bjs -O0 -o overloads-O0
./bin/bitjs examples/overloads.bjs -O1 -o overloads-O1
./overloads-O0
./overloads-O1
```

Beide Ausgaben müssen examples/EXPECTED-OVERLOADS.txt entsprechen.
Die optionalen Entwicklertests (Python 3) sind in tests/test_overloads.py.
Prüfstand: Linux real, Windows PE-Cross-Build und PE-Maschinencodes auf Linux
mit Win64-API-Mocks; Windows-Quellbootstrap und echter Windows-Loaderlauf
von 0.0.31 müssen noch auf Windows bestätigt werden. 0.0.30 hat der Anwender
mit beiden Smoke-Suiten und genau den erwarteten Größen bestätigt.
