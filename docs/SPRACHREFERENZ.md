# BitJS – Sprachhandbuch und Referenz

**Version 0.0.31-overloads · 22. Dezember 2026 · x86-64**  
Stand der tatsächlich implementierten Sprache, nicht der geplanten Sprache.

## Inhalt

1. [Einführung und Installation](#1-einführung-und-installation)
2. [Erstes Programm und Syntax](#2-erstes-programm-und-syntax)
3. [Variablen, Konstanten und Gültigkeit](#3-variablen-konstanten-und-gültigkeit)
4. [Datentypen und Literale](#4-datentypen-und-literale)
5. [Typkonvertierungen](#5-typkonvertierungen)
6. [Operatoren](#6-operatoren)
7. [Kontrollstrukturen](#7-kontrollstrukturen)
8. [Funktionen](#8-funktionen)
9. [Strings und Unicode](#9-strings-und-unicode)
10. [Eingabe und Ausgabe](#10-eingabe-und-ausgabe)
11. [Vollständige Beispielprogramme](#11-vollständige-beispielprogramme)
12. [Compiler-Kommandozeile](#12-compiler-kommandozeile)
13. [Fehler, Grenzen und offene Funktionen](#13-fehler-grenzen-und-offene-funktionen)
14. [Kompakte Grammatik](#14-kompakte-grammatik)
15. [Quellen und Verifikation](#15-quellen-und-verifikation)
16. [Feste typisierte Arrays](#16-feste-typisierte-arrays)
17. [Dynamische Arrays und Split](#17-dynamische-arrays-und-split)
18. [Structs und Enums](#18-structs-und-enums)
19. [Verschachtelte Aggregate](#19-verschachtelte-aggregate)
20. [Klassen und Referenzsemantik](#20-klassen-und-referenzsemantik)
21. Dynamische Compilerarchitektur
22. Zugriffsschutz und statische Mitglieder
23. Vererbung und Polymorphismus
24. Globale Bindungen und Standardwerte
25. [Interfaces, abstract/final und sichere Casts](#25-interfaces-abstractfinal-und-sichere-casts-0017)
26. [Generics](#26-generics-0018)
27. [Module, Import und Export](#27-module-import-und-export-0019)
28. [Qualitätsrelease und Benchmark-Suite](#28-qualitätsrelease-und-benchmark-suite-0020)
29. [Optimierungsstufen und Array-Fastpath](#29-optimierungsstufen-und-array-fastpath-0021)
30. [Deklarationspass und Symbolindizes](#30-deklarationspass-und-symbolindizes-0022)
31. [Typisierte Hybrid-IR](#31-typisierte-hybrid-ir-0023)
32. [Constant Folding und lokale DCE](#32-constant-folding-und-lokale-dce-0024)

33. [Registerallokation und Stack-Slot-Wiederverwendung](#33-registerallokation-und-stack-slot-wiederverwendung-0025)

34. [Skalare Codegenerierung](#34-skalare-codegenerierung-0026)

35. [XMM-Gleitkommaoptimierung](#35-xmm-gleitkommaoptimierung-0027)

36. [Funktionsaufrufe und Inlining](#36-funktionsaufrufe-und-inlining-0028)

## 1. Einführung und Installation

BitJS ist eine nativ kompilierte, statisch typisierte, objektorientiert ausgerichtete Sprache im Aufbau. Ihre Syntax orientiert sich an JavaScript/TypeScript, ihre festen Datentypen und ihre direkte Maschinencodeerzeugung eher an Systemsprachen. BitJS ist **kein JavaScript-Dialekt mit Kompatibilitätsversprechen** und besitzt weder eine JavaScript-Engine noch die JavaScript-Standardbibliothek.

Der Compiler, sein Backend und die Runtime sind handgeschriebenes x86-64-Assembly. Ein bereits gebauter `bitjs` bzw. `bitjs.exe` liest eine `.bjs`-Wurzeldatei sowie deren Imports und erzeugt direkt eine ausführbare ELF64- oder PE32+-Datei. Die benötigte Runtime ist im Compiler eingebettet. Es werden keine externen Buildwerkzeuge aufgerufen.

### 1.1 Windows (64 Bit)

**Mit fertigem Compiler:** vollständiges Binärarchiv entpacken und im entpackten Verzeichnis ausführen:

```cmd
bitjs.exe --version
bitjs.exe examples\hello.bjs -o hello.exe
hello.exe
```

**Aus vollständigem Quellcode:** im Wurzelverzeichnis des entpackten Projekts (`bitjs`, mit `tools` und `examples`):

```cmd
where as.exe && where ld.exe && where dlltool.exe
as --version
ld -V
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\hello.bjs -o hello.exe
hello.exe
```

GNU Binutils für x86_64-w64-mingw32 müssen beim einmaligen Compiler-Bau im PATH liegen (z. B. MinGW64). Dein bereits geprüfter MinGW64-Pfad ist `C:\chroot\msys64\mingw64\bin`; falls nötig in CMD setzen:

```cmd
set "PATH=C:\chroot\msys64\mingw64\bin;%PATH%"
```

### 1.2 Linux (x86-64)

**Mit fertigem Compiler:**

```bash
chmod +x bitjs
./bitjs --version
./bitjs examples/hello.bjs -o hello
./hello
```

**Aus vollständigem Quellcode:**

```bash
command -v as ld
as --version
ld -V
chmod +x tools/*.sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/hello.bjs -o hello
./hello
```

Für diesen Quellbootstrap sind GNU Binutils mit ELF64- und PE32+-Unterstützung (oder entsprechende Cross-Binutils) erforderlich. Der reguläre Compiler benötigt danach weder Python noch Binutils, C-Compiler, Shellskripte oder zusätzliche Runtime-Dateien. Die erzeugten Programme benötigen natürlich das passende Betriebssystem und eine x86-64-CPU.

**Teststatus:** Linux-Ausführung ist geprüft. Windows-PE-Ausgaben sind strukturell geprüft; der Windows-Compiler 0.0.6 wurde vom Anwender gebaut und gestartet, eine damit generierte Anwendung wurde aber vom Loader abgewiesen. Version 0.0.7 korrigiert das PE-Layout. Der Anwender hat die Grundfunktion von 0.0.7 auf Linux und Windows bestätigt. Auch 0.0.8 wurde vom Anwender als funktionierend gemeldet. Version 0.0.13 wurde vom Anwender unter Windows getestet und als funktionierend bestätigt. Version 0.0.14 wurde vom Anwender unter Windows und Linux mit Quellbootstrap und Konto-Beispiel bestätigt. Version 0.0.18 muss auf echtem Windows erneut getestet werden. Keine Antivirus-Freigabe oder Produktionsreife zugesichert.

## 2. Erstes Programm und Syntax

Speichere dieses Programm als `hello.bjs` (UTF-8):

```bjs
function main(): i32 {
    print("Hallo, Welt!");
    return 0;
}
```

Ausgabe: `Hallo, Welt!` gefolgt von einem Zeilenumbruch. `return 0;` signalisiert erfolgreiches Programmende.

- Eine Kompilation startet bei einer Quelldatei mit Endung `.bjs` und lädt seit 0.0.19 automatisch deren Imports.
- In der Wurzeldatei muss genau eine parameterlose Funktion `main` existieren; Rückgabetyp `i32`, `i64` oder `void`.
- Bezeichner bestehen aus ASCII-Buchstaben, Unterstrichen und (nach dem ersten Zeichen) Ziffern. Groß-/Kleinschreibung ist relevant.
- Anweisungen wie Variablendeklarationen, Zuweisungen, Aufrufe und `return` brauchen ein Semikolon. Funktions- und Kontrollblöcke stehen in `{ }`.
- Kommentare: `//` bis Zeilenende und `/* ... */` über mehrere Zeilen; Blockkommentare sind nicht verschachtelbar.
- Die Quelle muss gültiges UTF-8 sein und darf keine rohen NUL-Bytes enthalten. In einem Stringliteral ist der Escape `\0` erlaubt.
- Auf oberster Ebene stehen Funktionen, Typdeklarationen und seit 0.0.16 globale let/const-Bindungen; keine frei stehenden ausführbaren Anweisungen. Imports stehen vor Deklarationen; export markiert öffentliche Modulnamen (Kapitel 27).

## 3. Variablen, Konstanten und Gültigkeit

```bjs
function main(): i32 {
    let age: i32 = 25;     // expliziter Typ, veraenderbar
    let score = 10;        // Typinferenz: i32
    const name = "Ada";   // Typinferenz: string, nicht zuweisbar
    age += 1;
    score = score * 2;
    print(`${name}: ${age}, ${score}`);
    {
        let score = 99;   // eigener lexikalischer Scope
        print(score);
    }
    print(score);
    return 0;
}
```

Ausgabe:

```text
Ada: 26, 20
99
20
```

`let name[: Typ] = Ausdruck;` erzeugt eine veränderbare lokale oder globale Bindung. `const` verhindert spätere Zuweisungen und `++`/`--`, bedeutet aber nicht zwingend eine compilezeitlich berechnete Konstante. Bei Klassen verhindert const nur Neubindung, nicht Objektmutation (Kapitel 20). Seit 0.0.16 erhält `let name: Typ;` automatisch einen gültigen Standardwert (Kapitel 24). const braucht weiterhin einen expliziten Initialisierer. Ohne Typannotation übernimmt die Bindung den Typ des Ausdrucks und behält diesen.

Ein Block eröffnet einen lexikalischen Gültigkeitsbereich. Innerhalb desselben Scopes darf ein Name nicht zweimal deklariert werden; innere Scopes dürfen äußere Namen verdecken (Shadowing). Parameter bilden einen äußeren Funktionsscope. Es gibt keine implizit angelegten Variablen, kein `var` und keine uninitialisierten Speicherwerte. Globale Bindungen gelten ab ihrer Deklaration; lokale Namen können sie verdecken.

## 4. Datentypen und Literale

### 4.1 Integer

| Typ | Alternative Schreibweise | Wertebereich | Logische Größe |
|---|---|---|---:|
| `i8` | – | −128 … 127 | 1 Byte |
| `u8` | `byte` | 0 … 255 | 1 Byte |
| `i16` | `short` | −32768 … 32767 | 2 Byte |
| `u16` | – | 0 … 65535 | 2 Byte |
| `i32` | `int` | −2147483648 … 2147483647 | 4 Byte |
| `u32` | `uint` | 0 … 4294967295 | 4 Byte |
| `i64` | `long`, `isize` | −9223372036854775808 … 9223372036854775807 | 8 Byte |
| `u64` | `ulong`, `usize` | 0 … 18446744073709551615 | 8 Byte |
| `i128` | – | −2^127 … 2^127−1 | 16 Byte |
| `u128` | – | 0 … 2^128−1 | 16 Byte |

`i` steht für signed (mit Vorzeichen), `u` für unsigned (ohne Vorzeichen). `isize` und `usize` sind auf x86-64 64 Bit breit. 128-Bit-Zahlen sind echte Mehrwort-Integer, keine Float-Näherungen.

### 4.2 Weitere Typen

| Typ | Alias | Bedeutung | Logische Größe |
|---|---|---|---:|
| `bool` | – | `true` oder `false` | 1 Byte |
| `char` | – | Ein Unicode-Skalarwert | 4 Byte |
| `f32` | `float` | IEEE 754 binary32 | 4 Byte |
| `f64` | `double` | IEEE 754 binary64 | 8 Byte |
| `string` | – | Unveränderlicher, verwalteter UTF-8-Text | 8 Byte Handle |
| `void` | – | Kein Rückgabewert; nicht speicherbar | – |

`sizeof(T)` und `alignof(T)` liefern `usize` (hier `u64`). Bei primitiven Werttypen ist die logische Ausrichtung gleich der logischen Größe. `void` ist bei beiden unzulässig. Feste Arrays T[N] besitzen die logische Größe N * sizeof(T) und Ausrichtung alignof(T); dynamische T[] haben logische Handle-Größe und -Ausrichtung 8. Siehe Kapitel 16 und 17. Diese Größen sind keine Aussage über den Stackverbrauch: interne lokale Slots sind 16 Byte groß. `string` bezeichnet den 8-Byte-Handle, nicht die Größe des Textinhalts.

### 4.3 Literale

```bjs
function main(): i32 {
    let decimal = 42;                // i32
    let hex = 0xffu8;                // u8
    let binary = 0b1010;             // i32
    let octal = 0o17;                // i32
    let large = 18446744073709551615u64;
    let huge = 340282366920938463463374607431768211455u128;
    let pi = 3.141592653589793;       // f64
    let half = 0.5f;                 // f32
    let exponent = 2e3;              // f64
    let enabled = true;
    let symbol = '🌍';               // char
    let text = "Grüße aus Wien 🌍";  // string
    print(`${decimal}, ${hex}, ${binary}, ${octal}`);
    print(large);
    print(huge);
    print(pi);
    print(half);
    print(exponent);
    print(enabled);
    print(symbol);
    print(text);
    print(sizeof(u128));
    return 0;
}
```

- Ganzzahlen: Dezimal, `0x`/`0X` hexadezimal, `0b`/`0B` binär, `0o`/`0O` oktal. Keine Zifferntrennzeichen wie `1_000`.
- Ohne Suffix gilt `i32` bis 2^31−1, danach `i64` bis 2^63−1. Ein kleingeschriebenes Typsuffix (`42u8`, `100i128`) legt den Typ exakt fest. Explizit typisierte positive Literale müssen in den Typ passen.
- Der unäre Minusoperator darf seit 0.0.20 unmittelbar vor der exakt kleinsten signed Magnitude stehen: `-128i8`, `-9223372036854775808i64` und `-170141183460469231731687303715884105728i128` sind gültig. Ohne Suffix auch `-9223372036854775808`. Dieselbe positive Magnitude alleine oder hinter unary Plus bleibt ungültig; auch `-(128i8)` ist nicht zulässig.
- Floats: `0.5`, `2e3`, `2.0f`, `2f`; ohne `f`-Suffix ist ein Gleitkommaliteral standardmäßig `f64`, mit `f` ist es `f32`. Ein einzelnes unsuffigiertes Literal im erwarteten f32-Zielkontext wird seit 0.0.20 direkt als f32 gerundet (auch geklammert und mit unary ±). Ein Punkt in Quell-Literalen braucht nachfolgende Ziffern. Float-Literale werden direkt und exakt auf den Zieltyp gerundet (ties-to-even); Überlauf ist Compilefehler. Maximal 768 signifikante Dezimalziffern; expliziter Exponent betragsmäßig maximal 1.000.000.
- `char`: genau ein Unicode-Skalar, nicht notwendigerweise ein ganzes sichtbares Graphem. Einfache Anführungszeichen. `string`: doppelte Anführungszeichen, direkter UTF-8-Inhalt. Kein physischer Zeilenumbruch in diesen beiden Literalarten.
- Escapes: `\n`, `\r`, `\t`, `\0`, `\\`, `\"`; `\'` in char, sowie maskierter Backtick und Dollar in Strings. Template-Literale verwenden Backticks und erlauben echte Zeilenumbrüche (siehe Kapitel 9).

## 5. Typkonvertierungen

### Implizit erlaubt

- Identität (gleicher Typ).
- Integer gleicher Signedness von kleinerer zu größerer Breite (z. B. `i8` nach `i64`).
- Unsigned nach strikt breiterem signed (z. B. `u8` nach `i16`).
- Einzelne unsuffigierte Integer-Literale werden im erwarteten Integer-Typ akzeptiert, wenn darstellbar (auch geklammert und mit unary `+`/`-`).
- Einzelne unsuffigierte Float-Literale im erwarteten f32-Kontext werden direkt (ohne Zwischenrundung) als f32 gebunden, z.B. `let pi: float = 3.14159;`. Bereits typisierte f64-Variablen und zusammengesetzte Ausdrücke benötigen einen expliziten Cast.

### Explizites `cast<T>(expr)`

```bjs
function main(): i32 {
    let small: u8 = 42;
    let wide: u64 = small;
    let truncated = cast<u8>(300);    // 44
    let integer = cast<i32>(3.9);    // 3
    let fraction = cast<f64>(integer) / 2.0;
    let symbol = cast<char>(0x1f30d);
    print(`${wide}, ${truncated}, ${integer}, ${fraction}`);
    print(symbol);
    return 0;
}
```

| Konvertierung | Verhalten |
|---|---|
| Integer ↔ Integer, bis 128 Bit | Narrowing behält niedrige Bits; Erweiterung gemäß Ausgangstyp, Zielinterpretation gemäß Signedness |
| Integer bis 64 Bit → Float | IEEE-Rundung auf f32/f64 |
| Float → Integer bis 64 Bit | Abrunden zur Null; NaN, Inf und nicht darstellbare Ergebnisse sind Laufzeitfehler 73 |
| f32 ↔ f64 | Explizite Gleitkommakonvertierung |
| Integer → char | Gültiger Unicode-Skalar erforderlich, sonst Status 73 |
| char → Integer | Explizit, Breitenmodulo |
| Identitäts-Cast auf Werttypen | Erlaubt |

Feste Arrays T[N] können verlustfrei nach T[] desselben Elementtyps gebunden werden. Leere [] werden im expliziten dynamischen Typkontext konstruiert (Kapitel 17). Keine allgemeine implizite Zahlenkonvertierung, keine bool-Truthiness, kein Mischen von Floats und Integern. 128-Bit-Integer ↔ Float, bool ↔ Integer, String ↔ Zahl und char ↔ Float sind nicht implementiert. Zahlen in Text umwandeln: `.toString()` oder Template-String. Text aus stdin als Zahl einlesen: `readInt()` oder `readFloat()`.

Beispiele für Compilefehler (absichtlich nicht kompilierbar):

```typescript
let n: u8 = 1 + 2;  // Ausdruck hat i32; cast<u8>(1 + 2) verwenden
let m: i32 = 1.5;   // expliziten Cast verwenden
let f: bool = 1;    // keine automatische bool-Konvertierung
```

## 6. Operatoren

### 6.1 Übersicht und Präzedenz

Höchste Bindungsstärke oben. Runde Klammern können die Reihenfolge ändern.

| Priorität | Operatoren | Bedeutung |
|---:|---|---|
| 13 | `()`, `.`, `[]`, postfix `++`, `--` | Aufruf, Member, String-Index, Update |
| 12 | unär `+`, `-`, `!`, `~`, präfix `++`, `--`, `cast`, `sizeof`, `alignof` | Vorzeichen, Negation, Bit-NOT, Update, Typoperation |
| 11 | `**` | Integer-Potenz |
| 10 | `*`, `/`, `%` | Multiplikation, Division, Integerrest |
| 9 | `+`, `-` | Addition/Subtraktion; `+` auch Stringverkettung |
| 8 | `<<`, `>>`, `>>>` | Bitverschiebung |
| 7 | `<`, `>`, `<=`, `>=` | Größenvergleich |
| 6 | `==`, `!=` | Gleichheit/Ungleichheit |
| 5 | `&` | Bit-UND |
| 4 | `^` | Bit-XOR |
| 3 | `\|` | Bit-ODER |
| 2 | `&&` | Logisches UND |
| 1 | `\|\|` | Logisches ODER |
| 0 | `?:` | Bedingter Ausdruck |

Binäroperatoren sind linksassoziativ außer `**`; `**` und `?:` sind rechtsassoziativ. Auswertung von Operanden grundsätzlich links nach rechts. `&&`, `||` und `?:` werten nur benötigte Teile aus.

### 6.2 Arithmetik, Bitoperationen und Vergleiche

```bjs
function main(): i32 {
    print(7 / 2);               // 3
    print(7 % 2);               // 1
    print(7.0 / 2.0);           // 3.500000
    print(2 ** 3 ** 2);         // 512
    print(-2 ** 2);             // 4
    print(255u8 + 1u8);         // 0 (Wrap-around)
    print(255u8 + 1);           // 256 (i32)
    print(0b1100 & 0b1010);     // 8
    print(0b1100 | 0b1010);     // 14
    print(0b1100 ^ 0b1010);     // 6
    print(1 << 4);              // 16
    print(-8 >> 1);             // -4
    print(10 >= 5);             // true
    print(false && (1 / 0 == 0)); // false, keine Division
    print(true ? "ja" : "nein");
    return 0;
}
```

- Integerpromotion: gleiche Signedness → breiterer Typ; gemischte Signedness nur wenn der vorhandene signed Operand strikt breiter ist. Diese Regel gilt auch für Vergleiche und Shifts. `255u8 + 1` nutzt i32, weil `1` ein i32 ist. `u32 + i32` ist dagegen ohne Cast ungültig.
- `+`, `-`, `*`, `**`, Updates und Bitoperationen normalisieren modulo 2^N; Integerüberlauf löst bei diesen Operatoren keinen Trap aus.
- Signed Division rundet zur Null. Division oder Rest durch Null sowie signed `MIN / -1` oder `MIN % -1`: Status 70.
- `**` nur für Integer; negativer signed Exponent: Status 75. `0 ** 0` ergibt 1. Unäre Operatoren binden stärker als `**` (anders als in JS). Schreibe `-(2 ** 2)` für −4.
- Die Shift-Distanz wird nach der gemeinsamen Ergebnisbreite auf die unteren log2(N) Bits maskiert. `>>` bei signed arithmetisch, bei unsigned logisch; `>>>` immer logisch. Der Ergebnistyp behält seine Signedness.
- Floats: Operatoren `+ - * /` und Vergleiche; beide Operanden müssen exakt denselben Float-Typ haben. Division durch Null folgt IEEE-Verhalten; NaN ist ungeordnet (Vergleiche außer `!=` falsch).
- `char` lässt sich mit `char` vergleichen, aber nicht direkt arithmetisch verwenden. Stringgleichheit ist bytegenau; nur `==`/`!=`, kein lexikografisches `<`.
- `!`, `&&` und `||` erwarten bool. Für `bedingung ? a : b` müssen beide Zweige denselben Nicht-void-Typ haben, auch wenn nur einer ausgewertet wird.

### 6.3 Zuweisung und Updates

```bjs
function main(): i32 {
    let n = 5;
    print(n++); // 5, n danach 6
    print(++n); // 7
    n += 3;
    n *= 2;
    n -= 1;
    print(n);   // 19
    let s = "Bit";
    s += "JS";
    print(s);
    return 0;
}
```

`=` und `+= -= *= /= %= **= &= |= ^= <<= >>= >>>=` sind Anweisungen, keine Ausdrücke. Sie arbeiten mit einer benannten, veränderbaren lokalen Bindung (auch Parameter). Seit 0.0.12 werden auch verkettete Feld-/Indexpfade für einfache und Compound-Zuweisungen unterstützt (Kapitel 19/20). Die normale Operatorpromotion gilt; das Ergebnis muss anschließend verlustfrei zum Bindungstyp passen. Bei `u8` also z. B. `n += 1u8`, nicht `n += 1`. `string += string` ist ebenfalls möglich.

`++`/`--` sind auch in Ausdrücken möglich, allerdings nur für mutable Integer-Bindungen. Postfix liefert den alten Wert, Präfix den neuen. Kein Update von Stringindex, char oder Float. Für Integer-Felder/-Elemente seit 0.0.12 Postfix-Anweisung oder for-Update, aber kein Pfad-Update-Ausdruck; const-Klassenreferenzen erlauben Objektmutation.

## 7. Kontrollstrukturen

Bedingungen müssen bool sein. Blöcke mit geschweiften Klammern sind obligatorisch, auch bei einer einzigen Anweisung.

```bjs
function main(): i32 {
    let points = 75;
    if (points >= 90) {
        print("Sehr gut");
    } else if (points >= 50) {
        print("Bestanden");
    } else {
        print("Nicht bestanden");
    }
    for (let i = 0; i < 5; i++) {
        if (i == 2) { continue; }
        if (i == 4) { break; }
        print(i);
    }
    let count = 2;
    while (count > 0) {
        print(count--);
    }
    do {
        print("Mindestens einmal");
    } while (false);
    return 0;
}
```

- `if` prüft die Bedingung, `else if` erlaubt weitere Bedingungen, `else` ist optional.
- `while` prüft vor dem Schleifenkörper und kann nullmal laufen.
- `do { ... } while (bedingung);` prüft danach; mindestens ein Durchlauf.
- `for (init; bedingung; update) { ... }`: Initialisierung einmal, Bedingung vor jedem Durchlauf, Update nach jedem Durchlauf. Initialisierung, Bedingung und Update dürfen leer sein; leere Bedingung bedeutet `true`. Die Init-Bindung ist nur im Schleifenscope gültig.
- `break` beendet die innerste Schleife, `continue` startet den nächsten Durchlauf (bei `for` zuerst Update). Außerhalb einer Schleife sind beide unzulässig.

## 8. Funktionen

```bjs
function add(a: i32, b: i32): i32 {
    return a + b;
}

function factorial(n: u64): u64 {
    if (n <= 1u64) {
        return 1u64;
    }
    return n * factorial(n - 1u64);
}

function greet(name: string): void {
    print(`Hallo ${name}!`);
}

function main(): i32 {
    greet("Ada");
    print(add(20, 22));
    print(factorial(10u64));
    return 0;
}
```

Ausgabe: `Hallo Ada!`, `42`, `3628800` (jeweils eine Zeile).

- Signatur: `function name(parameter: Typ, ...): Rueckgabetyp { ... }`.
- Freie Funktionen dürfen seit 0.0.22 nach ihrer Verwendung definiert werden. Direkte und wechselseitige Rekursion sind zulässig; Kapitel 30.
- Dynamisch verwaltete Parameterliste (durch Frame-/Stackgrenzen begrenzt). Übergabe nach Wert; Strings teilen immutable Inhalte über verwaltete Handles, Arrays haben Wertsemantik (intern Copy-on-Write). Argumente werden links nach rechts ausgewertet.
- Eine nicht-void-Funktion muss auf allen statisch nachweisbaren Pfaden einen passenden Wert zurückgeben. Eine Schleife zählt konservativ nicht als garantierte Rückgabe.
- `void`-Funktionen dürfen `return;` schreiben oder am Blockende zurückkehren.
- Überladung seit 0.0.31 (Kapitel 39); es gibt keine optionalen Parameter, Variadics, verschachtelten Funktionen, Closures oder Funktionspointer.
- `main` beendet den Prozess: Linux beobachtet die unteren 8 Bit des Exitcodes, Windows die unteren 32 Bit. `main(): void` liefert Status 0.

## 9. Strings und Unicode

`string` ist ein immutable UTF-8-Wert. Stringlänge und Indizes beziehen sich auf Unicode-Skalarwerte (Codepoints, nicht Grapheme und nicht UTF-16-Codeunits wie in JavaScript). `char` ist ein einzelner Unicode-Skalar. Ein zusammengesetztes Emoji oder Buchstabe mit separatem Kombinationszeichen kann aus mehreren Skalaren bestehen.

### 9.1 Länge, Index und Verkettung

```bjs
function main(): i32 {
    let s = "A🌍ä";
    print(s.length);       // 3 Skalare
    print(s.byteLength);   // 7 UTF-8-Bytes
    print(s[1]);           // 🌍 (char)
    print(s.charAt(1));    // 🌍 (string)
    print(s.slice(1, 3));  // 🌍ä
    print("Hallo" + " Welt");
    return 0;
}
```

Zwei Strings lassen sich mit `+` verketten. `"Wert: " + 42` ist nicht erlaubt; benutze `"Wert: " + (42).toString()` oder Interpolation.

### 9.2 Vollständige Liste der Stringoperationen

| Operation | Rückgabe | Verhalten / Beispiel |
|---|---|---|
| `s.length` | i64 | Anzahl Unicode-Skalare |
| `s.byteLength` | i64 | UTF-8-Byteanzahl ohne Terminator |
| `s.size()` | i64 | Wie byteLength |
| `s[i]` | char | Skalar am Index i, 0-basiert |
| `s.charAt(i)` | string | Ein Skalar als String |
| `s.substring(a,b)` | string | Halboffener Bereich [a,b), b exklusiv |
| `s.slice(a,b)` | string | Alias für substring, keine negativen Indizes |
| `s.includes(t)` | bool | Enthält exakten Text t |
| `s.contains(t)` | bool | Alias für includes |
| `s.startsWith(t)` | bool | Beginnt mit t |
| `s.endsWith(t)` | bool | Endet mit t |
| `s.indexOf(t)` | i64 | Erster Trefferindex, −1 wenn nicht gefunden |
| `s.lastIndexOf(t)` | i64 | Letzter Trefferindex, auch überlappende Treffer |
| `s.replace(t,r)` | string | Ersetzt ersten exakten Treffer |
| `s.replaceAll(t,r)` | string | Ersetzt alle nicht überlappenden Treffer von links nach rechts |
| `s.repeat(n)` | string | Wiederholt n-mal, n ≥ 0 |
| `s.padStart(n,p)` | string | Füllt links bis mindestens n Skalare mit p auf |
| `s.padEnd(n,p)` | string | Füllt rechts bis mindestens n Skalare mit p auf |
| `s.split(separator)` | string[] | Literal aufteilen, leere Felder erhalten; leerer Separator → Unicode-Skalare |
| `s.trim()` | string | Unicode-Leerraum an beiden Enden entfernen |
| `s.trimStart()` | string | Leerraum links entfernen |
| `s.trimEnd()` | string | Leerraum rechts entfernen |
| `s.toUpperCase()` | string | Volle Unicode-Großschreibung |
| `s.toLowerCase()` | string | Volle Unicode-Kleinschreibung |
| `s.toString()` | string | Identischer Textwert |

Alle Textargumente müssen `string` sein. Index-, Zähl- und Bereichsargumente erwarten `i64` oder einen verlustfrei implizit nach i64 konvertierbaren Integer. Ungültige Indizes/Bereiche, negative Repeat-/Pad-Anzahlen und Größenüberschreitungen führen zu Status 72. Grenzen: `0 <= a <= b <= s.length` bei substring/slice; Index `0 <= i < s.length`.

Sonderfälle: leeres Suchmuster bei `indexOf` ergibt 0, bei `lastIndexOf` die Länge; `replace("", r)` fügt r am Anfang ein, `replaceAll("", r)` an jeder Skalargrenze einschließlich Anfang/Ende. Leerer Präfix/Suffix gilt als Treffer. Padding benötigt ein explizites Füllargument; leerer Fülltext oder bereits ausreichende Länge lässt den Wert unverändert. Fülltext wird auf Skalargrenzen gekürzt. Suchen/Ersetzen sind literal, keine regulären Ausdrücke.

### 9.3 Methodenbeispiele

```bjs
function main(): i32 {
    let text = "  Straße  ";
    print(text.trim().toUpperCase());    // STRASSE
    print("BitJS".toLowerCase());        // bitjs
    print("BitJS".includes("Bit"));      // true
    print("BitJS".startsWith("B"));      // true
    print("BitJS".endsWith("JS"));       // true
    print("banana".indexOf("na"));       // 2
    print("banana".lastIndexOf("na"));   // 4
    print("🌍x🌍".replace("🌍", "★")); // ★x🌍
    print("🌍x🌍".replaceAll("🌍", "★")); // ★x★
    print("ab".repeat(3));               // ababab
    print("7".padStart(3, "0"));        // 007
    print("7".padEnd(3, "."));          // 7..
    return 0;
}
```

Die Groß-/Kleinschreibung verwendet Unicode 15.0.0 Default Case Mappings inklusive Zeichenexpansion und Final Sigma, unabhängig von der Spracheinstellung. `ß` kann z. B. zu `SS` werden. Es gibt keine automatische Normalisierung, kein locale-spezifisches Casing und keine Graphemsegmentierung. `a == b` vergleicht UTF-8 bytegenau; NUL-Bytes innerhalb von Strings sind erlaubt und werden mitverglichen.

### 9.4 Template-Strings

```bjs
function main(): i32 {
    let name = "Ada";
    let n = 21;
    print(`Hallo ${name}, Ergebnis: ${n * 2}`);
    print(`Bool: ${true}, Zahl: ${3.125}, Zeichen: ${'🌍'}`);
    print(`Zeile 1
Zeile 2`);
    return 0;
}
```

Backticks erlauben Interpolation mit `${ausdruck}` und physische Zeilenumbrüche. Eingebettete Ausdrücke werden einmal von links nach rechts ausgewertet. Auch Funktionsaufrufe und verschachtelte Templates sind möglich. Primitive Werttypen (keine gesamten Arrays) werden nach `.toString()`-Semantik umgewandelt; `void` ist ausgeschlossen. Backtick und Dollar lassen sich per Backslash maskieren.

### 9.5 Automatische Speicherverwaltung

```bjs
function main(): i32 {
    let original = "BitJS";
    let alias = original;
    original = original.toUpperCase();
    print(alias);    // BitJS
    print(original); // BITJS
    return 0;
}
```

Stringmethoden ändern nicht den ursprünglichen Inhalt. Ein neuer Textwert kann neue Heapdaten belegen; einfache Kopien teilen einen Handle. Der Compiler verwaltet Referenzen automatisch und gibt Texte bei Zuweisungen und Scope-Enden sowie `return`, `break`, `continue` frei. Es gibt weder manuelles `free()` noch einen tracing Garbage Collector. Die aktuelle Referenzzählung ist single-threaded; keine atomaren Referenzen oder Thread-Sicherheit. Maximal 64 MiB pro dynamischem String. Normales Programmende prüft die Runtime-Ownership-Invariante. Dies ist kein formaler Nachweis vollständiger Speichersicherheit.

## 10. Eingabe und Ausgabe

| Builtin | Rückgabe | Funktion |
|---|---|---|
| `print(expr);` | Anweisung | Einen Wert mit LF ausgeben |
| `write(expr);` | Anweisung | Einen Wert ohne LF ausgeben |
| `read()` | string | Ganze Textzeile aus stdin lesen |
| `readChar()` | char | Nächsten Unicode-Skalar lesen |
| `readInt()` | i64 | Dezimal-Ganzzahl aus ganzer Zeile lesen |
| `readFloat()` | f64 | Gleitkommazahl aus ganzer Zeile lesen |
| `eof()` | bool | Eingabeende prüfen, ohne Daten zu verbrauchen; kann blockieren |

`print`/`write` akzeptieren genau einen primitiven Nicht-void-Wert (kein ganzes Array); mehrere Werte können mit einem Template ausgegeben werden. Alle fünf Eingabebuiltins erwarten genau null Argumente. Prompts über `write`, nicht `read("Prompt")`.

```bjs
function main(): i32 {
    write("Dein Name: ");
    let name = read();
    write("Dein Alter: ");
    let age = readInt();
    write("Kommazahl (mit Punkt): ");
    let value = readFloat();
    write("Ein Zeichen: ");
    let ch = readChar();
    print(`${name}: ${age}, ${value}, ${ch}`);
    return 0;
}
```

Beispieleingabe (jeweils Enter): `Ada`, `25`, `3.125`, `🌍`. Ausgabe nach den Prompts: `Ada: 25, 3.125000, 🌍`.

### 10.1 Eingaberegeln

- `read()` entfernt LF und ein direkt davor stehendes CR. Eine leere Zeile ist ein gültiger leerer String. Eine letzte nichtleere Zeile ohne LF wird zurückgegeben; dabei bleibt ein abschließendes CR erhalten.
- `readChar()` liest einen Skalar, nicht einen physischen Tastendruck (Terminal meist zeilenorientiert). CR, LF und NUL sind gültige Zeichen. Alle Leser teilen denselben Eingabestrom; nach `readChar()` liest `read()` den Rest der Zeile.
- `readInt()` liest genau eine ganze Zeile. Nach ASCII-Whitespace-Trim gilt `[+-]?[0-9]+`; keine Hex-/Binärpräfixe, kein Komma, keine mehreren Zahlen pro Zeile. Bereich signed i64.
- `readFloat()` liest genau eine Zeile, akzeptiert z. B. `3.125`, `-0`, `.5`, `2.`, `+1e3`. Dezimalpunkt erforderlich statt Komma; kein `nan`, `inf` oder Hex. Exakte binary64-Rundung. Höchstens 768 signifikante Ziffern und Exponent ±1.000.000.
- Ohne weitere Daten schlägt ein Leseaufruf fehl (Status 76). `eof()` erlaubt sichere Prüfung, verbraucht nichts, kann aber auf Daten bzw. EOF warten. Kein nichtblockierendes Polling.
- Zeilenlimit: 1 MiB UTF-8 vor LF inklusive ggf. vorhergehendem CR. Ungültiges Unicode → Status 78; falsche Zahl oder Überlauf → 77; Zeile zu groß → 79. Keine Exceptions, `tryRead` oder Wiederaufnahme nach einem Eingabefehler.
- Linux verwendet native Syscalls. Windows verwendet für echte Konsolen UTF-16-Console-APIs; bei Umleitung UTF-8-Datei-/Pipe-APIs. Die echte Windows-Praxis ist noch abzunehmen. Nur stdin/stdout, keine eigenen Dateihandles auf Sprachebene.

### 10.2 Ausgabeformat

`.toString()` für jeden primitiven Nicht-void-Typ ergibt den gleichen Text wie `write`; `print` fügt zusätzlich LF an.

| Typ | Format |
|---|---|
| Integer | Exakter Dezimalwert bis einschließlich u128/i128 |
| bool | `true`, `false` |
| char/string | UTF-8-Inhalt einschließlich ggf. eingebetteter NULs |
| Float | Null und 10^-6 bis unter 10^12 im Betrag: sechs Nachkommastellen, skaliert und zur Null gekürzt. Andere endliche Nichtnullwerte: wissenschaftlich, maximal 9/17 signifikante Stellen |

Float-Sonderwerte: `nan`, `inf`, `-inf`, negative Null mit Minus. Seit 0.0.20 werden endliche Werte außerhalb des Festformatbereichs exakt rundend in wissenschaftlicher Schreibweise ausgegeben; z.B. `1e-10`, `1e+15`. Das wissenschaftliche Format garantiert genügend Stellen für den Roundtrip zum jeweiligen IEEE-Typ; der gewöhnliche sechsstellige Festformatpfad bleibt aus Kompatibilitätsgründen nicht verlustfrei.

## 11. Vollständige Beispielprogramme

### 11.1 Kleiner Taschenrechner

Datei `calculator.bjs`. Zwei Float-Zahlen und einen Operator einlesen. Nur die Operatoren `+`, `-`, `*`, `/` sind in diesem Beispiel vorgesehen. Beachte den expliziten bool-Vergleich; das Programm benutzt nur eingebaute Funktionen.

```bjs
function main(): i32 {
    write("Erste Zahl: ");
    let a = readFloat();
    write("Operator (+ - * /): ");
    let op = read().trim();
    write("Zweite Zahl: ");
    let b = readFloat();
    let result: f64 = 0.0;
    if (op == "+") {
        result = a + b;
    } else if (op == "-") {
        result = a - b;
    } else if (op == "*") {
        result = a * b;
    } else if (op == "/") {
        if (b == 0.0) {
            print("Division durch Null!");
            return 1;
        }
        result = a / b;
    } else {
        print("Unbekannter Operator!");
        return 1;
    }
    print(`Ergebnis: ${result}`);
    return 0;
}
```

Eingabe `12.5`, `*`, `4` ergibt `Ergebnis: 50.000000` nach den Prompts. Eine ungültige numerische Zeile beendet die Runtime mit Status 77, nicht mit einer Eingabewiederholung.

### 11.2 Fibonacci mit 128 Bit

Datei `fibonacci.bjs`. Zeigt, wie größere Integer ohne Float-Verlust verwendet werden.

```bjs
function main(): i32 {
    let a: u128 = 0u128;
    let b: u128 = 1u128;
    for (let i = 0; i < 100; i++) {
        let next = a + b;
        a = b;
        b = next;
    }
    print(`F(100) = ${a}`);
    return 0;
}
```

Ergebnis: `F(100) = 354224848179261915075`.

### 11.3 Zeilenfilter (stdin)

Datei `filter.bjs`. Nimmt alle Eingabezeilen entgegen und gibt nichtleere, getrimmte Zeilen nummeriert aus.

```bjs
function main(): i32 {
    let count: i64 = 0;
    while (!eof()) {
        let line = read().trim();
        if (line.length == 0) { continue; }
        count++;
        print(`${count}: ${line}`);
    }
    return 0;
}
```

Windows CMD:

```cmd
bin\bitjs.exe filter.bjs -o filter.exe
filter.exe < input.txt
```

Linux:

```bash
./bin/bitjs filter.bjs -o filter
./filter < input.txt
```

Die Umleitung erledigt die Shell, nicht BitJS. Beispieldatei `input.txt` (UTF-8): eine Zeile `  Hallo  `, eine leere Zeile und eine Zeile `Welt`. Ergebnis: `1: Hallo` und `2: Welt`.

## 12. Compiler-Kommandozeile

```text
bitjs [--target linux-x86_64|windows-x86_64] [-o OUTPUT] [-O0|-O1] [--emit-ir|--emit-typed-ir] source.bjs
```

| Option | Bedeutung |
|---|---|
| `source.bjs` | Eine BitJS-Quelldatei |
| `-o OUTPUT` | Zieldatei festlegen (Zielverzeichnis muss existieren) |
| `--target linux-x86_64` | ELF64 ausgeben |
| `--target windows-x86_64` | PE32+ ausgeben |
| `--target=...` | Alternative Schreibweise |
| `-O0` / `-O 0` | Generischer Referenzpfad ohne die neuen O1-Passes |
| `-O1` / `-O 1` | Standard: direkte primitive Arrayzugriffe und kleine Peephole-Optimierungen |
| `--emit-ir` | Interne ASM-Zwischenrepräsentation ausgeben, kein eigenständiges GNU-Assemblyprogramm |
| `--emit-typed-ir` | Verifizierte Hybrid-IR v2 vor Optimierung als .tir ausgeben, siehe Kapitel 31–32 |
| `--version` | Compiler-Version anzeigen |
| `--help` / `-h` | Hilfe anzeigen |

Standardziel ist das Betriebssystem des Compilers. Cross-Compilation funktioniert in beide Richtungen mit demselben Compiler, ohne die GNU-Toolchain nochmals zu starten:

```cmd
bin\bitjs.exe examples\hello.bjs --target linux-x86_64 -o hello-linux
bin\bitjs.exe examples\hello.bjs --target windows-x86_64 -o hello.exe
```

```bash
./bin/bitjs examples/hello.bjs --target windows-x86_64 -o hello.exe
./bin/bitjs examples/hello.bjs --target linux-x86_64 -o hello-linux
```

Der native Compiler ist nicht Self-Hosting und noch kein allgemeiner Assembler oder Linker. `-S` und `-c` sind nur im getrennten Legacy-Pfad verfügbar, nicht im nativen Compiler 0.0.16; die Legacy-Driver benötigen externe GNU-Werkzeuge. Keine externen Objektdateien, Bibliotheken, Debug-Informationen oder Modul-Linker im nativen Modus. Bei vor der Veröffentlichung auftretenden Fehlern bleibt eine vorhandene Ausgabedatei unverändert. Die Programme nutzen unter Linux keine dynamische Bibliothek bzw. keinen ELF-Interpreter; unter Windows die normale System-DLL KERNEL32.

## 13. Fehler, Grenzen und offene Funktionen

### 13.1 Compilerfehler und Laufzeitfehler

Compilerdiagnosen enthalten normalerweise Pfad, Zeile und Byte-Spalte, z. B. `datei.bjs:zeile:spalte: error: ...`. Syntax-, Typ- und Namensfehler werden beim Kompilieren erkannt. Backend-/Dateifehler können eigene Diagnosen verwenden. Laufzeitfehler beenden derzeit das Programm direkt mit stderr-Diagnose und Exitcode (keine Exceptions).

| Code | Ursache |
|---:|---|
| 70 | Integerdivision/Modulo ungültig |
| 71 | String-Ownership-Invariante oder Free fehlgeschlagen |
| 72 | Ungültiger Stringbereich, Größe oder Allokationsfehler |
| 73 | Ungültiger numerischer oder char-Cast |
| 74 | Betriebssystem-I/O fehlgeschlagen |
| 75 | Negativer signed Integer-Exponent |
| 76 | Eingabeende bei geforderter Eingabe |
| 77 | Ungültige Zahl oder Zahlenbereich/Ressourcengrenze |
| 78 | Ungültige Unicode-Eingabe |
| 79 | Maximalgröße Eingabezeile überschritten |
| 80 | Arrayindex außerhalb der Grenzen, Allokationsfehler, leeres Pop oder nicht darstellbare Arraygröße |
| 81 | Struct-/Objekt-Allokationsfehler oder Ownership-Invariante |
| 82 | Fehlgeschlagener geprüfter Referenz-Cast (seit 0.0.17) |

Eigene Rückgabecodes aus main sind möglich; die obigen Codes sind Runtime-Traps. Betriebssystembeendigungen oder Stackoverflow können andere Codes haben.

### 13.2 Aktuelle Ressourcen- und Architekturgrenzen

| Ressource | Grenze seit 0.0.13 |
|---|---|
| Quelle, Text-IR, Compiler-Tabellen | dynamisch bis verfügbarer Speicher/Adressraum |
| Funktions-, Parameter-, Member- und Lokal-Tabellen | dynamisch; Frame-/Code-/Stackgrenzen |
| Nominale IDs / Arraytyp-IDs | 28 Bit Index / 30 Bit Index; Speicher begrenzt praktisch früher |
| Aggregattiefe / Parser-Verschachtelung | 64 / 128 Stufen |
| Logische Typgröße | bis 2^63−1 Bytes (geprüft) |
| Lokaler Frame | max. 0x7ffffff0 Bytes, praktisch OS-Stack; Stack-Probing |
| Erzeugter User-Code | dynamisch, signed rel32 / Imageformat-Schranke |
| Dynamischer String | 64 MiB Inhalt |
| Eingabezeile | 1 MiB vor LF |
| Array | fest positiv, dynamisch ab 0; Speicher- und darstellbarer Größenbereich |
| Float-Parser | 768 signifikante Ziffern, Exponent ±1.000.000 |

Die tatsächliche Rekursionstiefe hängt vom Betriebssystem-Stack ab. Kein automatischer Stackoverflow-Recovery. Keine Produktionsfreigabe für nichtvertrauenswürdige Quellen. Technische Details: DYNAMIC-COMPILER.md.

### 13.3 Noch nicht vorhanden

| Bereich | Offene Funktionalität |
|---|---|
| Datenstrukturen | Weitere Collection-Methoden, Slices, rekursive Typdefinitionen, Union/Bitfields, Maps, nullable/Option/Result |
| Speicher | Pointer, Adressoperatoren, öffentlicher Heap-Allocator, allgemeine Referenzen/weak references, manuelle Speicherverwaltung |
| String | `c_str`, Regex, Unicode-Normalisierung, Graphemsegmentierung, allgemeines Text-zu-Zahl-Parsing |
| Sprache | Destruktoren, Generic-Inferenz/Constraints, eigene Methodentypparameter, Default-Interfacemethoden, Closures, switch, foreach, Exceptions, `??`, `?.`, allgemeine Lvalues |
| System | Dateisystem-API, Netzwerk, Prozess-API, Threads, async/await, FFI und C-ABI |
| Toolchain | Paket-/Namespace-Imports, Modulzyklen, separate native Objektdateien/externes Linken, Debug-Infos, Optimierungsstufen, Self-Hosting und echte Windows-Abnahme |

Diese Liste ist eine Abgrenzung, keine verbindliche Release-Zusage. BitJS ist aktuell gut geeignet für kleine Konsolenprogramme, algorithmische Experimente, feste Integer-Arithmetik und Unicode-Textverarbeitung. Allgemeine Systemanwendungen mit Dateien, Netzwerk oder externen Bibliotheken sind noch nicht möglich.

## 14. Kompakte Grammatik

Vereinfachte EBNF (Typ- und Präzedenzregeln der Kapitel oben gelten zusätzlich):

```ebnf
program     = { importDecl } { [ "export" ] ( function | structDecl | enumDecl | classDecl | interfaceDecl | binding ) } EOF ;
importDecl  = "import" ( STRING | "{" [ importName { "," importName } [ "," ] ] "}" "from" STRING ) ";" ;
importName  = ID [ "as" ID ] ;
classDecl   = [ "abstract" | "final" ] "class" ID [ typeParams ] [ "extends" nominal ] [ "implements" nominal { "," nominal } ] "{" { fieldDecl } { constructor | method } "}" ;
interfaceDecl = "interface" ID [ typeParams ] [ "extends" nominal { "," nominal } ] "{" { [ "public" ] [ "function" ] ID "(" [ param { "," param } ] ")" ":" type ";" } "}" ;
fieldDecl   = ID ":" valueType [ "=" expr ] ";" ;
constructor = "constructor" "(" [ param { "," param } ] ")" block ;
method      = { "public" | "private" | "protected" | "static" | "virtual" | "override" | "abstract" | "final" } [ "function" ] ID "(" [ param { "," param } ] ")" ":" type (block | ";") ;
newExpr     = "new" nominal "(" [ expr { "," expr } ] ")" ;
root        = ID | "this" ;
structDecl  = "struct" ID [ typeParams ] "{" ID ":" valueType ";" { ID ":" valueType ";" } "}" ;
enumDecl    = "enum" ID ":" integerType "{" enumMember { "," enumMember } [ "," ] "}" ;
enumMember  = ID "=" [ "-" ] INT ;
recordLiteral = nominal "{" ID ":" expr { "," ID ":" expr } "}" ;
function    = "function" ID [ typeParams ] "(" [ param { "," param } ] ")" ":" type block ;
typeParams  = "<" ID { "," ID } ">" ;
typeArgs    = "<" valueType { "," valueType } ">" ;
nominal     = ID [ typeArgs ] ;
param       = ID ":" valueType ;
type        = valueType | "void" ;
block       = "{" { stmt } "}" ;
binding     = ("let" | "const") ID [ ":" valueType ] [ "=" expr ] ; (* let ohne Ausdruck nur mit Typ; const nur mit Ausdruck *)
assignment  = root [ path ] ("=" | "+=" | "-=" | "*=" | "/=" | "%=" | "**="
                  | "&=" | "|=" | "^=" | "<<=" | ">>=" | ">>>=") expr ;
path        = ( "." ID | "[" expr "]" ) { "." ID | "[" expr "]" } ;
arrayMutation = root [ path ] "." ( "push" "(" expr ")" | "pop" "(" ")" ) ;
update      = ("++" | "--") ID | root [ path ] ("++" | "--") ;
call        = ID [ typeArgs ] "(" [ expr { "," expr } ] ")" ;
methodCall  = root [ path ] "." ID "(" [ expr { "," expr } ] ")" { access } ;
inputCall   = ("read" | "readChar" | "readInt" | "readFloat" | "eof") "(" ")" ;
stmt        = arrayMutation ";" | binding ";" | assignment ";" | update ";" | call ";" | methodCall ";" | newExpr ";" | inputCall ";"
            | ("print" | "write") "(" expr ")" ";"
            | "return" [ expr ] ";" | block | ifStmt
            | "while" "(" expr ")" block
            | "do" block "while" "(" expr ")" ";"
            | "for" "(" [ binding | assignment | update | call | arrayMutation ] ";" [ expr ] ";"
                [ assignment | update | arrayMutation ] ")" block
            | "break" ";" | "continue" ";" ;
ifStmt      = "if" "(" expr ")" block [ "else" (block | ifStmt) ] ;
expr        = unary { binaryOp unary | "instanceof" nominal } [ "?" expr ":" expr ] ;
unary       = ("+" | "-" | "!" | "~") unary | (primary | update) { access } ;
primary     = recordLiteral | arrayLiteral | INT | FLOAT | CHAR | STRING | template | "true" | "false"
            | ID | "this" | newExpr | call | inputCall | "(" expr ")"
            | "cast" "<" type ">" "(" expr ")"
            | ("sizeof" | "alignof") "(" type ")" ;
access      = "." ("length" | "byteLength" | ID [ "(" [expr {"," expr}] ")" ])
            | "[" expr "]" ;
arrayLiteral = "[" [ expr { "," expr } ] "]" ;
template    = BACKTICK rawSegment { "${" expr "}" rawSegment } BACKTICK ;
```

`valueType` sind alle primitiven Werttypen und Aliase aus Kapitel 4 oder T[N]/T[] (Kapitel 16/17) oder deklarierte nominale Struct-/Enum-/Klassentypen (Kapitel 18/20), nicht `void`. Typsuffixe wiederholbar; Arrayelemente und Structfelder können alle Werttypen außer void enthalten (Kapitel 19). `binaryOp` sind die Binäroperatoren aus Kapitel 6. Es handelt sich nicht um die interne Parser-Implementierung, sondern eine Sprachübersicht.

Reservierte Wörter: `function`, `struct`, `enum`, `class`, `constructor`, `this`, `new`, `public`, `private`, `protected`, `static`, `let`, `const`, `return`, `if`, `else`, `while`, `for`, `do`, `break`, `continue`, `true`, `false`, `print`, `write`, `read`, `readChar`, `readInt`, `readFloat`, `eof`, `i8`, `i16`, `i32`, `i64`, `u8`, `u16`, `u32`, `u64`, `i128`, `u128`, `byte`, `short`, `int`, `uint`, `long`, `ulong`, `usize`, `isize`, `bool`, `char`, `f32`, `float`, `f64`, `double`, `string`, `void`, `cast`, `sizeof`, `alignof`, `length`, `byteLength`. Andere Methodennamen werden im Memberkontext erkannt.

## 15. Quellen und Verifikation

Diese Referenz basiert auf dem vorhandenen BitJS-0.0.20-Quellcode und der Sprachspezifikation, nicht auf den geplanten Features einer späteren Version. Relevante Projektdateien für Entwickler:

- `docs/SPEZIFIKATION.md`: normative Semantik von Typen, Syntax, Methoden, Laufzeit.
- `docs/EINGABE.md`: Eingabeverhalten und numerische Parser.
- `docs/OWNERSHIP.md`: String-Lifetime und Implementierungsregeln.
- `docs/NATIVE-BACKEND.md`: native Maschinencodeerzeugung und Binärformate.
- `docs/WINDOWS.md`, `docs/TESTREPORT.md`, `CHANGELOG.md`: Plattformgrenzen und Teststand.
- `examples/*.bjs`: Beispiele im Release; `tests/test_bitjs.py`, `tests/test_native_backend.py`, `tests/test_windows_native_mock.py`: optionale Entwicklerregressionen, nicht für das Kompilieren eines BitJS-Programms nötig.

Release-Prüfstand 0.0.20: siehe TESTREPORT.md und das vollständige Prüfprotokoll. Echte Windows-Ausführung dieser Version bleibt offen.

## 16. Feste typisierte Arrays

### 16.1 Sprachvertrag

```bjs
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
- **[e1, e2, ...]** ist ein nichtleeres Arrayliteral. Ohne Kontext werden Länge und ein identischer konkreter Elementtyp inferiert. Bei erwartetem Arraytyp gelten seit 0.0.20 pro neuem Literal-Element die Zuweisungsregeln, z.B. `let a:u8[]=[1,2,3];` oder `let a:i64[2]=[1,2];`. Auswertung einmal von links nach rechts; bestehende Arrays bleiben invariant.
- Zuweisung, Parameter, Rückgabe und bedingte Ausdrücke akzeptieren feste Arrays mit identischem Elementtyp und identischer Länge. Seit 0.0.9 ist T[N] → T[] zulässig, ab 0.0.11 rekursiv in jeder Dimension mit identischem Blatt-Typ. Kein implizites Retyping oder dynamisch → fest. Identitäts-Cast bleibt möglich.
- **a[i]** liefert den Elementtyp. Der Index muss verlustfrei nach i64 konvertierbar sein (normale Regeln). Nullbasiert; i < 0 oder i >= N: Runtime-Fehler Status 80. Auch temporäre Arraywerte und Funktionsresultate sind lesbar. Ein string-Element kann anschließend wie jeder andere String benutzt werden, etwa `names[0].length` oder `names[0][1]`.
- **a[i] = expr;** für benannte mutable Bindungen und ihre verschachtelten Array-/Structpfade, einschließlich Funktionsparameter. Index wird einmal, danach RHS einmal ausgewertet; Bounds-Check vor dem Schreiben, nach RHS-Auswertung. RHS muss zum Elementtyp kompatibel sein (einschließlich normaler erlaubter Literal-Konvertierung). Zulässig auch als for-Update. `const` blockiert Element- wie Ganzarrayzuweisung. Seit 0.0.12 auch Index-Compound und Postfix-Update als Anweisung/for-Update (siehe CLASSES.md).
- **a.length** liefert i64. Kein .byteLength, Array-toString, direkte Ausgabe, Arraygleichheit, Array-Arithmetik, push/pop auf festen Arrays, sort, Slices oder Iteratoren; Elemente lassen sich einzeln ausgeben und vergleichen.
- **sizeof(T[N])** = N * sizeof(T); **alignof(T[N])** = alignof(T). Das ist die logische Größe des Elementbereichs ohne privaten Header, nicht die tatsächliche Größe der lokalen Handle-Bindung. Noch kein öffentlicher Pointer-/FFI-Layoutvertrag.
- Wertsemantik: `let b=a; b[0]=...` verändert a nicht. Parameter werden nach Wert übergeben und können unabhängig verändert werden. Ein zurückgegebenes Array überträgt seinen Wert; wenn Originale noch leben, werden die Daten beim Schreiben getrennt.

### 16.2 Implementierung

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

Sechs native Array-Runtime-Exporte seit 0.0.8; vier zusätzliche seit 0.0.9 für dynamische Arrays und Split, eingebettete Templates neu erzeugt. Die normale Kompilation startet weiterhin keine externen Buildwerkzeuge oder Interpreter. Der GNU-Legacy-Pfad unterstützt dieselbe Sprachsemantik (Version 0.0.18-generics-legacy).

### 16.3 Grenzen und Fehler

- Keine feste Elementzahl oder Payload-Kapazität; Adressraum, Elementbreite und Stack für Literale begrenzen die Größe, ohne private Header/OS-Seitenrundung. Stringinhalte sind separat allokiert (weiterhin bis 64 MiB je String).
- Referenzzählung und COW sind private Implementierungsdetails. Kein allgemeiner Heap-Allocator, Pointer, ABI, Slices, Resize fester Arrays, globale Arrays seit 0.0.16. `split()` und dynamisches Resize siehe DYNAMIC-ARRAYS.md.
- Bounds- oder Arrayallokationsfehler: Exitcode 80 und stderr; Array-Ownership-Fehler: 71. Quelltyp-/Längenfehler: Compile-Diagnose. COW kann zusätzliche Speicherallokation benötigen.
- Literal benötigt temporär 16 Byte pro Element auf dem Stack. Maximale Rekursion und kombinierte temporäre Werte bleiben OS-Stack-limitiert; kein Stackoverflow-Recovery.
- Keine Sicherheitszertifizierung. 0.0.7 Linux/Windows und 0.0.8-Funktion vom Anwender bestätigt. Die 0.0.9-Runtime wurde auf Linux, als PE32+-Cross-Build und Win64-Heap-API-Mock geprüft; echte Windows-Ausführung dieser Version offen.

### 16.4 Test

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

### 16.5 Vollständiges Beispiel

```bjs
// Fixed-length, statically typed arrays. Copies have value semantics.
function total(values: i32[4]): i64 {
    let result: i64 = 0;
    for (let i = 0; i < values.length; i++) {
        result += values[i];
    }
    return result;
}
function change(values: i32[4]): i32[4] {
    values[0] = 100;
    return values;
}
function main(): i32 {
    let numbers: i32[4] = [10, 20, 30, 40];
    let copy = change(numbers);
    copy[1] = 99;
    print(numbers[0]);
    print(copy[0]);
    print(copy[1]);
    print(total(numbers));
    print(numbers.length);
    print(sizeof(i32[4]));
    print(alignof(i32[4]));
    let names = ["Anna", "Béla", "🌍"];
    let other = names;
    other[1] = names[0] + "!";
    print(names[1]);
    print(other[1]);
    print(other[2].length);
    let huge = [2u128 ** 100u128, 5u128];
    print(huge[0]);
    return 0;
}
```

## 17. Dynamische Arrays und Split

### 17.1 Sprachvertrag

```bjs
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

### 17.2 String-Split

```bjs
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

### 17.3 Private Implementierung

- Frontend: internierte TARRAY+Index-Typen; Länge 0 dynamisch, sonst fest (seit 0.0.11). Pseudotyp TEMPTYARRAY für [] ist kein speicherbarer Werttyp; kompatible T[]-Konvertierung emittiert Allokation. Nichtleere Literale bleiben statisch typisiert. Die Benutzersicht ist Wertsemantik, die private Darstellung ist ein Handle.
- Der gemeinsame Arrayheader wächst von 32 B (0.0.8) auf 48 B. Offsets: rc=0, len=8, elementType=16, elementWidth=24, cap=32, reserved=40, Payload=48. Alle Felder sind qwords. Payload enthält natürlich ausgerichtete kompakte Elemente. Speicher für cap*elementWidth+48 über OS. len<=cap; cap*elementWidth+48 muss als positive signed-64-Bit-Größe darstellbar sein. 0<=len für dynamische bzw. len=N für feste Werte. Nur aktive Zellen [0,len) besitzen Werte, nicht reservierte Kapazität.
- Feste Literale beginnen mit Kapazität N; [] mit 0. Wachstum bei voller Kapazität: max(4,2*cap), mit Überlaufprüfung und exakter Mindestkapazität nahe der Adressgrenze. Einzige Referenz und freie Kapazität: push schreibt in vorhandenen Speicher. Bei Bedarf wird ein neuer Bereich angelegt; bei geteiltem Array werden aktive Zellen unabhängig kopiert, verwaltete Kindreferenzen retained. Pop verringert Länge und überträgt Ownership des entfernten Elements an den Aufrufer; keine Schrumpfung, keine doppelte Freigabe. Alte inaktive Zellen werden nicht gelesen oder gedroppt. Bei einem geteilten Array trennt Pop die Werte zunächst per COW. Array-Freigabe verwendet Kapazitätsgröße, droppt aber nur aktive Zellen.
- Compiler lädt die benannte Slot-Referenz erst nach Push-Argumentauswertung; der Slot überträgt Ownership an Runtime und nimmt anschließend den aktualisierten Handle auf. Push-Rückgabewert i64 und Pop-Rückgabewert T werden getrennt vom Handle übertragen. Verworfenes verwaltetes Pop wird freigegeben. Normales Programmende prüft weiterhin live_arrays/live_records/live_strings.
- Split baut ein Array mit demselben geometrischen Wachstum auf, kopiert Felder über vorhandenen UTF-8-Span-Helfer, transferiert String-Ownership in jede Zelle und gibt Quelle/Separator frei. Kein libc, kein Interpreter, keine zusätzlichen OS-Imports.
- Native Exporte: bjs_array_empty, bjs_array_push, bjs_array_pop, bjs_string_split. Private Instruktionstabelle und Runtime-Templates aktualisiert. Der Standalone-Compiler bleibt eine einzelne native Datei, ohne Python oder externe Buildwerkzeuge im normalen Betrieb.

### 17.4 Fehler und Grenzen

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

### 17.5 Plattform- und Teststatus

Der Anwender hat am 20.12.2026 nach Auslieferung von 0.0.8 gemeldet, dass die Version funktioniert. Umfang des konkreten Tests nicht angegeben; dies ergänzt die Linux-/Windows-Bestätigung von 0.0.7. 0.0.9 wurde nativ unter Linux, per PE-Cross-Build und Windows-Host-/Runtime-Mocks unter Linux geprüft; erneute reale Windows-Ausführung der neuen Version noch offen.

Beispiel: examples/dynamic-arrays.bjs; bytegenaue Ausgabe examples/EXPECTED-DYNAMIC-ARRAYS.txt. Linux: ./tools/build-native.sh, ./tests/smoke-native.sh. Windows CMD: tools\build-native.cmd, tests\smoke-native.cmd. Details: TESTREPORT.md.

### 17.6 Vollständiges Beispiel

```bjs
// Dynamic arrays are typed, with the same independent value copies as T[N].
function collect(): string[] {
    let parts: string[] = [];
    parts.push("Bit" + "JS");
    parts.push("🌍");
    return parts;
}
function main(): i32 {
    let numbers: i32[] = [];
    print(numbers.length);
    print(numbers.push(10));
    numbers.push(20);
    numbers.push(30);
    let copy = numbers;
    print(copy.pop());
    copy[0] = 99;
    print(numbers[0]);
    print(copy[0]);
    print(copy.length);
    print(numbers.length);
    let fixed = [1, 2];
    let dynamic: i32[] = fixed;
    dynamic.push(3);
    print(fixed.length);
    print(dynamic.length);
    let names = collect();
    print(names.pop());
    print(names[0]);
    let fields = "Anna;Béla;🌍;;".split(";");
    print(fields.length);
    for (let i = 0; i < fields.length; i++) {
        print(`[${fields[i]}]`);
    }
    let scalars = "a🌍ä".split("");
    print(scalars.length);
    print(scalars[1]);
    let wide: u128[] = [1u128];
    wide.push(2u128 ** 100u128);
    print(wide.pop());
    print(wide.length);
    return 0;
}
```

### Historische Handbuchprüfung 0.0.9

Alle 21 vollständigen bjs-Beispiele wurden mit leerem PATH für Linux und Windows kompiliert. Alle 21 Linux-Programme lieferten Exitcode 0 ohne stderr. Die vorherigen Beispiele waren in früheren Releases geprüft; neue dynamische Ergebnisse stimmen mit den dokumentierten Kommentaren und der Referenzausgabe überein. Windows-Ausgaben kompiliert, nicht unter echtem Windows ausgeführt.


## 18. Structs und Enums

### Zweck und Sprachvertrag

BitJS soll objektorientiert werden, nicht nur eine prozedurale Sprache bleiben. Dieser Meilenstein ergänzt nominale Typidentität, deklarierte Felder, natürlich ausgerichtete Layouts und deterministische Ownership strukturierter Werte. **Structs sind Werttypen, keine Klasseninstanzen.** Seit 0.0.12 existieren referenzartige Objekte mit Konstruktoren und Methoden. Zugriffsschutz seit 0.0.14, Vererbung seit 0.0.15 und Interfaces seit 0.0.17; Destruktoren folgen.

```bjs
enum Role: u8 { Guest = 0, Member = 1, Admin = 2 }

struct Person {
    active: bool;
    age: i32;
    name: string;
    role: Role;
}

function promote(p: Person): Person {
    p.role = Role.Admin;
    return p;
}

function main(): i32 {
    let a = Person {
        active: true,
        age: 23,
        name: "Anna 🌍",
        role: Role.Member
    };
    let b = promote(a);
    b.name = "Béla";
    print(a.name);
    print(a.role == Role.Member);
    print(b.name);
    print(cast<u8>(b.role));
    print(sizeof(Person));
    print(alignof(Person));
    return 0;
}
```

Ausgabe: Anna 🌍, true, Béla, 2, 24, 8 (je eine Zeile).

- Deklarationen stehen auf Dateiebene; Structs und Enums dürfen seit 0.0.22 auch nach der ersten Verwendung stehen. Die bestehenden Funktionen werden weiterhin in Quellreihenfolge kompiliert. Typnamen sind in einer separaten globalen Typnamenstabelle, doppelte Typnamen werden abgewiesen. Lokale Namen haben bei Werteausdrücken Vorrang; einen Typnamen daher nicht mit einer lokalen Bindung verdecken, wenn man seine Literale verwenden möchte.
- Nominale Typdeklarationen und Membertabellen wachsen nach Bedarf. Structs und Enums benötigen mindestens einen Member. Keine leeren Typen, Forward-Declarations oder generischen Typen. struct und enum sind reserviert. Membernamen folgen den normalen ID-Regeln, keine reservierten Wörter.
- Seit 0.0.11 sind Structfelder und Arrayelemente alle konkreten Werttypen außer void, einschließlich bereits deklarierter Structs, Enums und verschachtelter Arrays; seit 0.0.12 auch Klassenreferenzen. Keine rekursiven Typen, Union, Bitfields, Tuple oder Pointer. Siehe AGGREGATES.md/Kapitel 19.
- Konstruktion: `Type { field: expr, ... }`. Alle Felder genau einmal in ihrer Deklarationsreihenfolge; kein ausgelassenes Feld und kein abschließendes Komma. Ausdrücke genau einmal von links nach rechts; normale verlustfreie Integer-/Literal-Konvertierungen. Structdeklarationen selbst benötigen kein abschließendes Semikolon nach der schließenden Klammer; Felder enden mit Semikolon.
- `value.field` liest aus einer beliebigen Struct-Expression, auch Rückgabe oder temporärem Literal. Folgezugriffe auf den Feldwert (z.B. `p.name.length`) sind möglich.
- `binding.field = expr;` an einer benannten mutable Wurzelbindung und verketteten Feld-/Indexpfaden; keine Mutation von const oder temporären Lvalues, seit 0.0.12 auch Compound-Assignment und Postfix-Inkrement/Dekrement als Anweisung/for-Update. RHS wird vollständig ausgewertet, bevor der aktuelle Slotwert verändert wird.
- `let b = a;`, Parameter, Rückgabe, Ganzstructzuweisung und gleichartige ternäre Zweige erhalten unabhängige Wertsemantik. Kein impliziter oder expliziter Cast zwischen unterschiedlichen Structtypen, auch wenn Felder und Layout gleich sind. Identitätscast ist möglich. Keine Struct-Gleichheit, Arithmetik, Direktdruck, toString/Interpolation. Felder einzeln verwenden.

### Enums

```bjs
enum Status: i8 { Error = -1, Idle = 0, Ready = 1 }

function check(s: Status): bool {
    return s == Status.Ready;
}

function main(): i32 {
    const s: Status = Status.Ready;
    print(check(s));
    print(cast<i8>(Status.Error));
    print(sizeof(Status));
    return 0;
}
```

Ausgabe: true, -1, 1.

- Expliziter underlying-Typ: i8/i16/i32/i64/u8/u16/u32/u64 bzw. entsprechende primitive Aliase. Keine 128-Bit-Enums, keine Float-/String-Enums.
- Jede Variante benötigt einen expliziten Integerliteralwert, optional mit vorangestelltem Minus. Dezimal/hex/binär/oktal nach Lexerregeln. Der Lexer prüft die Magnitude eines Suffixes; danach prüft die Deklaration den mathematischen vorzeichenbehafteten Wert auf Darstellbarkeit im underlying-Typ. Seit 0.0.20 ist die exakte signed Minimum-Magnitude unmittelbar hinter Minus zulässig, z.B. `-9223372036854775808i64`. Kein allgemeiner konstanter Ausdruck, kein Auto-Inkrement, keine doppelten Werte oder Namen. Abschließendes Komma erlaubt.
- `Type.Variant` liefert Wert vom nominalen Typ, kein Integer. Zwei unterschiedlich benannte Enums bleiben inkompatibel, auch bei gleicher Repräsentation. Nur Zuweisung/Argument/Return desselben Typs, Identitätscast, `==` und `!=` desselben Typs, bedingte Ausdrücke mit identischen Zweigtypen. Kein <, >, Bit-/Arithmetik, ++/--, impliziter Integercast, Cast aus Integer in Enum oder zwischen Enums. Expliziter Cast zum exakt deklarierten underlying-Typ ist erlaubt; anschließend normale numerische Operationen möglich. Direkter Druck/Interpolation ist verboten. Enum-Ausgabe z.B. `print(cast<u8>(Role.Member));`.
- Enumwerte werden ungeboxt gespeichert; Größe und Ausrichtung wie underlying-Typ. Es gibt keine Runtime-Allokation nur für ein Enum.

### Natürliches Layout

Feldreihenfolge unverändert. Jedes Feld beginnt am nächsten Vielfachen seiner logischen Ausrichtung; Gesamtlänge wird auf die maximale Feldausrichtung aufgerundet. String ist ein 8-Byte-Handle, 128-Bit-Typen haben 16 Byte und Ausrichtung 16. Bool/u8/i8 = 1, i16/u16 = 2, i32/u32/char/f32 = 4, i64/u64/f64 = 8. Enumfelder wie underlying. `sizeof(Person)` ist die logische Payloadgröße, nicht der Heapheader oder Frame-Slot. Seit 0.0.11 speichert die private tatsächliche Payload verschachtelte Aggregate als 8-Byte-Handles. `alignof(Person)` liefert die maximale Feldausrichtung.

| Person-Feld | Offset | Größe | Ausrichtung |
|---|---:|---:|---:|
| active | 0 | 1 | 1 |
| age | 4 | 4 | 4 |
| name | 8 | 8 | 8 |
| role | 16 | 1 | 1 |
| Gesamt | – | 24 | 8 |

Padding: Bytes 1–3 und 17–23. Physische und logische Layoutgrößen werden mit geprüften 64-Bit-Operationen berechnet. Compiler-/Runtime-Layout ist noch **kein öffentliches C-/SysV-/MSVC-ABI**. Keine Adressoperatoren oder Feld-Offset-Builtin.

### Private Implementierung

- src/records.s: nominale Typcodes TENUM=0x10000 + Deklarationsindex bzw. TSTRUCT=0x20000 + Index, getrennt von TARRAY. Deklarationstabelle (64 × 128 Bytes) und Membertabelle (64 × 32 × 32 Bytes) im Compiler-BSS. Eine Deklaration wird erst nach Abschluss sichtbar. Feldtypen und kanonische Speicher-Tags werden getrennt gespeichert. Enumvarianten speichern kanonische 64-Bit-Werte; Range-/Duplikatprüfung im Compiler. Keine Typnamenauflösung durch Runtime.
- Layoutdeskriptoren werden als Bytefolge in der RX-BitJS-Codesektion ausgegeben: drei u64-Wörter für physische Payloadgröße, Feldzahl und Alignment/Flags; pro Feld u64 Offset und u64 gepackter Storage-Tag (Bits 0–7)/Breite (Bits 8–15). Ein Sprung überspringt Descriptorbytes. Auflösung per RIP-relativem Label durch beide Backends, keine absoluten Adresskonstanten im Code. Descriptor wird im Runtimeheader gespeichert.
- Structheap: Offset 0 = 64-Bit RC, +8 = Descriptorpointer, +16 = natürlich ausgerichtete Payload. OS-Seitenallokation via mmap/VirtualAlloc; 16-Byte-Startausrichtung. Header ist privat. Frame-/Argument-Slot bleibt 16 Byte (Handle in RAX, high word unbenutzt). Felder nutzen kompakte kanonische Primitive-Repräsentation, inklusive RDX:RAX für 128 Bit. Reuse der array_read_cell/array_write_cell-Helfer.
- bjs_record_new konsumiert gestapelte Feldwerte, überträgt managed Besitz direkt in die Payload. bjs_record_retain/release verwalten Referenzen; letzte Freigabe dropt alle verwalteten Felder, dann OS-Speicher. bjs_record_get konsumiert den Struct-Haltegriff, behält ein gelesenes managed Feld vor Freigabe des Structs. bjs_record_set konsumiert den Slot-Haltegriff plus RHS: nur falls RC>1 wird die Payload kopiert, dabei jedes managed Feld retained, danach alte Structreferenz released; das zu ersetzende managed Feld wird released, RHS übernommen. Ergebnis ist der neue Slot-Haltegriff.
- Compile-seitige Ownership an Symbol-, Ausdrucks-, Call-/Return- und Scope-Grenzen, inklusive Discard, break und continue. Live-Record-Zähler muss beim normalen Programmende null sein, ebenso String-/Arrayzähler. RC nicht atomar; keine Threads. Azyklische Typabhängigkeiten und Wertsemantik verhindern zyklische Heapstrukturen.
- Laufzeitcode 81: Struct-/Objekt-Allokationsfehler oder Ownership-Invariante. Feldnamen/Typen und init-Reihenfolge sind Compilezeitprüfung. Errors terminieren; kein Exception-Unwinding. Keine Sicherheitsfreigabe.
- Fünf neue native Exporte, ein zusätzliches statisches Instruktionsencoding (mov rcx,rsp), Descriptor-Bytes nutzen bestehenden Encoder. Compiler bleibt handgeschriebenes Assembly, ohne Python-/externe Tool-Abhängigkeit bei normaler Programmkompilation.

### Tests und nächste Etappe

Linux nativ, beide Zielbilder kompiliert; PE-Struktur sowie Win64-Host/Heap-API-Mocks erfolgreich. Volle Tests (optional Python), smoke-native.sh und smoke-native.cmd enthalten die neuen Beispiele, auf realem Windows noch auszuführen. Testprotokoll in TESTREPORT.md.

Seit 0.0.12 sind Klassen mit eigener Referenzsemantik, new/this, Konstruktoren und Methoden implementiert; siehe CLASSES.md/Kapitel 20. Sichtbarkeit und statische Mitglieder seit 0.0.14. Einfachvererbung, readonly und virtueller Dispatch seit 0.0.15; Interfaces und checked casts seit 0.0.17; Generics seit 0.0.18; Module seit 0.0.19; nächster Fokus Compilerqualität, Architektur und Performance; Überladung seit 0.0.31 (Kapitel 39); Properties und Lifetime-Ausbau danach.


### Historische Handbuchprüfung 0.0.10

Alle 23 vollständigen bjs-Beispiele dieser Fassung für Linux und Windows mit leerem Compiler-PATH kompiliert. Alle 23 Linux-Programme mit passenden Eingabefixuren ausgeführt, Exitcode 0 ohne stderr. Die beiden neuen Beispiele liefern exakt die oben dokumentierten Ergebnisse. PE-Ausgaben nicht auf realem Windows ausgeführt.


## 19. Verschachtelte Aggregate

### Sprachvertrag

Der Entwicklervertrag erweitert 0.0.10 um beliebig kombinierbare, aber azyklische Wertaggregate bis zur dokumentierten Tiefengrenze. Seit 0.0.12 kommen Klassen als Referenztypen hinzu; siehe CLASSES.md bzw. Kapitel 20.

```bjs
enum Role: u8 { Guest = 0, Admin = 1 }
struct Position { x: f64; y: f64; }
struct Player {
    position: Position;
    name: string;
    roles: Role[];
}
function main(): i32 {
    let players: Player[] = [];
    players.push(Player {
        position: Position { x: 10.0, y: 20.0 },
        name: "Max",
        roles: []
    });
    let other = players;
    other[0].position.x = 50.0;
    other[0].roles.push(Role.Admin);
    print(players[0].position.x);
    print(other[0].position.x);
    print(players[0].roles.length);
    print(cast<u8>(other[0].roles.pop()));
    return 0;
}
```

Ausgabe: 10.000000, 50.000000, 0, 1 (jeweils eine Zeile).

- Structfelder und Arrayelemente können alle konkreten Werttypen außer void enthalten, einschließlich zuvor deklarierter Structs, Enums und verschachtelter Arrays sowie seit 0.0.12 Klassenreferenzen. Zyklische Werttypdefinitionen sind auch innerhalb dynamischer Arrays verboten. Structs/Enums dürfen seit 0.0.22 vorwärts referenziert werden; Klassen/Interfaces bleiben geordnet. Das schließt self/Mutual-Recursion in Structdeklarationen aus.
- Structliteral vollständig, exakt in Deklarationsreihenfolge. Arrayliteral homogen; ohne Zielkontext müssen alle Elemente denselben inferierten Typ haben. Mit Zielkontext wendet jedes neue Element die regulären Kompatibilitätsregeln an. Nonempty literal [e1,...,eN] hat statischen Typ T[N].
- Suffixe werden links nach rechts gebunden: i32[3][2] ist ein äußeres Array mit 2 Elementen vom Typ i32[3]. Index zuerst äußere Dimension. i32[][] ist dynamisches Array dynamischer Arrays; Mischformen i32[3][] (dynamisch viele feste Dreierzeilen), i32[][2] (zwei dynamische Zeilen). Keine besondere Matrix-/Tensor-Runtime, alle Werte typisiert und RC/COW.
- Eine verlustfreie Array-Konvertierung darf an jeder Dimension feste Länge beibehalten oder von fest zu dynamisch wechseln; Blatt-Typen bleiben exakt identisch nominal bzw. primitiv. Kein dynamisch→fest, keine Änderung fester Länge und keine elementweise numerische Promotion. Die Konvertierung verändert keinen Speicher: kopierte Werte behalten Wertsemantik durch COW.
- [] bleibt ein untypisierter Pseudowert bis zum erwarteten dynamischen T[]-Kontext (Feldinitialisierung, Zuweisung, Parameter, Return, push-Argument, Cast). In einem kontextuell typisierten Arrayliteral mit dynamischer innerer Dimension werden leere Elemente und unterschiedlich lange Zeilen direkt typisiert, z.B. `let a:u8[][]=[[],[1,2],[3]];`. Ohne Kontext bleibt explizites cast<i32[]>([]) bzw. Cast der Zeilen erforderlich.
- Enumarray-Zellen verwenden die kanonische Repräsentation des underlying Integer, aber statische Typidentität bleibt nominal. Unterschiedliche Enums mit gleicher Repräsentation sind inkompatibel.

### Mehrdimensionale Arrays

```bjs
function main(): i32 {
    let fixed: i32[3][2] = [[1, 2, 3], [4, 5, 6]];
    let dynamic: i32[][] = fixed;
    dynamic[0].push(7);
    dynamic[1][0] = 99;
    print(fixed[1][0]);
    print(dynamic[1][0]);
    print(dynamic[0].length);
    print(sizeof(i32[3][2]));
    print(alignof(i32[3][2]));

    let ragged: i32[][] = [
        cast<i32[]>([1]),
        cast<i32[]>([2, 3]),
        cast<i32[]>([])
    ];
    ragged[2].push(42);
    print(ragged[2][0]);
    return 0;
}
```

Ausgabe: 4, 99, 4, 24, 4, 42.

### Gekettete Zugriffe, Mutation und Evaluation

- Lesezugriffe auf Structfelder/Arrayindizes sind beliebig verkettbar, auch auf temporären Resultaten. Für eine benannte Aggregat-Wurzel wird der aktuelle Wert vor den Indexausdrücken als owned Snapshot retained. Indexausdrücke genau einmal von links nach rechts; Bounds-Checks bei anschließender Traversierung. Bei allgemeinen temporären Receiver-Ausdrücken werden Index und nächster Zugriff schrittweise verarbeitet.
- Mutation: root.field[index].field = rhs; für eine benannte mutable lokale Bindung oder Parameter. Pfadindizes einmal von links nach rechts, anschließend RHS einmal, dann Traversierung des aktuellen Root-Slot-Werts und Bounds-Checks. Seit 0.0.12 auch Compound-Zuweisung und Postfix-Update als Anweisung: alter Pfadwert aus retained Snapshot vor RHS, Schreiben gegen aktuellen Root. Const-Array/Structwurzel blockiert direkte Mutation, const-Klassenwurzel erlaubt Objektmutation. Keine Pfadzuweisung auf temporären Resultaten; Methodenaufruf auf temporärer Klasseninstanz möglich.
- root.arrayField.push(value) und root[0].pop() sind Anweisungen oder Ausdrücke, einschließlich for-Update. Nur dynamische Zielarray-Dimension. Push liefert i64 neue Länge, Pop den entfernten statischen Elementtyp (auch Struct, Array, Enum). Verworfene managed Pop-Resultate werden released. Indexausdrücke vor Argument, dann aktuelle Root-Bindung laden; erfolgreiches Update schreibt den Root-Slot zurück. Die temporäre Snapshot-Referenz einer Resize-Expression wird vor COW freigegeben.
- Bei jeder Mutation werden entlang des Pfads nur geteilte Wertcontainer kopiert. Klasseninstanzen sind seit 0.0.12 ausdrücklich von COW ausgenommen: deren Identität und Änderungen bleiben geteilt. Keine Benutzer-Pointer.

### Layout und Grenzen

Logisches sizeof/alignof: Structfelder nach ihrer logischen Ausrichtung, Gesamtlänge gerundet auf maximale Ausrichtung. Fixed T[N] = N × sizeof(T), alignof(T); Dynamic T[] = 8/8. Enums wie underlying. Ein nested Struct zählt logisch mit seinem vollen eigenen Layout. Die Größe von Strings bleibt ein 8-Byte-Handle.

**Wichtig: private physische Darstellung ist bei verschachtelten Aggregaten nicht inline.** Array- und Struct-Unterwerte werden als 8-Byte-Handles gespeichert, selbst wenn ihre logische Layoutgröße größer ist. Structs haben deshalb ab 0.0.11 getrennte logische und tatsächliche Payloadgrößen/-ausrichtungen; fixed arrays von Structs haben physisch Handle-Zellen. sizeof/alignof beschreibt das logische Wertlayout, nicht die tatsächliche OS-Allokation oder C-ABI. Primitive/enum-Felder packen weiter natürlich. Öffentliche Adressen, repr(C), gepackte Structs und FFI werden später separat spezifiziert.

| Grenze | Wert |
|---|---:|
| Nominale Typen | dynamisch, maximal 2^28 IDs |
| Felder/Enum-Varianten je Typ | dynamisch; Stack-/Codegrenzen |
| Unterschiedliche internierte Arraytypen | dynamisch, maximal 2^30 IDs |
| Statische Aggregattiefe (Arrays/Structs kombiniert) | 64 |
| Logische Größe eines Werttyps | bis 2^63−1 Bytes, Überlaufprüfung |
| Elemente pro Arraydimension | fest positiv, dynamisch nichtnegativ; Layout-/Allokationsgrenzen |

Die Tiefengrenze begrenzt die statische Typabhängigkeit und rekursive Drops. Der tatsächliche Speicherverbrauch hängt von Elementen, Sharing, Stringinhalten und OS-Seitenrundung ab. Kein allgemeines Speicherbudget oder Stackoverflow-Recovery. Bounds/Allokation/Pop leer/Growth Fehler 80, Array-Ownership 71, Struct-Allokation/Ownership 81. Ungültige Typen/Pfade, zyklische Definitionen, Depth/Size-Limit, const-Mutation und falsche Konvertierungen sind Compilefehler.

### Private Compiler-/Runtime-Implementierung

- src/arrays.s: TARRAY+index statt Bitpacked Element/Länge. Internierte 32-Byte-Einträge: element type ID, count (0 dynamic), logical size, logical align, depth. Exact interning; Typ-IDs nur Compiler-intern. Rekursive kompatible Konvertierung vergleicht Dimensionen bis zum Blatt. String split erhält denselben internierten Typ wie string[].
- src/records.s: 184-Byte-Deklarationsrecord (ab 0.0.15) mit logischem Layout (+32/+40), physischem Layout (+64/+72), Depth (+80). Memberrecords behalten statischen Typ und kanonischen Storage-Tag getrennt; Offset bezeichnet physische Zelle. Descriptor seit 0.0.13: u64 Größe, u64 Anzahl, u64 Alignment/Flags und pro Feld u64 Offset/u64 gepackter Storage-Tag und Breite, RIP-relatives Label.
- Runtime-Storage-Tags 1..16 kanonische Primitive, Enum auf underlying abgebildet; 17 Record-Handle, 18 Array-Handle. Managed tags 6 (String),17,18 werden beim Kopieren retained und bei letzter Freigabe rekursiv released. Arrayheader bleibt 48 B, Elementtypfeld ist jetzt Storage-Tag statt statischem Typ. Recordheader 16 B. Kapazität wächst geometrisch wie bisher; Pop transferiert genau eine aktive Zellreferenz. Kein Zyklus erreichbar.
- src/arrays.s erfasst generische Pfade aus benannten Wurzeln, Compiler emittiert Index/Fieldnummern auf Stack. runtime/path.s: bjs_path_get konsumiert den retained Root-Snapshot und liest nacheinander (jeder Getter retain Kind und drop Elternwert). bjs_path_update konsumiert aktuellen Root plus RHS und optional Snapshot; detach des jeweiligen Containers, move-up des aktualisierten Kind-Handles beim Rücksprung; Resize-Ergebnis getrennt vom aktualisierten Root. Pfadmutationen nutzen nicht mehrfach die Indexausdrücke.
- Scope-Drops, Zuweisung, Call/Return und Discard weiterhin 16-Byte-Value-Slots und RDX:RAX. Normales Programmende prüft alle live_arrays/live_records/live_strings. Keine atomare RC, kein Exception-Unwinding.
- Zwei neue native Runtime-Exporte (81 insgesamt). 106 statische Instruktionsencodings. ELF/PE-Templates frisch erzeugt, beide Buildpfade und optionaler GNU-Legacy-Pfad aktualisiert. Keine Python-/Werkzeugprozesse bei normaler .bjs-Kompilation.

### Prüfungen und Ausblick

Siehe examples/aggregates.bjs, EXPECTED-AGGREGATES.txt, TESTREPORT.md und Smoke-Tests. Linux real ausgeführt, Windows PE und Win64-Mocks geprüft; echter Windows-Lauf für 0.0.11 bleibt offen. 0.0.12 ergänzt echte Klassen mit Referenzsemantik (CLASSES.md/Kapitel 20). Union/Bitfields, generische Typen, Pointer/slices/FFI, Modulgraph und formale Layout-Abnahme bleiben offen.


### Handbuchprüfung 0.0.11

Alle 25 vollständigen bjs-Beispiele dieser Fassung für Linux und Windows mit leerem Compiler-PATH kompiliert. Alle 25 Linux-Programme mit passenden Eingabefixuren ausgeführt, Exitcode 0 ohne stderr. Die beiden neuen Beispiele liefern exakt die oben dokumentierten Ergebnisse. PE-Ausgaben nicht auf realem Windows ausgeführt.

## 20. Klassen und Referenzsemantik


### 1. Deklaration und Instanziierung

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
- Instanzmethoden: `name(parameter: Typ, …): Rückgabetyp { … }` oder mit vorangestelltem `function`. Methoden sind standardmäßig direkt/statisch aufgelöst. Seit 0.0.15 auch virtual/override (Kapitel 23). Methodenüberladung seit 0.0.31 (Kapitel 39). Seit 0.0.14: statische Methoden ohne this, aufgerufen über den Klassennamen.
- Alle Signaturen eines Methodenteils werden vor dessen Körpern erfasst. Eine Methode kann daher eine später deklarierte Methode derselben Klasse aufrufen; auch Konstruktoren und gegenseitige Rekursion. Freie Funktionen und Struct-/Enum-Typen seit 0.0.22 auch vorwärts; Klassen-/Interface-Layouts bleiben geordnet.
- `this` ist ein eigener, nicht neu zuweisbarer Klassenparameter. Felder/Methoden werden über `this.field` bzw. `this.method(...)` angesprochen. Kein implizites unqualifiziertes Feld oder Methoden-Dispatch. Außerhalb eines Konstruktor-/Instanzmethodenkörpers kein `this`, insbesondere auch nicht in statischen Methoden.
- Die Parameter-/Rückgabetypen von Methoden dürfen die gerade deklarierte Klasse selbst verwenden. Felder haben dagegen nur bereits vollständig deklarierte Typen.
- Alle Klassenidentitäten sind nominal: zwei unterschiedliche Klassen mit identischen Feldern sind inkompatibel. Seit 0.0.15 sind sichere Upcasts auf Basisklassen kompatibel; kein strukturelles Typing oder ungeprüfter Downcast. Jede Instanz entsteht ausschließlich mit `new`.

### 2. Initialisierung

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

### 3. Identität und Lebensdauer

- `let b = a;` bei einer Klasse kopiert die **Referenz**, nicht die Felder. Beide Variablen behalten dieselbe Instanz. `a = new C(...);` bindet nur a neu. `const b` verhindert Neuweisung der Bindung, nicht Objektmutation.
- Klassenwerte in Parametern, Rückgaben, ternären Ausdrücken, Structfeldern, Arrays und anderen Klassenfeldern behalten ihre Identität. Receiver werden vor den Methodenargumenten ausgewertet und behalten eine eigene lebende Referenz.
- `==` und `!=` nur zwischen demselben Klassentyp: Objektidentität, keine Feldgleichheit. Beide Operanden werden owned ausgewertet und nach dem Vergleich freigegeben.
- Structs und Arrays bleiben COW-Wertcontainer. Ein Containercopy ist keine Deep-Clone-Operation für die darin enthaltenen *Klasseninstanzen*. Er übernimmt die Referenzen. Austausch eines Arrayelements bzw. Structfelds trennt den Container wie vorher, Mutation des referenzierten Objekts bleibt geteilt.
- `const` an einer benannten Struct-/Arraywurzel verbietet Pfadzuweisung bzw. Resize; eine darin enthaltene Klassenreferenz kann aber gelesen und eine Methode darauf aufgerufen werden. `const` an einer Klassenwurzel (auch `this`) erlaubt Feldzuweisung, Resize und Methodenaufruf. readonly seit 0.0.15 (Kapitel 23).
- Die Lebensdauer ist deterministisch: behalten beim Lesen, Transfer an Parameter/Resultate/Felder, Freigabe bei Scope-Exit, frühem Return, Break/Continue, Neubindung und ungenutzten owned Resultaten. Beim letzten Release werden alle verwalteten Felder rekursiv freigegeben. Keine benutzerdefinierten Destruktoren oder weak references bisher.
- Klassen dürfen nicht sich selbst oder einen späteren Typ als Feld enthalten, auch nicht verschachtelt über Arrays oder Structs. Diese statische Regel verhindert zyklische Referenzgraphen ohne Garbage Collection. Der Rückgabe-/Parametertyp eigener Methoden darf die Klasse sein.
- Bei normalem Programmende müssen die Live-Zähler für Records (Structs und Objekte), Arrays und dynamische Strings null sein. Status 81 signalisiert Objekt-/Struct-Allokation oder Ownership-Verletzung. Bei fatalen Runtime-Traps kein Exception-Unwinding.

### 4. Felder, Methoden und Pfadupdates

- `obj.field`, `array[i].method()`, `new C().method()`, `obj.method().otherMethod()` und Feld-/Indexlesen aus temporären Rückgaben. Methoden können beliebige bereits unterstützte Typen oder void liefern. Methodenaufrufe und new dürfen als Anweisungen ihr Resultat verwerfen; es wird ggf. freigegeben.
- Benannte Wurzel für Feld-/Indexzuweisung und push/pop weiterhin erforderlich. `obj.method().field = …;` oder `new C().field = …;` ist kein Lvalue in dieser Version. Rückgabewert zuerst binden.
- Neu für alle benannten Aggregate: zusammengesetzte Pfadzuweisungen `+= -= *= /= %= **= &= |= ^= <<= >>= >>>=` mit denselben Binärtypregeln wie vorher; `++`/`--` als **Postfix-Anweisung oder for-Update** auf Integer-Feldern und -Elementen. Keine Präfix- oder Ausdrucksform für Pfadupdates. Normale lokale Integer-Bindungen unterstützen weiterhin beide Formen in Ausdrücken.
- Einfache Pfadzuweisung und Resize: Wurzelsnapshot vor Indexevaluation, Indizes genau einmal von links nach rechts, RHS einmal, dann Freigabe des Snapshots, Traversierung/Mutation der aktuellen Wurzel. Compound/Postfix: vor RHS wird zusätzlich der alte Pfadwert aus dem Snapshot gelesen; beim Schreiben derselbe Indexpfad gegen aktuelle Wurzel, inklusive Bounds-Checks. Kein zweites Ausführen der Indizes. Array-/Struct-COW an wertsemantischen Eltern, kein COW an Objekteltern. Für Klassen-Snapshot gilt Referenz-, nicht tiefe Snapshot-Semantik.

### 5. ABI, Layout und Grenzen

- X86-64, private BitJS-ABI. Klassenreferenz: 8 Byte, `sizeof(Class)` und `alignof(Class)` jeweils 8. Das ist die Referenz-, nicht die Heapobjektgröße; kein öffentliches C-kompatibles Layout. Array- und Structfelder mit Klassentyp speichern diese Referenz.
- Runtime-Recordheader (16 Byte): Referenzzähler + unveränderlicher Deskriptorzeiger. Felder folgen in einem privat ausgerichteten Payload; Strings, Arrays, Structs und Klassen als Handles, primitive Werte kanonisch gepackt.
- Deskriptor: u64 physische Größe, u64 Feldanzahl, u64 Alignment/Flags; Bit 7 der Flags markiert Referenzklasse. Je Feld: u64 physischer Offset, u64 gepackter Storage-Tag/Bytebreite. Leere Objekte besitzen einen eigenen Header ohne Felder. Record-Tag 17 bleibt für Structs und Klassen gemeinsam. `record_unique` prüft das Descriptor-Flag und klont nur Wertstructs.
- Klassen-Typ-ID 0x30000000+Deklarationsindex, Enum 0x10000000+, Struct 0x20000000+, Array 0x40000000+. Der Compiler separiert Methodennamensraum von globalen Funktionen über den Owner in F-Records. Zweipassige Signaturen verwalten auch Typen von Forward-/Mutual-Calls; Methodenkörper nutzen denselben Parser/Codegenerator wie globale Funktionen. Erste Pass überspringt Blöcke einschließlich verschachtelter Templateinterpolation, zweiter Pass validiert alle Körper.
- `new` emittiert zunächst Call des privaten Initialisierungslabels: Feldwerte auswerten, `bjs_record_new` aufrufen. Der erzeugte Handle besitzt eine Referenz; falls Konstruktor vorhanden, retain und eigener versteckter erster Parameter. Der Konstruktor konsumiert diesen beim Funktionsende. Die zweite Referenz ist das Resultat von new. Methoden werden direkt per Label aufgerufen. 16-Byte-Value-Slots auf Stack, Return RDX:RAX.
- Typ-, Member-, Funktions- und Parameterlisten wachsen dynamisch. Verstecktes this belegt einen zusätzlichen Argumentslot. Frame-/Adressbereich, OS-Stack und Speicherkapazität bleiben reale Grenzen. Aggregattiefe 64; Parser-/Scanner-Tiefe 128. Siehe DYNAMIC-COMPILER.md.
- Ein zusätzlicher Runtime-Export: `bjs_record_eq` (82 insgesamt). Keine zusätzlichen Encoder-Instruktionsmuster nötig. Beide Runtime-Templatebytes aus Linux regeneriert; Windows-Bootstrap via tools/build-native.cmd benutzt den Snapshot. Keine externen Werkzeuge bei normaler Programmkompilation.

### 6. Noch offen

Destruktoren/RAII-APIs, null/Option, weak references, rekursive Objektgraphen, generische Typen (seit 0.0.18) und Modulgraph (seit 0.0.19). readonly, Vererbung und virtual/override seit 0.0.15. Der aktuelle Stand implementiert Klassen, keine voll ausgebaute OOP-Sprache. Kein öffentliches FFI-ABI. Referenzzählung nicht atomar; keine Threads. Echte Windows-Ausführung 0.0.18 steht aus; PE- und Win64-ABI-Mockprüfungen siehe TESTREPORT.md.

### Handbuchprüfung 0.0.12 (historisch)

Alle 27 vollständigen bjs-Beispiele dieser Fassung mit leerem Compiler-PATH für Linux und Windows kompiliert. Alle 27 Linux-Programme mit passenden Eingaben ausgeführt, Exitcode 0 ohne stderr; beide neuen Klassenbeispiele mit exakt dokumentierter Ausgabe. Windows-PE-Ausgaben nicht auf echtem Windows ausgeführt.

## 21. Dynamische Compilerarchitektur (0.0.13)

# 0.0.13 – Dynamische Compilerarchitektur

## Ziel

Die Kapazitäten des frühen Prototyps sind keine Sprachsemantik. Seit 0.0.13 wachsen Quelle, interne Text-IR, native Image-Puffer, Symboltabellen, Parameterlisten und Labelinformationen nach Bedarf. Auch Arraylängen und der physische Record-Deskriptor sind erweitert. Der Compiler bleibt vollständig in handgeschriebenem x86-64 Assembly; nach einmaligem Bootstrap keine Python-, GNU-Binutils- oder externe Runtime-Abhängigkeit bei normaler Kompilation.

| Ressource | 0.0.12 | 0.0.13 |
|---|---:|---|
| Quelltext | 256 KiB | dynamisch, 64-KiB-Lesechunks |
| Text-IR / generierter User-Code | je 4 MiB | dynamisch; Code durch rel32-/Imageformat begrenzt |
| Funktionen | 128 | dynamische Tabelle, stabile Funktionsrecords |
| Parameter | 8 inkl. this | dynamische Typvektoren, Stack-/Framegrenze |
| Lokale Bindungen | 256 | dynamische Tabelle, Stack-/Framegrenze |
| Nominale Typen | 64 | dynamische Tabelle, 28-Bit-Index |
| Member | 32 | dynamischer Vektor, Frame-/Codegrenze |
| Arraytypen | 8192 | dynamisches Interning, 30-Bit-Index |
| Arraylänge | 4096 | geprüfte 64-Bit-Größenarithmetik, Speicherverfügbarkeit |
| Logisches Layout | 64 MiB | maximal signed 64 Bit (2^63−1 Bytes) |
| Blocklabels / numerische Labels | je 262144 | dynamisch, quantitativ durch Speicher/Code begrenzt |

## Compilerinterner Speichervertrag

- src/memory.s: vector header = pointer und Kapazität in Bytes (je 64 Bit); vec_ensure wächst geometrisch ab 4096 Bytes, kopiert und gibt das alte Mapping frei. Überlauf und OS-Allokationsfehler werden vor Ausgabe mit Exitcode 1 diagnostiziert. Kein RWX-Speicher.
- Linux mmap/munmap, Windows VirtualAlloc/VirtualFree aus runtime/heap.s. Prozesslebensdauer für verbleibende Compilervektoren. Stabile Function-/Declaration-Objekte in 16-Byte-ausgerichteten Arena-Chunks (64 KiB Granularität, kein Kapazitätslimit). Tabellen enthalten stabile Zeiger. Keine parallelen Compiler-Threads.
- Quelle wächst während Dateilesen; während lexikalischer Analyse bleibt der Quellzeiger stabil. IR kann bei jedem emit wachsen, out_ptr wird nach einer Relokation neu berechnet. Der native Backend-Encoder hält Labels als Offsets, keine absoluten Imagepointer zwischen Passagen; bei Image-Wachstum werden Codebeginn und Cursor neu berechnet. Zwei Passagen, die erste legt die endgültige Länge fest.
- Funktionsrecord (112 B seit 0.0.15): Parametervektor +40/+48, Owner +72, Konstruktorflag +80. Localrecord (40 B) in dichtem Vektor; Slots weiterhin 16 B. Deklarationsrecord (184 B seit 0.0.15): Membervektor +112/+120, statischer Membervektor +128/+136, stabile Klassen-/Konstruktorpointer. Memberrecord (64 B seit 0.0.14) enthält u64 Offset, statischen Typ/Storage-Tag, Modifikatoren und seit 0.0.15 deklarierenden Owner (+48). Siehe Kapitel 23 für VTable-Layout.
- Type-ID-Klassen: Enum 0x10000000 + index, Struct 0x20000000 + index, Klasse 0x30000000 + index, Array 0x40000000 + index. ID 32 Bit; nominale Indexbreite 28 Bit, Arrayindexbreite 30 Bit. Die Indizes sind Compilerinternas, keine öffentliche ABI.
- Arraytyp-Eintrag (32 B): +0 u32 Element-ID, +4 u32 Tiefe, +8 u64 Länge (0 dynamisch), +16 u64 logische Größe, +24 u64 Alignment. Multiplikation/Alignment mit Überlaufprüfung. sizeof liefert u64, ohne Abschneiden auf 32 Bit.
- Record-Deskriptor ab 0.0.13: drei u64-Wörter (Payloadgröße, Feldanzahl, Alignment/Flags; Bit 7 = Klasse); pro Feld zwei u64-Wörter (Offset, Storage-Tag in Bits 0–7, Breite in Bits 8–15). Private Laufzeit-ABI bricht bewusst mit 0.0.12; neue Runtime-Templates und Compiler müssen zusammen ausgeliefert werden.
- Generierte Funktionen reservieren weiterhin den Stackframe vollständig; bjs_stack_probe liest jede berührte Stackseite vor sub rsp, insbesondere wichtig für Windows Guard Pages. Displacement und immediate Größen bleiben im signed disp32-Bereich (Frame maximal 0x7ffffff0). Temporäre Aufruf-/Literalelemente belegen zusätzlichen Stack. Kein Stackoverflow-Recovery.
- Runtime-Arrayheader bleibt 48 B. len/cap sind qwords. Geometrisches Wachstum, geprüfte Multiplikation und Addition der Elementbreite/Headergröße; nahe der Adressbereichsgrenze exaktes Mindestwachstum. COW, String-/Record-/Array-Retain und Release, Klassenidentität und Pop-Ownership bleiben semantisch unverändert.

## Was bleibt tatsächlich begrenzt?

Die Infrastruktur ist dynamisch, **nicht unendlich**. RAM, virtueller Adressraum, OS-Stack, Typ-ID-Breite, x86-64 signed rel32/disp32 und PE-/ELF-Layout begrenzen Programme weiterhin. Der native Codepuffer wird vor dem Überschreiten des rel32-Spans ab Runtime (knapp unter 2 GiB inkl. Layoutreserve) abgelehnt. Große statische Literale und Argumentlisten benötigen Stack; große Arraywerte liegen dagegen auf dem Heap. Weiterhin feste Schutzgrenzen: Aggregattiefe 64, Parser-/Scanner-Verschachtelung 128, dynamischer String 64 MiB, eingegebene Zeile 1 MiB, Float-Parser-Grenzen, Windows-CLI-Pfad-/Argumentpuffer. Linux-Overcommit oder OS-Stacküberlauf können einen Prozess dennoch von außen beenden. Keine Sicherheitsfreigabe für nicht vertrauenswürdige Produktionsquellen.

In 0.0.13 waren Namens-/Typ- und Member-Lookups linear; seit 0.0.22 gelten Hash-Indizes für zentrale Bindungen (Kapitel 30); viele unterschiedliche Deklarationen können quadratische Kompilierzeit verursachen. Dynamische Hash-Tabellen sind seit 0.0.22 teilweise umgesetzt; AST/typisierte IR, weg von kumulativen Stackslots und modulübergreifende Symbolauflösung sind nächste Architekturverbesserungen. Generics sind seit 0.0.18 implementiert; FFI und Self-Hosting sind separat zu entwickeln; private/static, Vererbung und Interfaces sind in späteren Kapiteln beschrieben.

## Praktisches Beispiel

```typescript
function main(): i32 {
    let a: i32[] = [];
    for (let i=0; i<20000; i++) {
        a.push(i);
    }
    let b = a;
    b[19999] = 42;
    print(a.length);
    print(a[19999]);
    print(b[19999]);
    print(sizeof(u8[4294967297]));
    return 0;
}
```

Erwartet: 20000, 19999, 42, 4294967297 (je Zeile). sizeof alloziert den beschriebenen Typ nicht. Diese Version unterstützt statische Typgrößen oberhalb von 4 GiB, nicht automatisch reale Allokationen dieser Größe. Das mitgelieferte examples/scaling.bjs ergänzt einen Klassenmethoden-Aufruf mit zwölf expliziten Parametern.

## Bauen / testen

Windows-CMD (MinGW64 x64-Binutils im PATH):
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\scaling.bjs -o scaling.exe
scaling.exe
tests\smoke-native.cmd
```
Linux x86-64:
```bash
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/scaling.bjs -o scaling
./scaling
./tests/smoke-native.sh
```

Native Compiler cross-compilieren für beide Targets; --target windows-x86_64 bzw. --target linux-x86_64. Die Binärdistribution benötigt für normale Kompilation keine zusätzlichen Buildwerkzeuge. Python wird nur für optionale automatisierte Tests/Datengeneratoren benutzt.

## Verifikation

Über die alten Grenzen hinaus: 530 globale Zusatzfunktionen, 300 Parameter, 600 weitere lokale Bindungen, 130 nominale Typen, 4200 u128-Felder und 67200 Byte Record-Payload (COW/letztes Feld), 8250 unterschiedliche Arraytypen, 6000-Element-Literal, 20000 dynamische Elemente mit COW, Split über 4096, sizeof über 4 GiB, >256 KiB Quelltext, >4 MiB generiertes Image und über 262144 Block-/numerische Labels. Linux-RLIMIT_AS erzwingt Compiler-Allokationsfehler und kontrolliert, dass eine vorhandene Zieldatei unverändert bleibt. Größenüberläufe werden synthetisch geprüft; tatsächliche Maximalallokationen sind nicht testbar. Windows-PE/Layout und Win64-API-Mocks geprüft, echte Windows-Loader-Ausführung der neuen Version nicht durchgeführt.

**Handbuchprüfung 0.0.13 (historisch):** 28 vollständige Beispiele mit leerem Compiler-PATH für Linux und Windows kompiliert und real auf Linux ausgeführt; 27 Ausgaben bytegenau gegenüber dem vorherigen Release verglichen, das neue Beispiel mit erwarteten Werten. Vollständige Regressionsergebnisse: 294/298 native (4 Skips), 295/298 Legacy (3 Skips), 14/14 Standalone, 17/17 Win64-Mocks. Reale Windows-Ausführung nicht bestätigt.

## 22. Zugriffsschutz und statische Klassenmitglieder (0.0.14)

Historischer Abschnitt zur Einführung in 0.0.14; Kapitel 23 und 24 erweitern den Vertrag. 0.0.14 inzwischen vom Anwender auf beiden Plattformen bestätigt.
# BitJS 0.0.14 – Zugriffsschutz und statische Klassenmitglieder

## 1. Neue Sprachfunktionalität

Klassen erhalten die Schlüsselwörter public, private, protected und static. Sie sind im gesamten Quelltext reserviert. Member ohne Sichtbarkeitsmodifikator bleiben wie bisher public. Structs, Enums und freie Funktionen erhalten keine Klassenmodifikatoren.

| Deklaration | Bedeutung |
|---|---|
| public | Zugriff aus jedem Kontext |
| private | Zugriff ausschließlich aus Instanz- oder statischen Methoden bzw. Konstruktoren derselben deklarierenden Klasse |
| protected | Derzeit dieselbe Zugriffskontrolle wie private; Nachkommenzugriff folgt mit Vererbung |
| static | Klassenweiter Speicher bzw. Methode ohne versteckten this-Parameter |

Sichtbarkeit und static sind kombinierbar und dürfen in beliebiger Reihenfolge stehen; höchstens ein Sichtbarkeitsmodifikator und ein static. Doppelte und widersprüchliche Modifikatoren sind Compilefehler. Feld- und Methodennamen teilen einen Namensraum innerhalb der Klasse; derselbe Name kann nicht zugleich ein statischer und ein Instanzmember sein. Überladung seit 0.0.31 (Kapitel 39). Felder bleiben vor Methoden/Konstruktoren zu deklarieren. Namen lokaler Bindungen verdecken wie bisher nominale Typnamen.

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

Initialisierer dürfen freie Funktionen unabhängig von deren Deklarationsposition und zuvor deklarierte Klassen verwenden (Initialisierungsschutz, Kapitel 30). Die gerade deklarierte Klasse wird erst nach Abschluss ihrer Felddeklarationen sichtbar. Daher sind eigene Klassentypen/Fabrikmethoden und Zugriffe auf eigene statische Felder in Feldinitialisierern **noch nicht** erlaubt; in Methodenkörpern sind diese Zugriffe möglich. Dies hält die Initialisierungsabhängigkeiten azyklisch, bis eine gesonderte mehrphasige Modul-/Typinitialisierung implementiert ist. Ebenso bleiben nicht vollständig deklarierte Typen in Feldern unzulässig.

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

readonly, Basisklassen/extends, geschützter Zugriff in Nachkommen, virtuelle/override-Methoden und dynamischer Dispatch; Interfaces und abstrakte Klassen seit 0.0.17 (Kapitel 25), Generics seit 0.0.18 (Kapitel 26), weiterer Objekt-Lifetime-Ausbau offen. Kein Mehrfacherbe, kein GC, keine zyklischen Heap-Objektgraphen in diesem Release. Keine reale Windows-Abnahme der neuen Version im Testsystem. Windows-Grundfunktion von 0.0.13 wurde vom Anwender am 20.12.2026 bestätigt.

**Historische Handbuchprüfung 0.0.14:** 29 vollständige Beispiele mit leerem Compiler-PATH für beide Ziele kompiliert, real auf Linux ausgeführt. 28 Ausgaben bytegenau gegenüber dem vorherigen Release verglichen; neues Konto-Beispiel exakt wie dokumentiert. 304/308 native und 305/308 Legacy-Regressionen, 15/15 Standalone, 20/20 Win64-Mocks; echte Windows-Ausführung von 0.0.14 war damals noch offen (nun bestätigt).


## 23. Vererbung und Polymorphismus (0.0.15)

Für Standardwerte und frei globale Variablen gilt die Ergänzung in Kapitel 24.

# BitJS 0.0.15 – Vererbung, Polymorphismus und readonly

Historischer Vertrag für 0.0.15-inheritance; die Interface-/Cast-Erweiterung in Kapitel 25 hat Vorrang. Er erweitert CLASSES.md und OOP-ACCESS-STATIC.md; bei Widersprüchen gilt dieses Kapitel. Die bisherige Syntax bleibt bis auf die fünf neuen reservierten Wörter extends, super, virtual, override und readonly erhalten.

## 1. Vererbung und Referenztypen

`class B extends A { ... }` deklariert genau eine Basisklasse. A muss eine bereits vollständig deklarierte Klasse sein. Damit sind zirkuläre Vererbungsbeziehungen ausgeschlossen. Leere und mehrstufig abgeleitete Klassen sind erlaubt. Keine Mehrfach-Klassenvererbung. Instanzen sind weiterhin RC-Referenzen mit sizeof/alignof von 8 Byte; Structs und Arrays bleiben COW-Wertcontainer.

- Eine B-Instanz enthält alle Instanzfelder von A samt privaten Feldern, danach ihre eigenen Felder; die Basisfeldindizes und physischen Offsets bleiben identisch.
- Basismethoden arbeiten auf demselben Objekt, nicht auf einer abgeschnittenen Kopie. Zuweisung B → A, Argument, Return, Structfeld, Arrayelement und expliziter `cast<A>(b)` behalten Identität und dynamischen Typ.
- Kein impliziter oder ungeprüfter expliziter Downcast. Gleichheit/Ungleichheit zwischen statisch direkt oder indirekt verwandten Klassentypen vergleicht Objektidentität; unverwandte Typen sind ein Typfehler. Laufzeit-Typabfragen und sichere explizite Downcasts wurden in 0.0.17 ergänzt (Kapitel 25).
- Mutable Arrays bleiben invariant: B[] wird nicht A[]. Ein neu konstruiertes, explizit typisiertes A[]-Literal darf seit 0.0.20 B-Objekte über den gewöhnlichen sicheren Upcast enthalten (z.B. `let a:A[]=[new B()];`). Die Invarianz bereits bestehender Arrays und der bedingte Ausdruck bleiben unverändert.
- Felder und Methodennamen dürfen nicht verdeckt werden (auch keine privaten oder statischen geerbten Namen). Seit 0.0.31 ergänzen andere Parametersignaturen die geerbte Methodengruppe; dieselbe Signatur erfordert weiterhin korrektes override. Konstruktoren besitzen einen Sondernamensraum (Kapitel 39).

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
- F_SIZE=112 (historisch, ab 0.0.22 128): Slotnummer **plus eins** an +96 (0 = direkter Call). Zweipassige Signaturregistrierung prüft overrides vor Emission des Descriptors und kompiliert anschließend die Bodies. this hat weiterhin den ersten 16-Byte-Argumentslot. Memberlookup und Subtypprüfung traversieren die Basiskette; Vektoren wachsen dynamisch.
- Runtime-Descriptor einer Klasse: bisheriger 24-B-Header (Payloadgröße, Feldzahl, Alignment/Bit7), anschließend pro Instanzfeld 16 B (Offset, Storage-Tag/Breite); neu danach u64 VTable-Slotzahl und pro Slot ein vorzeichenbehafteter 64-Bit-Offset vom Descriptor zur Methodenadresse. Keine Zeigerrelocation beim Laden nötig. Structdescriptor unverändert. Dieses Layout ist kein öffentliches FFI-ABI.
- Der Compiler setzt rcx=Slotindex, rdx=Gesamtargumentzahl und call bjs_virtual_call. Die Runtime liest den Receiver aus dem Stack, holt dessen dynamischen Descriptor und springt per indirektem Tail-Jump auf die Implementierung; das ursprüngliche Call-Return und alle Argumente bleiben unverändert. super.method nutzt den normalen direkten .LF-Aufruf. Ein neuer Runtime-Export, beide Runtime-Templates reproduzierbar aktualisiert.
- src/arrays.s und runtime/path.s prüfen readonly-Pfade und transportieren den RHS-Storage-Tag im oberen Byte der Path-Flags zur Zyklusprüfung; RC/COW-Lifetime und normale statische Felder unverändert. Runtime-DFS in runtime/record.s.
- Alle neuen produktiven Routinen in handgeschriebenem x86-64 Assembly, keine neuen DLL-Imports, kein Python, kein externer Assembler/Linker beim Übersetzen von Programmen.

## 8. Verbleibende OOP-Arbeit

Seit 0.0.17 in Kapitel 25 umgesetzt: Interfaces/implements, abstract/final, Laufzeit-Typprüfung und sichere Downcasts. Generics in Kapitel 26; offen: Properties/Getter/Setter, allgemeine forward/self-Referenzen, null/Option, weak/GC oder anderes ausgebautes Lifetime-Modell, Destruktoren sowie Modul-/FFI-ABI. Keine vollständige C++-/Java-/C#-Semantik behauptet. Tests und Plattformabnahme siehe TESTREPORT.md.

**Handbuchprüfung 0.0.15:** Alle 30 vollständigen Beispiele für ELF64 und PE32+ mit leerem Compiler-PATH kompiliert und auf Linux ausgeführt; sämtliche Ausgaben bytegenau geprüft. 317/321 native und 318/321 Legacy-Regressionen, 16/16 Standalone, 23/23 Win64-Mocks; insgesamt 674 bestanden, sieben Skips. Die neue Version benötigt eine reale Windows-Abnahme; 0.0.14 zuvor durch Anwender bestätigt.


## 24. Globale Variablen und Standardwerte (0.0.16)

# BitJS 0.0.16 – Globale Variablen und Standardwerte

Normativer Sprachvertrag für 0.0.16-global-bindings. Interface-Referenzen seit 0.0.17 gemäß Kapitel 25. Ergänzt die Variablen-, Array-, Struct- und Klassenregeln früherer Releases. Bei widersprüchlichen historischen Aussagen zu Initialisierung gilt dieses Kapitel.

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

- Freie let/const-Bindungen stehen zwischen Typ- und Funktionsdeklarationen auf Dateiebene. Keine frei stehenden ausführbaren Anweisungen. Seit 0.0.19 mehrere Quelldateien mittels Imports/Exports (Kapitel 27); keine extern exportierten globalen ABI-Symbole.
- Globale Variablen sind für alle **danach deklarierten** Funktionen, Initialisierer, Klassen und Methoden sichtbar. Die Definition muss vor der ersten Verwendung stehen. Direkte Vorwärtsreferenzen auf später deklarierte Variablen und direkter Selbstbezug des eigenen Initialisierers werden abgelehnt. Seit 0.0.22 sind spätere freie Funktionen aufrufbar; indirekter verfrühter Slotzugriff löst Trap 83 aus. Das ist die bestehende quellreihenfolgebasierte Compilersemantik, kein allgemeines mehrphasiges Modulsystem.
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

Allgemeine Vorwärtsauflösung und separate Initialisierungsgraphen (Module in Kapitel 27), Destrukturierung, nullable/Option und allgemeine selbstreferentielle Typen. Interfaces/abstract/final und sichere dynamische Casts folgen in Kapitel 25. String-Index bleibt lesend; Float-Literalregeln seit 0.0.20 erweitert. Die Einführung freier Variablen und der sicheren Standardwerte war der vorgezogene Anwenderwunsch; die nächste OOP-Ausbaustufe wird separat versioniert.

**Handbuchprüfung 0.0.16:** 32 vollständige Beispiele für ELF64 und PE32+ mit leerem Compiler-PATH kompiliert und auf Linux ausgeführt; alle Ausgaben bytegenau geprüft. 329/333 native und 330/333 Legacy-Regressionen, 17/17 Standalone, 25/25 Win64-Mocks; insgesamt 701 bestanden, sieben Skips. Die neue Version benötigt eine reale Windows-Abnahme.


## 25. Interfaces, abstract/final und sichere Casts (0.0.17)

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

Generics seit 0.0.18 (Kapitel 26); Properties/Getter/Setter, allgemeine Forward-Typauflösung, nullable/Option, weak references, Destruktoren/RAII und FFI; Module seit 0.0.19 (Kapitel 27). Mehrfach-Klassenvererbung ist ausdrücklich nicht Teil des Designs; mehrere Interfaces schon. String-Index bleibt lesend; Float-Literalregeln seit 0.0.20 erweitert. Keine automatische Flow-Typverfeinerung und keine Default-Interfacemethoden. Windows real noch abzunehmen. TESTREPORT.md fasst die durchgeführten Tests zusammen.

**Handbuchprüfung 0.0.17:** Alle 33 vollständigen Beispiele für ELF64 und PE32+ mit leerem Compiler-PATH kompiliert und auf Linux ausgeführt, sämtliche Ausgaben bytegenau erwartet. 343/347 native und 344/347 Legacy-Regressionen, 18/18 Standalone, 27/27 Win64-Mocks; insgesamt 732 bestanden, sieben Skips. Echte Windows-Ausführung noch abzunehmen.


## 26. Generics (0.0.18)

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

Automatische Typinferenz bei generischen Aufrufen, Typconstraints (extends/where auf Parametern), Default-Typargumente, eigene Methodentypparameter, Typalias-Deklarationen, partielle/volle manuelle Spezialisierungen, Higher-Kinded-/Const-Generics, Forward-Deklarationen und allgemeine zyklische Typgraphen. Vorlagenkörper werden bei konkreter Verwendung geprüft; unbenutzte Vorlagen werden noch nicht vollständig semantisch validiert. Kein generischer Enum. Eine Dateiscope-Deklaration, die erstmalig eine Spezialisierung benutzt, muss die Argumenttypen und deren Abhängigkeiten vorher verfügbar machen. Modulübergreifende Instanziierung exportierter Vorlagen seit 0.0.19; siehe Kapitel 27. Die vorliegende List<T> ist ein Beispiel, keine bereits eingebaute Standardbibliothek.

**Handbuchprüfung 0.0.18:** Alle 34 vollständigen Beispiele für ELF64 und PE32+ mit leerem Compiler-PATH kompiliert und auf Linux ausgeführt, sämtliche Ausgaben bytegenau erwartet. 360/364 native und 361/364 Legacy-Regressionen, 19/19 Standalone, 29/29 Win64-Mocks; insgesamt 769 bestanden, sieben Skips. Echte Windows-Ausführung noch abzunehmen.

## 27. Module, Import und Export (0.0.19)

# BitJS 0.0.19 – Module, Import und Export

Modul-Sprachvertrag seit 0.0.19, unverändert in 0.0.20. Die bisherige statisch typisierte Sprache einschließlich Klassen, Interfaces, Referenzsemantik und Generics (GENERICS.md) bleibt erhalten. Der native Compiler übersetzt jetzt zusätzlich einen Graphen aus .bjs-Quelldateien zu **einem** ELF64- oder PE32+-Programm. Die Benutzer benötigen weder Python noch einen externen Assembler, Linker, Präprozessor oder Paketmanager.

## 1. Syntax

```bjs
import { User, Role } from "./models.bjs";
import { List as Collection } from "./collections/list.bjs";
import "./startup.bjs";
```

- Importanweisungen gehören an den Anfang einer Datei, vor ihre erste Deklaration. Kommentare und Leerraum sind zulässig.
- In geschweiften Klammern stehen null oder mehr exportierte Namen, durch Kommas getrennt. Ein abschließendes Komma ist möglich. `as` legt einen lokalen Alias fest. Ein leerer Import (`import {} from "./file.bjs";`) hat die gleiche Lade-/Initialisierungssemantik wie der reine Seiteneffektimport.
- `export` steht unmittelbar vor einer Deklaration auf Dateiebene: `class`, `abstract class`, `final class`, `struct`, `enum`, `interface`, `function`, `let` oder `const`. Auch generische Varianten dieser Typen/Funktionen können exportiert werden.
- `import` und `export` sind reservierte Wörter. `from` und `as` sind kontextuelle Schlüsselwörter bei Imports; sie bleiben sonst normale Bezeichner. Die Präfixe `__bjs_m_` und `__bjs_g_` sind in Modulquellen für Compiler-intern erzeugte Namen reserviert.
- Semikolons am Ende jedes Imports und der Bindungsdeklarationen sind Pflicht. Die Syntax für Typen und Funktionen ändert sich sonst nicht.

## 2. Namensauflösung und Typidentität

Jede geladene Datei bildet einen eigenen Modulnamensraum. Ohne explizites export bleiben freie Deklarationen privat für die Datei. Andere Dateien müssen die exportierten Namen ausdrücklich importieren. Ein Import ist kein Re-Export. Ein Modul kann einen eigenen exportierten Adapter bzw. eine eigene Wrapper-Funktion definieren, um einen Vertrag weiterzugeben.

Zwei Module dürfen denselben privaten oder exportierten Bezeichner verwenden. Bei Importen in dieselbe Datei sind dafür unterschiedliche lokale Aliase erforderlich. Kollisionen zwischen zwei Imports oder zwischen Imports und eigenen Dateiscope-Deklarationen sind Fehler. In Modulen teilen sich freie Typ-, Funktions- und Bindungsnamen einen Dateiscope-Namensraum. Lokale Variablen und Parameter dürfen diesen wie bisher lexikalisch verdecken; Klassenmember gehören weiter zum jeweiligen Klassenscope. Klassen-Zugriffsschutz bleibt unverändert: Ein exportierter Typ macht seine private/protected Member nicht öffentlich.

Ein Alias verweist auf genau dieselbe Deklaration, denselben nominalen Typ oder denselben globalen Slot. Er erzeugt keine Kopie. Zwei unabhängig deklarierte Klassen/Structs/Enums/Interfaces mit gleichem Namen und gleicher Definition sind weiterhin unterschiedliche nominale Typen. Importierte mutable globale let-Bindungen sind les- und schreibbar; bei const bleiben die normalen Unveränderlichkeitsregeln bestehen. Lokale Schattenvariablen sind unabhängig.

Nur die parameterlose main-Funktion der als CLI-Eingabe angegebenen Wurzeldatei ist der Programmeinstieg. Eine importierte Funktion namens main kann (sofern exportiert) unter anderem Namen importiert und normal aufgerufen werden. Sie ersetzt nicht die main-Funktion der Wurzeldatei. Wie zuvor muss der Einstieg i32, i64 oder void zurückgeben.

## 3. Pfade und Modulgraph

- Importpfade sind doppelt gequotete, relative UTF-8-Dateipfade mit explizitem `./` oder `../` und kleingeschriebener Endung `.bjs`. Immer / als Trenner, auch auf Windows. Pfade mit Leerzeichen und Unicode sind möglich; Backslash, Doppelpunkt, rohe Steuerzeichen und Escapes sind unzulässig. Keine absolute Pfade, Paketnamen oder URL-Imports. Der zusammengesetzte Pfad einschließlich abschließender NUL darf höchstens 4064 Bytes umfassen (zusätzliche OS-Grenzen möglich).
- Auflösung relativ zum Verzeichnis des importierenden Moduls, nicht zum Arbeitsverzeichnis. Eine Quelle in models darf z. B. `import { X } from "../common.bjs";` verwenden. Der Compiler kollabiert .. nicht lexikalisch über Symlinks; das Betriebssystem löst den Pfad auf.
- Quelldateien müssen gültiges UTF-8 ohne rohe NUL-Bytes sein. Jede importierte Quelle wird ebenso validiert wie die Wurzel. Reguläre Quelldateien, keine FIFOs/Verzeichnisse. Eine fehlende/nicht lesbare Datei oder ein fehlender Export beendet die Kompilation mit Fehler.
- Deduplication anhand tatsächlicher Dateiidentität (Linux device/inode; Windows volume/file index), nicht bloßer Pfadschreibweise: Mehrfachimporte, z. B. über einen Diamond-Graphen, erzeugen nur eine Deklarationsmenge und eine Initialisierung. Der Loader kann dieselbe Datei erneut öffnen, um ihre Identität festzustellen.
- Zyklen im Importgraphen werden gemeldet (auch reine Typimporte). Maximal 128 gleichzeitig aktive Module inkl. Wurzel als Schutz des Compiler-Stacks; keine feste Gesamtzahl an Modulen. Beliebige getrennte Abhängigkeiten bis Ressourcen-/Imagegrenzen. Compiler ist noch nicht zur Verarbeitung nichtvertrauenswürdiger Quellen freigegeben; relative Imports können bewusst das Projektverzeichnis verlassen.
- Der Compiler prüft Eingabe-/Ausgabeidentität auch für importierte Dateien, damit kein Ausgabeprogramm eine Quelldatei überschreibt. Fehlgeschlagene Kompilationen veröffentlichen keine neue Ausgabe.

## 4. Initialisierungsreihenfolge und Ownership

Abhängigkeiten werden tiefenorientiert in Importreihenfolge verarbeitet: jede Datei erst nach ihren Abhängigkeiten und dann ihre freien Deklarationen in Quellreihenfolge. Für eine Datei A, die B und C importiert, wobei beide D importieren, ist die Initialisierungsreihenfolge D, B, C, A. Globale let/const-Bindungen und statische Klassenfelder werden wie vorher vor main genau einmal initialisiert. Beim normalen Programmende werden verwaltete Werte in umgekehrter Slot-Reihenfolge freigegeben. Ein Seiteneffektimport führt keine frei stehenden Anweisungen aus (diese sind nicht erlaubt); er erfasst die Deklarationen und deren Initialisierer. Auch nicht referenzierte globale Initialisierer einer geladenen Datei laufen.

Die bisherigen Regeln für Deklarationsreihenfolge, sichere Defaults (insbesondere keine implizit null-initialisierten Klassenreferenzen), COW-Werttypen, RC-Referenzen und Zyklen in Objektgraphen gelten unverändert. Seit 0.0.22 gilt der Deklarationspass auch in Modulen (Kapitel 30); Importzyklen bleiben unzulässig. Generische statische Felder werden bei der jeweiligen konkreten Spezialisierung in die geordnete Slotliste aufgenommen; die generische Vorlage selbst allokiert keine statischen Slots.

## 5. Vollständiges OOP-Projekt

Im mitgelieferten examples/modules/ liegen drei Quelltexte:

### models/user.bjs

```bjs
function normalize(value: string): string {
    return value;
}
export class User {
    private userName: string;
    constructor(name: string) { this.userName = normalize(name); }
    name(): string { return this.userName; }
}
```

### collections/list.bjs

```bjs
export class List<T> {
    private items: T[] = [];
    push(value: T): void { this.items.push(value); }
    get(index: i64): T { return this.items[index]; }
    count(): i64 { return this.items.length; }
}
```

### main.bjs

```bjs
import { User } from "./models/user.bjs";
import { List as Collection } from "./collections/list.bjs";

function normalize(value: string): string {
    return value + "!";
}
function main(): void {
    let users = new Collection<User>();
    users.push(new User(normalize("Nadine")));
    users.push(new User("Manuel"));
    print(users.get(0).name());
    print(users.get(1).name());
    print(users.count());
}
```

Ausgabe:

```text
Nadine!
Manuel
2
```

Die private freie Funktion normalize in models/user.bjs und gleichnamige Funktion in main.bjs haben getrennte Identitäten. Die Klasse User bindet ihre eigene normalize; der Aufruf in main bindet die lokale Version. Die generische Klasse List<T> steht in einer dritten Datei. Collection ist ein Alias derselben Klasse, keine zweite Vorlage.

Windows CMD (Quellarchiv, im bitjs-Verzeichnis):

```cmd
where as.exe && where ld.exe && where dlltool.exe
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\modules\main.bjs -o modules.exe
modules.exe
tests\smoke-native.cmd
```

Linux (Quellarchiv, im bitjs-Verzeichnis):

```sh
command -v as ld
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/modules/main.bjs -o modules
./modules
./tests/smoke-native.sh
```

Beim Binärarchiv entfällt der Bootstrap: unter Windows `bitjs.exe examples\modules\main.bjs -o modules.exe`; unter Linux nach `chmod +x bitjs` der Aufruf `./bitjs examples/modules/main.bjs -o modules`. Nur die Wurzel wird auf der CLI angegeben; Abhängigkeiten werden automatisch gefunden. Cross-Target mit --target windows-x86_64 bzw. linux-x86_64.

## 6. Kombination mit Generics

Exportierte generische Klassen, Structs, Interfaces und freie Funktionen sind normale importierbare Symbole. Konkrete Argumente werden an der Nutzungsstelle in deren Modulnamensraum aufgelöst; der Vorlagenkörper behält den Namensraum seiner Deklarationsdatei. Beispielsweise bedeutet Box<X> in A dasselbe wie Box<Y> in B, wenn X und Y Aliasnamen desselben User-Typs sind und Box dieselbe exportierte Vorlage ist. Ein gleichnamiger User aus einem unabhängigen Modul erzeugt eine getrennte Spezialisierung. Jede Spezialisierung besitzt ihre eigenen statischen Felder; Aliasnamen derselben Spezialisierung teilen die Felder. Private Nominaltypen aus der Vorlagendatei werden nicht durch bloßes Nennen im importierenden Modul sichtbar.

Die allgemeinen Einschränkungen der Generics (explizite Typargumente, keine eigenen Methodentypparameter, Instanziierungsreihenfolge, keine Constraints und keine allgemeine Forward-Typauflösung) bleiben bestehen.

## 7. Diagnose und Tests

Fehlermeldungen behalten ursprünglichen Dateipfad, Zeile und Spalte, auch bei einer spezialisierten Vorlage aus einer importierten Datei. Ladefehler nennen den betroffenen Pfad. Negativfälle: fehlender Export, doppelte lokale Names, unzulässige Pfade, spätere Imports, zyklische Imports, falsche nominale Typen, unzulässige const-Zuweisung und Schutz der Quellen.

`python tests/test_modules.py` führt optionale ausführliche native Regressionstests aus. Für den Compiler oder die Shell-/CMD-Smoke-Tests ist Python nicht erforderlich. Der Testreport dokumentiert getrennt Linux-Ausführung, PE-Struktur und Windows-API-Mocks; diese ersetzen keine echte Windows-Abnahme.

## 8. Implementierungsdetails und Grenzen

src/modules.s lädt Dateien über vorhandene native OS-Routinen, erfasst ihre Deklarationsnamen und Exporte, ermittelt Abhängigkeiten, bildet einen dynamischen Symbol-/Modulgraphen und erzeugt eine kompilierinterne, nach Abhängigkeiten geordnete Quellansicht. Imports und Exportpräfixe werden positionsgetreu durch Leerraum ersetzt. Anders als bei textuellem Include werden Namen unter ihren eigenen kanonischen Identitäten registriert und aufgelöst. Die ursprünglichen Dateiquellen und eine Positionsabbildung bleiben für Diagnosen erhalten. src/generics.s verwendet die kanonische Vorlagen- und Typargumentidentität im Spezialisierungscache; die vorhandene Generic-Positionsabbildung wird mit der Modulabbildung kombiniert. src/records.s, src/symbols.s und src/statements.s verwenden die kontextuelle Dateiscope-Auflösung. Modul-Alias-Lookup und Modulidentitätssuche bleiben linear; zentrale Compiler-Symbolindizes sind seit 0.0.22 hash-basiert; kein fester Gesamtmodulzähler. Der bisherige Typ-/Layout-/Codegenerator und direkte ELF-/PE-Imagewriter bleiben in Verwendung; keine neuen Runtime-Exporte und keine zusätzlichen OS-Imports.

Nicht implementiert: Default-Exports, Wildcard-/Namespace-Imports, Re-Exports, dynamische Imports, Paketmanager/Standardbibliotheksmodule, getrennte Objektdateien/inkrementielle Modullinks, allgemeine Forward-Auflösung und Importzyklen. Modulsyntax ist im nativen Compiler vorhanden; der optionale GNU-Legacy-STDIN-Backendpfad unterstützt sie mangels Dateikontext nicht. Normale Ein-Datei-Programme bleiben kompatibel, abgesehen von den neuen reservierten Wörtern. Diese Version wurde unter Linux real sowie für Windows mit PE- und Win64-Mock-Tests geprüft; reale Windows-Ausführung bleibt offen.

## 28. Qualitätsrelease und Benchmark-Suite (0.0.20)

# BitJS 0.0.20 – Compiler Quality

**Normativer Zusatz zur SPEZIFIKATION.md.** Die Phase stabilisiert die Sprache vor dem weiteren OOP-Ausbau. Unveränderte Grundsätze: statische Typisierung, COW für Wertaggregate, Referenzidentität und Ownership für Klassen, ein nativer x86-64-Compiler ohne Python, VM oder externe Compilerwerkzeuge im normalen Betrieb.

## Signed Integer-Minimum

Alle fünf signed Integer-Breiten können ihr Minimum direkt notieren:

| Typ | Beispiel |
|---|---|
| i8 | `-128i8` |
| i16 | `-32768i16` |
| i32 | `-2147483648i32` |
| i64 | `-9223372036854775808i64` |
| i128 | `-170141183460469231731687303715884105728i128` |

Dezimal, Hex, Oktal und Binär gelten wie bisher. Die exakt minimale Magnitude ohne Suffix für i64 ist als `-9223372036854775808` gültig. Die Sonderregel gilt unmittelbar hinter unary Minus, auch mit Leerraum/Kommentaren. Bare positive Magnitude, unary Plus davor, größere Magnituden oder Klammern direkt um die positive Magnitude sind ungültig. Beispiel: `(-128i8)` geht, `-(128i8)` nicht. Gewöhnliche signed/unsigned Operatorwraps und Castregeln ändern sich nicht. Enum-Werte mit signed Minimum verwenden dasselbe Token und überprüfen danach den underlying-Typ.

## Kontextuelle Arrayliterale

Ein ausdrücklich erwarteter Arraytyp (Initialisierer, Rückgabe, Ganzarray-Zuweisung, formaler Parameter, Feldinitialisierung, Pfadzuweisung oder push-Argument) liefert dem neu erzeugten Literal seinen Elementtyp. Bei bekannten verschachtelten Dimensionen wird der Kontext rekursiv weitergegeben. Der Literaltyp ist fest mit tatsächlicher Dimension und Elementtyp; fest→dynamisch bleibt ein kompatibler Handletransfer. Statisch erwartete feste Länge muss exakt passen.

```typescript
let a: u8[] = [1, 2, 255];
let b: i64[2] = [1, 2];
let rows: u8[][] = [[], [3, 4], [255]];
```

Jedes Element wird einmal links nach rechts ausgewertet. Nur normale Zuweisungskompatibilität (einschließlich in-range unsuffigierter Integer-Literale, verlustfreier Integer-Widening-Regeln, f32-Literalkontext, sicheren Referenz-Upcasts) ist zulässig. Keine stillen Casts oder Narrowing beliebiger Ausdrücke. Ohne Kontext exakt gleicher konkreter Elementtyp; leeres inneres Literal benötigt einen dynamischen Typkontext. Bereits existierende Arrays bleiben invariant; weder nachträgliches Retyping noch dynamisch→fest. Ternäre Zweige erhalten derzeit keinen neuen Arraykontext; explizite Casts behalten ihre bisherigen Regeln. Der Kontext gilt für das unmittelbar beginnende Literal, auch in Klammern, nicht für beliebige Subausdrücke oder den ganzen Operatorbaum.

## Kontextuelle Float-Literale und exakte Ausgabe

```typescript
let pi: float = 3.14159;
let negative: f32 = -(3.125);
let numbers: f32[] = [1.25, 2.5];
```

Ein einzelnes, unsuffigiertes dezimales Float-Literal im f32-Zielkontext wird direkt auf IEEE binary32 gerundet (ties-to-even), einschließlich Klammern und unary ±. Ohne Kontext gilt f64. Das f-Suffix bleibt explizit f32. Bereits typisierte Variablen sowie zusammengesetzte Ausdrücke (z.B. `1.0+2.0`) werden nicht implizit f32; Cast oder f-Suffix verwenden. Keine automatische Integer→Float-Konvertierung. Die bestehenden Syntax- und Overflow-/Underflowregeln bleiben gleich.

Compilerkern und Legacy-Backend teilen nun die exakte Dezimalkonvertierung. Der Codegenerator emittiert IEEE-Bitmuster als Immediate statt als textuelle .float/.double-Daten mit Sprung. Contextual Narrowing nutzt die originale Dezimalspanne, nicht einen schon gerundeten f64-Wert; es entsteht keine Doppelrundung. Fehler wie f64-Variable → f32 erhalten spezifische Typdiagnosen. Bei Überlauf verweist der Compiler auf die Literalposition.

print, write, toString und Template-Interpolation verwenden dieselbe Formatierung:

- Null (auch negative) und Nichtnullwerte mit 10^-6 ≤ |x| < 10^12: bisheriges festes Format, sechs Nachkommastellen; skaliert und zur Null gekürzt.
- Endliche Nichtnullwerte außerhalb des Bereichs: wissenschaftliches Format mit maximal 9 (f32) bzw. 17 (f64) signifikanten Stellen, korrekt gerundet (ties-to-even), ohne überflüssige Endnullen, e und explizites Exponentvorzeichen. Beispiele `1e-10`, `1e+15` und `4.9406564584124654e-324`. Diese Präzision reicht für den Roundtrip in den jeweiligen binären Typ.
- NaN, Inf, -Inf unverändert als nan, inf, -inf. Der normale Festformatpfad bleibt absichtlich nicht roundtrip-genau. Ein allgemeiner shortest-roundtrip-Formatter und Formatierungsoptionen bleiben offen.
- Grenzvergleich erfolgt mit dem tatsächlich gespeicherten Wert (f32 wird exakt zu f64 erweitert); ein f32-Wert knapp unter 10^-6 kann daher bereits wissenschaftlich erscheinen.

## Abgrenzung und Performance

Der Release-Stand korrigiert Sprache und Diagnose, führt aber keinen allgemeinen Optimierer, keine neue IR, keine Hash-Symboltabellen oder direkte Array-Fastpaths ein. Vorwärtsreferenzen freier Funktionen, konservative Return-Pfadanalyse und erst bei Instanziierung vollständig typgeprüfte Generics sind weiterhin dokumentierte Grenzen. Historischer Stand 0.0.20: Stringmutation, Properties, Überladung und FFI waren offen; Überladung seit 0.0.31.

Die sieben vom Anwender eingesandten BitJS/C-Paare sind unverändert unter benchmarks/ abgelegt. run.py ist optionales Entwicklungstestwerkzeug mit unabhängiger Referenz, Median und Einzelwerten. Kein Python/GCC im normalen Compilerpfad. Separate Performance-Dokumentation: BENCHMARKS.md. Der folgende, nun umgesetzte Milestone 0.0.21 fokussiert auf Array-Reads/Writes mit statisch bekanntem Elementtyp unter Erhalt der Bounds-Prüfung, COW und Auswertungsreihenfolge.

### Vollständiges Beispiel

```bjs
struct Sample {
    bytes: u8[];
    ratio: float;
}
enum Minimum: i8 { Value = -128i8 }

function makeBytes(): u8[] {
    return [1, 2, 255];
}
function main(): void {
    print(-128i8);
    print(-32768i16);
    print(-2147483648i32);
    print(-9223372036854775808i64);
    print(-170141183460469231731687303715884105728i128);
    print(cast<i8>(Minimum.Value));

    let data: u8[] = makeBytes();
    let copy = data;
    copy[0] = 42;
    print(data[0]);
    print(copy[0]);
    print(data[2]);

    let nested: u8[][] = [[], [3, 4], [255]];
    print(nested[1][1]);
    let sample = Sample { bytes: [1, 2], ratio: 3.14159 };
    print(sample.ratio);
    print(1e-10);
    print(1e15);
    print(5e-324);
}
```

Erwartete Ausgabe:

```text
-128
-32768
-2147483648
-9223372036854775808
-170141183460469231731687303715884105728
-128
1
42
255
4
3.141590
1e-10
1e+15
4.9406564584124654e-324
```

## 29. Optimierungsstufen und Array-Fastpath (0.0.21)


Datum: 22.12.2026. **Sprachsemantik unverändert gegenüber 0.0.20.** Die native Übersetzung bleibt vollständig in handgeschriebenem x86-64 Assembly; keine externe Compiler-Infrastruktur, kein Python/GCC im normalen Compilerbetrieb.

## CLI und Umfang

| Option | Wirkung |
|---|---|
| Keine Option / -O1 / -O 1 | Optimierte direkte primitive Array-Zugriffe und kleine Peephole-Passfolge. |
| -O0 / -O 0 | Allgemeiner Referenzpfad wie 0.0.20 ohne die neuen O1-Passes. Nicht zwingend byteidentische Executables zu 0.0.20 (Template/API und Opcode-Tabelle aktualisiert). |
| --emit-ir | Zeigt die interne textuelle ASM-Repräsentation nach den gewählten Passes. |
| -O2 / -O3 | Noch nicht implementiert, Diagnose statt stiller Pseudooption. |

Der getrennte GNU-Legacy-Compiler bleibt Referenz-Backend mit -O0. Beide nativen Ziele ELF64 und PE32+ benutzen denselben O1-Codegenerator. Kein allgemeines Constant Folding, keine DCE, keine neue IR oder Registerallokation in diesem Release.

## Direkter Zugriff: Auswahl und Korrektheit

Ein einfaches benanntes festes oder dynamisches Array mit statisch bekanntem Elementtyp (bool, char, i8..i128, u8..u128, f32/f64 und Enums mit zugrunde liegendem Integer) ist Kandidat für die Spezialisierung. In src/arrays.s bleibt die bisherige Parserlogik für Pfade, Typen und Mutabilität erhalten. Der Compiler sammelt zunächst die vollständige Index-/RHS-Emission mit normalem Snapshot.

Für einen einzelnen Leseindex oder eine einfache **=**-Indexzuweisung untersucht der Compiler den gerade erzeugten ASM-Abschnitt konservativ auf Aufrufe. Nur der nichtmutierende statische Slot-Load, bjs_static_load, ist als Ausnahme zugelassen. Alle anderen Calls (auch solche, die in Wirklichkeit rein sind) verhindern die Snapshot-Elision. Für die heute implementierte Sprache können nur solche Aufrufe oder explizit verwaltete Pfadoperationen die Array-Bindung neu binden/resize auslösen; keine Zeiger, By-Reference-Parameter, Threads oder beliebige Inline-ASM auf Sprachebene. Lokale skalare Prä-/Postinkremente dürfen im Index/RHS vorkommen; ein skalarer Slot kann den Arrayslot nicht aliasen.

Bei erfolgreichem Beweis entfernt der Compiler ausschließlich die zuvor emittierte Snapshot-Sequenz (das übrige Codefragment wird im Ausgabepuffer nach links verschoben; symbolische Labels bleiben erhalten). Index und RHS werden einmal, in ursprünglicher Reihenfolge und mit ursprünglicher Typprüfung, ausgewertet. Fehlerhafte Eingaben erreichen weiterhin dieselben typisierten Diagnosen. Der Root wird nach der Indexauswertung (Lesen) bzw. nach der RHS (Schreiben) geladen, was ohne mögliche Neubindung äquivalent ist. Falls der Beweis nicht gelingt, bleibt der vollständige allgemeine Pfad (Snapshot + Ownership) erhalten: Abruf liest vom alten, vor Indexauswertung gehaltenen Root; Schreiben mutiert den nach der RHS aktuellen Root.

### Schneller Lesezugriff

Bei einem i64-Array erzeugt O1 etwa (hier nach Laden des Roots und Indexes):

```asm
cmp rcx,[rax+8]
jae bjs_array_bounds_error
mov rax,[rax+rcx*8+48]
xor edx,edx
```

Der unsigned Bounds-Vergleich erkennt auch negative Indizes als ungültig. Er vergleicht gegen die **aktuelle** Arraylänge, nicht nur den statisch deklarierten Typ. Nutzdaten beginnen bei Header+48, RC bei +0, Länge bei +8. Breiten 1/2/4/8 werden mit gepackten SIB-/Offset-Operanden gelesen; 128 Bit verwenden einen um 4 verschobenen Index und zwei Qwords. Signed schmale Integer sign-extend, andere schmale Werte zero-extend. Kein generischer Pfad, keine Retain/Release-Kette pro zulässigem skalarem Zugriff.

### Schneller Schreibzugriff

Nach Index- und RHS-Auswertung lädt die Emission den aktuellen Root. Bounds-Prüfung bleibt vor jedem Store. Bei RC exakt 1 erfolgt der gepackte Store direkt (nur unmanaged Elemente); ein geteilter Root fällt auf bjs_array_set zurück, der exakt einen bisherigen Handle konsumiert und einen COW-Klon bzw. gültigen Root zurückgibt. Nur im langsamen Pfad wird der neue Handle in den Rootslot zurückgeschrieben. Fehlerhafte Ownership wird nicht als RC=1 behandelt. Keine in-place Mutation eines tatsächlich geteilten Arrays.

Nicht spezialisiert: verschachtelte oder über Struct-/Klassenfelder erreichte Arrays, string/Record/Klassen-/Array-Elemente, temporäre Array-Ausdrücke, .length/.push/.pop, +=/++/-- auf dem Arrayelement, Index/RHS mit nicht freigegebenen Calls. Alle bleiben funktional über den alten Pfad. Der Effektbeweis muss bei späteren Pointern, Threads, Referenzparametern oder neuer Mutationsemantik neu bewertet werden.

## Kleine, konservative Peephole-Passfolge

src/optimizer.s läuft nur im nativen O1 nach vollständig abgeschlossener Emission, vor IR-Export und zweipassigem Encoder. Der Pass arbeitet an vollständigen Zeilen bzw. exakt benachbarten Instruktionsfolgen, nicht über Labels, Calls oder Daten hinweg.

- Aufeinanderfolgendes push rdx; push rax; pop rax; pop rdx (z.B. Return ohne Ownership-Cleanup) entfällt. Ebenso push rax; pop rax.
- push rax; movabs rax,N; mov rcx,rax; pop rax wird zu mov ecx,N für 32-Bit-Zahlwerte oder movabs rcx,N für größere.
- Ein exakt benachbartes push rax; mov rax,[rbp-N]; mov rdx,[rbp-M]; mov rcx,rax; pop rax wird zu mov rcx,[rbp-N]; mov rdx,[rbp-M]. Der linke Operand in RAX, die obere Spur RDX und die Flags bleiben erhalten.
- Isoliertes movabs rax,N wird bei N <= 2^32-1 zu mov eax,N. Null wird als MOV geladen, nicht XOR (Flags bleiben erhalten).
- Die native Opcode-Tabelle kennt die neuen typenspezifischen Lade-/Store-Instruktionen und jae rel32. Die Runtime exportiert den bisherigen Bounds-Fehlerhandler. Windows-Template wurde aus Quellen neu erzeugt.

Kein allgemeines Constant Folding; bei print(1+2*3) bleiben Multiplikation und Addition erhalten. Kein beliebiges Instruction Scheduling, keine DCE, kein Inlining. Die textbasierte Schnittstelle bleibt eine Vorstufe; später ersetzt eine strukturierte typisierte IR den fragilen Teil der Architektur.

## Tests und Regression-Gate

- O0/O1-Differentialtests für alle zehn Integerbreiten/-vorzeichen: 600 erwartete Werte aus fester Zufallsfolge (300 Writes, je aktueller und alter Alias). Dazu feste Beispiele für f32/f64, bool, char, enum, signed/min, 128-Bit, Globals, COW und explizite Seiteneffekte.
- Negative/out-of-bounds-Traps in beiden Stufen (gleiche Exitcodes, stderr), darunter Schreibzugriff nach RHS-pop auf nun leeres Array.
- ASM-Shape-Tests: O1 direkte Skalarlasten und Unique-Check, O0 allgemeine Runtime; O1-Peepholes mit 32-/64-/128-Bit-Grenzen.
- Windows Compilerhost und Runtime mit Win64-API-Mocks; echte Windows-Ausführung bleibt Anwenderabnahme.
- benchmarks/run.py kennt --compare-o0, --baseline-compiler, --second-baseline-compiler, --max-regression. Die Gate-Option bricht nach Rohdatenspeicherung mit Fehler ab, falls ein Hauptbenchmark den erlaubten Median-Rückschritt überschreitet. Numerische Toleranz ist konfigurierbar, kein universeller Performance-Vertrag; Hostlast, Cache und Scheduling können Ergebnisse beeinflussen.

Alle sieben früheren Benchmark-Quellpaare bleiben unverändert. Messdetails siehe BENCHMARKS.md; vollständige Tests siehe TESTREPORT.md.


## 30. Deklarationspass und Symbolindizes (0.0.22)


Stand: 22. Dezember 2026. Normativer Zusatz zu SPEZIFIKATION.md; ältere anderslautende Ordnungsregeln in historischen Kapiteln sind für die hier beschriebenen Konstrukte aufgehoben.

## 1. Freie Funktionen

Alle nicht-generischen freien Funktionen der geladenen Module (einschließlich bereits konkret generierter Spezialisierungen) erhalten vor dem Kompilieren der Körper eine stabile Identität. Eine Funktion darf daher später im Quelltext definiert werden. Rekursion und gegenseitige Rekursion sind zulässig. Keine separate Prototyp-Syntax; seit 0.0.31 eine Identität pro Parametersignatur innerhalb einer Funktionsgruppe (Kapitel 39). Signaturen werden bei Bedarf aufgelöst, vollständige Körper weiterhin auch dann geprüft, wenn sie nie aufgerufen werden. Argumentanzahl, Typkonversionen, Rückgabepfadanalyse und Ownership bleiben unverändert.

```typescript
function main(): void {
    print(isEven(42));
}
function isEven(n: i32): bool {
    if (n == 0) { return true; }
    return isOdd(n - 1);
}
function isOdd(n: i32): bool {
    if (n == 0) { return false; }
    return isEven(n - 1);
}
```

## 2. Structs und Enums

Reine Werttypdeklarationen dürfen später stehen, auch als Parameter-/Return-Typ, verschachteltes Feld, Arrayelement und Structliteral. Eine Enum-Definition braucht weiterhin einen primitiven Integer-Underlying-Type. Layout-Abhängigkeiten werden bei Bedarf rekursiv aufgelöst und Deskriptoren genau einmal emittiert. Auch Definitionen, die nicht referenziert werden, werden geprüft. Zyklische Werttypdefinitionen (auch über Arrays) bleiben unzulässig; Abhängigkeitsauflösung ist aus Gründen der Stack-Sicherheit auf 128 Ebenen begrenzt.

```typescript
function main(): void {
    let order: Order = make();
    print(order.point.x);
}
function make(): Order {
    return Order { point: Point { x: 42 }, state: State.Pending };
}
struct Order { point: Point; state: State; }
struct Point { x: i32; }
enum State: i32 { Pending = 1 }
```

Klassen und Interfaces werden namentlich erfasst, ihre Layouts, Basisklassen, Interfaceverträge, statischen Felder und Methodenkörper aber weiter in der bisherigen Reihenfolge verarbeitet. Ein später deklarierter Klassen-/Interface-Typ ist daher noch nicht allgemein als Signatur-, extends-/implements-, new- oder cast-Ziel verfügbar. Eine später deklarierte **freie Funktion** aus einem Klassenmethodenkörper aufzurufen ist möglich, wenn deren Typen bereits auflösbar sind. Vorwärtsreferenzen auf noch nicht erfasste generische *Vorlagen* werden noch nicht unterstützt; das Template-Lowering läuft vor diesem Pass. Modul-Importzyklen bleiben verboten. Importalias, Dateiscope und Exportsichtbarkeit ändern sich nicht.

## 3. Initialisierung bleibt deterministisch

Globale let/const-Bindungen und statische Klassenfelder werden ausschließlich in der bisherigen gemeinsamen, modulabhängigen Quellreihenfolge initialisiert. Ein globaler Name ist im eigenen Initialisierer nicht direkt auflösbar und direkte Zugriffe auf spätere globale Bindungen bleiben ein Compilefehler. Ein Vorwärtsaufruf kann jedoch indirekt einen Zugriff auf ein noch nicht initialisiertes Feld vermitteln:

```typescript
let a: i32 = later();
let b: i32 = 12;
function later(): i32 { return b; }
function main(): void { print(a); }
```

Der Compiler akzeptiert die Signatur und den Körper, das Programm beendet sich **vor main** mit Exitcode 83 und der Fehlermeldung `BitJS runtime error: global or static binding accessed before initialization`. Das gilt auch für Schreibzugriffe (einschließlich verwalteter Werte) und transitive Aufrufe. Es gibt keine implizite Null-Referenz und keine Umordnung von Seiteneffekten. Das Beispiel wird korrekt, wenn b vor a initialisiert wird. Jedes erfolgreiche Init veröffentlicht exakt den nächsten Slot in der Runtime (static_ready). Normale Load/Store prüfen dieselbe Grenze statt der Gesamtgröße; kein zweiter Hot-Path-Check. Ein neuer Runtime-Export bjs_static_init_store ermöglicht die Publikation. Normales Ende räumt alle initialisierten Werte wie bisher rückwärts auf; bei Trap greift normale OS-Prozessbereinigung.

## 4. Architektur

Pipeline: Module-Lowering → Generic-Monomorphisierung → **Deklarationssuche** → Typ-/Layoutauflösung bei Bedarf → normale Körperprüfung und textuelle ASM-IR → bestehender nativer Encoder und ELF/PE-Writer.

- src/declarations.s: lexical top-level discovery; Kommentar-, Brace- und Template-Skips nutzen den bestehenden Lexer. Reservierte F-Records speichern Name, ID, Headerposition und Signaturzustand. Typ-Header speichern Art, Quellspanne und Zustand. Lexerposition nach temporärer Signatur-/Layoutauflösung wird erneut eingelesen. Die Reihenfolge früher Fehlerdiagnosen kann sich durch die vorgelagerte lexikalische Suche ändern.
- src/hash.s: FNV-1a mit 64 Bit und Owneranteil, offene Adressierung/lineares Probing bei Funktions-, Typ-, Header- und globalen Bindungsindizes; dynamische, zweierpotenzgroße, zero-fill Buckets, Rehash vor >50 % Belegung. Bytevergleich und Ownerprüfung entscheiden Identität, nicht der Hash allein. Stabile Records im Arena-Speicher, geordnete Vektoren bleiben für IDs und Initialisierung vorhanden.
- Lokale Bindungen: getrennte Bucketketten mit Vektorindizes plus eins statt instabiler Adressen. Jeder neue Record speichert den früheren Bucketkopf, bei Scope-Ende wird in umgekehrter Reihenfolge zurückgesetzt. Shadowing, gleichnamige Variablen in verschiedenen Methoden/Funktionen und Rehash bei Vektorwachstum bleiben korrekt. Erwartete Lookup-Komplexität O(1), adversarielle Kollisionen weiterhin linear; Löschung durch Scope-Rewind O(Anzahl entfernter Bindungen). Kein erneutes Scannen aller früheren Locals pro Lookup.
- Symbolische F_*/L_*/H_*-Felder für neue Records und die überarbeiteten zentralen Funktions-/Local-Pfade in core.s/declarations.s/hash.s; F_SIZE=128, L_SIZE=56. Alte numerische Offsets in anderen Routinen sind noch nicht vollständig migriert.
- Der Modul-Alias-/Identitätssucher, Mitglieder von Structs/Klassen, Arraytyp- und Generic-Caches sowie Teile des Backend-Labelsystems bleiben eigene, teilweise lineare Strukturen. Kein Anspruch auf O(1) für alle Lookups oder strikt lineare Gesamtkompilierzeit.
- Stackprobe auf 64 Byte ausgerichtet; kleiner Stackframe bis 4096 Byte prüft den Endpunkt direkt. Größere Frames prüfen weiterhin alle berührten Seiten. Beide Targets profitieren strukturell; reale Windows-Leistungsmessung steht aus.

## 5. Kompilieren und prüfen

Windows (CMD):
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\declarations.bjs -o declarations.exe
declarations.exe
```

Linux:
```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/declarations.bjs -o declarations
./declarations
```

Erwartet: 7, 9, true, false, 1 (je eigene Zeile). Compiler-Build aus Assembly einmalig mit GNU Binutils, die Benutzung der fertigen EXE bzw. ELF-Datei weiterhin ohne Assembler, Linker, Python oder externe Runtime. Optionaler Entwicklungsbenchmark: `python benchmarks/compile_scaling.py --baseline /pfad/zu/bitjs-0.0.21 --output scaling.json`. Python ist nur das Test-/Messwerkzeug.

## 6. Noch offen

Vollständiger Klassen-/Interface-Deklarations- und Layoutpass; Prüfung uninstanziierter Generics; vollständige Return-Pfadanalyse; strukturierte typisierte IR und darauf aufbauende allgemeine Constant Folding, DCE, Inline- und Registeroptimierung; Wiederverwendung von Stack-Slots und selektive Runtime. Diese Änderungen sind nicht Bestandteil von 0.0.22.

## 31. Typisierte Hybrid-IR (0.0.23)

Historische v1-Grundlage; aktuelle Recorderweiterungen und O1-Passes siehe Kapitel 32 (0.0.24).

## Ziel und Abgrenzung

Eine erste echte, strukturierte Zwischenschicht im nativen Assembly-Compiler. Skalare Literale und binäre skalare Operationen werden als binäre Records im Compilerspeicher abgelegt und erst nach vollständiger Körperprüfung und Emission des Programmeinstiegs verifiziert und in die bisherige Maschinen-Assembly-Zwischensprache abgesenkt. Der bestehende x86-64-Encoder verarbeitet dann wie zuvor die Assembly. Compiler und Runtime bleiben Assembly; keine externe Abhängigkeit bei der normalen Verwendung.

Das ist **keine vollständige SSA**, kein AST-Umbau und kein typisierter Kontrollflussgraph. Lokale/globale Lade- und Speicheroperationen, Aufrufe, Ownership, Array-/Feld-/Objektpfade, ternäre Ausdrücke, Kurzschlusslogik, unäre Operatoren, Casts, sizeof/alignof und Default-Initialisierung bleiben im bisherigen Assemblypfad. Auch verwaltete/nominale binäre Operationen verbleiben dort. Der Migrationsumfang ist absichtlich begrenzt; Sprachsyntax, Wertebereich, ABI, Runtime, Trap- und Ownership-Semantik ändern sich nicht.

### Pipeline

1. Quelle und Imports laden, Generic-Lowering, Deklarationen erfassen, Hash-Symbole.
2. Parser prüft Typen und Auswertungsreihenfolge. Für migrierte Instruktionen entstehen Records, nicht deren Assembly-Instruktionen. Operanden-Transfers und übrige Compileremission bleiben rohe Assemblyfragmente.
3. `ir_finish` in `src/typed_ir.s` durchläuft die Hybrid-IR, prüft die Ankerreihenfolge und jeden Record vor dem Lowering. Fehler brechen ab, bevor eine fertige Ausgabedatei veröffentlicht wird.
4. Normale Kompilierung: `ir_lower_const` und `binary_lower_scalar` senken die Records ab; die letztere Routine verwendet die typisierten Metadaten ohne erneute Auswahl des gemeinsamen Typs. Der native O1-Peephole und native Encoder folgen wie bisher. Der GNU-Legacy-Pfad erhält dieselbe abgesenkte Assembly.
5. Mit `--emit-typed-ir` statt Lowering: verifizierter, lesbarer Hybrid-Dump. Mit `--emit-ir`: weiterhin abgesenkte ASM-IR nach der gewählten Optimierungsstufe.

### Interner Record-Vertrag

Dynamischer Vektor mit fester Recordgröße **64 Byte**, little-endian. Alle Offsets sind symbolisch in `src/typed_ir.s` benannt. Ein Record wird über seinen stabilen nullbasierten Index adressiert, nicht über einen beim Wachstum ungültig werdenden Zeiger.

| Byteoffset | Feld | Größe | Bedeutung |
|---:|---|---:|---|
| 0 | IR_KIND | 4 | 1 = BINARY, 2 = CONST |
| 4 | IR_OP | 4 | Operator-Token; bei CONST 0 |
| 8 | IR_LHS | 4 | statischer linker Operandtyp |
| 12 | IR_RHS | 4 | statischer rechter Operandtyp |
| 16 | IR_COMMON | 4 | gemeinsamer Ausführungstyp |
| 20 | IR_RESULT | 4 | Ergebnistyp |
| 24 | IR_BITS | 4 | Breite des Ausführungstyps in Bit |
| 28 | IR_FLAGS | 4 | Kategorie, Signedness, Effekte |
| 32 | IR_LWORDS | 4 | Wortzahl des linken binären Operanden (1 oder 2) |
| 36 | IR_RESERVED | 4 | 0 |
| 40 | IR_SOURCE | 8 | Byteoffset in der intern abgesenkten Quelle |
| 48 | IR_LOW | 8 | CONST: niederwertige Bits |
| 56 | IR_HIGH | 8 | CONST: oberes Wort bei 128 Bit |

Nicht verwendete Felder sind null, mit Ausnahme der für CONST definierten Typ-/Breiten-/Flagfelder. Konstanten enthalten exakte Bitwerte einschließlich des Vorzeichens bei Integers, IEEE-Bitmustern für f32/f64 und beiden Wörtern bei i128/u128; keine Parse-Wiederholung im Lowering. Unicode-char ist ein Skalarwert; bool ist 0/1.

Ein **9-Byte-Anker** (reserviertes Byte 0x1e, dann u64-Index) verbindet die typisierten Records mit den bestehenden Textfragmenten. Die Reihenfolge ist weiterhin die ursprüngliche Auswertungsreihenfolge. Die Records sind kein austauschbares Dateiformat und die Textdarstellung ist kein Compilerinput. Die Koexistenz beider Repräsentationen ist eine Übergangsarchitektur. Der Compilerscratch ist pro Kompilierung; er wird beim Prozessende zurückgewonnen. Die alte Hybrid-Ausgabefläche wird nach der Absenkung freigegeben.

Ein unsuffigiertes, kontextuell f32-gefordertes Literal darf nach seiner ursprünglichen f64-Erfassung exakt neu gerundet werden. `ir_rewind_float` prüft, dass der letzte Record und sein Anker tatsächlich die zuvor gespeicherte f64-Konstante sind, nimmt beide zurück und erlaubt die präzise f32-Ersetzung. Damit bleiben direkte Rundung und Quellreihenfolge erhalten.

#### Typen und Effekte

`ir_infer_binary` ist der gemeinsame Vertrag für Parser und Verifier. Integer bis 128 Bit inklusive vorhandener verlustfreier Promotionsregeln; Arithmetik, Bitoperatoren, Vergleiche, Potenz und Shifts gemäß Sprachreferenz. f32/f64-Operationen mit gleichem Typ, bool-Gleichheit/-Ungleichheit und char-Vergleiche. Vergleichsresultat ist bool; die Ausführungsbreite gehört weiterhin zum verglichenen Typ.

| Flag | Wert | Bedeutung |
|---|---:|---|
| IRF_CALL | 1 | Lowering benötigt Runtime-Aufruf |
| IRF_TRAP | 2 | Operation kann einen definierten Laufzeit-Trap auslösen |
| IRF_UNSIGNED | 4 | Integer-Ausführung ohne Vorzeichen |
| IRF_INT | 8 | Integer-Kategorie |
| IRF_FLOAT | 16 | Float-Kategorie |
| IRF_BOOL | 32 | Bool-Kategorie |
| IRF_CHAR | 64 | Char-Kategorie |
| IRF_COMPARE | 128 | Boolesches Vergleichsergebnis |

Effekte sind konservative Markierungen der migrierten Instruktion, **keine vollständige Effektanalyse eines Ausdrucks oder einer Funktion**. Der bestehende O1-Array-Optimierer überspringt korrekt binäre Anker und prüft IRF_CALL statt nach zufälligen Bytefolgen zu suchen. Nicht migrierte Textbereiche werden weiter konservativ bewertet. Bounds-Prüfung, COW und Root-Snapshot-Regeln bleiben unverändert.

### Verifier

- bekannte Recordart/Operatoren/zulässige Operandtypen und Resultate; gemeinsamer Typ, Bitbreite, Flags und linker Stackwortbedarf werden aus dem kanonischen Typvertrag rekonstruiert;
- konstante Werte entsprechen dem skalaren Typ, erforderliche Vorzeichen-/Nullerweiterung und unbenutzte Payloads sind korrekt; bool/Unicode-char werden geprüft;
- reservierte Felder null, Quelloffset innerhalb des internen Quellpuffers;
- Anker vollständig und exakt einmal in aufsteigender Recordreihenfolge, keine fehlenden, doppelten, fremden oder verwaisten Records, auch beim leeren Recordvektor;
- Fehler führen zu einer internen IR-Diagnose und einem Abbruch (kein ungeprüftes Executable).

Grenzen: Der Verifier benutzt denselben Typvertrag wie der Parser und ist keine unabhängige Referenzimplementierung der Semantik. Er prüft nicht die tatsächlichen Produzenten jedes Stackwerts, keine gesamte Def-Use-Kette, Domination oder Kontrollflusskonsistenz, keine allgemeine Speicher-/Lifetime-Analyse der rohen Fragmente. Er schützt vor bestimmten internen Inkonsistenzen, ist kein Beweis der Compilerkorrektheit.

### Benutzung

Windows CMD:
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\typed-ir.bjs -o typed.exe
typed.exe
bin\bitjs.exe --emit-typed-ir examples\typed-ir.bjs -o typed.tir
type typed.tir
bin\bitjs.exe --emit-ir examples\typed-ir.bjs -o typed.ir
tests\smoke-native.cmd
```

Linux:
```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/typed-ir.bjs -o typed
./typed
./bin/bitjs --emit-typed-ir examples/typed-ir.bjs -o typed.tir
cat typed.tir
./bin/bitjs --emit-ir examples/typed-ir.bjs -o typed.ir
./tests/smoke-native.sh
```

Erwartete Programmausgabe: siehe `examples/EXPECTED-TYPED-IR.txt` (7, 12, 18446744073709551617, 1.250000, true, false). `--emit-typed-ir` ohne -o benutzt die Endung .tir. Die Ausgabe enthält sowohl typisierte Records als auch rohe ASM-Zeilen. Zum Beispiel (gekürzt, Quelloffsets beziehen sich auf das konkrete Beispiel):

```text
@0 const low=1 result=i32 bits=32 flags=8 src=177
@1 const low=2 result=i32 bits=32 flags=8 src=181
@2 const low=3 result=i32 bits=32 flags=8 src=185
@3 binary mul lhs=i32 rhs=i32 common=i32 lhs_words=1 result=i32 bits=32 flags=8 src=183
@4 binary add lhs=i32 rhs=i32 common=i32 lhs_words=1 result=i32 bits=32 flags=8 src=179
```

Der Offset ist relativ zur modul-/generic-abgesenkten Quelle, nicht zwangsläufig zur ursprünglichen Quelldatei. Diagnoseausgaben des Parsers bleiben wie bisher.

### Absicherung und nächster Schritt

`tests/test_typed_ir.py`: neun Tests, darunter 510 unabhängige deterministisch erzeugte Integer-Ausdrücke an beiden Optimierungsstufen, f32-Kontext, Effekte/COW, Diagnose/Output-Erhalt, native Verifier-Mutationen mit 15 defekten Record-/Ankerfällen. Windows-Host-Mock und Linux-/Windows-Smoke erweitert; echte 0.0.23-Windows-Ausführung steht aus. `benchmarks/compare_images.py` vergleicht komplette ELF-/PE-Dateien gegen 0.0.22. 132/132 identisch bei 33 Quellwurzeln, zwei Targets und zwei Optimierungsstufen.

0.0.24: konservatives Constant Folding in nachweislich zusammengehörenden typisierten Integer-Regionen, anschließend gezielte Propagation/DCE. Effekte, Laufzeit-Traps, Wrap, signedness und Auswertungsreihenfolge müssen erhalten bleiben. Noch keine allgemeine Registerallokation oder neue Optimierungsstufe in diesem Release.

## 32. Constant Folding und lokale DCE (0.0.24)

## Ziel und Abgrenzung

Die neue native Standardoptimierungsstufe -O1 verwendet die typisierte Hybrid-IR für echte, semantisch sichere konstante Auswertungen. -O0 bleibt der Referenzpfad ohne diese neuen Optimierungen. GNU-Legacy bleibt unoptimiert. Keine Änderung der Sprache, des Runtime-Vertrags, der Programmausgabe oder der normalen Tool-Abhängigkeiten. Der Compiler und der Optimierer sind x86-64 Assembly. Die vom Anwender am 22.12.2026 bestätigte Windows-Smoke-Abnahme von 0.0.23-typed-ir-hotfix1 ist die Basis; alle Publish- und CMD-Korrekturen bleiben enthalten.

Das Release ist bewusst **keine allgemeine SSA-Optimierung**. Es propagiert konstante Zwischenergebnisse innerhalb zusammenhängender typisierter Ausdrucksregionen. Variablen-/Funktionsübergreifende Konstantenpropagation, ein CFG, globales DCE, Registerallokation und Stack-Slot-Wiederverwendung sind weitere Aufgaben.

### Beispiel und Befehle

```typescript
function main(): void {
    print(1 + 2 * 3);
}
```

O0 (gekürzt):

```asm
    movabs rax,1
    push rax
    movabs rax,2
    push rax
    movabs rax,3
    mov rcx,rax
    pop rax
    imul rax,rcx
    movsxd rax,eax
    mov rcx,rax
    pop rax
    add rax,rcx
    movsxd rax,eax
    call bjs_print_int
```

O1 (tatsächliche abgesenkte und peephole-optimierte Ausgabe):

```asm
    mov eax,7
    call bjs_print_int
```

Runtime, Prolog/Epilog und Stackprobe bleiben wie zuvor; der Review-Ausdruck schrumpft von dreizehn Arithmetik-/Operandinstruktionen auf einen Load, der Print-Aufruf bleibt bestehen.

Windows CMD (Quellarchiv):
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\constant-folding.bjs -O0 -o fold-O0.exe
bin\bitjs.exe examples\constant-folding.bjs -O1 -o fold-O1.exe
fold-O0.exe
fold-O1.exe
bin\bitjs.exe examples\constant-folding.bjs -O0 --emit-ir -o fold-O0.ir
bin\bitjs.exe examples\constant-folding.bjs -O1 --emit-ir -o fold-O1.ir
bin\bitjs.exe examples\constant-folding.bjs --emit-typed-ir -o fold.tir
type fold-O1.ir
tests\smoke-native.cmd
```

Linux:
```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/constant-folding.bjs -O0 -o fold-O0
./bin/bitjs examples/constant-folding.bjs -O1 -o fold-O1
./fold-O0
./fold-O1
./bin/bitjs examples/constant-folding.bjs -O0 --emit-ir -o fold-O0.ir
./bin/bitjs examples/constant-folding.bjs -O1 --emit-ir -o fold-O1.ir
./bin/bitjs examples/constant-folding.bjs --emit-typed-ir -o fold.tir
diff -u fold-O0.ir fold-O1.ir
./tests/smoke-native.sh
```

Beide Programme liefern: 7, −128, −15, 1267650600228229401496703205379, 1024, true, 42 (jeweils eigene Zeile). Originale exakte Ausgabedatei: examples/EXPECTED-CONSTANT-FOLDING.txt. `--emit-typed-ir` ist weiterhin der verifizierte **Vor-Optimierungs-Dump**, jetzt Version 2. `--emit-ir -O1` zeigt den optimierten Maschinen-ASM-Body.

### Implementierte Folds

| Opcode-/Typgruppe | Umfang |
|---|---|
| Integer 8/16/32/64, signed/unsigned | +, -, *, &, \|, ^, <<, >>, >>>, Vergleiche, unary -/~; /, %, ** wenn nachweislich trapfrei |
| Integer 128, signed/unsigned | +, -, *, &, \|, ^, <<, >>, >>>, Vergleiche, unary -/~ |
| Bool | !, ==, !=; statement-Bedingung |
| Char | alle bisher zulässigen Vergleiche |
| f32/f64 | keine neue Float-Faltung; unveränderte exakte Literal-Bitkodierung/Runtimearithmetik |
| i128/u128 /, %, ** | unverändert zur Laufzeit, inklusive aller Traps |
| Managed-/nominale Operationen, Casts, Loads/Stores, Calls, sizeof/alignof | nicht migriert bzw. nicht gefaltet |

Ergebnistyp und Operandpromotion stammen aus dem schon verifizierten ursprünglichen Record. Es gelten weiterhin Wrap in der exakten Zielbreite, Vorzeichenerweiterung, signed/unsigned-Vergleich (bei 128 Bit high signed/unsigned, low unsigned), modulo Bitbreite maskierte Shiftcounts und Trunkierung der Division gegen null. Logischer Right Shift nullerweitert zuerst auf die gemeinsame Breite. Die direkte Division wird niemals bei Null oder signed MIN/-1 ausgeführt (auch bei narrow i8/i16/i32, auch für Modulo). Ein negativer signed Exponent bleibt Runtime-Trap. Sogar negative Exponenten im abgekürzten Zweig dürfen erst dann ausgewertet werden, wenn der Zweig erreicht wird. 64-Bit-Potenzierung nutzt höchstens 64 Quadrierungsschritte; keinen Quell-Ausdruck als Compiler-Code ausführen.

### Hybrid-IR v2, zusätzliche Recordarten

Das 64-Byte-Layout, Anchor-Format und die Felder aus TYPED-IR.md bleiben erhalten. Für die neu migrierten Instruktionen sind zusätzliche Verträge definiert:

- IR_PUSH = 3: typisierter Save des linken skalaren Ausdrucksoperanden. OP=0, LHS/RHS=0, COMMON/RESULT sind der gespeicherte skalare Typ, BITS/FLAGS gemäß ir_const_type; LWORDS=1 oder 2, LOW/HIGH=0. Lowering erzeugt wie bisher push rax bzw. push rdx; push rax. Nichtskalare Saves bleiben raw.
- IR_UNARY = 4: OP=45 (neg), 126 (~), 33 (!); LHS/RHS=0, COMMON/RESULT=Typ, BITS/FLAGS wie CONST, LWORDS=0, Payload null. Typprüfung: neg/~ nur Integer; ! nur bool. Float-Plus/Minus und andere Altpfade bleiben raw.
- IR_BRANCH = 5: Statement-Condition aus if/while/for/do-while. COMMON/RESULT=bool, BITS=1, FLAGS=IRF_BOOL, LHS/RHS/LWORDS/HIGH=0, LOW=Blocklabel-ID im gültigen Bereich. OP=0 jz, 1 jnz, 2 erwiesen genommen, 3 erwiesen Fallthrough; Parser erzeugt nur 0/1, der Optimierer nur nach Prüfung 2/3. Der Bool-Wert ist für diese Statement-Kanten nicht live. Short-circuit und ternärer Ausdruck sind nicht solche Branch-Records; ihre bestehenden Wert-/Kontrollflussverträge bleiben unberührt.

src/typed_ir.s prüft alle Recordarten und senkt sie ab. Dump zeigt push, unary und branch mit lesbaren Feldern. Quelle und Record-IDs werden nicht als öffentliche Importformate spezifiziert.

### Passreihenfolge und Sicherheitsgrenzen

1. Parsing, Typprüfung, Ownership- und Array-Fastpath-Entscheidungen für **alle** Quellblöcke, auch tote. Ursprüngliche Records/Anker werden vollständig erzeugt.
2. Native O1 und nicht --emit-typed-ir: ir_fold_regions (src/ir_optimizer.s) prüft jeden Originalanker und -record vor dem Verschieben. In-place Kompaktierung der ursprünglichen Hybridbytes sowie des vorhandenen Recordvektors: read index monoton, write index nie größer als read, keine neue Vektorallokation. Raw-Spans unterbrechen die Region, nie Analyse über ASM-Barrieren. IDs werden dicht neu geschrieben.
3. Nur folgende unmittelbar benachbarte, validierte Sequenzen werden ersetzt:
   - CONST, UNARY → CONST
   - CONST, PUSH, CONST, BINARY → CONST (linker/rechter Typ und Anzahl der PUSH-Wörter müssen mit dem BINARY-Record übereinstimmen)
   - CONST(bool), BRANCH → BRANCH (JMP oder leerer Fallthrough)
   Durch die Kompaktierung können innere gefaltete Werte sofort als Operanden des äußeren Ausdrucks dienen. Kein Konstante-Folding über Stores, Loads, calls oder rohe Fragmente hinweg. Syntheserecord erhält die Quellposition des Operators, wird direkt verifiziert.
4. Normales ir_finish prüft erneut die kompaktierte Ankerfolge und alle verbliebenen Records, dann Lowering. O0 und typisierter Dump überspringen den Fold-Pass, nicht den Verifier.
5. Native O1 Peephole (src/optimizer.s): nach einem exakt erkannten unbedingten direkten `jmp .LB<Ziffern>` werden ausschließlich folgende eingerückte Instruktionszeilen ohne Label (Doppelpunkt) bis zu einer möglichen Einsprungmarke, Direktive oder unbekanntem Layout entfernt. Kein Entfernen von Labels oder Daten, kein CFG-weites Entfernen von Blöcken oder Branches, keine Analyse dynamischer Sprungziele. Der gewöhnliche DCE-Fall ist der geradeaus laufende, nie betretbare then-/while-Präfix einer als falsch erwiesenen Bedingung. Ein verschachteltes totes Teilstück mit eigenem Label kann weiterhin in der Datei vorhanden sein. Dynamische Branches und Short-Circuit-Bedingungen bleiben korrekt.

Alle Laufzeit-Nebenwirkungen, Trap-Pfade, ABI-Werte in ihrem definierten Live-Bereich, Bounds und COW bleiben erhalten. Optimierungen dürfen nur bereits unbedenklich ausgewertete skalare Produzenten entfernen bzw. erwiesen unerreichbare Instruktionen verwerfen. Der Parser prüft auch unerreichbaren Code semantisch; Optimierung kann keine Typfehler verstecken.

### Verifikation und Grenzen

- 510 unabhängige Integer-Ausdrucksorakel aus der vorherigen IR-Suite, 640 verschachtelte Zufallsbäume und zusätzliche Mixed-Width-/Division-/Power-Fälle in beiden Stufen.
- Trap-Differentialsuite für Null, MIN/-1 und negative Potenzen; unveränderte Float- und 128-Bit-Divisions-/Potenz-Runtime; bool-/char-Vergleiche, Seiteneffekte, COW und DCE-Sentinels. Größe und ASM-Form des Review-Ausdrucks werden ausdrücklich getestet.
- Verifier-Mutationen der zusätzlichen Recordarten Push/Unary/Branch mit sechs neuen Negativfällen.
- Alte große Encoder-Stresstests wurden von konstant falschen Bedingungen und Konstantendivisionen auf dynamisch geladene lokale Werte umgestellt, damit sie weiterhin unverändert die ursprünglich geforderten Imagegrößen und Labeltabellen prüfen. Die Größenassertion blieb unverändert.
- Beide Smoke-Varianten verwenden getrennte Ausgabedateien, der Windows-Publish-Hotfix ist erhalten. Die echte Windows-Ausführung dieser neuen Version ist noch offen.

Siehe TESTREPORT.md und BENCHMARKS.md. Keine Behauptung, dass alle Programme schneller werden; durch die zusätzliche strukturierte Migration kann insbesondere die Compilezeit bzw. temporärer Speicher wachsen. Keine Registerallokation, keine globale Def-Use-Analyse, kein allgemeines CSE, keine interprozeduralen Optimierungen.

## 33. Registerallokation und Stack-Slot-Wiederverwendung (0.0.25)


Stand 22.12.2026. **Keine Änderung der Sprachsemantik.** Native Standardstufe
`-O1` erhält zwei neue Optimierungen; `-O0` sowie der GNU-Legacy-Pfad bleiben
Referenzimplementierungen. Compiler, Runtime und Codegenerator bleiben
handgeschriebenes x86-64 Assembly. Python ist nur optionales Testwerkzeug.

## 1. Stack-Slot-Wiederverwendung

Bisher reservierte jede lokale Deklaration pro Funktion dauerhaft einen
eigenen 16-Byte-Slot (Low/High-Qword). Die Lexikalscope-Symboltabelle hat
inaktive Bindungen bereits entfernt, aber die nächste Slotnummer blieb
monoton steigend. Das führte zu Frames proportional zur gesamten Anzahl
Deklarationen, statt zur maximalen Anzahl gleichzeitig sichtbarer Bindungen.

In src/symbols.s / src/hash.s / src/statements.s / src/storage.s:

- `next_slot`: aktuelle Allokationsposition, bei O1 gleich Anzahl aktiver
  lokaler Bindungen/Parameter. `frame_peak`: größter erreichter Slotindex.
- Deklaration reserviert den nächsten Slot; Initialisierungsregeln, Shadowing,
  Datentyp und Ownership bleiben unverändert.
- `parse_block` und das Ende eines for-Headers rufen zuerst `drop_locals`
  auf, danach `local_rewind`. Der bestehende Hash-Stack stellt dabei die
  verdrängten Bindungen wieder her. O1 setzt zusätzlich `next_slot` zurück.
  Ein Return/break/continue emittiert seine Cleanup-Kante wie zuvor;
  `drop_locals` selbst ändert die Compilezeit-Symboltabelle nicht.
- Das Prolog-/Frame-Label hängt von `frame_peak` ab, nicht vom am Funktionsende
  verbleibenden Slotcursor. 16-Byte-Ausrichtung und Stack-Guard-Probing gelten
  unverändert. `next_slot` und Peak werden für jede Funktionsdefinition,
  auch Methoden und generische Instanziierungen, neu initialisiert.
- O0/Legacy setzen nur den aktiven Symbolcount zurück; Peak ist dort gleich
  dem bisherigen monotonen next_slot.

Zulässig, weil lokale Slots weder als Pointer noch über By-Reference-Parameter
adressierbar sind. Dynamische Strings, Arrays, Structs und Klassenreferenzen
werden weiterhin vor Ablauf ihrer Binding-Lebensdauer nach dem alten
Ownershipvertrag behandelt. Referenzen auf *Objekte* sind nicht Referenzen
auf die Stack-Speicherzelle eines lokalen Bindings. Keine Stack-Slot-Elision
für gleichzeitig aktive Variablen: konservative lexikalische, nicht allgemeine
Liveness-Analyse.

Beispiel: eine äußere Variable plus 400 nacheinander ausgeführte Blöcke mit je
zwei lokalen Variablen benötigt O0 `16*(1+2*400)=12.816` Byte Frame; O1
`16*(1+2)=48` Byte. Ergebnis beider Programme: 80200.

## 2. Physische Registerallokation (erste Ausbaustufe)

`src/register_allocator.s` ist ein später native-O1-Pass **nach**
Typprüfung, Folding, Lowering und den bisherigen Peepholes, aber **vor**
dem nativen Encoder. Der Pass arbeitet auf einer unveränderlichen Kopie
des abgesenkten ASM-Stroms; Ersatzspans werden in einen separaten dynamischen
Puffer geschrieben. Keine Codeausführung zur Compilezeit.

### Auswahl

1. Erkenne eine reguläre BitJS-Funktion am .LF-Label und am exakten
   Stack-Prolog; Funktion endet bei .set .Lframe.
2. Zähle für die ersten 32 Frame-Slots die exakten Low-Lane-Referenzen
   `mov rax,[rbp-N]`, `mov rcx,[rbp-N]` und `mov [rbp-N],rax`
   (N positiv, durch 16 teilbar). Code von globalen Initialisierern,
   Default-Hilfsroutinen und Datenlabels wird nicht allokiert.
3. Belege höchstens vier Slots mit physischen Registern R12, R13, R14, R15.
   Statische Häufigkeit, mindestens fünf Referenzen; bei gleicher Häufigkeit
   kleinerer Slotoffset zuerst. Diese feste Heuristik ist deterministisch,
   keine Profilierung. Niedrigere Häufigkeit oder Slotindex >32 bleibt im
   Frame. Ein Slot behält seine physische Zuordnung für die ganze Funktion;
   zeitlich getrennte Variablen im selben wiederverwendeten Slot nutzen
   automatisch dieselbe Zuordnung.

### Register- und Stackvertrag

Jeder ausgewählte Slot hat eine Low-Qword-Zelle, die vorher den Wert trug.
Nach Prolog/Stackprobe speichert der Callee dort den eingehenden Wert des
gewählten nonvolatile Registers. Der eigentliche Low-Wert lebt nun in
diesem Register. Der High-Qword bleibt im Frame: dadurch bleiben 128-Bit-Werte
und auch der bisherige RDX-Vertrag schmaler Werte unverändert.

```asm
; nach sub rsp, OFFSET FLAT:.Lframe0
mov [rbp-32],r12 ; eingehendes R12 sichern
; bisher mov [rbp-32],rax
mov r12,rax
; bisher mov rax,[rbp-32]
mov rax,r12
; bisher mov rcx,[rbp-32]
mov rcx,r12
; an JEDEM tatsächlich emittierten LEAVE
mov r12,[rbp-32]
leave
ret
```

Der ursprüngliche Slot belegt weiter 16 Bytes. Die physische Registerallokation
allein verkleinert den Frame **nicht**; dafür ist die vorherige lexikalische
Slot-Wiederverwendung zuständig. Keine zusätzliche Framegröße, keine
zusätzlichen PUSH/POP, kein veränderter Argumentoffset oder Alignment.
Sicherungs-/Restore-MOVs verändern keine EFLAGS bzw. RAX/RDX-Rückgabe.
Auch bei Rekursion hat jede Aktivierung ihre eigenen Sicherungszellen.

Die private BitJS-ABI und Runtime-Verträge erhalten R12–R15, RBX und RBP.
Die bisherigen Generatorpfade schreiben keine R12–R15 im erzeugten
Funktionsbody. Der native Encoder erhält 12 genaue Register-MOV-Formen
sowie gesicherte R12–R15-Frame-Loads/-Stores mit disp32. Beide Zielformate
verwenden dieselben x86-64-Instruktionen. Der optionale Wartungscheck tests/generate_native_encodings.py --check prüft
alle 141 festen Encodings gegen GNU as. Der frühere String-Scraper konnte
seit Hybrid-IR auch Diagnosefragmente als Assembly interpretieren; das
geprüfte Instruktionsmanifest ist jetzt explizite Quelle für den Generator.
Windows-APIs laufen wie bisher
über die Runtime-Bridges; PE-/Runtime-Templates bleiben unverändert.

Registerzuordnung kann auch einen String-/Array-/Record-Handle umfassen,
weil sie nur dessen Speicherort ändert. Kein Retain/Release, kein COW,
kein Bounds-Check und kein Runtime-Trap wird deshalb entfernt. Der
Array-Fastpath profitiert, wenn Arrayroot oder Indexwerte im Register liegen.
Der Vertrag muss vor Einführung von lokalen Adressen, byref, Inline-ASM,
unbekannten Clobbern oder andersartigen Stackzugriffen erneut überprüft werden.

## 3. Ausgaben und Grenzen

- `--emit-ir -O1`: zeigt die tatsächlichen Register-MOVs und Framegrößen.
- `--emit-ir -O0`: bisherige Stack-Zugriffe und monotone Slots.
- `--emit-typed-ir`: weiterhin skalare Hybrid-IR v2 vor spätem Registerpass;
  bei O1 können die rohen ASM-Fragmente bereits wiederverwendete
  Frame-Offsets enthalten. Es ist kein Importformat.
- Kein SSA-Allocator, keine Interferenzgraphen, keine CFG-Liveness, keine
  loopgewichtete Auswahl, keine XMM-Registerallokation, kein vollständiger
  Spill-/Reload-Scheduler, kein Inlining oder ABI-Wechsel. Keine neue
  Optimierungsstufe O2/O3. Ein kalter kurzer Funktionspfad kann wegen
  Save/Restore mehr Instruktionen haben; die Heuristik amortisiert nur anhand
  statischer Zugriffe. Fibonacci und andere rekursive Fälle separat messen.

## 4. Abnahme

```sh
./tools/build-native.sh
./bin/bitjs --version
./tests/smoke-native.sh
./bin/bitjs examples/register-allocation.bjs -O1 --emit-ir -o regs.ir
./bin/bitjs examples/register-allocation.bjs -O1 -o regs
./regs
```

Unter Windows CMD: `tools\build-native.cmd`, `tests\smoke-native.cmd`,
`bin\bitjs.exe examples\register-allocation.bjs -O1 --emit-ir -o regs.ir`.
Die CMD-Suite benutzt für jede Stufe eigene Dateinamen. Als Reaktion auf die
Cleanup-Warnung aus 0.0.24 wird der tatsächliche Verzeichnisbestand anstelle
des möglicherweise alten ERRORLEVEL geprüft und bis zu drei Mal entfernt,
mit kurzer Pause dazwischen. Persistenter Cleanup-Fehler bleibt eine Warnung
nach erfolgreich durchlaufenen Tests (Exit 0); Diagnoseordner bei echtem
Testfehler bleibt vollständig erhalten. Die konkrete Ursache der damaligen
Warnung ist aus dem Konsolenprotokoll nicht nachweisbar.

Testwerkzeuge: `python tests/test_register_allocation.py -v`,
`python tests/test_windows_native_mock.py -v`. Testreport, vollständige
Rohdaten, Image- und Benchmarkvergleiche siehe TESTREPORT.md und BENCHMARKS.md.

## 34. Skalare Codegenerierung (0.0.26)

Stand: 22. Dezember 2026. **Keine neue Sprache, kein neues ABI.** Die native Standardstufe O1 wird gezielt optimiert; O0 und GNU-Legacy dienen weiterhin als Referenz. Alle Compileränderungen sind Assembly; Python ist nur optional für Entwicklungstests/Messungen. Der Anwender hat 0.0.25 auf echtem Windows mit vollständigem Smoke bestätigt. Diese Version wurde unter Linux gebaut und ausgeführt; Windows-Host und -Runtime mit API-Mocks sowie PE-Encoder geprüft. Echter Windows-Lauf von 0.0.26 steht aus.


Native O1 nutzt Low-only lokale primitive Werte bis 64 Bit, direkte Vergleichs-Branches, eine Schleifenheuristik für die bestehende Registerallokation und integrierte Stackprobes bei Frames bis 4096 Byte. O0 unverändert, keine neuen Sprachfeatures, keine Änderung an Bounds, COW oder ABI. Alle Typen, Operatoren und Laufzeitfehler bleiben spezifikationsgemäß. Siehe SCALAR-CODEGEN.md, BENCHMARKS.md und TESTREPORT.md für Implementierung, Limits und Messdaten.

## 35. XMM-Gleitkommaoptimierung (0.0.27)

Native O1 kann bis zu acht float-exklusive lokale Slots in XMM8–XMM15 halten. Alle Belegungen wiederverwendeter Slots werden berücksichtigt; die volle 128-Bit-Registerbank wird für verwendete Homes gesichert und restauriert. Gleitkommaoperationen bleiben exakt in Quellreihenfolge ohne Fast-Math/FMA. O0, Typen, Syntax, explizite main, Runtime- und Ownership-Semantik bleiben unverändert. Siehe XMM-CODEGEN.md, BENCHMARKS.md und TESTREPORT.md.


## 36. Funktionsaufrufe und Inlining (0.0.28)

Sprachsyntax, Sichtbarkeit, Rückgabetypen, Parameterreihenfolge,
Kopie-/Ownership-Regeln, explizite main und Laufzeitfehler bleiben
unverändert. Neue Optimierungen gehören ausschließlich zum nativen O1.
Der Compiler übersetzt freie Funktionen mit genau einem primitiven
Parameter bis 64 Bit intern nach einer Registerkonvention; Methoden, mehrere
Parameter, nominale Typen, i128/u128 und verwaltete Argumente behalten die
bestehende Übergabe. Schmale Argumente können auch an Funktionen mit
breitem oder verwaltetem Rückgabewert übergeben werden. Direkte Aufrufe
sehr kleiner ganzzahliger Leaf-Funktionen können entfallen. Kein allgemeiner
Inlining-/Interprocedural-Optimierer und keine öffentliche FFI/ABI.

```typescript
function inc(x:i64):i64 { return x+1; }
function main():void { print(inc(41)); }
```

O0 und O1 geben jeweils 42 aus. In O1 ist der Aufruf am Callsite durch die
geprüften arithmetischen Instruktionen ersetzt. Funktion bleibt im Image.
CALL-CODEGEN.md dokumentiert genaue Selektions-, Frame- und
Registerregeln. 0.0.27 wurde vom Anwender auf Windows und WSL/Linux
vollständig bestätigt. Die neue Version benötigt noch echte Windows-Abnahme.

## 37. Selektive Runtime-Einbindung (historisch 0.0.29)

Die native Standardstufe `-O1` verwendet automatisch ein kleineres
aus vier Runtime-Profilen (Skalar, Text, Aggregate, Voll), sofern alle im
generierten Programm benötigten Runtime-Einstiege enthalten sind. Die
Sprachsemantik (inklusive Unicode, Sicherheitsprüfungen, Wert- und
Referenzsemantik und Fehlercodes) ändert sich dadurch nicht.
`-O0` verwendet weiterhin immer die vollständige Runtime; keine
zusätzlichen Sprachschlüsselwörter oder erforderlichen Compileroptionen.

```typescript
function main(): void {
    print(42);
}
```

`bitjs examples/runtime-linking.bjs -O1 -o small` erzeugt ein kleineres
Programm als dieselbe Quelle mit `-O0`. Bei `toLowerCase()` bzw.
`toUpperCase()` bleibt das vollständige Unicode-Profil erforderlich.
Details und Grenzen: RUNTIME-LINKING.md. Insbesondere sind dies
vorgefertigte, abhängigkeitsgeschlossene Profile, keine freie
funktionsweise Linker-DCE und kein externer Linker.

## 38. Funktionsbasiertes Runtime-Linking (0.0.30)

Die Sprache bleibt unverändert. Native -O1 (Standard) ersetzt die
vier vordefinierten 0.0.29-Profile durch eine interne Linkphase,
die anhand der im finalen Nutzcode aufgelösten Runtime-Exporte
und ihrer Assembler-Relokationen die erreichbaren Code-/Dateneinheiten
ermittelt. Die vorhandenen Bounds-, Ownership-, Fehler- und OS-ABI-
Verträge bleiben vollständig erhalten. PE-Imports werden ebenfalls
selektiv neu erzeugt. -O0 bindet die volle Runtime im neuen Layout ein.
Das Dateiformat und die Wahl interner Fragmente sind kein Sprach-ABI.
Weitere Details, Größen und Grenzen: FUNCTION-LINKING.md / BENCHMARKS.md.

## 39. Überladungen (0.0.31)

### Deklaration und statische Auswahl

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
