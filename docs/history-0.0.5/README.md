# BitJS
**Version 0.0.5-no-python · 20. Dezember 2026 · x86-64**

BitJS ist eine nativ kompilierte, statisch typisierte Systemsprache im Aufbau. Syntax und Bedienung orientieren sich an TypeScript, ohne JavaScript-Engine, VM oder Interpreter. Der Bootstrap-Compiler und die Runtime sind handgeschriebenes x86-64-GNU-Assembly. Seit 0.0.5 wird für Build, Kompilierung und Ausführung **kein Python** benötigt. Die UTF-8-Quellvalidierung ist nun ebenfalls natives Assembly. Betriebssystemeigene Shellskripte (/bin/sh bzw. CMD) koordinieren die externen GNU-Binutils; kein C/C++-Compiler, keine libc im BitJS-Compiler oder Programm. Python bleibt ausschließlich als optionales Entwicklungs-/Testwerkzeug im tests/-Verzeichnis.

**0.0.4** ergänzte native interaktive und umgeleitete Eingabe: read(), readChar(), readInt(), readFloat(), eof() und write(). Echte 128-Bit-Mehrwortwerte und die Operatoren aus 0.0.3 bleiben erhalten. Windows-PE32+-Dateien werden mit GNU ld gelinkt; echte Konsolen verwenden UTF-16, Dateien und Pipes unveränderte UTF-8-Bytes. Noch kein vollständiges v0.1: Arrays, Pointer, OOP, Module, FFI und Self-Hosting bleiben offen.

**Quellcode-Release:** bewusst keine fertig kompilierten EXE-/ELF-Dateien enthalten. Erst die Quellen prüfen, dann lokal bauen. Nach früherer Apex-One-Meldung (Cryp_Xin1 in 0.0.2) besteht keine Antivirus-Freigabe für alte oder neue Binärdateien. Der Linkerwechsel ist Architekturpflege, keine Garantie gegen Scanner-Meldungen. Unternehmensrichtlinien beachten, keine Ausnahmen oder Schutzabschaltungen. Siehe docs/WINDOWS.md.

## Schnellstart

Voraussetzungen: x86-64 Linux bzw. x64-Windows-Host, GNU Binutils (as/ld; Windows zusätzlich dlltool oder eine passende Importbibliothek) und die üblichen OS-Shellwerkzeuge. Kein Python, kein py-Launcher, kein PowerShell, kein WSL für den Windows-Host-Build. Die fertige Unicode-Tabelle wird als Assembly-Quelle mitgeliefert.

### Linux (z. B. Debian/Ubuntu)

```sh
sudo apt install binutils
cd bitjs
chmod +x bitjs tools/*.sh tests/smoke.sh
./tools/build.sh --target linux-x86_64
./bitjs --version
./bitjs examples/input.bjs -o input
./input
./input < examples/INPUT-0.0.4.txt
./tests/smoke.sh
# Optional, nur Entwicklertests: python3 tests/test_bitjs.py
```

Bei einem Upgrade in ein bestehendes Verzeichnis alte Dateien nicht mit dem neuen Release vermischen. Die CLI prüft die Compiler-Quellsignatur und baut den Kern bei fehlender oder veralteter Markierung neu.

Der Windows-Cross-Build verlangt GNU ld mit i386pep-Emulation. `ld -V` zeigt die unterstützten Emulationen. Ein kompletter Build beider Zielcompiler:

```sh
./tools/build.sh --target all
./bitjs examples/console.bjs --target windows-x86_64 -o console.exe
```

### Windows (CMD, x64)

In MSYS2 UCRT64 GNU Binutils installieren: `pacman -S mingw-w64-ucrt-x86_64-binutils`. Keine Python-Installation erforderlich. Für CMD den tatsächlichen MSYS2-Pfad verwenden (hier Standardinstallation):

```bat
set "PATH=C:\msys64\ucrt64\bin;%PATH%"
cd C:\chroot\bitjs
where as
where ld
where dlltool
tools\build.cmd --target windows-x86_64
bitjs.cmd --version
bitjs.cmd examples\input.bjs -o input.exe
input.exe
input.exe < examples\INPUT-0.0.4.txt
tests\smoke.cmd
REM Optional, nur Entwicklertests: python tests\test_bitjs.py
```

Im Normalfall ist für direkt sichtbare Konsolenausgabe kein `chcp 65001` mehr erforderlich, sofern das Handle eine echte Windows-Konsole ist und die Schrift die Zeichen darstellt. **Die Windows-Ausführung der Version 0.0.5 ist noch nicht auf Windows validiert.** Die Befehle sind der vorgesehene Hostweg; WSL ist nicht prinzipiell nötig. Details, Testanleitung und Umgang mit Dateisperren: docs/WINDOWS.md.

### Abhängigkeiten und verbleibende Schritte

Der eigentliche Compilerkern ist ein nativer ELF64-/PE32+-Prozess. Der öffentliche Aufruf bitjs/bitjs.cmd ist noch ein Shell-Driver, nicht ein eigenständiges bitjs.exe. GNU as und ld (und ggf. dlltool) bleiben Build-Abhängigkeiten; die generierten Programme brauchen sie nicht. Ein vollständig selbstenthaltener Toolchain-Driver sowie ein eigener Objekt-/Executable-Writer sind spätere Schritte. Siehe docs/TOOLCHAIN.md.

## Weitere Buildmodi

```sh
./bitjs examples/wide.bjs --target linux-x86_64 -o wide
./bitjs examples/wide.bjs --target windows-x86_64 -o wide.exe
./bitjs examples/wide.bjs -S -o wide.s
./bitjs examples/wide.bjs -c -o wide.o --target linux-x86_64
./bitjs examples/wide.bjs -O0 -o wide
```

-S gibt vollständiges GNU-Assembly mit Ziel-Runtime aus. Windows-Assembly erwartet beim Linken eine KERNEL32-Importbibliothek. -c erzeugt ein ELF64-Ganzprogrammobjekt, keine separate Modulkompilation; COFF-Ausgabe als öffentliches -c-Feature ist nicht implementiert. -O0 ist der einzige Optimierungsmodus.

## Beispiel: interaktive Eingabe

```typescript
function main(): i32 {
    write("Wie heisst du? ");
    let name: string = read();

    write("Wie alt bist du? ");
    let age: i64 = readInt();

    print(`Hallo ${name}, du bist ${age} Jahre alt.`);
    return 0;
}
```

| Builtin | Ergebnis |
|---|---|
| read() | string (eine Zeile) |
| readChar() | char (ein Unicode-Skalar, keine einzelne physische Taste) |
| readInt() | i64 (signed Dezimalzahl) |
| readFloat() | f64 (exakt gerundete dezimale Eingabe) |
| eof() | bool (Eingabeende; kann auf neue Eingabe warten) |
| write(expr); | Ausgabe ohne LF |
| print(expr); | Ausgabe mit LF |

read() entfernt LF/CRLF, unterscheidet leere Zeile und EOF; bei EOF ohne Daten Status 76, fehlerhafter Zahl Status 77, ungültigem Unicode Status 78, Zeile >1 MiB Status 79. Mit while (!eof()) können Dateien und Pipes verarbeitet werden. Die exakten Semantiken, Zahlen-/Zeilengrenzen und Windows-Tests stehen in docs/EINGABE.md.

## Implementierte Teilmenge

- i8/i16/i32/i64/i128 und u8/u16/u32/u64/u128, char, bool, f32/f64, string, void. Aliase byte=u8, short=i16, int=i32, uint=u32, long=i64, ulong=u64, usize=u64, isize=i64 (x64).
- Dezimal-, Hex-, Binär-, Oktalliterale, typisierte Integer-Suffixe. Verlustfreie implizite Konvertierung, Bereichsprüfung unsuffigierter Literale, explizite Casts. Integer↔Float-Casts für Typen bis 64 Bit; 128-Bit↔Float noch nicht. Integer↔char, sizeof/alignof.
- Native Integer-Arithmetik, Bitoperatoren und SSE-Gleitkomma-Arithmetik. **, ++, --, +=, -=, *=, /=, %=, **=, &=, |=, ^=, <<=, >>=, >>>=, ?:.
- Dynamische UTF-8-Strings, Unicode-Skalarindex, concat, Vergleich, Templates mit Interpolation und primitive toString()-Konvertierung.
- Methoden: length, byteLength, size(), charAt(), substring(), slice(), includes(), contains(), startsWith(), endsWith(), indexOf(), lastIndexOf(), replace(), replaceAll(), trim(), trimStart(), trimEnd(), toLowerCase(), toUpperCase(), repeat(), padStart(), padEnd(), toString(). Unicode 15.0.0 default casing. split und c_str fehlen.
- Deterministische Referenzzählung, Linux mmap/munmap, Windows VirtualAlloc/VirtualFree; kein libc-Zwang, keine GC. 64 MiB maximale Payload pro dynamischem String, keine Thread-Sicherheit in dieser Version.
- Funktionen, Rekursion, Scopes, if/else, while/do/for, break/continue, print/write, native Unicode-Eingabe und Zahlparser, Compilerdiagnosen.
- 216 automatisierte Tests: 215 bestanden, 1 übersprungen (native Windows-Ausführung); 1.920 128-Bit-Ergebnisse gegen unabhängigen Python-Integer-Oracle geprüft, zusätzlich Float-Bitvektoren und Windows-API-Mocks auf Linux.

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
│   ├── input.s, input_float.s # Native stdin, Unicode, numerische Eingabe
│   ├── string.s, unicode15-data.s
│   └── kernel32.def           # Standard-Importbibliothek aus API-Namen
├── tools/                     # build.sh, common.sh, driver.sh, build.cmd
├── examples/                  # .bjs-Beispiele und erwartete Ausgaben
├── tests/                     # smoke.sh, smoke.cmd, optionale Python-Testwerkzeuge, ASM-Mocks
└── docs/
    ├── SPEZIFIKATION.md       # Normative Referenz 0.0.5
    ├── ARCHITEKTUR.md         # Compiler, Runtime und ABI
    ├── EINGABE.md             # Neue Builtins und genaue Semantik
    ├── WINDOWS.md             # Build, Konsolentest, Sicherheitsgrenzen
    ├── OWNERSHIP.md, UNICODE-DATEN.md
    ├── ROADMAP.md, STATUS.md
    ├── TESTREPORT.md, test-report.log
    ├── ENTWICKLUNGSLOG.md
    └── history-0.0.1/, history-0.0.2/, history-0.0.3/, history-0.0.4/
```

Die Originalanforderungen verbleiben im Archiv und in docs/ANFORDERUNGEN.txt. Neuerungen werden mit Tests abgesichert, vorhandene Semantik bleibt soweit möglich stabil. Kein eigener Kernel oder Betriebssystem.
