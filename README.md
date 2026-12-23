# BitJS
**0.0.31-overloads · 22. Dezember 2026 · x86-64**

BitJS ist eine nativ kompilierte, statisch typisierte, objektorientiert ausgerichtete Systemsprache im Aufbau. Der Bootstrap-Compiler, der Kommandozeilentreiber, das x86-64-Backend und die Runtime sind handgeschriebenes Assembly. Version 0.0.6 führte den eigenständigen Compiler ein; 0.0.7 korrigierte dessen Windows-PE-Layout; 0.0.8 ergänzte feste Arrays mit Wertsemantik, 0.0.9 dynamische Arrays mit push/pop und String-Split. 0.0.10 implementierte nominale Structs und Enums als Fundament der Objektorientierung; 0.0.11 ergänzt verschachtelte Aggregate, mehrdimensionale Arrays und gekettete Pfadmutationen. 0.0.12 implementiert echte Klassen mit Referenzsemantik, Konstruktoren, Instanzmethoden, this/new und Compound-/Postfix-Pfadanweisungen. Der eigenständige Compiler übernimmt die normale Übersetzung: Es liest .bjs-Quellen, erzeugt Maschinencode, löst Sprünge und Referenzen auf und erzeugt direkt ELF64 oder PE32+. Kein Python, kein Assembler/Linker-Prozess, kein Shellskript, keine externe Runtime-Datei bei der Benutzung. Windows benutzt reguläre OS-APIs in KERNEL32; Linux direkte Syscalls.

## Neu 0.0.31: Überladungen

Freie Funktionen, Instanz-/statische Methoden und Konstruktoren können
mehrere konkrete Parametersignaturen desselben Namens besitzen. Statische
Kostenauflösung, virtuelle Slots je Signatur, Interface-Verträge, vererbte
Gruppen und Modulimports. Argumente werden genau einmal links nach rechts
ausgewertet; unauflösbare oder mehrdeutige Aufrufe sind Compilefehler.
Keine neue Runtime-Suche, explizites main unverändert. 168/168 bisherige
ELF-/PE-Images unter O0/O1 byteidentisch zu 0.0.30. Beispiele und Vertrag:
examples/overloads.bjs, docs/OVERLOADS.md, Sprachreferenz Kapitel 39.
Windows-/WSL-Abnahme 0.0.30 vom Anwender bestätigt; echte Windows-Abnahme
0.0.31 offen.

## Historisch 0.0.30: Funktionsbasiertes Runtime-Linking

O1 (Standard) bindet nur noch die tatsächlich erreichbaren Code- und
Dateneinheiten der Runtime ein. Assembler-Relokationen liefern den
Abhängigkeitsgraph; die interne Linkphase packt Fragmente, löst PC32-
Referenzen neu auf und erzeugt selektive PE-Imports. Statt acht Profilen
nur ein vollständiges Image pro Ziel plus Manifest. O0 verwendet die
vollständige Runtime im neuen Layout. Keine neue Sprachsyntax,
kein externer Linker bei Benutzung, keine Änderung an Ownership/Bounds.
Details: docs/FUNCTION-LINKING.md, Sprachreferenz Kapitel 38,
docs/BENCHMARKS.md. Anwender bestätigte 0.0.29 auf realem Windows und WSL
inklusive exakt erwarteter Größen. 0.0.30 ebenfalls vom Anwender auf Windows und WSL/Linux bestätigt.

## Historisch 0.0.29: Selektive Runtime-Einbindung

Native O1 (Standard) wählt automatisch das kleinste von vier
Runtime-Profilen: Skalar, Text, Aggregate, Voll (einschließlich Unicode-Casing).
Ein einfaches `print(42)` erzeugt dadurch etwa **12 KiB ELF / 9 KiB PE**
statt etwa 68/67 KiB. O0 bleibt der vollständige Referenzpfad.
Kein Funktionslinker für beliebige Objektdateien; keine Veränderung an
Sprachausdruck, Ownership, Grenzprüfungen oder Betriebssystem-ABI.
Der Compiler selbst wächst durch die zusätzlichen Templates.
Details: docs/RUNTIME-LINKING.md, Sprachreferenz Kapitel 37,
docs/BENCHMARKS.md. 0.0.28 wurde vom Anwender auf Windows und WSL/Linux
inklusive Call-O0/O1 sowie Smoke bestätigt; 0.0.29 später vom Anwender auf Windows und WSL/Linux bestätigt.

## Seit 0.0.28: Direkte Funktionsaufrufe und kleines Leaf-Inlining

Native O1 übergibt genau einen primitiven skalaren Parameter (bis 64 Bit)
freier Funktionen in R8 statt zwei Stack-Qwords. Kleine ganzzahlige
Leaf-Funktionen (null/ein Parameter, maximal acht zugelassene Instruktionen)
werden nach vollständiger Prüfung des abgesenkten Körpers direkt am Callsite
eingesetzt. Die Argumentauswertung bleibt einmalig und in Quellreihenfolge.
Methoden, breite/verwaltete Parameter und komplexe Körper behalten ihre
bisherigen Pfade. Dies ändert eine **interne O1-Aufrufkonvention**, keine
Sprachsemantik, OS-ABI oder externe FFI. O0/Legacy unverändert.
Explizites main bleibt. Details: docs/CALL-CODEGEN.md, Sprachhandbuch
Kapitel 36 und docs/BENCHMARKS.md. Anwenderbestätigung 0.0.27: Windows-
und WSL/Linux-Build, Smoke und XMM-Beispiel unter O0/O1 vollständig erfolgreich.
0.0.28 auch vom Anwender real unter Windows und WSL/Linux bestätigt.

## Seit 0.0.27: XMM-Gleitkommaoptimierung

Native O1 hält bis zu acht float-exklusive lokale Slots in XMM8–XMM15, mit voller 128-Bit-Sicherung pro Aktivierung. GPR-Allokation bleibt für übrige Werte verfügbar. Ein begrenzter Folgepass verkürzt GPR/XMM-Transfers und verkettet direkt aufeinanderfolgende skalare Gleitkommaoperationen, ohne Reassociation oder Fast-Math. O0 unverändert, keine neuen Sprachfeatures, keine ABI- oder Ownership-Änderung; explizite main bleibt. Siehe docs/XMM-CODEGEN.md, Sprachhandbuch Kapitel 35 und Messwerte docs/BENCHMARKS.md. Linux real und Windows-API/-Encoder-Mocks geprüft; echte Windows- und WSL/Linux-Abnahme von 0.0.27 anschließend vom Anwender bestätigt.

## Seit 0.0.26: Skalare Codegenerierung

O1 lässt ungenutzte High-Lanes schmaler primitiver lokaler Bindungen und Parameter weg, verbindet verifizierte skalare Vergleichs- und Branch-Records, wählt bei Schleifen weitere häufig genutzte Low-Lanes für R12–R15 und integriert die unveränderte Endpunkt-Stackprobe bei kleinen Frames direkt in den Prolog. Keine Änderung an ABI, Bounds, Ownership oder Sprachsemantik. O0-Images gegen 0.0.25 vollständig byteidentisch. Keine künstliche Mindestspeedup-Vorgabe; reale Vergleichsmessungen siehe docs/BENCHMARKS.md. Details: docs/SCALAR-CODEGEN.md und Sprachhandbuch Kapitel 34. Anwenderbestätigung 0.0.25: echte Windows-Smoke-Suite erfolgreich. Sicherheitsbefund separat offen; 0.0.26 real unter Linux, Windows mit Cross-Build und Mocks geprüft, echte Windows-Abnahme offen.

## Seit 0.0.25: Registerallokation und Stack-Slot-Reuse

Native O1 verwendet lexikalisch freigewordene 16-Byte-Slots nach der Ownership-Bereinigung erneut; der Frame wird durch das Maximum gleichzeitig aktiver Bindungen bestimmt. Ein später Registerpass wählt bis zu vier häufig verwendete Low-Lanes für R12–R15; High-Lanes, Argumentkonvention, Bounds und COW bleiben unverändert. R12–R15 werden pro Aktivierung in den ursprünglichen Low-Slots gesichert und an allen Rückgaben wiederhergestellt. O0/Legacy unverändert, keine neuen Sprachfeatures. Siehe docs/REGISTER-ALLOCATION.md, Kapitel 33 der Sprachreferenz und die Messwerte in docs/BENCHMARKS.md. Anwenderbestätigung 0.0.24: Windows und WSL/Linux vollständig bestanden; CMD meldete einmal eine Cleanup-Warnung, nun mit tatsächlicher Existenzprüfung und begrenzten Wiederholungen gehärtet.

## Seit 0.0.24: Constant Folding und lokale Dead Code Elimination

Native O1 faltet typisierte Integer-/Bool-/Char-Ausdrücke (128 Bit einschließlich Addition/Subtraktion/Multiplikation/Bitops/Shift/Vergleich, 8–64 Bit auch sichere Division/Modulo/Potenz); verschachtelte Zwischenwerte propagieren innerhalb einer Region. Statement-Bedingungen aus Konstanten werden zu unbedingten Sprüngen oder Fallthrough; unerreichbare Instruktionen bis zur nächsten möglichen Einsprungmarke entfallen. Kein allgemeiner SSA-/CFG- oder Variablenpropagationspass. O0 unverändert, Float und 128-Bit-Division/Modulo/Potenz bleiben Laufzeitoperationen. `--emit-typed-ir` zeigt die verifizierte Hybrid-IR v2 vor Optimierung, `--emit-ir -O1` den optimierten Body. Siehe docs/CONSTANT-FOLDING.md, Sprachhandbuch Kapitel 32 und docs/BENCHMARKS.md. Der Anwender hat 0.0.23-typed-ir-hotfix1 samt nativer Windows-Smoke-Suite bestätigt; diese Version enthält den Hotfix ebenfalls.

## Seit 0.0.23: typisierte Hybrid-IR

Skalare Konstanten und binäre skalare Operationen sind echte 64-Byte-Records mit Operand-/Ergebnistypen, Bitbreite, Effekten und Quellposition. Verifier und späteres Lowering ersetzen für diese Instruktionen die direkte Assemblyemission; übrige Pfade bleiben zunächst unverändert. `--emit-typed-ir` (.tir) zeigt die verifizierten Records mit den verbleibenden rohen ASM-Fragmenten, `--emit-ir` wie gehabt die abgesenkte ASM. Keine neue Sprachsyntax, kein allgemeines Folding/SSA. 132/132 komplette ELF-/PE-Dateien gegen 0.0.22 byteidentisch. Siehe docs/TYPED-IR.md, docs/TESTREPORT.md, docs/BENCHMARKS.md und Sprachhandbuch Kapitel 31. Anwender hat 0.0.23-typed-ir-hotfix1 auf echtem Windows inklusive Smoke bestätigt; 0.0.24 ist inzwischen durch den Anwender auf Linux/WSL und Windows vollständig bestätigt.

## Seit 0.0.22: Deklarationspass und Hash-Symbolauflösung

Freie Funktionen (auch gegenseitig rekursiv) und reine Struct-/Enum-Typen dürfen nach ihrer ersten Verwendung definiert werden. Globale Bindungen und statische Felder behalten die bisherige Initialisierungsreihenfolge; indirekte zu frühe Zugriffe werden mit Exitcode 83 abgefangen. Hash-Indizes beschleunigen die Suche nach lokalen Bindungen, freien Funktionen, Methoden nach Owner, globalen Bindungen und nominalen Typen. Die native O1-Optimierung von 0.0.21 bleibt erhalten. Details: docs/DECLARATIONS.md, Sprachreferenz Kapitel 30, docs/BENCHMARKS.md. Anwenderbestätigung: 0.0.21 und 0.0.22 (inklusive Smoke-Hotfix) funktionieren auf Windows.

## Seit 0.0.21: Performance-Release

Native Standardstufe **-O1**: direkte, weiterhin grenzgeprüfte primitive Array-Reads und einfache -Writes, ohne unnötige Retain/Release-Aufrufe bei nachweislich effektfreien Index-/RHS-Ausdrücken; Unique-Store mit COW-Fallback. O1 enthält außerdem kleine Peephole-Rewrites für Immediates und Stack-Operationen. **-O0** nutzt den bisherigen generischen Referenzpfad; beide Stufen teilen dieselbe Sprachsemantik. `--emit-ir` zeigt die gewählte Ausgabe. Details: docs/OPTIMIZATION.md, Sprachhandbuch Kapitel 29 und docs/BENCHMARKS.md.

Die sieben Original-Benchmarkpaare bleiben unverändert. Das optionale Entwicklungsmessskript kann 0.0.19, 0.0.20 und 0.0.21 sowie C und O0 im selben Lauf vergleichen und mit `--max-regression 5` einen konfigurierbaren Performance-Gate ausführen.

## Seit 0.0.20: Compilerqualität

Signed Integer-Minimalwerte, kontextuelle Array-/Float-Literale und wissenschaftliche Float-Ausgabe sind korrigiert. Der gemeinsame Compilerkern rundet Dezimalliterale exakt und emittiert deren IEEE-Bitwerte direkt. Details: docs/QUALITY.md und Sprachhandbuch Kapitel 28. Die sieben eingesandten Benchmark-Quellpaare sind unverändert in `benchmarks/` enthalten. Optionaler Entwicklungsbenchmark: `python3 benchmarks/run.py` (Windows: `python benchmarks\run.py`); C-Vergleich benötigt GCC. **Weder Python noch GCC werden zum normalen BitJS-Kompilieren benötigt.** Der neue Schwerpunkt auf Performance verschiebt Properties/Überladung. Siehe docs/ROADMAP.md.

## Sofort benutzen – eigenständige Compiler-Dateien

Das separate Binärarchiv enthält bitjs.exe (Windows x64) und bitjs (Linux x86-64) mit Beispielen. In ein neues Verzeichnis entpacken; keine alten Release-Dateien darüberkopieren.

Windows CMD:
```bat
bitjs.exe --version
bitjs.exe examples\hello.bjs -o hello.exe
hello.exe
bitjs.exe examples\input.bjs -o input.exe
input.exe
```

Linux:
```sh
chmod +x bitjs
./bitjs --version
./bitjs examples/hello.bjs -o hello
./hello
./bitjs examples/input.bjs -o input
./input < examples/INPUT-0.0.4.txt
```

Cross-Target:
```sh
./bitjs examples/wide.bjs --target windows-x86_64 -o wide.exe
./bitjs examples/wide.bjs --target linux-x86_64 -o wide
```

Der Compiler braucht keine zusätzlichen Dateien außer den .bjs-Quellen (Wurzel und importierte Dateien). Er legt keine Assembly- oder Objektdateien an. Das Zielverzeichnis muss existieren. Ein temporärer Geschwisterpfad wird nur zur Veröffentlichung der fertigen Datei benutzt. Ausgabe-Programm ist eigenständig, abgesehen vom normalen Betriebssystem.

**PE-Hotfix:** 0.0.6 erzeugte ein Windows-Image mit einer nicht zulässigen RVA-Lücke vor .bjs. 0.0.7 platziert die Code-Sektion direkt hinter der Runtime, prüft die Adjazenz und validiert die Startup-Referenz. Anwenderscreenshot: Compiler aus Quellen gestartet, hello.exe vom Loader abgelehnt. Anwender bestätigt am 20.12.2026, dass 0.0.7 auf Linux und Windows funktioniert. Keine vollständige Windows-Testsuite vorliegend.

**Windows-Grenze:** Die PE-Binärdateien wurden unter Linux gebaut und strukturell geprüft. Die Windows-Host-API-Aufrufe wurden zusätzlich in einem Linux-Mock geprüft, die echten Windows-Loader-/Konsolen-/Dateisperrpfade dieser neuen Version aber nicht ausgeführt. Die Grundfunktion von 0.0.7 ist vom Anwender auf beiden Plattformen bestätigt; auch 0.0.8 als funktionierend gemeldet. Eine frühere Apex-One-Erkennung von 0.0.2 wurde nicht unabhängig geklärt. Keine AV-Freigabe; lokale Sicherheitsrichtlinie beachten, ggf. mit IT aus Quellen prüfen. Weder Schutzabschaltung noch Ausnahmeregeln sind nötig oder empfohlen.

## Compiler selbst aus Quellen bauen (einmaliger Bootstrap)

Nur für den Bau des Compiler-Executables aus handgeschriebenem Assembly sind GNU Binutils und Shellwerkzeuge nötig. Der normale Programmcompiler braucht sie danach nicht.

Linux x86-64 (GNU as/ld mit elf_x86_64 und i386pep, oder passende Cross-Binutils):
```sh
chmod +x tools/*.sh
./tools/build-native.sh
./bin/bitjs examples/hello.bjs -o hello
./hello
```
Erzeugt bin/bitjs und bin/bitjs.exe. Beide enthalten ab 0.0.30 je eine vollständige Runtime für beide Targets und deren Relokationsmanifeste.

Windows x64, MSYS2 UCRT64 GNU Binutils (as, ld, dlltool), nativer CMD-Bootstrap:
```bat
set "PATH=C:\msys64\ucrt64\bin;%PATH%"
tools\build-native.cmd
bin\bitjs.exe examples\hello.bjs -o hello.exe
hello.exe
```
Der Windows-Bootstrap benutzt die reproduzierbare, textuelle Runtime-Template-Momentaufnahme runtime/native_templates.inc. Der Windows-COFF-Bootstrap von 0.0.6 wurde durch den Anwender mit MinGW64 GNU Binutils 2.45.1 erfolgreich ausgeführt. 0.0.7 wurde vom Anwender auf beiden Plattformen als funktionierend bestätigt. 0.0.8-Funktion ebenfalls vom Anwender bestätigt. 0.0.21 auf Windows bestätigt; neue Version 0.0.22 erneut auf echtem Windows prüfen. Änderungen an der Runtime müssen aus den Quellen mit tools/refresh-native-templates.sh auf Linux neu erzeugt werden. Der Linux-Bootstrap erzeugt die Templates stets frisch. Optionaler Maintainer-Generator der statischen Opcode-Tabelle in tests/; kein Python im normalen Bootstrap.

## CLI und Umfang

- source.bjs, -o OUTPUT, --target linux-x86_64|windows-x86_64, --target=..., -O0/-O 0, -O1/-O 1 (Standard), --version, --help/-h.
- --emit-typed-ir gibt die verifizierte Hybrid-IR aus; siehe docs/TYPED-IR.md.
- --emit-ir gibt die interne ASM-Zwischenrepräsentation aus, nicht eine eigenständig assemblierbare Runtime-Quelle. Standalone -S/-c (vollständiges GNU-Assembly bzw. ELF-Objekt) sind noch nicht implementiert.
- Der vorherige GNU-Backend-Pfad ist explizit als bitjs-legacy / bitjs-legacy.cmd weiterhin vorhanden und nutzt tools/build.sh / tools/build.cmd. Dort bleiben -S/-c und die GNU-Toolchain (jetzt Version 0.0.31-overloads-legacy) erhalten, damit Regressionen vergleichbar bleiben. Er ist **nicht** der normale native Compiler.
- Noch kein Self-Hosting: GNU as/ld sind für die Erstellung des Compilers selbst aus seinen Assembly-Quellen erforderlich; nicht für die Erstellung eines BitJS-Programms. Kein allgemeiner Assembler/Linker, keine Modulobjekte, keine Debug-Informationen. Der Encoder unterstützt genau die vom BitJS-Frontend emittierten Instruktionen.
- Sprachstand 0.0.4/0.0.5 vollständig erhalten, mit Typen bis i128/u128, Unicode-Strings/Ownership, Kontrollstrukturen und read(), readChar(), readInt(), readFloat(), eof(), write()/print(). Die Float-Literal-Konvertierung verwendet exakte rationale Arithmetik mit direkter f32-/f64-Rundung. Literale mit mehr als 768 signifikanten Ziffern, Exponent außerhalb ±1.000.000 oder Überlauf werden abgewiesen. Neu: T[N] (1–4096), Arrayliterale, Indexlesen/-zuweisung, length, sizeof/alignof, Parameter/Rückgaben mit COW-Wertsemantik. Neu 0.0.9: T[] (0–4096), typisierte leere Literale, push/pop, T[N] → T[], string.split(separator). Seit 0.0.10: Structs, Wertkopien, Feldzugriff, nominale Enums. Neu 0.0.11: verschachtelte Structs, Struct-/Enum-Arrays, Arrays als Felder, mehrdimensionale Arrays, gekettete Feld-/Indexmutation und nested push/pop. Neu 0.0.12: class/new/this, Konstruktoren, Instanzmethoden mit Forward-/Mutual-Calls, Referenzidentität, automatische Objekt-Ownership und Compound-/Postfix-Pfadanweisungen. Sichtbarkeit, statische Methoden, Vererbung, Interfaces, Generics und Module sind seit den Versionen 0.0.14–0.0.19 implementiert. Überladung seit 0.0.31; Properties, Pointer, FFI und Self-Hosting bleiben offen.

```typescript
function main(): i32 {
    write("Wie heisst du? ");
    let name: string = read();
    print(`Hallo ${name}!`);
    return 0;
}
```

## Feste Arrays

```typescript
function main(): i32 {
    let a: i32[3] = [10, 20, 30];
    let b = a;
    b[1] = 99;
    print(a[1]); // 20
    print(b[1]); // 99
    print(a.length); // 3
    return 0;
}
```

`bin\bitjs.exe examples\arrays.bjs -o arrays.exe` (Windows) bzw.
`./bin/bitjs examples/arrays.bjs -o arrays` (Linux).
Alle primitiven Elementtypen außer void, exakte Elementtyp-/Längenprüfung,
automatische Freigabe und Bereichsprüfung (Status 80). Kopien sind unabhängig
veränderbar; intern Copy-on-Write. Details: docs/ARRAYS.md.

## Dynamische Arrays und split

```typescript
function main(): i32 {
    let values: i32[] = [];
    values.push(10);
    values.push(20);
    print(values.pop()); // 20
    print(values.length); // 1
    let fields = "Anna;Béla;🌍".split(";");
    print(fields[1]); // Béla
    return 0;
}
```

Windows: bin\bitjs.exe examples\dynamic-arrays.bjs -o dynamic-arrays.exe
Linux: ./bin/bitjs examples/dynamic-arrays.bjs -o dynamic-arrays
Beide: tests/smoke-native.cmd bzw. tests/smoke-native.sh.

Dynamische T[] wachsen nach Bedarf bis zur Speicher- oder Adressraumgrenze. push liefert die neue Länge,
pop das entfernte Element (bei leerem Array Status 80); Kopien erhalten
Wertsemantik. split liefert string[], erhält leere Felder und trennt bei
leerem Separator Unicode-Skalare. Details: docs/DYNAMIC-ARRAYS.md.

## Structs und Enums

```typescript
enum Role: u8 { Guest = 0, Member = 1 }
struct Person { age: i32; name: string; role: Role; }

function main(): i32 {
    let a = Person { age: 23, name: "Anna", role: Role.Member };
    let b = a;
    b.name = "Béla";
    print(a.name); // Anna
    print(b.name); // Béla
    print(cast<u8>(b.role)); // 1
    return 0;
}
```

Windows: bin\bitjs.exe examples\records.bjs -o records.exe; anschließend records.exe.
Linux: ./bin/bitjs examples/records.bjs -o records; anschließend ./records.
Vollständiger Vertrag: docs/RECORDS-ENUMS.md. Structs sind unabhängige Wertkopien,
keine referenzartigen Klasseninstanzen. Dynamisch wachsende Typ-/Membertabellen; Felder auch Structs und Arrays seit 0.0.11. Seit 0.0.12 sind Klassen mit Referenzsemantik verfügbar (docs/CLASSES.md).

## Verschachtelte Aggregate

```typescript
struct Position { x: f64; y: f64; }
struct Player { position: Position; scores: i32[]; }

function main(): i32 {
    let a: Player[] = [];
    a.push(Player { position: Position { x: 10.0, y: 20.0 }, scores: [] });
    let b = a;
    b[0].position.x = 50.0;
    b[0].scores.push(42);
    print(a[0].position.x); // 10.000000
    print(b[0].position.x); // 50.000000
    return 0;
}
```

Auch i32[][] und gemischte fixe/dynamische Dimensionen. Rekursive
verlustfreie Arraykonvertierung, verschachteltes push/pop, tiefe COW-Wertkopien.
Aggregattiefe weiterhin 64; dynamisches Arraytyp-Interning und geprüfte 64-Bit-Layoutgrößen.
Logical sizeof/alignof separat von privaten Handle-Zellen. Keine zyklischen
Typdefinitionen. Details: docs/AGGREGATES.md.
Windows: bin\bitjs.exe examples\aggregates.bjs -o aggregates.exe
Linux: ./bin/bitjs examples/aggregates.bjs -o aggregates

## Klassen

```bjs
class Counter {
    value: i32;
    constructor(start: i32) { this.value = start; }
    increment(): void { this.value++; }
    get(): i32 { return this.value; }
}

function main(): i32 {
    let c = new Counter(10);
    const alias = c;
    alias.increment();
    print(c.get()); // 11
    print(c == alias); // true
    return 0;
}
```

Windows: bin\bitjs.exe examples\classes.bjs -o classes.exe; danach classes.exe.
Linux: ./bin/bitjs examples/classes.bjs -o classes; danach ./classes.
Klassen sind RC-Referenztypen; Structs und Arrays bleiben COW-Wertcontainer.
Klassenfelder dürfen bisherige Typen enthalten; azyklischer Feldtypgraph, kein null,
keine Garbage Collection. Vollständiger Sprachvertrag: docs/CLASSES.md.

## Verifikation und Dokumentation

- Aktuelle Ergebnisse der Regressionen: docs/TESTREPORT.md.
- Standalone-Prüfung mit leerem PATH, isoliertem Compiler, ELF-/PE-Layout, deterministischer Ausgabe, Fehlern und Pfaden mit Leerzeichen.
- Win64-Host-/Runtime-API-Mocks mit Microsoft-x64-Aufrufkonvention (kein echter Windows-Test).
- Vergleich mit GNU-Legacy-Backend, vollständige Logdateien.
- Vollständige Quellen und Testberichte im Quellcodearchiv; Binärarchiv separat. Optionaler Python-Testprozess (nicht Teil des Compilers):
```sh
BITJS_TEST_NATIVE=1 python3 tests/test_bitjs.py
python3 tests/test_native_backend.py
python3 tests/test_windows_native_mock.py
python3 tests/test_bitjs.py
```
Siehe docs/NATIVE-BACKEND.md, docs/TOOLCHAIN.md, docs/WINDOWS.md, docs/SPEZIFIKATION.md, docs/STATUS.md, docs/TESTREPORT.md. Historie der vorherigen Releases bleibt erhalten.


## Dynamische Architektur (0.0.13)

Keine alten festen 128-Funktionen-/8-Parameter-/256-Lokal-/64-Typen-/32-Member-/4096-Array-Kapazitäten mehr. Quelle, IR, generierter Code und Compiler-Tabellen wachsen nach Bedarf; reale Speicher-/Stack-/Adressgrenzen bleiben. Detailvertrag und Tests: docs/DYNAMIC-COMPILER.md.

Windows: `bin\bitjs.exe examples\scaling.bjs -o scaling.exe`, dann `scaling.exe`.
Linux: `./bin/bitjs examples/scaling.bjs -o scaling`, dann `./scaling`.
Erwartete Ausgabe: examples/EXPECTED-SCALING.txt.

## Zugriffsschutz und static (0.0.14)

public (Standard), private und protected für Felder, Methoden und Konstruktoren. Statische Felder pro Prozess einmal vor main; statische Methoden ohne this, statische Member nur per Klassenname. Private Konstruktoren ermöglichen Factory-Methoden. Zugriff auf private/protected Member wird beim Kompilieren geprüft. protected umfasst seit 0.0.15 auch Nachkommen.

Windows: `bin\bitjs.exe examples\oop-access-static.bjs -o oop.exe`, danach `oop.exe`.
Linux: `./bin/bitjs examples/oop-access-static.bjs -o oop`, danach `./oop`.

Vollständiger Vertrag: docs/OOP-ACCESS-STATIC.md; erwartete Ausgabe: examples/EXPECTED-OOP-ACCESS-STATIC.txt. Der Anwender hat 0.0.14 am 20.12.2026 auf Windows und Linux inklusive Quellbootstrap und Konto-Beispiel bestätigt. Neue Version 0.0.15 siehe unten.

## Vererbung und Polymorphismus (0.0.15)

Einfachvererbung via extends, super-Konstruktor und direkter Basismethodenaufruf, virtual/override mit realer VTable, protected in Nachkommen, impliziter Upcast, readonly für Felder (inkl. Konstruktorzuweisung). Zyklische starke Ownership wird erkannt und mit Status 81 abgelehnt; kein GC. Alle Details: docs/OOP-INHERITANCE.md.

Windows: `tools\build-native.cmd`, anschließend `bin\bitjs.exe examples\oop-inheritance.bjs -o oop.exe` und `oop.exe`.
Linux: `./tools/build-native.sh`, anschließend `./bin/bitjs examples/oop-inheritance.bjs -o oop` und `./oop`.

Erwartete Ausgabe: examples/EXPECTED-OOP-INHERITANCE.txt. Die Version 0.0.14 ist auf dem Anwendersystem unter beiden Betriebssystemen bestätigt; 0.0.15 hier native Linux-Ausführung, PE-Struktur und Win64-API-Mocks, erneute echte Windows-Abnahme offen.

## Globale Variablen und Standardwerte (0.0.16)

Lokale und globale `let name: Typ;` ohne explizite Initialisierung, globale let/const inklusive Inferenz und statische Prozess-Lifetime, konsistente sichere Defaults auch für Enums, Structs sowie feste und dynamische Arrays; dieselben Felddefaults in Klassen. Klassenreferenzen ohne null benötigen explizit ein Objekt. Lokale und globale const-Bindungen benötigen einen Initialisierer. Alle globalen und statischen Slots werden einmal vor main in Quellreihenfolge initialisiert und bei regulärem Ende rückwärts freigegeben.

Windows: `tools\build-native.cmd`, `bin\bitjs.exe examples\global-bindings.bjs -o globals.exe`, `globals.exe`.
Linux: `./tools/build-native.sh`, `./bin/bitjs examples/global-bindings.bjs -o globals`, `./globals`.

Vollständiger Vertrag: docs/GLOBAL-BINDINGS.md; erwartete Ausgabe: examples/EXPECTED-GLOBAL-BINDINGS.txt. 0.0.14 wurde vom Anwender auf Linux und Windows bestätigt. 0.0.16 hier Linux real, Windows PE und Win64-API-Mocks; echte neue Windows-Abnahme offen.

## Interfaces und vollständigerer Polymorphismus (0.0.17)

Neu: interface mit Mehrfachvererbung, class implements, abstrakte Klassen/Methoden, final, instanceof und geprüfte Referenz-Casts. Einzelne positive/negative Beispiele, Regeln und ABI in docs/OOP-INTERFACES.md; vollständiges Programm examples/oop-interfaces.bjs.

Windows CMD:

```cmd
tools\build-native.cmd
bin\bitjs.exe examples\oop-interfaces.bjs -o oop.exe
oop.exe
tests\smoke-native.cmd
```

Linux:

```sh
./tools/build-native.sh
./bin/bitjs examples/oop-interfaces.bjs -o oop
./oop
./tests/smoke-native.sh
```

Die aktuelle Version ist auf Linux ausgeführt und für Windows als PE gebaut und per Win64-Host-/Runtime-Mock überprüft. Keine echte Windows-Ausführung dieser Version hier. Der native Compiler bleibt ohne Python oder externe Buildwerkzeuge für normale Programme. Generics seit 0.0.18; Module und Imports seit 0.0.19.

## Generics (0.0.18)

Neu: generische Klassen, Structs, Interfaces und freie Funktionen mit expliziten Typen, echten statischen Spezialisierungen, verschachtelten Typen und konkreten OOP-Verträgen. Der Compiler benötigt zum Übersetzen weder Python noch as/ld oder externe Präprozessoren. Details, Entscheidungen, Einschränkungen und Beispiele: docs/GENERICS.md.

Windows CMD:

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

0.0.18 Linux real, Windows PE und Win64-API-Mocks; Windows-Abnahme auf realem System erforderlich. Module/Import/Export seit 0.0.19 vorhanden (siehe unten).

## Module (0.0.19)

Echte Dateinamensräume mit expliziten Exporten, benannten Imports, Aliasnamen und generischen Klassen über Dateigrenzen. Der native Compiler lädt Abhängigkeiten automatisch, initialisiert jede Datei einmal, erzeugt weiterhin ein einzelnes direkt ausführbares Programm und benötigt weder Python noch as/ld/dlltool bei normaler Nutzung. Vollständige Regeln und Grenzen: docs/MODULES.md; Beispielprojekt: examples/modules/.

Windows CMD:

```cmd
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\modules\main.bjs -o modules.exe
modules.exe
tests\smoke-native.cmd
```

Linux:

```sh
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/modules/main.bjs -o modules
./modules
./tests/smoke-native.sh
```

Erwartet: Nadine!, Manuel, 2 (je Zeile). Linux real ausgeführt; Windows PE und Win64-Mocks erfolgreich; kein echter Windows-Lauf dieser Version hier. Historische Modultests aus 0.0.19: 794/801 bestanden. Historischer Stand 0.0.20: 816/823 bestanden. 0.0.21 implementiert direkte primitive Arrayzugriffe; Prüfstand siehe docs/TESTREPORT.md. Separate Objektdateien, Paket-/Namespace-Imports und Zyklen im Modulgraphen bleiben offen.
