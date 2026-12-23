# BitJS 0.0.22 – Deklarationspass und Symbolindizes

Stand: 22. Dezember 2026. Normativer Zusatz zu SPEZIFIKATION.md; ältere anderslautende Ordnungsregeln in historischen Kapiteln sind für die hier beschriebenen Konstrukte aufgehoben.

## 1. Freie Funktionen

Alle nicht-generischen freien Funktionen der geladenen Module (einschließlich bereits konkret generierter Spezialisierungen) erhalten vor dem Kompilieren der Körper eine stabile Identität. Eine Funktion darf daher später im Quelltext definiert werden. Rekursion und gegenseitige Rekursion sind zulässig. Keine separate Prototyp-Syntax, seit 0.0.31 eine Identität pro Parametersignatur in der Namensgruppe im Modul (OVERLOADS.md). Signaturen werden bei Bedarf aufgelöst, vollständige Körper weiterhin auch dann geprüft, wenn sie nie aufgerufen werden. Argumentanzahl, Typkonversionen, Rückgabepfadanalyse und Ownership bleiben unverändert.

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

Aktualisierung 0.0.31: Details zu Überladung und aktuellen Signaturregeln in OVERLOADS.md. Historische Layoutangaben gelten für den jeweiligen damaligen Stand.
