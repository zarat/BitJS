# BitJS
**Version 0.0.2-ownership · 19. Dezember 2026 · x86-64**

BitJS ist eine nativ kompilierte, statisch typisierte Systemsprache im Aufbau. Syntax und Bedienung orientieren sich an TypeScript, ohne JavaScript-Engine, VM oder Interpreter. Der Bootstrap-Compiler und die Runtime sind handgeschriebenes x86-64-GNU-Assembly. Python dient als Build-/CLI-Orchestrator, UTF-8-Validierung und offline zur reproduzierbaren Erstellung der Unicode-Datentabellen; es implementiert keine BitJS-Grammatik, Typprüfung oder Codeerzeugung.

**Dieses Release** erweitert 0.0.1 um neue primitive Typen, sichere Konvertierungen, Unicode-char, dynamische UTF-8-Strings mit deterministischer Referenzzählung, mehrzeilige Template-Strings, Interpolation, Stringmethoden und bedarfsgerecht dimensionierte Stackframes. Es ist noch nicht die vollständige erste Nutzversion 0.1: i128/u128, split/c_str (Arrays/Pointer), weitere Operatoren, OOP, Module, FFI und Self-Hosting sind offen.

## Schnellstart

Voraussetzungen: x86-64 Linux bzw. vorgesehener x64-Windows-Host, Python 3.10+ und GNU Binutils. Die Unicode-Tabelle ist mitgeliefert; zum normalen Build ist keine spezielle Unicode-Version von Python nötig.

### Linux

```sh
chmod +x bitjs bin/bitjs-core-linux
./bitjs --version
./bitjs examples/ownership.bjs -o ownership
./ownership
python3 tools/build.py --target all
python3 tests/test_bitjs.py
```

### Windows (PowerShell)

```powershell
.\bitjs.cmd --version
.\bitjs.cmd examples/ownership.bjs -o ownership.exe
.\ownership.exe
python tools/build.py --target windows-x86_64
python tests/test_bitjs.py
```

Die Windows-Compiler- und Programm-EXEs wurden auf Linux erzeugt und ihr PE32+-Format einschließlich der neuen VirtualAlloc-/VirtualFree-Importe strukturell validiert. Eine tatsächliche Windows-Ausführung war weiterhin nicht verfügbar. Obige Windows-Befehle sind der vorgesehene Hostweg; WSL ist nicht prinzipiell nötig.

### Cross-Builds

```sh
./bitjs examples/ownership.bjs --target windows-x86_64 -o ownership.exe
./bitjs examples/ownership.bjs --target linux-x86_64 -o ownership
./bitjs examples/ownership.bjs -S -o ownership.s
./bitjs examples/ownership.bjs -c -o ownership.o --target linux-x86_64
./bitjs examples/ownership.bjs -O0 -o ownership
```

-S gibt vollständiges GNU-Assembly mit Ziel-Runtime aus. -c erzeugt ein ELF64-Ganzprogrammobjekt, keine separate Modulkompilation. -O0 ist der einzige Optimierungsmodus. Linux-Cross-Builds von Windows verlangen ELF-fähige Binutils (siehe docs/ARCHITEKTUR.md).

## Beispiel

```typescript
function greeting(name: string): string {
    return `Hallo, ${name}!`;
}

function main(): i32 {
    let v: u8 = 255;
    print(v + 1u8); // 0 (definierter 8-Bit-Overflow)
    let message = greeting("BitJS 🌍");
    let alias = message;
    message = message.toUpperCase();
    print(alias);    // Hallo, BitJS 🌍!
    print(message);  // HALLO, BITJS 🌍!
    print(alias[7]); // B (char)
    print("🌍ä".repeat(2));
    print(`Ergebnis: ${42}, ${3.125}, ${true}`);
    return 0;
}
```

Normale String-Werte müssen nicht manuell freigegeben werden. Literale leben statisch, dynamische Werte werden refcount-basiert an Scope-Enden, bei Zuweisungen und Kontrollfluss automatisch freigegeben.

## Neuerungen auf einen Blick

- i8/i16/i32/i64 und u8/u16/u32/u64, char, bool, f32/f64, string, void.
- Aliase byte=u8, short=i16, int=i32, uint=u32, long=i64, ulong=u64, usize=u64, isize=i64 (x64).
- Dezimal-, Hex-, Binär-, Oktalliterale, typisierte Integer-Suffixe. Verlustfreie implizite Konvertierung, Bereichsprüfung unsuffigierter Literale, explizite Casts inklusive Float → Integer (mit Laufzeitbereichsprüfung) und Integer ↔ char, sizeof/alignof.
- Native Integer-Arithmetik/Bitoperatoren und SSE-Gleitkomma-Arithmetik, signed/unsigned-Vergleich/Division.
- Dynamische UTF-8-Strings, Unicode-Skalarindex, concat, Vergleich, Templates mit Interpolation und primitive toString()-Konvertierung.
- Methoden: length, byteLength, size(), charAt(), substring(), slice(), includes(), contains(), startsWith(), endsWith(), indexOf(), lastIndexOf(), replace(), replaceAll(), trim(), trimStart(), trimEnd(), toLowerCase(), toUpperCase(), repeat(), padStart(), padEnd(), toString(). Unicode 15.0.0 default casing. split und c_str fehlen.
- Deterministische Referenzzählung, Linux mmap/munmap, Windows VirtualAlloc/VirtualFree; kein libc-Zwang, keine GC. 64 MiB maximale Payload pro dynamischem String, keine Thread-Sicherheit in dieser Version.
- Funktionen, Rekursion, Scopes, if/else, while/do/for, break/continue, print, Compilerdiagnosen.
- 136 automatisierte Tests: 135 bestanden, 1 übersprungen (Windows-Ausführung).

## Verzeichnisstruktur

```text
bitjs/
├── bitjs, bitjs.cmd
├── bin/                       # Native Linux- und Windows-Compiler
├── src/                       # Handgeschriebener Assembly-Compiler
│   ├── core.s, lexer.s, symbols.s
│   ├── statements.s, expressions.s, binary.s
│   ├── string_methods.s
│   └── storage.s
├── runtime/
│   ├── os.s, heap.s, data.s   # OS-/Speicherbackend
│   ├── program.s, string.s    # Start, print, Unicode, Ownership
│   ├── unicode15-data.s       # Generierte, versionierte Unicode-Daten
│   └── pe-header.s, pe-imports.s
├── tools/
│   ├── bitjs.py, build.py
│   └── generate_unicode.py
├── examples/                  # .bjs-Beispiele und erwartete Ausgaben
├── tests/test_bitjs.py
└── docs/
    ├── SPEZIFIKATION.md       # Normative Referenz 0.0.2
    ├── ARCHITEKTUR.md          # Compiler, Runtime und ABI
    ├── OWNERSHIP.md            # Speicherregeln und Testgrenzen
    ├── UNICODE-DATEN.md        # Unicode-Daten und Reproduktion
    ├── ROADMAP.md, STATUS.md
    ├── TESTREPORT.md, test-report.log
    ├── ENTWICKLUNGSLOG.md
    └── history-0.0.1/         # Dokumentation des Seeds
```

Die Originalanforderungen verbleiben im Archiv und in docs/ANFORDERUNGEN.txt. Neuerungen werden mit Tests abgesichert, vorhandene Semantik bleibt soweit möglich stabil. Kein eigener Kernel oder Betriebssystem.
