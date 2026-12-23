# BitJS 0.0.11 – verschachtelte Aggregate

## Sprachvertrag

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

## Mehrdimensionale Arrays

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

## Gekettete Zugriffe, Mutation und Evaluation

- Lesezugriffe auf Structfelder/Arrayindizes sind beliebig verkettbar, auch auf temporären Resultaten. Für eine benannte Aggregat-Wurzel wird der aktuelle Wert vor den Indexausdrücken als owned Snapshot retained. Indexausdrücke genau einmal von links nach rechts; Bounds-Checks bei anschließender Traversierung. Bei allgemeinen temporären Receiver-Ausdrücken werden Index und nächster Zugriff schrittweise verarbeitet.
- Mutation: root.field[index].field = rhs; für eine benannte mutable lokale Bindung oder Parameter. Pfadindizes einmal von links nach rechts, anschließend RHS einmal, dann Traversierung des aktuellen Root-Slot-Werts und Bounds-Checks. Seit 0.0.12 auch Compound-Zuweisung und Postfix-Update als Anweisung: alter Pfadwert aus retained Snapshot vor RHS, Schreiben gegen aktuellen Root. Const-Array/Structwurzel blockiert direkte Mutation, const-Klassenwurzel erlaubt Objektmutation. Keine Pfadzuweisung auf temporären Resultaten; Methodenaufruf auf temporärer Klasseninstanz möglich.
- root.arrayField.push(value) und root[0].pop() sind Anweisungen oder Ausdrücke, einschließlich for-Update. Nur dynamische Zielarray-Dimension. Push liefert i64 neue Länge, Pop den entfernten statischen Elementtyp (auch Struct, Array, Enum). Verworfene managed Pop-Resultate werden released. Indexausdrücke vor Argument, dann aktuelle Root-Bindung laden; erfolgreiches Update schreibt den Root-Slot zurück. Die temporäre Snapshot-Referenz einer Resize-Expression wird vor COW freigegeben.
- Bei jeder Mutation werden entlang des Pfads nur geteilte Wertcontainer kopiert. Klasseninstanzen sind seit 0.0.12 ausdrücklich von COW ausgenommen: deren Identität und Änderungen bleiben geteilt. Keine Benutzer-Pointer.

## Layout und Grenzen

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

## Private Compiler-/Runtime-Implementierung

- src/arrays.s: TARRAY+index statt Bitpacked Element/Länge. Internierte 32-Byte-Einträge: element type ID, count (0 dynamic), logical size, logical align, depth. Exact interning; Typ-IDs nur Compiler-intern. Rekursive kompatible Konvertierung vergleicht Dimensionen bis zum Blatt. String split erhält denselben internierten Typ wie string[].
- src/records.s: 160-Byte-Deklarationsrecord (ab 0.0.14) mit logischem Layout (+32/+40), physischem Layout (+64/+72), Depth (+80). Memberrecords behalten statischen Typ und kanonischen Storage-Tag getrennt; Offset bezeichnet physische Zelle. Descriptor seit 0.0.13: u64 Größe, u64 Anzahl, u64 Alignment/Flags und pro Feld u64 Offset/u64 gepackter Storage-Tag und Breite, RIP-relatives Label.
- Runtime-Storage-Tags 1..16 kanonische Primitive, Enum auf underlying abgebildet; 17 Record-Handle, 18 Array-Handle. Managed tags 6 (String),17,18 werden beim Kopieren retained und bei letzter Freigabe rekursiv released. Arrayheader bleibt 48 B, Elementtypfeld ist jetzt Storage-Tag statt statischem Typ. Recordheader 16 B. Kapazität wächst geometrisch wie bisher; Pop transferiert genau eine aktive Zellreferenz. Kein Zyklus erreichbar.
- src/arrays.s erfasst generische Pfade aus benannten Wurzeln, Compiler emittiert Index/Fieldnummern auf Stack. runtime/path.s: bjs_path_get konsumiert den retained Root-Snapshot und liest nacheinander (jeder Getter retain Kind und drop Elternwert). bjs_path_update konsumiert aktuellen Root plus RHS und optional Snapshot; detach des jeweiligen Containers, move-up des aktualisierten Kind-Handles beim Rücksprung; Resize-Ergebnis getrennt vom aktualisierten Root. Pfadmutationen nutzen nicht mehrfach die Indexausdrücke.
- Scope-Drops, Zuweisung, Call/Return und Discard weiterhin 16-Byte-Value-Slots und RDX:RAX. Normales Programmende prüft alle live_arrays/live_records/live_strings. Keine atomare RC, kein Exception-Unwinding.
- Zwei neue native Runtime-Exporte (81 insgesamt). 106 statische Instruktionsencodings. ELF/PE-Templates frisch erzeugt, beide Buildpfade und optionaler GNU-Legacy-Pfad aktualisiert. Keine Python-/Werkzeugprozesse bei normaler .bjs-Kompilation.

## Prüfungen und Ausblick

Siehe examples/aggregates.bjs, EXPECTED-AGGREGATES.txt, TESTREPORT.md und Smoke-Tests. Linux real ausgeführt, Windows PE und Win64-Mocks geprüft; echter Windows-Lauf für 0.0.11 bleibt offen. 0.0.12 ergänzt echte Klassen mit Referenzsemantik (CLASSES.md/Kapitel 20). Union/Bitfields, generische Typen, Pointer/slices/FFI, Modulgraph und formale Layout-Abnahme bleiben offen.


**Aktualisierung 0.0.22:** DECLARATIONS.md ist normativ und ersetzt ältere Reihenfolgeregeln für freie Funktionen und reine Struct-/Enum-Typen. Klassen-/Interface-Layouts und direkte globale Bindungen bleiben geordnet.
