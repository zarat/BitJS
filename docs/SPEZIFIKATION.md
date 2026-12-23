# BitJS – normative Sprachreferenz
**Sprachversion 0.0.31-overloads (normativ einschließlich Abschnitte 9–20, ARRAYS.md, DYNAMIC-ARRAYS.md, RECORDS-ENUMS.md, AGGREGATES.md CLASSES.md, OOP-ACCESS-STATIC.md, OOP-INHERITANCE.md, GLOBAL-BINDINGS.md, OOP-INTERFACES.md, GENERICS.md MODULES.md, QUALITY.md OPTIMIZATION.md DECLARATIONS.md und OVERLOADS.md)**

Beschreibt den tatsächlich implementierten Compiler. Ziel-Spezifikation und Phasen: ROADMAP.md. Versionen 0.0.1, 0.0.2 und 0.0.3 bleiben in den jeweiligen history-Verzeichnissen erhalten. Die Erweiterungen sind auf Linux getestet; Windows-PE32+-Dateien dieser Version sind gebaut und strukturell geprüft, nicht auf echtem Windows ausgeführt. Der Anwender hat 0.0.7 auf Linux und Windows und anschließend 0.0.8 als funktionierend bestätigt.

## 1. Quellen und Token
Eine Kompilation verarbeitet eine UTF-8-Wurzeldatei mit Endung .bjs und die transitiv importierten .bjs-Dateien. Der CLI-Treiber lehnt ungültiges UTF-8 und NUL-Bytes ab. Bezeichner bestehen aus ASCII-Buchstaben, Unterstrich und (nach dem ersten Zeichen) Dezimalziffern; Groß-/Kleinschreibung ist signifikant. Leerzeichen, Tab, CR/LF trennen Token. Kommentare: // bis Zeilenende und /* ... */ (nicht verschachtelt). Semikolons obligatorisch.

Reserviert: import, export, abstract, final, interface, implements, instanceof, function, struct, enum, class, constructor, this, new, public, private, protected, static, extends, super, virtual, override, readonly, let, const, return, if, else, while, for, do, break, continue, true, false, print, write, read, readChar, readInt, readFloat, eof, i8, i16, i32, i64, u8, u16, u32, u64, i128, u128, byte, short, int, uint, long, ulong, usize, isize, bool, char, f32, float, f64, double, string, void, cast, sizeof, alignof, length, byteLength. Andere Methodennamen werden nur nach "." erkannt.

### Literale
- Integer: dezimale Ziffern, 0x/0X für Hex, 0b/0B für Binär, 0o/0O für Oktal. Mindestens eine gültige Ziffer; keine numerischen Unterstriche. Ohne Suffix i32 bei Wert bis 2³¹−1, ansonsten i64 bis 2⁶³−1. Mit exaktem kleingeschriebenem Suffix i8/i16/i32/i64/i128/u8/u16/u32/u64/u128 ist der Literaltyp explizit und die positive Magnitude muss in dessen Bereich passen. Beispiele: 0xffu8, 0b1100, 18446744073709551615u64. Für 128-Bit-Werte ist ein i128/u128-Suffix oder eine explizite Konvertierung erforderlich; größte positive Magnitude ist 2^128−1 (u128). Unsuffigierte Literale bleiben auf signed i64 begrenzt.
- Negative Zahlen verwenden den unären Minusoperator. Seit 0.0.20 ist die exakt minimale signed Magnitude 2^(N−1) als Sondertoken **nur unmittelbar hinter unary Minus** zulässig (mit beliebigem Leerraum/Kommentaren dazwischen), für i8/i16/i32/i64/i128 einschließlich aller Radices. Ohne Suffix gilt die Sonderregel für −2^63. Bare positive Magnitude, unary Plus, größere Magnituden und das positive Literal in Klammern bleiben unzulässig; z.B. -128i8 ist gültig, 128i8 und -(128i8) nicht.
- Gleitkomma dezimal: Punkt mit nachgestellten Ziffern, e/E mit Ziffern und optionalem Exponentvorzeichen oder kleines f-Suffix. f32 bei Suffix f, sonst f64 außer bei direktem erwartetem f32-Zieltyp eines einzelnen unsuffigierten Literals (optional Klammern, unary +/-). Der gemeinsame Compilerkern kodiert beide Präzisionen direkt als IEEE-Bits mit Rundung ties-to-even, ohne f64-Zwischenrundung bei f32 und ohne GNU-Assembler-Rundungsabweichung. 768 signifikante Ziffern, Exponent ±1.000.000; Überlauf Compilefehler, Unterlauf darf zu Null runden.
- char: genau ein Unicode-Skalar (keine Graphemcluster-Anforderung) in einfachen Anführungszeichen. Escapes: Backslash mit n, r, t, 0, Backslash, einfachem oder doppeltem Anführungszeichen. Keine physischen Zeilenwechsel.
- string: doppelte Anführungszeichen, keine physischen Zeilenwechsel, UTF-8 direkt. Escapes: Backslash mit n, r, t, 0, Backslash, doppeltem Anführungszeichen, Backtick oder Dollar.
- Template-String: Backticks, physische Zeilenumbrüche erlaubt, ${expr} interpoliert einen statisch typisierten Wert. Verschachtelte Templates/aufgerufene Funktionen im Ausdruck erlaubt. Backtick und Dollar können escapet werden. Jeder Ausdruck wird einmal von links nach rechts ausgewertet. Das Resultat ist ein verwalteter string. String, bool, char, alle unterstützten Integer, f32/f64 werden über unten definierte toString-Semantik konvertiert; void ist Fehler.

## 2. Typen und Semantik

| Typ | Alias | Wertemenge/Format | Logische Größe/Ausrichtung |
|---|---|---|---:|
| i8 | – | signed Zweierkomplement | 1 Byte |
| i16 | short | signed Zweierkomplement | 2 Byte |
| i32 | int | signed Zweierkomplement | 4 Byte |
| i64 | long, isize (x64) | signed Zweierkomplement | 8 Byte |
| i128 | – | signed Zweierkomplement −2^127..2^127−1 | 16 Byte |
| u8 | byte | unsigned 0..255 | 1 Byte |
| u16 | – | unsigned | 2 Byte |
| u32 | uint | unsigned | 4 Byte |
| u64 | ulong, usize (x64) | unsigned | 8 Byte |
| u128 | – | unsigned 0..2^128−1 | 16 Byte |
| bool | – | true, false | 1 Byte |
| char | – | Unicode-Skalarwert 0..0x10FFFF ohne Surrogate | 4 Byte |
| f32 | float | IEEE 754 binary32 | 4 Byte |
| f64 | double | IEEE 754 binary64 | 8 Byte |
| string | – | unveränderlicher UTF-8-Wert, verwalteter Handle | 8 Byte |
| void | – | keine Wertrepräsentation | – |

Signed-N-Wertemenge: −2^(N−1) bis 2^(N−1)−1; unsigned: 0 bis 2^N−1. sizeof(T) und alignof(T) liefern usize/u64 nach Tabelle (void verboten). Größen sind logische Typ-/Layoutgrößen, nicht tatsächliche Frame-Slots; interne lokale Werte und Parameter haben je einen 16-Byte-Slot. Ein 128-Bit-Wert besteht aus zwei unabhängigen 64-Bit-Wörtern (low/high); die private Rückgabe ist RDX:RAX. Kleinere Werte nutzen nur das niedrige Wort; kein öffentliches Speicher-/FFI-Layout. Signed schmale Integer werden vorzeichenerweitert, unsigned schmale nullerweitert, char in den unteren 32 Bits, bool 0/1, f32 in unteren 32 Bits, f64 und string-Handle 64 Bits. Kein C-ABI-Versprechen.

### Konvertierungen
- Implizit: Identität, Integer gleicher Signedness von kleinerer zu größerer Breite, unsigned → strikt breiteres signed. Zusätzlich darf ein **unsuffigiertes, als einzelnes Literal erkanntes** positives/negatives Integer-Literal (auch geklammert oder mit unary +/-) in einen erwarteten Integer-Typ passen, wenn Wert darstellbar. Kein implizites Narrowing beliebiger Ausdrücke oder typisierter Literale. Beispiel: let x:u8=42; zulässig; let x:u8=1+2; nicht zulässig, cast<u8>(1+2) verwenden. Keine truthiness oder implizites Float-/Integer-/Char-Mischen. Seit 0.0.20 darf außerdem das einzelne unsuffigierte Float-Literal im erwarteten f32-Kontext exakt auf binary32 gerundet werden. Keine implizite Konvertierung von f64-Variablen oder zusammengesetzten Float-Ausdrücken; Details QUALITY.md.
- Explizit cast<T>(expr): Identität bei Werttypen; alle Integer ↔ Integer (Zweierkomplement, bei Narrowing niedrige Bits, bei signwechsel gleichem Bitmuster); Integer bis 64 Bit → f32/f64 mit IEEE-Rundung, f32 ↔ f64, Float → Integer bis 64 Bit (truncation zur Null, Ergebnis muss darstellbar sein; NaN/Inf und out-of-range Laufzeitfehler Status 73); Integer → char (0..0x10FFFF, keine D800..DFFF; Laufzeitprüfung Status 73), char → Integer (explizit, Breitenmodulo). 128-Bit↔Float-Casts sind in 0.0.4 noch nicht unterstützt. Keine bool↔Integer-, String↔Zahlen-Casts, Char↔Float. Für Ausgabe: toString() oder Template.
- void ist ausschließlich Rückgabetyp, nicht speicherbar oder druckbar.
- Binäre Integer-Operatoren gleicher Signedness nutzen den breiteren Typ. Gemischt signed/unsigned nur wenn der bereits vorhandene signed Operand strikt breiter ist; sonst statischer Fehler (explizite Konvertierung nötig). Diese Regel gilt auch für Shifts und Vergleiche. Keine kontextabhängige Literal-Promotion in binären Operatoren. 255u8+1u8 ergibt 0; 255u8+1 ergibt i32 256. Float-Operatoren erfordern exakt gleichen Typ. char nur Vergleiche char ↔ char.

### Variablen und Speicher
let name[:Typ] = Ausdruck; bzw. const name[:Typ] = Ausdruck;. Ohne Typannotation wird der Ausdruckstyp übernommen. Seit 0.0.16 darf let mit explizitem Typ ohne Ausdruck deklariert werden; sichere automatische Defaults gemäß Abschnitt 17. Const benötigt expliziten Initialisierer. Bindungen bleiben statisch typisiert; const kann nicht zugewiesen werden. Zuweisung ist an eine benannte mutable lokale oder globale Bindung oder ein Element einer solchen Arraybindung möglich, als name = Ausdruck; oder Compound-Zuweisung (siehe Operatoren). Prefix-/Postfix-Update ist auch ein Ausdruck; Zuweisungsausdrücke und allgemeine Lvalues fehlen. Index-/Feld-Lvalues sind verkettete benannte Pfade; seit 0.0.12 auch Compound- und Postfix-Anweisungen. Const-Klassenwurzel erlaubt Objektmutation, nicht Neubindung (Abschnitt 13). Freie globale Bindungen seit 0.0.16; keine uninitialisierten Speicherwerte. Blöcke öffnen lexikalische Scopes. Doppelte Namen im selben Scope sind Fehler, Shadowing in inneren erlaubt. Parameter leben in einem äußeren Funktionsscope. Initialisierer sieht vorangegangene Bindungen. String-Zuweisung gibt deterministisch die alte Referenz frei, nachdem neuer Wert vollständig ausgewertet ist. Lesen kopiert Handle mit Retain, nicht Inhalt; immutable Inhalt macht Aliasing sicher.

## 3. Operatoren

Absteigende Präzedenz, binäre Operatoren linksassoziativ außer **; ** und ?: rechtsassoziativ. Klammern überschreiben Präzedenz.

| Priorität | Operatoren | Typregel |
|---:|---|---|
| 13 | Klammern, Funktionsaufruf, .member, [index], Postfix ++ -- | passende Werte; Update nur mutable Integerbindung |
| 12 | unär + - ! ~, Präfix ++ --, cast, sizeof, alignof | +/− Zahl, ! bool, ~ und Update Integer |
| 11 | ** | Integer-Potenz, rechtsassoziativ |
| 10 | * / % | Zahlen, % nur Integer |
| 9 | + - | Zahlen; string + string → string |
| 8 | << >> >>> | Integer |
| 7 | < > <= >= | Zahlen oder char: bool |
| 6 | == != | Zahlen, gleichartige bool/char/string: bool |
| 5 | & | Integer |
| 4 | ^ | Integer |
| 3 | \| | Integer |
| 2 | && | bool |
| 1 | \|\| | bool |
| 0 | ?: | bool-Bedingung, identische nicht-void Zweigtypen |

Operanden links→rechts, && und || mit Short-Circuit. Alle Integer +, −, *, **, Negation, ++/-- und Bitoperationen modulo 2^N; signed und unsigned haben den definierten Ergebnisbereich. / und % bei signed runden zur Null; Division durch 0 oder MIN/−1 (auch %) beendet Prozess definiert mit Status 70. Bei unsigned Division/Modulo durch 0 ebenfalls Status 70. Shift-Distanz wird nach Ergebnisbreite auf die unteren log2(N) Bits maskiert (N=8,16,32,64,128); >> bei signed arithmetisch, bei unsigned logisch; >>> logisch. Ergebnis behält gemeinsamen Typ (auch signed). Integervergleiche gemäß signedness. char vergleicht Skalarwerte.

Float-Arithmetik SSE/SSE2, IEEE 754 binary32/binary64, normale CPU-Standardrundung round-to-nearest ties-to-even. Gleitkomma-Division durch Null folgt IEEE-Verhalten; NaN ungeordnet (Vergleiche außer != falsch; != wahr). Keine Garantie für Bit-identische NaN-Payloads. string + string erzeugt dynamischen String; keine implizite Stringkonvertierung im +. ** ist Integer-Potenzierung durch wiederholtes Quadrieren, rechtsassoziativ: 2**3**2 = 512. Anders als in JavaScript binden unäre Operatoren stärker, daher −2**2 = 4; Klammern für −(2**2) = −4. 0**0 = 1. Negative signed Exponenten beenden den Prozess mit Status 75. Gleitkomma-Potenzierung nicht unterstützt.

- ++name/--name liefern den neuen Wert, name++/name-- liefern den alten Wert. Der Name muss eine veränderbare Integerbindung sein, kein const, char, float, Index oder allgemeiner Ausdruck. Updates erfolgen sofort in Links-nach-rechts-Auswertungsreihenfolge und mit definierter Breiten-Normalisierung.
- Zusammengesetzte Zuweisung: +=, -=, *=, /=, %=, **=, &=, |=, ^=, <<=, >>=, >>>=. Nur als Anweisung oder for-Update; alter Wert vor RHS lesen, RHS einmal auswerten, normale binäre Typregeln anwenden und Ergebnis verlustfrei zuweisen. Z.B. x:u8 mit x+=1u8 zulässig, x+=1 (i32-Promotion) nicht ohne explizite Konvertierung. string += string ist erlaubt und erhält Ownership.
- Bedingter Ausdruck: boolExpr ? exprA : exprB. Nur ausgewählter Zweig wird ausgewertet; beide Zweige werden statisch geprüft und müssen exakt denselben nicht-void Typ besitzen. Kein gemeinsamer Promotion-Typ, keine kontextuelle Narrowing-Klassifikation des Gesamtausdrucks. Verschachtelte Ausdrücke sind rechtsassoziativ; der Operator bindet schwächer als ||.
- ??, ?., logische Compound-Zuweisungen, allgemeine Lvalues und Zuweisungsausdrücke bleiben offen.

## 4. Funktionen und Kontrollfluss

`function name(a: Typ, ...): Typ { ... }`. Dynamisch verwaltete Parameterliste (durch Frame-/Stackgrenzen begrenzt). Jeder Parameter wird nach Wert übergeben; string ist ein unveränderlicher, besitzender Handle. Argumente werden links nach rechts ausgewertet. Freie Funktionsnamen bilden pro Modul eine Überladungsgruppe mit eindeutigen konkreten Parameterfolgen. Freie Funktionen dürfen nach Verwendung definiert sein; direkte und gegenseitige Rekursion sind zulässig (DECLARATIONS.md). Keine verschachtelten Funktionen, Standardparameter, Funktionspointer oder Closures.

Genau eine parameterlose `main`-Funktion mit Rückgabetyp i32, i64 oder void ist erforderlich. Ihr Rückgabewert beendet den Prozess (Linux beobachtet die unteren 8 Bit, Windows API die unteren 32 Bit). Void impliziert Status 0. Non-void-Funktionen brauchen auf allen syntaktisch nachweisbaren Pfaden eine Rückgabe; eine Schleife wird dabei konservativ nicht als garantierte Rückgabe gewertet. Void-Funktionen akzeptieren `return;` oder implizites Ende.

- `if (boolExpr) { ... } else if (boolExpr) { ... } else { ... }`: Blöcke obligatorisch; else-Zweige optional.
- `while (boolExpr) { ... }`: Vorabprüfung.
- `do { ... } while (boolExpr);`: Nachprüfung, mindestens eine Iteration.
- `for (init; condition; update) { ... }`: init ist let/const-Bindung, Zuweisung, Funktionsaufruf oder leer; condition ist bool oder leer (=true); update ist namensbasierte Zuweisung, Compound-Zuweisung, Präfix-/Postfix-Update oder leer. init kann auch ein benanntes Update sein. Der Initialisierungsscope endet hinter der Schleife. Continue springt zu update.
- break/continue betreffen nur die innerste Schleife; außerhalb einer Schleife ist ihre Verwendung ein Fehler.
- return beendet die Funktion direkt. Der Compiler führt vor jedem normalen/return/break/continue-Scope-Exit die erforderlichen String-Drops aus. Exceptions und deferred cleanup fehlen.

## 5. Native Strings

Strings sind unveränderliche UTF-8-Werte. Ein Stringwert ist ein owned 64-Bit-Handle auf Header und Bytes: 8 Byte signed Referenzzähler (−1 = immortal Literal), 8 Byte unsigned Byte-Länge, Inhalt und trailing NUL (nicht zur Länge gehörend). Eingebettetes NUL erlaubt. VM oder tracing GC nicht nötig. Handle kein C-Pointervertrag; c_str() und Pointer offen.

Statische Literale leben im RX-Segment, dynamische Werte in nicht ausführbarem OS-Speicher. Normale Variablen, Parameter, Rückgaben, verkettete/interpolierte Strings und temporäre Resultate werden automatisch refcount-basiert verwaltet. Referenzzählung derzeit single-threaded, keine atomaren Operationen. Linux mmap/munmap, Windows VirtualAlloc/VirtualFree. Maximaler dynamischer Stringinhalt: 64 MiB; Überschreiten, Allokationsfehler oder Index-Regelverletzung: stderr, Status 72. Bei normalem Prozessende prüft Runtime, dass Zähler lebender Heap-Strings null ist (Ownership-Invariante; Status 71 bei Verletzung). Runtime-Traps beenden Prozess ohne Exception-Unwinding. Details: OWNERSHIP.md.

Alle Indizes und Längen sind Unicode-Skalarwerte (Codepoints, nicht Grapheme), außer byteLength/size(). Alle Bereichsargumente erwarten i64 bzw. einen verlustfrei nach i64 konvertierbaren Integer. Alle Stringargumente sind string. Vergleich ==/!= bytegenau, keine automatische Unicode-Normalisierung.

| Operation | Rückgabetyp | Semantik |
|---|---|---|
| s.length | i64 | Zahl der Unicode-Skalare |
| s.byteLength / s.size() | i64 | UTF-8-Bytes ohne NUL-Terminator |
| s[i] | char | Skalar an 0-basiertem Index, negativer/zu großer Index: Fehler |
| s.charAt(i) | string | ein Skalar als neuer String, gleiche Grenzen |
| s.substring(start,end) / s.slice(start,end) | string | halboffen [start,end), 0 ≤ start ≤ end ≤ length; keine negative Indizierung/Sortierung |
| s.includes(t) / s.contains(t) | bool | bytegenau enthaltene Skalarsequenz |
| s.startsWith(t), s.endsWith(t) | bool | exakter Präfix/Suffix, leerer t wahr |
| s.indexOf(t) | i64 | erster 0-basierter Skalarindex, −1 wenn nicht enthalten; leerer t: 0 |
| s.lastIndexOf(t) | i64 | letzter Skalarindex (auch überlappende Treffer), −1 wenn nicht enthalten; leerer t: length |
| s.replace(t,r) | string | ersetzt ersten exakten Treffer, kein Regex; leerer t fügt r am Anfang ein |
| s.replaceAll(t,r) | string | ersetzt links→rechts nicht überlappende Treffer; leerer t fügt r an allen Skalargrenzen inkl. Anfang/Ende ein |
| s.repeat(n) | string | n≥0, n Wiederholungen, 0/leer ergeben leeren String |
| s.padStart(n,p), s.padEnd(n,p) | string | mindestens n Skalare, p repetiert und auf Skalargrenze gekürzt; negativer n Fehler, leeres p oder n≤length: unverändert |
| s.trim(), trimStart(), trimEnd() | string | entferne Unicode-White_Space an beiden/ersten/letzten Rändern |
| s.toLowerCase(), toUpperCase() | string | volle locale-neutrale Default-Case-Mappings Unicode 15.0.0 einschließlich Expansion und griechischem Final Sigma; keine sprach-/locale-spezifische Anpassung |
| s.toString() | string | unveränderter Wert, Ownership-Transfer |

Seit 0.0.9 liefert split(separator) ein dynamisches string[]; exakt ein Separator, nichtüberlappende Suche, leere Felder, leeres Trennzeichen teilt in Skalare (siehe DYNAMIC-ARRAYS.md). c_str() fehlt bis zur typisierten Pointer-/Lifetime-Spezifikation. Case-Folding/Normalisierung und Graphemsegmentierung keine aktuellen Features. Naive literale Suche kann O(n*m) Laufzeit haben; keine Regex oder Leistungs-/DoS-Garantie. Padding erfordert explizites zweites Argument. String-Literalvergleich berücksichtigt eingebettete NUL-Bytes.

## 6. Eingabe, print, write und toString
print(expr); schreibt einen Wert und LF auf stdout. write(expr); schreibt denselben formatierten Wert ohne LF. Beide sind Anweisungen; void ist unzulässig. .toString() auf allen aktuell unterstützten primitiven Werttypen (außer void) liefert denselben darstellbaren Text ohne LF. Interpolation nutzt gleiche Konvertierung.
- signed/unsigned Integer: exakte Dezimalausgabe (inkl. min/max).
- bool: true/false.
- char: UTF-8-Kodierung des Skalars.
- string: rohe UTF-8-Bytes einschließlich eingebetteter NULs.
- f32/f64: Kompatibles sechsstellliges Festformat mit zur Null gekürztem skaliertem Nachkommateil bei Null und 10^−6 ≤ |x| < 10^12. Bei endlichen Nichtnullwerten außerhalb dieses Bereichs wissenschaftliche Dezimaldarstellung mit rundungsgenauen maximal 9 (f32) bzw. 17 (f64) signifikanten Ziffern, ties-to-even, ohne redundante Endnullen; e und explizites Exponentvorzeichen. NaN/±Inf: nan/inf/-inf. Negative Null mit Minus. Keine allgemeine kürzeste oder verlustfreie Festformatdarstellung.

Windows verwendet bei echten Konsolen GetConsoleMode, MultiByteToWideChar (UTF-8 zu UTF-16 an Skalargrenzen) und WriteConsoleW; bei Datei/Pipe schreibt WriteFile unveränderte UTF-8-Bytes. Kein Wechsel der Codepage. Die tatsächliche Schrift-/Terminaldarstellung und Windows-Ausführung bleiben für 0.0.4 ungetestet. Umgeleitete Testausgabe wird als Bytefolge verglichen.

### Eingabe

Die Eingabe-Builtins sind reservierte Namen mit exakt null Argumenten. Sie sind normale typisierte Ausdrücke oder eigenständige Aufrufanweisungen; ein verworfenes read() wird freigegeben.

| Builtin | Typ | Semantik |
|---|---|---|
| read() | string | Liest eine Zeile, entfernt LF und ggf. unmittelbar vorhergehendes CR; leere Zeile gültig; eine nichtleere Schlusszeile ohne LF wird zurückgegeben |
| readChar() | char | Nächster Unicode-Skalar aus demselben Strom; CR/LF und NUL sind normale Zeichen; kein Raw-Key-API |
| readInt() | i64 | Ganze Zeile, außen ASCII-Whitespace getrimmt, optionales +/- und dezimale Ziffern, exakte signed-i64-Bereichsprüfung |
| readFloat() | f64 | Ganze Zeile, optionales +/-, Dezimalpunkt/Dezimalexponent; exakte IEEE-754 ties-to-even-Rundung inklusive subnormaler Werte und negativer Null |
| eof() | bool | Peek auf Eingabestrom, kein Verbrauch; kann warten, bis Daten oder EOF vorliegen |

Alle Leser teilen einen Prozess-statischen 4-KiB-Lese-Puffer; reine UTF-8-Daten bei Linux und umgeleitetem Windows-stdin, echte Windows-Konsolen per ReadConsoleW und WideCharToMultiByte. Unicode-Validierung strikt. Max. 1 MiB UTF-8 pro Zeile vor LF einschließlich eines ggf. vorhandenen CR; bei Überschreitung Status 79. EOF ohne noch zu lesende Daten: read/readChar/readInt/readFloat Status 76. eof() dient zur sicheren Abfrage vor einer Eingabe; leere Zeilen bleiben davon unterscheidbar. Ungültiges Unicode Status 78, Zahlsyntax/Überlauf oder Zahlen-Ressourcengrenze Status 77.

Float-Grammatik: optionales Vorzeichen, mindestens eine Ziffer (auch vor/nach Dezimalpunkt), optionales e/E mit optionalem Vorzeichen und mindestens einer Ziffer; Dezimalpunkt statt Komma, keine NaN/Inf/Hex/Suffixe. Maximal 768 signifikante Dezimalziffern ab der ersten Nichtnull und expliziter Exponent ±1.000.000. Überlauf zu Infinity ist Fehler; kleine Werte können zu signed zero runden. Der bestehende print/write-Formatter ist nicht verlustfrei. Einzelheiten einschließlich Terminalmodus und Implementierung: EINGABE.md.

## 7. Grammatik (vereinfachte EBNF)

```ebnf
program      = { function | structDecl | enumDecl } EOF ;
structDecl   = "struct" ID "{" ID ":" valueType ";" { ID ":" valueType ";" } "}" ;
enumDecl     = "enum" ID ":" primitive "{" enumMember { "," enumMember } [ "," ] "}" ;
enumMember   = ID "=" [ "-" ] INT ;
recordLiteral = ID "{" ID ":" expr { "," ID ":" expr } "}" ;
function     = "function" ID "(" [ param { "," param } ] ")" ":" type block ;
param        = ID ":" valueType ;
type         = valueType | "void" ;
valueType    = ( primitive | ID ) { "[" [ INT ] "]" } ;
primitive    = "i8" | "i16" | "i32" | "i64" | "u8" | "u16" | "u32" | "u64" | "i128" | "u128"
             | "byte" | "short" | "int" | "uint" | "long" | "ulong" | "isize" | "usize"
             | "bool" | "char" | "f32" | "float" | "f64" | "double" | "string" ;
block        = "{" { stmt } "}" ;
stmt         = arrayMutation ";" | binding ";" | assignment ";" | update ";" | call ";" | inputCall ";" | ("print" | "write") "(" expr ")" ";"
             | "return" [ expr ] ";" | block
             | ifStmt | "while" "(" expr ")" block
             | "do" block "while" "(" expr ")" ";"
             | "for" "(" [binding | assignment | update | call | arrayMutation] ";" [expr] ";"
               [assignment | update | arrayMutation] ")" block | "break" ";" | "continue" ";" ;
ifStmt       = "if" "(" expr ")" block [ "else" (block | ifStmt) ] ;
binding      = ("let" | "const") ID [ ":" valueType ] "=" expr ;
assignment   = ID path "=" expr | ID ("=" | "+=" | "-=" | "*=" | "/=" | "%=" | "**="
                    | "&=" | "|=" | "^=" | "<<=" | ">>=" | ">>>=") expr ;
path         = ( "." ID | "[" expr "]" ) { "." ID | "[" expr "]" } ;
arrayMutation = ID [ path ] "." ( "push" "(" expr ")" | "pop" "(" ")" ) ;
update       = ("++" | "--") ID | ID ("++" | "--") ;
call         = ID "(" [ expr { "," expr } ] ")" ;
expr         = unary { binaryOp unary } [ "?" expr ":" expr ] ; (* Präzedenz nach Tabelle *)
unary        = ("+" | "-" | "!" | "~") unary | (primary | update) { access } ;
inputCall    = ("read" | "readChar" | "readInt" | "readFloat" | "eof") "(" ")" ;
primary      = recordLiteral | arrayLiteral | INT | FLOAT | CHAR | STRING | template | "true" | "false" | ID | call | inputCall
             | "(" expr ")" | "cast" "<" type ">" "(" expr ")"
             | ("sizeof" | "alignof") "(" type ")" ;
access       = "." ( "length" | "byteLength" | ID [ "(" [expr { "," expr }] ")" ] )
             | "[" expr "]" ;
arrayLiteral = "[" [ expr { "," expr } ] "]" ;
template     = BACKTICK rawSegment { "${" expr "}" rawSegment } BACKTICK ;
```

Methoden- und Konvertierungsregeln sind semantisch einzuhalten. Aufruf-/Zuweisungsanweisungen sind keine allgemeinen Expression-Statements.

## 8. Fehler, Grenzen, Sicherheitsmodell

Quelle, Text-IR, Codepuffer, Symbol- und Labeltabellen wachsen dynamisch; tatsächliche Grenzen sind Adressraum, Speicher, x86-64-Displacements und Imageformat. Max. 128 geschachtelte Ausdrucks-/Block-/Anweisungsstufen. Frame = kumulative lokale Slots × 16 Byte (max. 0x7ffffff0; OS-Stack begrenzt praktisch früher). Stack-Probing vor Frame-Reservierung, kein automatisches Stackoverflow-Recovery. Siehe DYNAMIC-COMPILER.md.

Diagnose datei.bjs:zeile:byte-spalte: error: ... am aktuellen Token, ggf. folgendes Token; kein AST-basierter Quellbereich-/Mehrfachdiagnose-Recovery. Native Backend-/Layout- und Datei-I/O-Fehler separat. Vor Veröffentlichung auftretende Fehler lassen die vorhandene Ausgabe unverändert. Runtime-Codes: 70 Integer-Division, 71 Ownership-Invariante/Free-Fehler, 72 String-Grenze/Bereich/Allokation, 73 ungültiger numerischer/char-Cast, 74 OS-I/O-Fehler, 75 negativer Integer-Exponent, 76 Eingabeende, 77 ungültige/nicht darstellbare Zahl, 78 ungültiges Unicode, 79 Eingabezeilenlimit, 80 Array-Bounds/Allokation, leeres Pop, Längenüberschreitung bei Push/Split, 81 Struct-Allokation/Ownership-Invariante. Betriebssystembeendigung oder Stackoverflow können andere Codes haben. Safe Default ohne rohe Pointer/Heap-Zugriff durch BitJS; formales Unsafe-Modell/FFI/Threads noch nicht vorhanden. Keine Sicherheitsfreigabe für nicht vertrauenswürdige Produktionsquellen.


## 9. Typisierte Arrays

ARRAYS.md und AGGREGATES.md definieren feste T[N] (positive Länge innerhalb des darstellbaren Layoutbereichs) und homogene Arrayliterale, unabhängige Wertkopien, Indexlesen/-zuweisung, length und natürliche logische Layoutgrößen. Alle konkreten Werttypen außer void als Elemente. Seit 0.0.11 auch Structs, Enums und verschachtelte Arrays; seit 0.0.12 Klassenreferenzen. Feste Dimensionen können rekursiv in dynamische Dimensionen umgewandelt werden, wenn Blatt-Typ identisch und alle festen Zieldimensionen unverändert bleiben. Dynamisch→fest und nachträgliche Element-Promotion bestehender Arrays verboten. Neu erzeugte Literale dürfen ab 0.0.20 im bekannten Zielkontext pro Element normale Zuweisungskompatibilität nutzen (QUALITY.md). Arrayargumente und Rückgaben übernehmen owned Handles; Scope-Drops und Discard geben sie frei. Fehler 80 bei Bounds/Allokation, 71 bei Ownership-Verletzung. Ganze Arrays nicht direkt druck-/interpolierbar oder binär vergleichbar. Mutation nur an benannten mutable Wurzeln, einfache Zuweisung auch über verkettete Pfade.

## 10. Dynamische Arrays

DYNAMIC-ARRAYS.md und AGGREGATES.md definieren T[], typisierte leere Literale, rekursive kompatible Arraykonvertierung, push(expr) → i64, pop() → T. Resize an dynamischer Zieldimension einer benannten mutable Wurzel, auch durch Feld-/Indexpfad. Indizes, dann Argument einmal auswerten, aktuelle Wurzel laden und verändern. COW-Wertsemantik. sizeof/alignof(T[])=8. String.split(separator) → string[] exakt ein Argument, literal/nichtüberlappend, leere Felder erhalten, leerer Separator auf Unicode-Skalarbasis. Geprüfte 64-Bit-Größenarithmetik ohne feste Elementgrenze, Status 80 für Bounds, Allokation, leeres Pop oder Längenüberschreitung. Kein öffentlicher Kapazitäts-/Layoutvertrag.

## 11. Nominale Structs und Enums

RECORDS-ENUMS.md und AGGREGATES.md definieren nominale Structs mit vollständiger expliziter geordneter Literalinitialisierung bzw. rekursivem Default seit 0.0.16, natürlichen logischen Layouts und Feldlesen/-zuweisung. Primitive, Enums, Structs, Arrays und bereits deklarierte Klassenreferenzen als Felder. COW mit rekursiven verwalteten Drops. sizeof/alignof bezieht sich auf logisches Layout, intern nested Werte als Handles. Enums: explicit underlying Integer 8..64 Bit, explizite eindeutige Werte, gleiche Typen per ==/!= und expliziter Cast zum exakt deklarierten underlying-Typ. Keine Umwandlung von Zahlen in Enums. Keine nominale Promotion, kein direkter Druck oder Interpolation. Beide in Funktionsparametern/Rückgaben und ternären Ausdrücken identischer Typen. Dynamische Typ-/Membertabellen. Status 81 für Struct-Allokation/Ownership. Klassen mit new/this, Methoden, Konstruktoren und Referenzsemantik seit 0.0.12 implementiert (Abschnitt 13).

## 12. Verschachtelte Aggregate

AGGREGATES.md ist normativ für 0.0.11: Wiederholte Typsuffixe binden von links nach rechts. Verkettete Feld-/Indexzugriffe und mutable Pfadzuweisungen, Resize-Ausdrücke auch in verschachtelten benannten Arrays; rekursive COW-Ownership und transitive Freigabe. Reine Struct-/Enum-Typen können vorwärts aufgelöst werden; Klassen/Interfaces weiterhin vorher deklarieren; zyklische Werttypdefinitionen verboten. Read-Snapshot benannter Wurzeln vor Indexauswertung; Mutationspfade nach Indizes und RHS gegen aktuellen Root-Slot. Dynamisches Typinterning, statische Aggregattiefe 64, logische Typgrößen und Dimensionen innerhalb signed-64-Bit-Adressbereich. Private aggregierte Werte liegen physisch als 8-Byte-Handles in Elternelementen/-feldern; kein Inline-/FFI-Layoutversprechen. Seit 0.0.12 Compound-/Postfix-Pfadanweisungen und Klassen, aber keine Pfad-Update-Ausdrücke oder ungeprüften Pointer.

## 13. Klassen (0.0.12)

CLASSES.md ist normativ. Klassen sind RC-Referenztypen mit nominaler Identität, sizeof/alignof=8, new, optionalem einzigen Konstruktor, this (nicht neu zuweisbar), standardmäßig öffentlichen Instanzfeldern (private/protected/public seit 0.0.14) und statisch oder virtuell aufgelösten Instanzmethoden mit vollständiger Signaturregistrierung vor Körperkompilation. Feldinitialisierer vor Konstruktorargumenten in Deklarationsfolge; primitive Defaults 0/false/U+0000 (kein null-Objekt), string/T[] leer; Enum/Struct/festes Array erhalten seit 0.0.16 rekursive Defaultwerte gemäß Abschnitt 17. Eine Klassenreferenz benötigt weiterhin expliziten Initialisierer. Klassenfeldtypen nur zuvor vollständig deklarierte Typen, kein zyklischer Besitzgraph. Klassen in Aggregaten, Parametern, Rückgaben; ==/!= verwandte Klassen identitätsbasiert. Const-Objektreferenz verhindert Neubindung, nicht Objektmutation. Array-/Struct-Wertcontainer kopieren Klassengriffe, nicht Instanzen. Methoden auf temporären Ergebnissen, Feld-/Indexmutation an benannter Wurzel; Compound-Pfadzuweisung/Postfix-Anweisungen inkl. for-Update. Keine Prefix-/Ausdrucksform für Pfadupdates. Dynamische Typ-, Member-, Funktions- und Parameterverwaltung; this zählt als zusätzlicher Stackslot. Status 81 bei Objekt/Struct-Allokation oder Ownership-Verletzung. Kein Garbage Collector, null, Destruktoren oder FFI-ABI. Einfachvererbung seit 0.0.15 (Abschnitt 16). Normales Programmende prüft alle managed Live-Zähler.

## 14. Dynamische Compiler- und Runtime-Ressourcen (0.0.13)
DYNAMIC-COMPILER.md beschreibt die seit 0.0.13 gültigen Ressourcengrenzen und das private Layout. Alte Kapazitätsgrenzen sind aufgehoben; reale Darstellungs-/OS-Speichergrenzen und die dokumentierten Parser-, Aggregat-, String- und Input-Schutzgrenzen bleiben. Die automatisch verwaltete Klassen-/Wertsemantik ist unverändert.

## 15. Zugriffsschutz und statische Klassenmember (0.0.14)
OOP-ACCESS-STATIC.md ist normativ. Sichtbarkeitsmodifikatoren public (Standard), private und protected sind für Felder, Methoden und Konstruktoren möglich. protected war in 0.0.14 class-only; seit 0.0.15 auch Nachkommen. static für Felder und Methoden, nicht Konstruktoren. Statische Methoden haben kein this; Zugriff auf statische Member ausschließlich per Klassenname, auf Instanzmember ausschließlich über einen Objektwert. Statische Felder werden einmal vor main in Quellreihenfolge initialisiert und bei regulärem Ende in umgekehrter Reihenfolge freigegeben. Bei privaten Membern muss der lexikalische Klassenkontext dem deklarierenden Typ entsprechen; bei protected sind auch Nachkommen zugelassen. Felder behalten vorerst die Typ-/Deklarationsreihenfolge aus 0.0.12. Die Klasse ist in eigenen Feldinitialisierern noch nicht sichtbar. Readonly-/Vererbungs-/Dispatch-Semantik seit 0.0.15 gemäß Abschnitt 16.

## 16. Vererbung und Polymorphismus (0.0.15)
OOP-INHERITANCE.md ist normativ. Eine vorher deklarierte Basisklasse (extends), unveränderte Objektidentität bei Upcast, nominale Typprüfung, invariant bleibende Mutable Arrays. Basisfeldinitialisierer vor eigenen Feldern, alle vor Konstruktorargumenten und -körpern; super(...) zuerst oder impliziter parameterloser Basisaufruf; bei fehlendem eigenen Konstruktor geerbte Signatur. virtual/override verwenden stabile Slots mit identischer Signatur und nicht reduzierter Sichtbarkeit; super.method(...) ruft direkt die nächste Basisimplementierung. readonly verhindert Feldneubindung/Mutation von enthaltenen Werttypen; direkte einfache this-Zuweisung im deklarierenden Konstruktor zulässig. protected lexikalisch inkl. Nachkommen. Geerbte static-Slots sind identisch. Zyklische starke Besitzgraphen werden vor Einfügen einer Kante durch Laufzeitprüfung mit Status 81 abgelehnt. Neue reservierte Wörter und ausführliche Regeln in OOP-INHERITANCE.md. Keine ungeprüften Downcasts, GC oder Mehrfach-Klassenvererbung. Interfaces und geprüfte Casts seit 0.0.17 (Abschnitt 18).

## 17. Globale Bindungen und Standardwerte (0.0.16)
GLOBAL-BINDINGS.md ist normativ. Globale freie let/const-Bindungen vor der ersten Verwendung; lokale Bindungen verdecken sie lexikalisch. Keine doppelte globale Bindung und keine Kollision mit freier Funktion oder Typ. Gemeinsame Prozess-Lifetime mit static-Feldern, genau einmal vor main in Quellreihenfolge initialisiert, bei regulärem Ende rückwärts freigegeben. Typisierte let-Deklarationen dürfen ohne expliziten Initialisiererausdruck stehen; const benötigt ihn. Alle primitiven Standardwerte, leere Strings/T[], erste Enumvariante, rekursive Struct-/Festarray-Defaults gelten auch für Instanz-/Static-Felder. Klassenreferenz (auch als erforderliches Unterelement) braucht explizite Initialisierung; kein implizites new und kein null. Typinferenz nur mit Ausdruck. Definierte Standardwerte statt uninitialisierten Rohspeichers. Keine allgemeinen Forward-Refs; Module seit 0.0.19 gemäß Abschnitt 20. Keine neuen externen Abhängigkeiten.

## 18. Interfaces, Abstract/Final und Laufzeit-Typabfragen (0.0.17)
OOP-INTERFACES.md ist normativ. Nominale Interface-Referenzen, mehrere zuvor deklarierte Interfaces (extends/implements), öffentliche Methodensignaturen mit identischen Parametern und Returns, transitive Mitgliedschaft und dynamischer Dispatch über den konkreten Objektdescriptor. Abstrakte Klassen und Methoden nicht instanziierbar bzw. ohne Körper; konkrete Nachkommen erfüllen sämtliche Verträge und abstrakten Slots. final class und final method verhindern Ableitung bzw. Override. instanceof liefert bool; explizite Down-/Interface-Casts prüfen den dynamischen Typ und brechen bei Fehlschlag mit Status 82 ab. Referenz- und Ownership-Semantik unverändert, kein null, Arrays invariant. Nominaltypen in Deklarationsreihenfolge außer Selbstreferenzen in Methodensignaturen. Keine Default-Interfacemethoden oder Mehrfach-Klassenvererbung. Generics seit 0.0.18 gemäß Abschnitt 19.

## 19. Generics (0.0.18)
GENERICS.md ist normativ. Nichtleere explizite Typparameterlisten auf Dateiebene für Klassen, Structs, Interfaces und freie Funktionen; konkrete nicht-void Typargumente, einschließlich verschachtelter Spezialisierungen und Arrays. Normalisierte Typkombinationen werden monomorphisiert, nominal invariant, mit konkreter Layout-/Ownership-/Dispatch-Semantik. Derselbe Schlüssel bedeutet denselben Typ/dieselbe Funktion; separate Static-Slots pro Kombination. Vorlagenkörper erst bei Verwendung vollständig typgeprüft; Instanziierung vor umgebender Dateiscope-Deklaration, Abhängigkeiten zuerst. Direkte Rekursion gleicher Argumente möglich; keine Inferenz, Constraints, eigenen Methodentypparameter oder allgemeinen Forward-/zyklischen Abhängigkeiten. Keine Runtime- oder externen Toolabhängigkeiten zusätzlich.

## 20. Module, Import und Export (0.0.19)

MODULES.md ist normativ. Benannte Imports bzw. Aliase und Seiteneffektimports vor allen Deklarationen, explizite Exporte freier Typen/Funktionen/Bindungen, einschließlich Templates. Separate Dateinamensräume und nominale Identitäten, lokales Shadowing, gemeinsame Identität importierter Slots und Typen, private Deklarationen nicht direkt importierbar. Relative ./- oder ../-.bjs-Pfade, UTF-8, Importreihenfolge tiefenorientiert, physische Dateiidentität gegen Mehrfachinitialisierung und Zyklen. Keine Importzyklen, maximale aktive Tiefe 128. Wurzel-main ist Einstieg. Initialisierung jeder geladenen Datei nach Abhängigkeiten, geordnete Slots und Rückwärtsfreigabe. Generics behalten Definition-Scope, Argumenttypen Nutzungs-Scope, Spezialisierungen dedupliziert. Nativer Compiler, direkte Ganzprogrammausgabe, kein externer Buildprozess. Keine getrennten Modulobjekte, keine Paket-/Namespace-/Default-Imports, keine Re-Exports und kein allgemeines Forward-System. Legacy-STDIN ohne Modulsyntax.

## 21. Qualitätsrelease 0.0.20
QUALITY.md ergänzt die normative Literaltypisierung, Floatformatierung und Diagnosen. Die übrigen Semantikregeln bleiben bestehen; insbesondere Arrayinvarianz, Copy-on-Write, Auswertungsreihenfolge und Overflow-/Trapregeln.

## Optimierungsvertrag ab 0.0.21

-O0 und -O1 sind semantisch äquivalent; die native Standardstufe -O1 spezialisiert direkte unmanaged primitive Arrayzugriffe nur, wenn der konservative Effektbeweis eine Snapshot-Elision zulässt. Bounds-Prüfung, COW, Typisierung, Ownership und einmalige Auswertung in ursprünglicher Reihenfolge bleiben verpflichtend. Details und Grenzen in OPTIMIZATION.md. Der Legacy-Compiler bleibt -O0.

## Deklarationsvertrag ab 0.0.22

DECLARATIONS.md ist normativ. Freie Funktionen und nichtzyklische reine Struct-/Enum-Layouts dürfen später definiert werden. Vorwärtsaufrufe lösen keine Änderung der Sichtbarkeit globaler Binding-Namen aus; jeder Zugriff auf einen noch nicht initialisierten statischen Prozessslot ist Runtime-Trap 83. Klassen-/Interface-Layouts und generische Vorlagen bleiben reihenfolgeabhängig.


## Compiler-Implementierung 0.0.23

Die Semantik dieser Sprachversion entspricht 0.0.22; die neue typisierte Hybrid-IR verändert weder Auswertungsreihenfolge noch Typregeln, Ownership, Wrap oder Traps. `--emit-typed-ir` ist ein zusätzlicher nativer Diagnosemodus (Standardendung .tir), `--emit-ir` weiterhin die abgesenkte interne Assembly-Ausgabe. Beide Modi sind alternative Ausgaben, keine importierbaren Quellformate. Details in TYPED-IR.md.


## Compiler-Implementierung 0.0.24

Sprachsemantik unverändert. Native -O1 darf reine konstante Regionen lokal falten und erwiesenermaßen unerreichbare Instruktionen eliminieren, nicht Fehlerdiagnosen, erforderliche Laufzeit-Traps oder beobachtbare Nebenwirkungen. -O0 bleibt Referenzpfad, -O1 Standard. Der Hybrid-Dump --emit-typed-ir zeigt v2 vor Optimierung, --emit-ir zeigt die nach gewählter Stufe abgesenkte ASM. Siehe CONSTANT-FOLDING.md.

## Compiler-Implementierung 0.0.25

Sprachsemantik unverändert. Slotwiederverwendung nur nach lexikalischem Lebensdauerende und unverändertem Cleanup; Registerzuordnung ändert Speicherort, nicht Wert, Ownership oder Auswertungsreihenfolge. O0/Legacy bleiben Referenz. Private Stack-ABI unverändert, R12–R15 in generierten Funktionen gesichert. REGISTER-ALLOCATION.md dokumentiert den Implementierungsvertrag.

## Compiler-Implementierung 0.0.26

Low-only lokale Slots für schmale primitive skalare Werte (physisch weiter 16 Byte reserviert), direkte typisierte Vergleichssprünge, Schleifenheuristik für R12–R15 und kleine Inline-Stackprobes in O1. Keine Änderung der normativen Sprachsemantik, des ABI, der Fehler oder Ownership. Details SCALAR-CODEGEN.md.

## Compiler-Implementierung 0.0.27

XMM8–XMM15 für float-exklusive lokale Slots, konservative lineare XMM-Peepholes. Kein Fast-Math oder Sprach-/ABI-Wechsel. Details XMM-CODEGEN.md.

## Native O1 ab 0.0.28

Die interne Einzelargument-Registerkonvention und das konservative Leaf-Inlining (CALL-CODEGEN.md) ändern kein sprachlich beobachtbares Verhalten. Argumente werden weiterhin genau einmal in Quellreihenfolge ausgewertet; Bounds-, Trap- und Ownership-Semantik bleiben erhalten. Keine Funktionzeiger/öffentliche FFI in diesem Stand.

## Native Runtime-Profile ab 0.0.29

Keine neue Sprachsemantik. Native O1 kann beim Layout eine kleinere
abhängigkeitsgeschlossene Runtime wählen; alle referenzierten Einstiege,
beobachtbaren Ausgaben und die spezifizierten Fehler-/Ownership-Verträge
müssen erhalten bleiben. O0 bindet die vollständige Referenzruntime ein.
Die Dateigröße und Wahl der internen Variante sind nicht Teil des
Sprach-ABI. RUNTIME-LINKING.md beschreibt das aktuelle Implementierungsverfahren.

## Native Funktions-Linkphase ab 0.0.30

Ersetzt die in 0.0.29 dokumentierten Profile. O1 darf nur unerreichbare
Runtime-Code-/Dateneinheiten und unbenötigte Imports weglassen.
Startup, vollständige transitive Runtime-Abhängigkeiten, beobachtbare
Ausgabe und alle bestehenden Fehler-/Ownership-Verträge bleiben erhalten.
O0 ist die vollständige Referenzruntime im neuen Code-Layout. Keine
Sprachänderung; keine öffentliche FFI oder fremden Objektdateien.

## Überladungen ab 0.0.31

OVERLOADS.md definiert normativ Signaturidentität, statische Kostenwahl, einmalige Argumentauswertung, Sichtbarkeit, Vererbung und Interface-Verträge. Bei Widerspruch zu historischen OOP-Kapiteln gilt der neuere Vertrag.
