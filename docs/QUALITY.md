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

Der Release-Stand korrigiert Sprache und Diagnose, führt aber keinen allgemeinen Optimierer, keine neue IR, keine Hash-Symboltabellen oder direkte Array-Fastpaths ein. Vorwärtsreferenzen freier Funktionen, konservative Return-Pfadanalyse und erst bei Instanziierung vollständig typgeprüfte Generics sind weiterhin dokumentierte Grenzen. Stringmutation, Properties, Überladung/FFI bleiben offen.

Die sieben vom Anwender eingesandten BitJS/C-Paare sind unverändert unter benchmarks/ abgelegt. run.py ist optionales Entwicklungstestwerkzeug mit unabhängiger Referenz, Median und Einzelwerten. Kein Python/GCC im normalen Compilerpfad. Separate Performance-Dokumentation: BENCHMARKS.md. Der nächste Milestone 0.0.21 fokussiert auf Array-Reads/Writes mit statisch bekanntem Elementtyp unter Erhalt der Bounds-Prüfung, COW und Auswertungsreihenfolge.

**Nachtrag 0.0.21:** Die beschriebenen 0.0.20-Sprachregeln bleiben unverändert. Der anschließende Performance-Meilenstein ist implementiert; siehe OPTIMIZATION.md und aktualisierte BENCHMARKS.md.


**Aktualisierung 0.0.22:** DECLARATIONS.md ist normativ und ersetzt ältere Reihenfolgeregeln für freie Funktionen und reine Struct-/Enum-Typen. Klassen-/Interface-Layouts und direkte globale Bindungen bleiben geordnet.
