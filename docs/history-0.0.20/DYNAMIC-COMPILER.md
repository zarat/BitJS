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
- Funktionsrecord (96 B): Parametervektor +40/+48, Owner +72, Konstruktorflag +80. Localrecord (40 B) in dichtem Vektor; Slots weiterhin 16 B. Deklarationsrecord (128 B): Membervektor +112/+120, stabile Klassen-/Konstruktorpointer. Memberrecord (32 B) enthält u64 Offset und statischen Typ/Storage-Tag.
- Type-ID-Klassen: Enum 0x10000000 + index, Struct 0x20000000 + index, Klasse 0x30000000 + index, Array 0x40000000 + index. ID 32 Bit; nominale Indexbreite 28 Bit, Arrayindexbreite 30 Bit. Die Indizes sind Compilerinternas, keine öffentliche ABI.
- Arraytyp-Eintrag (32 B): +0 u32 Element-ID, +4 u32 Tiefe, +8 u64 Länge (0 dynamisch), +16 u64 logische Größe, +24 u64 Alignment. Multiplikation/Alignment mit Überlaufprüfung. sizeof liefert u64, ohne Abschneiden auf 32 Bit.
- Record-Deskriptor ab 0.0.13: drei u64-Wörter (Payloadgröße, Feldanzahl, Alignment/Flags; Bit 7 = Klasse); pro Feld zwei u64-Wörter (Offset, Storage-Tag in Bits 0–7, Breite in Bits 8–15). Private Laufzeit-ABI bricht bewusst mit 0.0.12; neue Runtime-Templates und Compiler müssen zusammen ausgeliefert werden.
- Generierte Funktionen reservieren weiterhin den Stackframe vollständig; bjs_stack_probe liest jede berührte Stackseite vor sub rsp, insbesondere wichtig für Windows Guard Pages. Displacement und immediate Größen bleiben im signed disp32-Bereich (Frame maximal 0x7ffffff0). Temporäre Aufruf-/Literalelemente belegen zusätzlichen Stack. Kein Stackoverflow-Recovery.
- Runtime-Arrayheader bleibt 48 B. len/cap sind qwords. Geometrisches Wachstum, geprüfte Multiplikation und Addition der Elementbreite/Headergröße; nahe der Adressbereichsgrenze exaktes Mindestwachstum. COW, String-/Record-/Array-Retain und Release, Klassenidentität und Pop-Ownership bleiben semantisch unverändert.

## Was bleibt tatsächlich begrenzt?

Die Infrastruktur ist dynamisch, **nicht unendlich**. RAM, virtueller Adressraum, OS-Stack, Typ-ID-Breite, x86-64 signed rel32/disp32 und PE-/ELF-Layout begrenzen Programme weiterhin. Der native Codepuffer wird vor dem Überschreiten des rel32-Spans ab Runtime (knapp unter 2 GiB inkl. Layoutreserve) abgelehnt. Große statische Literale und Argumentlisten benötigen Stack; große Arraywerte liegen dagegen auf dem Heap. Weiterhin feste Schutzgrenzen: Aggregattiefe 64, Parser-/Scanner-Verschachtelung 128, dynamischer String 64 MiB, eingegebene Zeile 1 MiB, Float-Parser-Grenzen, Windows-CLI-Pfad-/Argumentpuffer. Linux-Overcommit oder OS-Stacküberlauf können einen Prozess dennoch von außen beenden. Keine Sicherheitsfreigabe für nicht vertrauenswürdige Produktionsquellen.

Namens-/Typ- und Member-Lookups sind derzeit linear; viele unterschiedliche Deklarationen können quadratische Kompilierzeit verursachen. Dynamische Hash-Tabellen, AST/typisierte IR, weg von kumulativen Stackslots und modulübergreifende Symbolauflösung sind nächste Architekturverbesserungen. Sprachfeatures (private/static und weitere objektorientierte Semantik, Vererbung/Interfaces, Generics, FFI und Self-Hosting) sind weiterhin separat zu entwickeln.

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

**Nachtrag 0.0.14:** D-Records jetzt 160 B, M-Records 64 B, separate statische Member-/Initialisierungsvektoren und 16-Byte-Prozess-Lifetime-Slots. Siehe OOP-ACCESS-STATIC.md. Die dynamischen Kapazitätsregeln und Record-Runtime-Deskriptoren bleiben erhalten. Anwender bestätigte Windows-Grundfunktion der Version 0.0.13.
