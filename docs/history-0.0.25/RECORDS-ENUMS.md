# BitJS 0.0.10 – Structs, Enums und der Weg zur Objektorientierung

**0.0.16-Erweiterung:** Typisierte Bindungen ohne Initialisierer erhalten rekursive Struct-Defaults und die erste deklarierte Enumvariante; explizite Structliterale bleiben vollständig und geordnet. Siehe GLOBAL-BINDINGS.md.

## Zweck und Sprachvertrag

BitJS soll objektorientiert werden, nicht nur eine prozedurale Sprache bleiben. Dieser Meilenstein ergänzt nominale Typidentität, deklarierte Felder, natürlich ausgerichtete Layouts und deterministische Ownership strukturierter Werte. **Structs sind Werttypen, keine Klasseninstanzen.** Seit 0.0.12 existieren referenzartige Objekte mit Konstruktoren und Methoden. Destruktoren, Zugriffsschutz, Vererbung und Interfaces folgen.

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

## Enums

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

## Natürliches Layout

Feldreihenfolge unverändert. Jedes Feld beginnt am nächsten Vielfachen seiner logischen Ausrichtung; Gesamtlänge wird auf die maximale Feldausrichtung aufgerundet. String ist ein 8-Byte-Handle, 128-Bit-Typen haben 16 Byte und Ausrichtung 16. Bool/u8/i8 = 1, i16/u16 = 2, i32/u32/char/f32 = 4, i64/u64/f64 = 8. Enumfelder wie underlying. `sizeof(Person)` ist die logische Payloadgröße, nicht der Heapheader oder Frame-Slot. Seit 0.0.11 speichert die private tatsächliche Payload verschachtelte Aggregate als 8-Byte-Handles. `alignof(Person)` liefert die maximale Feldausrichtung.

| Person-Feld | Offset | Größe | Ausrichtung |
|---|---:|---:|---:|
| active | 0 | 1 | 1 |
| age | 4 | 4 | 4 |
| name | 8 | 8 | 8 |
| role | 16 | 1 | 1 |
| Gesamt | – | 24 | 8 |

Padding: Bytes 1–3 und 17–23. Physische und logische Layoutgrößen werden mit geprüften 64-Bit-Operationen berechnet. Compiler-/Runtime-Layout ist noch **kein öffentliches C-/SysV-/MSVC-ABI**. Keine Adressoperatoren oder Feld-Offset-Builtin.

## Private Implementierung

- src/records.s: nominale Typcodes TENUM=0x10000 + Deklarationsindex bzw. TSTRUCT=0x20000 + Index, getrennt von TARRAY. Deklarationstabelle (64 × 128 Bytes) und Membertabelle (64 × 32 × 32 Bytes) im Compiler-BSS. Eine Deklaration wird erst nach Abschluss sichtbar. Feldtypen und kanonische Speicher-Tags werden getrennt gespeichert. Enumvarianten speichern kanonische 64-Bit-Werte; Range-/Duplikatprüfung im Compiler. Keine Typnamenauflösung durch Runtime.
- Layoutdeskriptoren werden als Bytefolge in der RX-BitJS-Codesektion ausgegeben: drei u64-Wörter für physische Payloadgröße, Feldzahl und Alignment/Flags; pro Feld u64 Offset und u64 gepackter Storage-Tag (Bits 0–7)/Breite (Bits 8–15). Ein Sprung überspringt Descriptorbytes. Auflösung per RIP-relativem Label durch beide Backends, keine absoluten Adresskonstanten im Code. Descriptor wird im Runtimeheader gespeichert.
- Structheap: Offset 0 = 64-Bit RC, +8 = Descriptorpointer, +16 = natürlich ausgerichtete Payload. OS-Seitenallokation via mmap/VirtualAlloc; 16-Byte-Startausrichtung. Header ist privat. Frame-/Argument-Slot bleibt 16 Byte (Handle in RAX, high word unbenutzt). Felder nutzen kompakte kanonische Primitive-Repräsentation, inklusive RDX:RAX für 128 Bit. Reuse der array_read_cell/array_write_cell-Helfer.
- bjs_record_new konsumiert gestapelte Feldwerte, überträgt managed Besitz direkt in die Payload. bjs_record_retain/release verwalten Referenzen; letzte Freigabe dropt alle Stringfelder, dann OS-Speicher. bjs_record_get konsumiert den Struct-Haltegriff, behält ein gelesenes managed Feld vor Freigabe des Structs. bjs_record_set konsumiert den Slot-Haltegriff plus RHS: nur falls RC>1 wird die Payload kopiert, dabei jedes managed Feld retained, danach alte Structreferenz released; das zu ersetzende managed Feld wird released, RHS übernommen. Ergebnis ist der neue Slot-Haltegriff.
- Compile-seitige Ownership an Symbol-, Ausdrucks-, Call-/Return- und Scope-Grenzen, inklusive Discard, break und continue. Live-Record-Zähler muss beim normalen Programmende null sein, ebenso String-/Arrayzähler. RC nicht atomar; keine Threads. Azyklische Typabhängigkeiten und Wertsemantik verhindern zyklische Heapstrukturen.
- Laufzeitcode 81: Struct-Allokationsfehler oder Ownership-Invariante. Feldnamen/Typen und init-Reihenfolge sind Compilezeitprüfung. Errors terminieren; kein Exception-Unwinding. Keine Sicherheitsfreigabe.
- Fünf neue native Exporte, ein zusätzliches statisches Instruktionsencoding (mov rcx,rsp), Descriptor-Bytes nutzen bestehenden Encoder. Compiler bleibt handgeschriebenes Assembly, ohne Python-/externe Tool-Abhängigkeit bei normaler Programmkompilation.

## Tests und nächste Etappe

Linux nativ, beide Zielbilder kompiliert; PE-Struktur sowie Win64-Host/Heap-API-Mocks erfolgreich. Volle Tests (optional Python), smoke-native.sh und smoke-native.cmd enthalten die neuen Beispiele, auf realem Windows noch auszuführen. Testprotokoll in TESTREPORT.md.

Seit 0.0.12 sind Klassen mit eigener Referenzsemantik, new/this, Konstruktoren und Methoden implementiert; siehe CLASSES.md/Kapitel 20. Sichtbarkeit und statische Mitglieder seit 0.0.14. Nächster Fokus: readonly, weiterer Lifetime-Ausbau, Vererbung und Interfaces.


**Aktualisierung 0.0.22:** DECLARATIONS.md ist normativ und ersetzt ältere Reihenfolgeregeln für freie Funktionen und reine Struct-/Enum-Typen. Klassen-/Interface-Layouts und direkte globale Bindungen bleiben geordnet.
