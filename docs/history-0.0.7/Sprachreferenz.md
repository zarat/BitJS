# BitJS – Sprachhandbuch und Referenz

**Version 0.0.7-pe-layout · 20. Dezember 2026 · x86-64**  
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

## 1. Einführung und Installation

BitJS ist eine nativ kompilierte, statisch typisierte Sprache im Aufbau. Ihre Syntax orientiert sich an JavaScript/TypeScript, ihre festen Datentypen und ihre direkte Maschinencodeerzeugung eher an Systemsprachen. BitJS ist **kein JavaScript-Dialekt mit Kompatibilitätsversprechen** und besitzt weder eine JavaScript-Engine noch die JavaScript-Standardbibliothek.

Der Compiler, sein Backend und die Runtime sind handgeschriebenes x86-64-Assembly. Ein bereits gebauter `bitjs` bzw. `bitjs.exe` liest eine `.bjs`-Datei und erzeugt direkt eine ausführbare ELF64- oder PE32+-Datei. Die benötigte Runtime ist im Compiler eingebettet. Es werden keine externen Buildwerkzeuge aufgerufen.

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

**Teststatus:** Linux-Ausführung ist geprüft. Windows-PE-Ausgaben sind strukturell geprüft; der Windows-Compiler 0.0.6 wurde vom Anwender gebaut und gestartet, eine damit generierte Anwendung wurde aber vom Loader abgewiesen. Version 0.0.7 korrigiert das PE-Layout. Die erneute echte Windows-Ausführung der korrigierten Programme ist noch nicht bestätigt. Keine Antivirus-Freigabe oder Produktionsreife zugesichert.

## 2. Erstes Programm und Syntax

Speichere dieses Programm als `hello.bjs` (UTF-8):

```bjs
function main(): i32 {
    print("Hallo, Welt!");
    return 0;
}
```

Ausgabe: `Hallo, Welt!` gefolgt von einem Zeilenumbruch. `return 0;` signalisiert erfolgreiches Programmende.

- Eine Kompilation verarbeitet eine Quelldatei mit der Endung `.bjs`.
- Es muss genau eine parameterlose Funktion `main` existieren; Rückgabetyp `i32`, `i64` oder `void`.
- Bezeichner bestehen aus ASCII-Buchstaben, Unterstrichen und (nach dem ersten Zeichen) Ziffern. Groß-/Kleinschreibung ist relevant.
- Anweisungen wie Variablendeklarationen, Zuweisungen, Aufrufe und `return` brauchen ein Semikolon. Funktions- und Kontrollblöcke stehen in `{ }`.
- Kommentare: `//` bis Zeilenende und `/* ... */` über mehrere Zeilen; Blockkommentare sind nicht verschachtelbar.
- Die Quelle muss gültiges UTF-8 sein und darf keine rohen NUL-Bytes enthalten. In einem Stringliteral ist der Escape `\0` erlaubt.
- Auf oberster Ebene dürfen derzeit nur Funktionen stehen, keine frei stehenden Anweisungen oder globalen Variablen.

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

`let name[: Typ] = Ausdruck;` erzeugt eine veränderbare lokale Bindung. `const` verhindert spätere Zuweisungen und `++`/`--`, bedeutet aber nicht zwingend eine compilezeitlich berechnete Konstante. Jede Bindung braucht einen Initialisierer. Ohne Typannotation übernimmt sie den Typ des Ausdrucks und behält diesen.

Ein Block eröffnet einen lexikalischen Gültigkeitsbereich. Innerhalb desselben Scopes darf ein Name nicht zweimal deklariert werden; innere Scopes dürfen äußere Namen verdecken (Shadowing). Parameter bilden einen äußeren Funktionsscope. Es gibt keine implizit angelegten Variablen, kein `var` und keine uninitialisierten Variablen.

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

`sizeof(T)` und `alignof(T)` liefern `usize` (hier `u64`). Bei den aktuellen Werttypen ist die logische Ausrichtung gleich der logischen Größe. `void` ist bei beiden unzulässig. Diese Größen sind keine Aussage über den Stackverbrauch: interne lokale Slots sind 16 Byte groß. `string` bezeichnet den 8-Byte-Handle, nicht die Größe des Textinhalts.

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
- `-` ist ein unärer Operator, kein Bestandteil des Integers. Deshalb geht `let x: i8 = -128;`, aber `-128i8` ist ungültig, da schon `128i8` nicht darstellbar ist. Für das Minimum von i64/i128 kann ein expliziter Cast von `0x8000000000000000u64` bzw. `0x80000000000000000000000000000000u128` verwendet werden.
- Floats: `0.5`, `2e3`, `2.0f`, `2f`; ohne `f`-Suffix ist ein Gleitkommaliteral `f64`, mit `f` ist es `f32`. Ein Punkt in Quell-Literalen braucht nachfolgende Ziffern. Float-Literale werden direkt und exakt auf den Zieltyp gerundet (ties-to-even); Überlauf ist Compilefehler. Maximal 768 signifikante Dezimalziffern; expliziter Exponent betragsmäßig maximal 1.000.000.
- `char`: genau ein Unicode-Skalar, nicht notwendigerweise ein ganzes sichtbares Graphem. Einfache Anführungszeichen. `string`: doppelte Anführungszeichen, direkter UTF-8-Inhalt. Kein physischer Zeilenumbruch in diesen beiden Literalarten.
- Escapes: `\n`, `\r`, `\t`, `\0`, `\\`, `\"`; `\'` in char, sowie maskierter Backtick und Dollar in Strings. Template-Literale verwenden Backticks und erlauben echte Zeilenumbrüche (siehe Kapitel 9).

## 5. Typkonvertierungen

### Implizit erlaubt

- Identität (gleicher Typ).
- Integer gleicher Signedness von kleinerer zu größerer Breite (z. B. `i8` nach `i64`).
- Unsigned nach strikt breiterem signed (z. B. `u8` nach `i16`).
- Einzelne unsuffigierte Integer-Literale werden im erwarteten Integer-Typ akzeptiert, wenn darstellbar (auch geklammert und mit unary `+`/`-`).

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

Keine allgemeine implizite Zahlenkonvertierung, keine bool-Truthiness, kein Mischen von Floats und Integern. 128-Bit-Integer ↔ Float, bool ↔ Integer, String ↔ Zahl und char ↔ Float sind nicht implementiert. Zahlen in Text umwandeln: `.toString()` oder Template-String. Text aus stdin als Zahl einlesen: `readInt()` oder `readFloat()`.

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

`=` und `+= -= *= /= %= **= &= |= ^= <<= >>= >>>=` sind Anweisungen, keine Ausdrücke. Sie arbeiten nur mit einer benannten, veränderbaren lokalen Bindung (auch Parameter). Die normale Operatorpromotion gilt; das Ergebnis muss anschließend verlustfrei zum Bindungstyp passen. Bei `u8` also z. B. `n += 1u8`, nicht `n += 1`. `string += string` ist ebenfalls möglich.

`++`/`--` sind auch in Ausdrücken möglich, allerdings nur für mutable Integer-Bindungen. Postfix liefert den alten Wert, Präfix den neuen. Kein Update von Stringindex, char, Float oder const.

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
- Funktionen müssen vor ihrer Verwendung definiert sein. Direkte Rekursion ist zulässig; wechselseitige Rekursion/Forward-Deklarationen sind noch nicht möglich.
- Maximal 8 Parameter. Übergabe nach Wert; Strings teilen immutable Inhalte über verwaltete Handles. Argumente werden links nach rechts ausgewertet.
- Eine nicht-void-Funktion muss auf allen statisch nachweisbaren Pfaden einen passenden Wert zurückgeben. Eine Schleife zählt konservativ nicht als garantierte Rückgabe.
- `void`-Funktionen dürfen `return;` schreiben oder am Blockende zurückkehren.
- Es gibt keine Überladung, optionalen Parameter, Variadics, verschachtelten Funktionen, Closures oder Funktionspointer.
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

Backticks erlauben Interpolation mit `${ausdruck}` und physische Zeilenumbrüche. Eingebettete Ausdrücke werden einmal von links nach rechts ausgewertet. Auch Funktionsaufrufe und verschachtelte Templates sind möglich. Primitive Werttypen werden nach `.toString()`-Semantik umgewandelt; `void` ist ausgeschlossen. Backtick und Dollar lassen sich per Backslash maskieren.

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

`print`/`write` akzeptieren genau einen Nicht-void-Wert; mehrere Werte können mit einem Template ausgegeben werden. Alle fünf Eingabebuiltins erwarten genau null Argumente. Prompts über `write`, nicht `read("Prompt")`.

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
| Float | Sechs Nachkommastellen; der Nachkommateil wird mittels binärer Arithmetik skaliert und zur Null gekürzt; kein lossless Roundtrip |

Float-Sonderwerte: `nan`, `inf`, `-inf`, negative Null mit Minus. Für endliche Werte mit Betrag ≥ 10^12 erscheint `<float outside fixed-format range>`. Diese Anzeigegrenze beschränkt die Ausgabedarstellung, nicht die Rechengenauigkeit.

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
bitjs [--target linux-x86_64|windows-x86_64] [-o OUTPUT] [-O0] [--emit-ir] source.bjs
```

| Option | Bedeutung |
|---|---|
| `source.bjs` | Eine BitJS-Quelldatei |
| `-o OUTPUT` | Zieldatei festlegen (Zielverzeichnis muss existieren) |
| `--target linux-x86_64` | ELF64 ausgeben |
| `--target windows-x86_64` | PE32+ ausgeben |
| `--target=...` | Alternative Schreibweise |
| `-O0` / `-O 0` | Keine Optimierungsstufe über O0 verfügbar |
| `--emit-ir` | Interne ASM-Zwischenrepräsentation ausgeben, kein eigenständiges GNU-Assemblyprogramm |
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

Der native Compiler ist nicht Self-Hosting und noch kein allgemeiner Assembler oder Linker. `-S` und `-c` sind nur im getrennten Legacy-Pfad verfügbar, nicht im nativen Compiler 0.0.7; die Legacy-Driver benötigen externe GNU-Werkzeuge. Keine externen Objektdateien, Bibliotheken, Debug-Informationen oder Modul-Linker im nativen Modus. Bei vor der Veröffentlichung auftretenden Fehlern bleibt eine vorhandene Ausgabedatei unverändert. Die Programme nutzen unter Linux keine dynamische Bibliothek bzw. keinen ELF-Interpreter; unter Windows die normale System-DLL KERNEL32.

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

Eigene Rückgabecodes aus main sind möglich; die obigen Codes sind Runtime-Traps. Betriebssystembeendigungen oder Stackoverflow können andere Codes haben.

### 13.2 Aktuelle feste Grenzen

| Ressource | Grenze |
|---|---:|
| Quelldatei | 256 KiB |
| Funktionen pro Kompilation | 128 |
| Parameter je Funktion | 8 |
| Lokale Bindungen inkl. Parameter je Funktion | 256 kumuliert |
| Verschachtelung von Ausdrücken/Blöcken/Anweisungen | 128 Stufen |
| Lokaler Frame | 4096 Byte; zusätzliche temporäre Stackwerte kommen hinzu |
| Interne Text-IR | 4 MiB |
| Erzeugter User-Code | 4 MiB |
| Dynamischer String | 64 MiB Inhalt |
| Eingabezeile | 1 MiB vor LF |
| Float-Parser | 768 signifikante Ziffern, expliziter Exponent ±1.000.000 |

Die tatsächliche Rekursionstiefe hängt vom Betriebssystem-Stack ab. Kein automatischer Stackoverflow-Recovery. Nicht für nichtvertrauenswürdige Produktionsquellen freigegeben.

### 13.3 Noch nicht vorhanden

| Bereich | Offene Funktionalität |
|---|---|
| Datenstrukturen | Typisierte Arrays, Slices als Datenstruktur, Structs/Records, Enums, Maps, nullable/Option/Result, globale Variablen |
| Speicher | Pointer, Adressoperatoren, öffentlicher Heap-Allocator, Referenzen, manuelle Speicherverwaltung |
| String | `split`, `c_str`, Regex, Unicode-Normalisierung, Graphemsegmentierung, allgemeines Text-zu-Zahl-Parsing |
| Sprache | Klassen/OOP, Interfaces, Generics, Funktionsüberladung, Closures, switch, foreach, Exceptions, `??`, `?.`, allgemeine Lvalues |
| System | Dateisystem-API, Netzwerk, Prozess-API, Threads, async/await, FFI und C-ABI |
| Toolchain | Module/import/export, native Objektdateien/externes Linken, Debug-Infos, Optimierungsstufen, Self-Hosting und echte Windows-Abnahme |

Diese Liste ist eine Abgrenzung, keine verbindliche Release-Zusage. BitJS ist aktuell gut geeignet für kleine Konsolenprogramme, algorithmische Experimente, feste Integer-Arithmetik und Unicode-Textverarbeitung. Allgemeine Systemanwendungen mit Dateien, Netzwerk oder externen Bibliotheken sind noch nicht möglich.

## 14. Kompakte Grammatik

Vereinfachte EBNF (Typ- und Präzedenzregeln der Kapitel oben gelten zusätzlich):

```ebnf
program     = { function } EOF ;
function    = "function" ID "(" [ param { "," param } ] ")" ":" type block ;
param       = ID ":" valueType ;
type        = valueType | "void" ;
block       = "{" { stmt } "}" ;
binding     = ("let" | "const") ID [ ":" valueType ] "=" expr ;
assignment  = ID ("=" | "+=" | "-=" | "*=" | "/=" | "%=" | "**="
                  | "&=" | "|=" | "^=" | "<<=" | ">>=" | ">>>=") expr ;
update      = ("++" | "--") ID | ID ("++" | "--") ;
call        = ID "(" [ expr { "," expr } ] ")" ;
inputCall   = ("read" | "readChar" | "readInt" | "readFloat" | "eof") "(" ")" ;
stmt        = binding ";" | assignment ";" | update ";" | call ";" | inputCall ";"
            | ("print" | "write") "(" expr ")" ";"
            | "return" [ expr ] ";" | block | ifStmt
            | "while" "(" expr ")" block
            | "do" block "while" "(" expr ")" ";"
            | "for" "(" [ binding | assignment | update | call ] ";" [ expr ] ";"
                [ assignment | update ] ")" block
            | "break" ";" | "continue" ";" ;
ifStmt      = "if" "(" expr ")" block [ "else" (block | ifStmt) ] ;
expr        = unary { binaryOp unary } [ "?" expr ":" expr ] ;
unary       = ("+" | "-" | "!" | "~") unary | (primary | update) { access } ;
primary     = INT | FLOAT | CHAR | STRING | template | "true" | "false"
            | ID | call | inputCall | "(" expr ")"
            | "cast" "<" type ">" "(" expr ")"
            | ("sizeof" | "alignof") "(" type ")" ;
access      = "." ("length" | "byteLength" | ID "(" [expr {"," expr}] ")")
            | "[" expr "]" ;
template    = BACKTICK rawSegment { "${" expr "}" rawSegment } BACKTICK ;
```

`valueType` sind alle Werttypen und Aliase aus Kapitel 4, nicht `void`. `binaryOp` sind die Binäroperatoren aus Kapitel 6. Es handelt sich nicht um die interne Parser-Implementierung, sondern eine Sprachübersicht.

Reservierte Wörter: `function`, `let`, `const`, `return`, `if`, `else`, `while`, `for`, `do`, `break`, `continue`, `true`, `false`, `print`, `write`, `read`, `readChar`, `readInt`, `readFloat`, `eof`, `i8`, `i16`, `i32`, `i64`, `u8`, `u16`, `u32`, `u64`, `i128`, `u128`, `byte`, `short`, `int`, `uint`, `long`, `ulong`, `usize`, `isize`, `bool`, `char`, `f32`, `float`, `f64`, `double`, `string`, `void`, `cast`, `sizeof`, `alignof`, `length`, `byteLength`. Andere Methodennamen werden im Memberkontext erkannt.

## 15. Quellen und Verifikation

Diese Referenz basiert auf dem vorhandenen BitJS-0.0.7-Quellcode und der Sprachspezifikation, nicht auf den geplanten Features einer späteren Version. Relevante Projektdateien für Entwickler:

- `docs/SPEZIFIKATION.md`: normative Semantik von Typen, Syntax, Methoden, Laufzeit.
- `docs/EINGABE.md`: Eingabeverhalten und numerische Parser.
- `docs/OWNERSHIP.md`: String-Lifetime und Implementierungsregeln.
- `docs/NATIVE-BACKEND.md`: native Maschinencodeerzeugung und Binärformate.
- `docs/WINDOWS.md`, `docs/TESTREPORT.md`, `CHANGELOG.md`: Plattformgrenzen und Teststand.
- `examples/*.bjs`: Beispiele im Release; `tests/test_bitjs.py`, `tests/test_native_backend.py`, `tests/test_windows_native_mock.py`: optionale Entwicklerregressionen, nicht für das Kompilieren eines BitJS-Programms nötig.

Release-Prüfstand 0.0.7: 212/216 native Regressionstests bestanden (4 Skips), 9/9 Standalone-Tests, 2/2 Windows-Host-Mocks unter Linux, 215/216 Legacy-Tests (1 Windows-Skip). Keine echte Windows-Laufzeitabnahme der korrigierten PE-Dateien.

### Prüfung der Handbuchbeispiele

Alle 16 vollständigen `bjs`-Codeblöcke dieses Handbuchs wurden mit dem nativen Compiler `BitJS 0.0.7-pe-layout (standalone backend)` separat für Linux und Windows kompiliert. Der Compiler lief dabei jeweils mit leerem PATH. Alle 16 Linux-Programme lieferten exakt die erwartete Standardausgabe, Exitcode 0 und keine stderr-Ausgabe (einschließlich der vorgesehenen Eingabedaten für interaktive Beispiele). Für alle 16 Windows-Ausgaben wurde zusätzlich PE32+, x86-64 und ein gültiger MZ-/PE-Signaturheader bestätigt. Dies ist keine echte Windows-Ausführung. Die ausdrücklich als fehlerhaft gekennzeichneten Syntaxfragmente sind keine lauffähigen Programme.
