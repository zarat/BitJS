# BitJS
**Version 0.0.3-toolchain · 19. Dezember 2026 · x86-64**

BitJS ist eine nativ kompilierte, statisch typisierte Systemsprache im Aufbau. Syntax und Bedienung orientieren sich an TypeScript, ohne JavaScript-Engine, VM oder Interpreter. Der Bootstrap-Compiler und die Runtime sind handgeschriebenes x86-64-GNU-Assembly. Python dient als Build-/CLI-Orchestrator, UTF-8-Validierung und offline zur reproduzierbaren Erstellung der Unicode-Datentabellen; es implementiert keine BitJS-Grammatik, Typprüfung oder Codeerzeugung.

**0.0.3** erweitert die Sprachversion 0.0.2 um echte i128/u128-Mehrwortwerte, Integer-Potenzierung, Präfix-/Postfix-Inkrement und -Dekrement, zusammengesetzte Zuweisungen und den bedingten Ausdruck. Windows-PE32+-Dateien werden jetzt durch GNU ld gelinkt; echte Konsolen erhalten Unicode (UTF-16), Dateien und Pipes unveränderte UTF-8-Bytes. Noch kein vollständiges v0.1: Arrays, Pointer, OOP, Module, FFI und Self-Hosting bleiben offen.

**Quellcode-Release:** bewusst keine fertig kompilierten EXE-/ELF-Dateien enthalten. Erst die Quellen prüfen, dann lokal bauen. Nach früherer Apex-One-Meldung (Cryp_Xin1 in 0.0.2) besteht keine Antivirus-Freigabe für alte oder neue Binärdateien. Der Linkerwechsel ist Architekturpflege, keine Garantie gegen Scanner-Meldungen. Unternehmensrichtlinien beachten, keine Ausnahmen oder Schutzabschaltungen. Siehe docs/WINDOWS.md.

## Schnellstart

Voraussetzungen: x86-64 Linux bzw. x64-Windows-Host, Python 3.10+ und GNU Binutils. Die Unicode-Tabelle ist mitgeliefert, zum normalen Build ist keine spezielle Unicode-Version von Python nötig.

### Linux (z. B. Debian/Ubuntu)

```sh
sudo apt install python3 binutils
cd bitjs
chmod +x bitjs
python3 tools/build.py --target linux-x86_64
./bitjs --version
./bitjs examples/wide.bjs -o wide
./wide
./bitjs examples/operators.bjs -o operators
./operators
python3 tests/test_bitjs.py
```

Bei einem Upgrade in ein bestehendes Verzeichnis alte Dateien nicht mit dem neuen Release vermischen. Die CLI prüft die Compiler-Quellsignatur und baut den Kern bei fehlender oder veralteter Markierung neu.

Der Windows-Cross-Build verlangt GNU ld mit i386pep-Emulation. `ld -V` zeigt die unterstützten Emulationen. Ein kompletter Build beider Zielcompiler:

```sh
python3 tools/build.py --target all
./bitjs examples/console.bjs --target windows-x86_64 -o console.exe
```

### Windows (CMD, x64)

In MSYS2 UCRT64 GNU Binutils installieren: `pacman -S mingw-w64-ucrt-x86_64-binutils`. Native Python-Installation vorausgesetzt. Für CMD den tatsächlichen MSYS2-Pfad verwenden (hier Standardinstallation):

```bat
set "PATH=C:\msys64\ucrt64\bin;%PATH%"
cd C:\chroot\bitjs
where as
where ld
where dlltool
py -3 tools\build.py --target windows-x86_64
bitjs.cmd --version
bitjs.cmd examples\wide.bjs -o wide.exe
wide.exe
bitjs.cmd examples\console.bjs -o console.exe
console.exe
py -3 tests\test_bitjs.py
```

Im Normalfall ist für direkt sichtbare Konsolenausgabe kein `chcp 65001` mehr erforderlich, sofern das Handle eine echte Windows-Konsole ist und die Schrift die Zeichen darstellt. **Die Windows-Ausführung der Version 0.0.3 ist noch nicht auf Windows validiert.** Die Befehle sind der vorgesehene Hostweg; WSL ist nicht prinzipiell nötig. Details, Testanleitung und Umgang mit Dateisperren: docs/WINDOWS.md.

### Weitere Buildmodi

```sh
./bitjs examples/wide.bjs --target linux-x86_64 -o wide
./bitjs examples/wide.bjs --target windows-x86_64 -o wide.exe
./bitjs examples/wide.bjs -S -o wide.s
./bitjs examples/wide.bjs -c -o wide.o --target linux-x86_64
./bitjs examples/wide.bjs -O0 -o wide
```

-S gibt vollständiges GNU-Assembly mit Ziel-Runtime aus. Windows-Assembly erwartet beim Linken eine KERNEL32-Importbibliothek. -c erzeugt ein ELF64-Ganzprogrammobjekt, keine separate Modulkompilation; COFF-Ausgabe als öffentliches -c-Feature ist nicht implementiert. -O0 ist der einzige Optimierungsmodus.

## Beispiel

```typescript
function main(): i32 {
    let max: u128 = 340282366920938463463374607431768211455u128;
    print(max + 1u128);   // 0 (definierter 128-Bit-Overflow)
    print(2u128 ** 100u128); // 1267650600228229401496703205376

    let counter = 0;
    for (let i = 0; i < 5; i++) {
        counter += i;
    }
    let message = counter > 5 ? "Hallo, BitJS 🌍!" : "Hallo!";
    message += ` Summe: ${counter}`;
    print(message);
    return 0;
}
```

Die exakte Semantik steht in docs/SPEZIFIKATION.md. Insbesondere sind 128-Bit-Literale mit i128/u128 zu suffixieren; Integer-Arithmetik folgt der definierten Bitbreite, `**` ist rechtsassoziativ (unäre Operatoren binden stärker), negative Integer-Exponenten sind Laufzeitfehler. `?:` fordert bool und gleichartige, nicht-void Zweige. Compound-Zuweisungen nutzen die normale Typ-Promotion und Zuweisungskompatibilität; für `let x:u8=1; x+=1u8;` ist der Suffix wichtig.

## Implementierte Teilmenge

- i8/i16/i32/i64/i128 und u8/u16/u32/u64/u128, char, bool, f32/f64, string, void. Aliase byte=u8, short=i16, int=i32, uint=u32, long=i64, ulong=u64, usize=u64, isize=i64 (x64).
- Dezimal-, Hex-, Binär-, Oktalliterale, typisierte Integer-Suffixe. Verlustfreie implizite Konvertierung, Bereichsprüfung unsuffigierter Literale, explizite Casts. Integer↔Float-Casts für Typen bis 64 Bit; 128-Bit↔Float noch nicht. Integer↔char, sizeof/alignof.
- Native Integer-Arithmetik, Bitoperatoren und SSE-Gleitkomma-Arithmetik. **, ++, --, +=, -=, *=, /=, %=, **=, &=, |=, ^=, <<=, >>=, >>>=, ?:.
- Dynamische UTF-8-Strings, Unicode-Skalarindex, concat, Vergleich, Templates mit Interpolation und primitive toString()-Konvertierung.
- Methoden: length, byteLength, size(), charAt(), substring(), slice(), includes(), contains(), startsWith(), endsWith(), indexOf(), lastIndexOf(), replace(), replaceAll(), trim(), trimStart(), trimEnd(), toLowerCase(), toUpperCase(), repeat(), padStart(), padEnd(), toString(). Unicode 15.0.0 default casing. split und c_str fehlen.
- Deterministische Referenzzählung, Linux mmap/munmap, Windows VirtualAlloc/VirtualFree; kein libc-Zwang, keine GC. 64 MiB maximale Payload pro dynamischem String, keine Thread-Sicherheit in dieser Version.
- Funktionen, Rekursion, Scopes, if/else, while/do/for, break/continue, print, Compilerdiagnosen.
- 181 automatisierte Tests: 180 bestanden, 1 übersprungen (native Windows-Ausführung); 1.920 128-Bit-Ergebnisse gegen unabhängigen Python-Integer-Oracle geprüft, zusätzlich Windows-API-Mock auf Linux.

## Verzeichnisstruktur

```text
bitjs/
├── bitjs, bitjs.cmd
├── bin/                        # Beim Build erzeugte Native-Compiler
├── src/                        # Handgeschriebener Assembly-Compiler
│   ├── core.s, lexer.s, symbols.s
│   ├── statements.s, expressions.s, binary.s
│   ├── string_methods.s
│   └── storage.s
├── runtime/
│   ├── os.s, heap.s, data.s    # OS-/Speicherbackend
│   ├── program.s, int128.s    # Start, print, native Mehrwort-Arithmetik
│   ├── string.s, unicode15-data.s
│   └── kernel32.def           # Standard-Importbibliothek aus API-Namen
├── tools/
│   ├── bitjs.py, build.py
│   └── generate_unicode.py
├── examples/                  # .bjs-Beispiele und erwartete Ausgaben
├── tests/test_bitjs.py, mock_windows_console.s
└── docs/
    ├── SPEZIFIKATION.md       # Normative Referenz 0.0.3
    ├── ARCHITEKTUR.md         # Compiler, Runtime und ABI
    ├── WINDOWS.md             # Build, Konsolentest, Sicherheitsgrenzen
    ├── OWNERSHIP.md, UNICODE-DATEN.md
    ├── ROADMAP.md, STATUS.md
    ├── TESTREPORT.md, test-report.log
    ├── ENTWICKLUNGSLOG.md
    └── history-0.0.1/, history-0.0.2/
```

Die Originalanforderungen verbleiben im Archiv und in docs/ANFORDERUNGEN.txt. Neuerungen werden mit Tests abgesichert, vorhandene Semantik bleibt soweit möglich stabil. Kein eigener Kernel oder Betriebssystem.
