# Testreport – BitJS 0.0.3-toolchain

Datum: 19.12.2026. Host: Linux x86-64, Python 3.12.16, GNU Binutils Debian 2.44 (elf_x86_64 und i386pep). Der Testprozess baut den nativen Compiler aus dem Assembly-Quellcode neu. Externe C-Laufzeit oder Compiler sind nicht Teil des BitJS-Builds.

## Ergebnis

| Aktueller Lauf | Anzahl |
|---|---:|
| Tests insgesamt | 181 |
| Bestanden | 180 |
| Übersprungen | 1 |
| Fehler | 0 |

Skip: test_windows_execution – echte Windows-Ausführung erfordert Windows-Host. Der vollständige Log ist test-report.log. Historische Baselines: 0.0.1 67 Tests (66 pass), 0.0.2 136 Tests (135 pass).

## Abgedeckte Merkmale

| Bereich | Ergebnis |
|---|---|
| 0.0.2-Regression | Funktionen, Rekursion, Kontrollfluss, Scopes, Integer bis 64 Bit, SSE-IEEE, Stringmethoden, Unicode, Ownership, Fehlerdiagnosen und CPU-native Ausführung unter Linux bestanden |
| 128-Bit-Typen | Dezimal/Hex/Binär/Oktal, signed/unsigned min/max, exakte Ausgabe, carry/overflow, Promotion, Casts, sizeof/alignof, mehrwortige lokale Bindungen/Parameter/Returns bestanden |
| 128-Bit-Oracle | 96 deterministische Fallpaare (48 je Signedness, Randwerte und seeded Zufall), je 20 Resultate; 1.920 Werte gegen Python-Ganzzahlarithmetik (Python ausschließlich Testoracle) |
| Neue Operatoren | **, ++/--, Compound-Zuweisungen, ?:, lazy Auswahl, Aktualisierung in for, Type/const/negative-Exponent-Fehler, String-Ownership bestanden |
| Integerfehler | Divisionsnull, signed MIN/−1, negative Potenz, Literaloverflow, Narrowing, Char-Cast-Highword und nicht unterstützte Float-Wide-Casts |
| Speicher | RC-Aliasing, return zweier Wörter über String-Cleanup, String +=, ?: Ownership, Zähler-Invariante und 0.0.2 RLIMIT_AS-Stresstest mit 1200 Durchläufen und 128 MiB Grenze |
| Unicode-Oracle | 200 deterministische Folgen, uppercase/lowercase gegen Unicode 15.0.0; lange UTF-8-Ausgaben |
| ELF | ELF64-Compiler-/Programmausführung, Objekt-/Assembly-Emission, keine C-Runtime |
| PE | Standard-PE32+-Compiler und Programm, Maschinenarchitektur, Entry-Punkt in RX, keine W+X-Section, BSS-Zero-Fill, NX, echte KERNEL32-DLL-Deskriptoren und erwartete API-Namen. 128-Bit-PE-Cross-Build und byteidentischer wiederholter PE-Link bestanden |
| Windows-OS-Bridge | Linux-Test des unveränderten Windows-Assembly-Wrappers mit simulierten Microsoft-x64-Aufrufen; überprüfte Stackalignment/Argumentpositionen, 512-Byte-UTF-8-Grenze innerhalb mehrbyteiger Zeichen, UTF-16-Teilwrites und rohe UTF-8-Pipe-Teilwrites. Keine tatsächlichen Windows-API-/Loader-Aufrufe |
| CLI/Build | Stabile Ausgabedatei bei Fehler, Quellsignatur-Cache-Marker, simulierte WinError 32 bei os.replace mit unverändertem Ziel, Version und Quellgrenzen |

### Unabhängiger Oracle

Reproduzierbarer RNG-Seed 582. Jeder Fall prüft +, -, *, &, |, ^, <<, >>, >>>, /, %, ==, !=, <, <=, >, >=, ~, unary -, **. Erwartete Werte werden nach Bitbreiten- und Signedness-Regeln normalisiert; signed Division wird ausschließlich aus Ganzzahl-Quotient und Vorzeichen berechnet (kein Float). Exponenten sind teilweise vollbreit; pow(a,b,2^128) ist der unabhängige Referenzwert.

### Toolchain-Prüfung (Linux)

- GNU as/ld 2.44 erzeugen den nativen ELF64-Compiler und das Standard-PE32+-Gegenstück.
- `file` identifiziert Linux als statisch gelinktes ELF64 x86-64 und Windows als PE32+ x86-64 Console.
- `objdump -p` bestätigt KERNEL32.dll, GetStdHandle, ReadFile, WriteFile, ExitProcess, GetLastError, GetConsoleMode, MultiByteToWideChar, WriteConsoleW; beim Programm zusätzlich VirtualAlloc, VirtualFree.
- Die PE-Importprüfung liest die RVAs/Importthunks direkt aus den Binärdaten; sie sucht nicht lediglich nach Namenszeichenketten.
- GNU PE-Emulation ist kein Windows-Test. ELF→PE-Link wurde mit dieser konkreten Binutils-Version getestet; der native Windows-COFF-Assemblerpfad ist noch nicht erprobt.

### AV-/Dateisperren-Grenze

Apex-One-Meldung Cryp_Xin1 bei zwei 0.0.2-Dateien wurde vom Anwender gezeigt; kein unabhängiges Malware-/False-Positive-Gutachten. Der neue Linkweg wurde nicht als Antivirus-Fix zertifiziert; keine Schutzabschaltung oder Ausnahme empfohlen. Ausgabe wird lokal nach Prüfung gebaut, nicht als vorgefertigte EXE verteilt. Die Testdateisperre simuliert WinError 32, nicht das reale Verhalten des Virenscanners.

## Reproduktion

```sh
python3 tools/build.py --target all
python3 tests/test_bitjs.py
./bitjs examples/wide.bjs -o wide
./wide
./bitjs examples/operators.bjs -o operators
./operators
./bitjs examples/console.bjs --target windows-x86_64 -o console.exe
objdump -p console.exe
```

Windows: siehe WINDOWS.md. Erwartete Beispielausgaben: examples/EXPECTED-0.0.3.txt.

## Offene Abnahme

- Native Windows-Compiler-/Programm-Ausführung, tatsächliche Unicode-Konsolendarstellung, Datei-/Pipe-Verhalten, Windows→Linux Cross und Windows-Toolchain.
- Keine vollständige ASLR-/Unwind-/SEH-/CFG-/Signierungsprüfung oder unabhängige Sicherheitszertifizierung.
- 128-Bit↔Float-Casts, Float-Potenz, ??/?., allgemeine Lvalues, Module, Arrays/Pointer/FFI/OOP, AST/IR, Debug/Release, Self-Hosting und weitere Zielmerkmale fehlen. Siehe STATUS.md und ROADMAP.md.
- Parser-Fuzzing, unabhängige Heap-/Stack-/Leak-/ABI-Härtung weiterhin Produktionsgate. API-Mock und Testoracle sind keine formale Verifikation.
