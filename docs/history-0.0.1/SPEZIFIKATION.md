# BitJS – normative Sprachreferenz
**Sprachversion 0.0.1-seed**

Die Aussagen in diesem Dokument beschreiben ausschließlich den aktuellen ausführbaren Bootstrap. Die zukünftige Ziel-Spezifikation steht in ROADMAP.md. Änderungen an dieser Baseline sind zu versionieren und vor einer Veröffentlichung durch Regressionstests abzusichern.

## 1. Quellen und Token
Eine Kompilation verarbeitet eine UTF-8-Datei mit der Endung `.bjs`. Der CLI-Treiber lehnt ungültiges UTF-8 und NUL-Bytes ab. Bezeichner bestehen aus ASCII-Buchstaben, Unterstrich und (nach dem ersten Zeichen) Dezimalziffern; Groß-/Kleinschreibung ist signifikant. Leerzeichen, Tab, CR und LF trennen Token. Kommentare: `//` bis Zeilenende und `/* ... */` (nicht verschachtelt). Semikolons sind obligatorisch, es gibt keine automatische Semikolon-Einfügung. Zahlen sind dezimal; Hex-, Binär-, Oktal- und Trennzeichenliterale sind noch nicht vorhanden.

Reservierte Wörter:
`function let const return if else while for do break continue true false print i32 int i64 long bool f32 float f64 double string void cast length byteLength`.

Zahlenliterale: Dezimalziffern ohne Vorzeichen. Ein Punkt mit nachgestellten Ziffern, ein Exponent `e/E[+/-]Ziffern` oder ein abschließendes kleines `f` machen das Literal zu einer Gleitkommazahl. Das `f`-Suffix bezeichnet f32, sonst f64. Beispiele: `12`, `0.5`, `2e3`, `2.0f`, `2f`. Ein negatives Literal ist ein unärer Minusoperator auf dem positiven Literal.

Strings: Doppelte Anführungszeichen. Escapes: `\n`, `\r`, `\t`, `\0`, `\\`, `\"`. Keine physischen Zeilenwechsel, Backtick-Strings, Unicode-Escapes oder Interpolation. UTF-8-Zeichen können direkt in der Quelldatei stehen.

## 2. Typen und Semantik

| Typ | Alias | Wertemenge/Format | Logische Größe |
|---|---|---|---:|
| i32 | int | Zweierkomplement −2³¹ … 2³¹−1 | 4 Byte |
| i64 | long | Zweierkomplement −2⁶³ … 2⁶³−1 | 8 Byte |
| bool | – | true, false | 1 Byte |
| f32 | float | IEEE 754 binary32 | 4 Byte |
| f64 | double | IEEE 754 binary64 | 8 Byte |
| string | – | unveränderlicher UTF-8-Byte-String | 8-Byte-Handle |
| void | – | keine Wertrepräsentation | – |

Die logischen Größen sind nicht die tatsächlichen Seed-Frame-Slots: Jeder lokale Wert/Parameter/Push belegt 8 Byte; i32 wird auf 64 Bit vorzeichenerweitert, bool ist 0/1, f32 nutzt die unteren 32 Bits und f64 alle 64 Bits. Diese interne Repräsentation verspricht kein C-ABI.

Ganzzahlliterale bis 2³¹−1 haben Typ i32, danach i64 bis 2⁶³−1. Ein größeres absolutes Literal ist Fehler. Für MIN_i64 verwende z.B. `9223372036854775807+1`. Für MIN_i32 ist `cast<i32>(2147483648)` explizit.

### 2.1 Konvertierungen
- Implizit: Identität und i32 → i64 (verlustfrei), auch bei Funktionsparametern und Rückgaben. Keine Truthiness, kein implizites Float/Integer oder f32/f64-Mischen.
- Explizit: `cast<T>(expr)`: i64 → i32 (niedrige 32 Bits), i32 → i64, i32/i64 → f32/f64 (CPU-Rundung), f32 ↔ f64 (CPU-Rundung), Identität für Werttypen.
- Float → Integer, bool ↔ Zahlen, Stringkonvertierungen nicht implementiert; Diagnose statt stiller Umwandlung.
- `void` ist ausschließlich Rückgabetyp; kein Parameter, keine Bindung oder druckbarer Wert.
- Operationen zweier Integer benutzen i64, wenn mindestens ein Operand i64 ist, sonst i32. Gleitkommaoperatoren benötigen exakt gleichen Typ.

### 2.2 Variablen
Form: `let name[: Typ] = Ausdruck;` oder `const name[: Typ] = Ausdruck;`. Initialisierung obligatorisch, ohne Typannotation wird der Ausdruckstyp übernommen. Bindungen bleiben statisch typisiert. `const` kann nicht neu zugewiesen werden. Zuweisung ausschließlich `name = Ausdruck;` als Anweisung. Keine implizit angelegten Bindungen, keine uninitialisierten Variablen, keine globalen Variablen.
Blöcke öffnen lexikalische Scopes, in denen neue Namen gebunden werden. Doppelte Namen im selben Scope sind Fehler; Shadowing in inneren Scopes erlaubt. Parameter leben in einem äußeren Funktionsscope. Der Initialisierer sieht die vor der Deklaration existierenden Bindungen.

## 3. Operatoren

Absteigende Präzedenz (alle binären Operatoren linksassoziativ; Klammern überschreiben Präzedenz):

| Priorität | Operatoren | Typregel |
|---:|---|---|
| 12 | Klammern, Funktionsaufruf, .length, .byteLength | passende Werte |
| 11 | unär + - ! ~, cast<T>(...) | +/− Zahl, ! bool, ~ Integer |
| 10 | * / % | Zahlen, % nur Integer |
| 9 | + - | Zahlen |
| 8 | << >> >>> | Integer |
| 7 | < > <= >= | Zahlen → bool |
| 6 | == != | Zahlen, bool mit bool, string mit string → bool |
| 5 | & | Integer |
| 4 | ^ | Integer |
| 3 | \| | Integer |
| 2 | && | bool |
| 1 | \|\| | bool |

Operanden werden von links nach rechts ausgewertet. Für && und || wird rechts nur ausgewertet, falls erforderlich. Kein Überladen, kein String-+, keine ternären Operatoren oder zusammengesetzten Zuweisungen.

Integer +, −, *, Negation, Bitoperation und Shift verhalten sich modulo 2^N (N=32 oder 64). Das Ergebnis wird als vorzeichenbehaftetes N-Bit-Zweierkomplement interpretiert. / und % runden zur Null; Division durch 0 oder MIN/−1 (auch %) beendet den Prozess definiert mit Status 70 und Meldung auf stderr. << und >> nutzen Hardware-Maskierung der Schiebedistanz auf die unteren 5 bzw. 6 Bits; >> ist arithmetisch, >>> logisch, das Ergebnis behält den vorzeichenbehafteten Typ. Integervergleiche sind signed.

Float-Operationen verwenden SSE/SSE2, IEEE 754 binary32/binary64 und die anfängliche CPU-Standardrundung (round-to-nearest ties-to-even im normalen Hostprozess). Gleitkomma-Division durch Null folgt IEEE-Verhalten; NaN ist ungeordnet (Vergleiche außer != sind falsch; != ist wahr). Keine Garantie für Bit-identische NaN-Payloads. Keine eigene Festlegung oder Prüfung des MXCSR nach FFI, da FFI nicht implementiert ist.

## 4. Funktionen und Kontrollfluss

`function name(a: Typ, ...): Typ { ... }`. Maximal 8 Parameter. Jeder Parameter wird nach Wert übergeben; string ist ein unveränderlicher Handle auf statische Daten. Argumente werden links nach rechts ausgewertet. Funktionsnamen sind in dieser Version eindeutig und müssen vor Verwendung definiert sein; direkte Rekursion ist verfügbar, wechselseitige Rekursion noch nicht. Keine verschachtelten Funktionen, Überladung, Standardparameter, Funktionspointer oder Closures.

Genau eine parameterlose `main`-Funktion mit Rückgabetyp i32, i64 oder void ist erforderlich. Ihr Rückgabewert beendet den Prozess (Linux beobachtet die unteren 8 Bit, Windows API die unteren 32 Bit). Void impliziert Status 0. Non-void-Funktionen brauchen auf allen syntaktisch nachweisbaren Pfaden eine Rückgabe; eine Schleife wird dabei konservativ nicht als garantierte Rückgabe gewertet. Void-Funktionen akzeptieren `return;` oder implizites Ende.

- `if (boolExpr) { ... } else if (boolExpr) { ... } else { ... }`: Blöcke obligatorisch; else-Zweige optional.
- `while (boolExpr) { ... }`: Vorabprüfung.
- `do { ... } while (boolExpr);`: Nachprüfung, mindestens eine Iteration.
- `for (init; condition; update) { ... }`: init ist let/const-Bindung, Zuweisung, Funktionsaufruf oder leer; condition ist bool oder leer (=true); update ist namensbasierte Zuweisung oder leer. Der Initialisierungsscope endet hinter der Schleife. Continue springt zu update.
- break/continue betreffen nur die innerste Schleife; außerhalb einer Schleife ist ihre Verwendung ein Fehler.
- return beendet die Funktion direkt. Keine deferred cleanup oder Exceptions im Seed, weil es noch keine besitzenden Heap-Werte gibt.

## 5. Strings

String ist ein eigenständiger statischer Typ. Ein Literal wird im nicht beschreibbaren Programmsegment gespeichert: 8 Byte Byte-Länge (unsigned little endian), die exakten UTF-8-Bytes und ein nicht zur Länge gehörendes NUL-Abschlussbyte. Der 64-Bit-Handle zeigt auf den Header; er ist kein C-String. Das eingebettete NUL ist erlaubt und zählt zur Länge. Der Handle besitzt statische Lebensdauer, so dass Übergabe, Rückgabe und Zuweisung keinen Speicher allozieren oder freigeben. Es gibt keine implizite GC und kein temporäres Heap-Leck.

`s.length` liefert die Zahl der Unicode-Skalarwerte (Codepoints, nicht Grapheme) als i64; `s.byteLength` liefert die Zahl der UTF-8-Bytes als i64. Vergleiche ==/!= prüfen Länge und Byteinhalt, nicht Normalisierung oder Handles. Für gültiges UTF-8 bedeutet dies exakte Skalarsequenz-Gleichheit. Kein Indexzugriff, keine dynamische Verkettung, kein Heap-String, keine String-Methodensammlung – dies sind explizite Lücken vor der ersten vollen Nutzversion.

## 6. Built-in print

`print(expr);` schreibt einen Wert und LF auf stdout.
- i32/i64: signed Dezimaldarstellung, einschließlich MIN.
- bool: true oder false.
- string: rohe UTF-8-Bytes einschließlich eingebetteter NULs.
- f32/f64: feste Ausgabe mit sechs Nachkommastellen; der Nachkommateil wird mittels binärer CPU-Arithmetik skaliert und zur Null gekürzt, kein verlustfreier Roundtrip-Formatter. Werte mit absolutem Betrag >= 10^12 werden als `<float outside fixed-format range>` ausgegeben; NaN/±Inf als nan/inf/-inf. Negative Null wird mit Minus ausgegeben.
Windows: Byteausgabe mit WriteFile; die Anzeige hängt beim direkten Terminalbetrieb von dessen UTF-8-Unterstützung ab. Die Testausgabe wird als Bytefolge geprüft.

## 7. Grammatik (vereinfachte EBNF)

```ebnf
program      = { function } EOF ;
function     = "function" ID "(" [ param { "," param } ] ")" ":" type block ;
param        = ID ":" valueType ;
type         = valueType | "void" ;
valueType    = "i32" | "int" | "i64" | "long" | "bool" | "f32" | "float"
             | "f64" | "double" | "string" ;
block        = "{" { stmt } "}" ;
stmt         = binding ";" | assignment ";" | call ";" | "print" "(" expr ")" ";"
             | "return" [ expr ] ";" | block
             | "if" "(" expr ")" block [ "else" (block | ifStmt) ]
             | "while" "(" expr ")" block
             | "do" block "while" "(" expr ")" ";"
             | "for" "(" [binding | assignment | call] ";" [expr] ";"
               [assignment] ")" block
             | "break" ";" | "continue" ";" ;
ifStmt       = "if" "(" expr ")" block [ "else" (block | ifStmt) ] ;
binding      = ("let" | "const") ID [ ":" valueType ] "=" expr ;
assignment   = ID "=" expr ;
call         = ID "(" [ expr { "," expr } ] ")" ;
expr         = unary { binaryOp unary } ; (* mit Präzedenz nach Tabelle *)
unary        = ("+" | "-" | "!" | "~") unary | primary { "." property } ;
primary      = INT | FLOAT | STRING | "true" | "false" | ID | call
             | "(" expr ")" | "cast" "<" type ">" "(" expr ")" ;
property     = "length" | "byteLength" ;
```

Zusätzliche semantische Regeln siehe Abschnitte 2–5; die Grammatik ersetzt keine Typprüfung.

## 8. Grenzen und Diagnosen

Quelle max. 256 KiB, generiertes Assembly max. 4 MiB, max. 128 Funktionen, 8 Parameter, 256 lokale Bindungen inkl. Parameter je Funktion (auch über getrennte Scopes kumuliert), max. 128 geschachtelte Ausdrucks-/Block-/Anweisungsstufen. Feste Grenzen sind bewusst diagnostiziert; kein stilles Überschreiten. Tiefere Laufzeitrekursion ist durch den Host-Stack begrenzt.

Ein Compilerfehler beendet mit Nichtnullstatus und Diagnose `datei.bjs:zeile:byte-spalte: error: ...`. Semantische Meldungen beziehen sich auf das aktuelle Parser-Token, das dem fehlerhaften Konstrukt auch folgen kann; keine vollständigen Quellbereiche oder Mehrfachfehler-Wiederherstellung. Zielassemblerfehler sind Tool-Diagnosen. Ein vorhandenes Ausgabeartefakt wird bei Übersetzungsfehlern nicht überschrieben; es gibt keine Teilausgabe aus der Compilerphase. Es gibt keine unimplementierten Sprachmerkmale mit vorgetäuschter Laufzeitwirkung.
