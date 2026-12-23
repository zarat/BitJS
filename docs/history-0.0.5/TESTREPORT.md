# Testreport – BitJS 0.0.5-no-python

Datum: 20.12.2026. Host: Linux x86-64, Python 3.12.16, GNU Binutils Debian 2.44 (elf_x86_64 und i386pep). Der Testprozess baut den Assembly-Compiler aus den aktuellen Quellen neu.

| Testlauf | Anzahl |
|---|---:|
| Tests insgesamt | 216 |
| Bestanden | 215 |
| Übersprungen | 1 |
| Fehler | 0 |

Skip: test_windows_execution – echte Windows-Ausführung erfordert Windows-Host. Vollständiger Log test-report.log. Historische Baselines: 0.0.1 67 Tests (66 pass), 0.0.2 136 Tests (135 pass), 0.0.3 181 Tests (180 pass).

## Prüfungen 0.0.5

- Regressionstests rufen den produktiven Shell-/CMD-Driver statt der früheren Python-CLI auf.
- Eingeschränkter PATH enthält nur Shell-/Binutils-Werkzeuge; python, python3 und py fehlen. Build, Kompilierung und Laufzeit mit UTF-8-Eingabe bestanden.
- Nativer Source-Validator: Overlong, Surrogate, ungültige/trunkierte Sequenzen, NUL auch in Kommentaren.
- Quellcache: wiederverwendeter Kern und Neubau nach entferntem Marker; Assemblerfehler lässt existierende Ausgabe unverändert. Kein Überschreiben des Quellpfads.
- CMD-Treiber und CMD-Smoke-Test sind nicht nativ ausgeführt. Die bisherigen Windows-API-Mocks und PE-Tests ersetzen das nicht.

## Fortgeführte Prüfungen aus 0.0.4

| Bereich | Ergebnis |
|---|---|
| read() | UTF-8, leere Zeile, CRLF, letzte Zeile ohne LF, einzelnes Schluss-CR, BOM/NUL, Owned-String-Kopie, 1 MiB Grenze |
| readChar() | mehrere Unicode-Skalargrößen, Unicode/ASCII, CR und LF, gemeinsam mit read() gepufferter Stream |
| EOF | eof() nicht verbrauchend/mehrfach, leere Zeile unterscheidbar, definierter Status 76 |
| Invalid Unicode | Overlongs, Surrogate, ungültige Fortsetzungsbytes, >U+10FFFF, abgeschnittene Sequenz, Fehler über 4096-Byte-Grenze; Status 78 |
| readInt() | signed min/max, führende Nullen/Vorzeichen/Whitespace, Overflow, ungültige Syntax, 303 Oracle-Werte |
| readFloat() | Grammatik, exponentielle Schreibweise, signed zero, Overflow, ungültige Zahlen, 768-Ziffern-Limit, ±1.000.000-Exponentgrenze, 1.522 bitgenaue Oracle-Vergleiche |
| write() | string, bool, char, 64-/128-Bit-Integer, f32/f64, kein LF, Ownership, void-Fehler |
| Typprüfung | falsche Argumentzahl, falsche Zieltypen, reservierte Eingabenamen |
| Interaktion | stdout-Prompt sichtbar, Eingabe "Anna" per geöffneter Pipe gesendet, Prozess endet ohne stdin vorher zu schließen |
| Ownership | 1200 verworfene read()-Strings, String-Alias über Rückgaben, write(s) und write(s+"c"), normale Runtime-Leak-Invariante |
| Windows-Input-Mock | Linux-Harness mit Microsoft-x64-Argumentkonvention, ReadConsoleW UTF-16-Blockgrenze, einzelnes High-Surrogat, exakte Konversionspuffer, Ctrl+Z, 3-Byte-ReadFile-Teilstücke und ERROR_BROKEN_PIPE als EOF |
| PE | Compiler und Programme via GNU ld i386pep; tatsächliche Importdeskriptoren, ReadConsoleW/WideCharToMultiByte bei Programmen, BSS, Entry RX, NX, kein W+X, deterministischer PE-Link |

### Exakte Zahl-Oracle
- Integer: Seed 501, 300 zufällige signed-i64-Werte plus MIN/MAX/0 (303 Gesamtwerte), unabhängige Python-Integer-Ausgabe.
- Float: Seed 144, 1.500 endliche deterministische Dezimalwerte (bis 768 Ziffern), 22 zusätzliche Randwerte. Darunter negative Null, höchster endlicher f64, kleinster Subnormalbereich, min-normal/subnormal-Grenze, exakte Halfway-Ties bei 2^-1075 und 2^-1022−2^-1075, 2^53-Rundungsgrenzen, Ressourcenobergrenzen und extrem kleine Werte.
- Der Test erzeugt einen nativen ASM-Testkörper, ruft die unveränderte bjs_read_float-Routine und gibt direkt die acht IEEE-754-Bytes via Pipe aus. Vergleich mit struct.pack("<d", float(decimal_string)) in Python. Kein Vergleich nur der gerundeten sechs Nachkommastellen. Die Werte werden im Fehlerfall einzeln im Test benannt.

## Erhaltene Regressionen aus 0.0.3
1.920 unabhängige i128/u128-Arithmetik-/Bitoperationstests, 200 Unicode-Case-Oracle-Folgen, RC-Speicherstress (1200 Iterationen, 128 MiB RLIMIT_AS), vollständige Kontrollfluss-/Funktions-/Integer-/Float-/String-/Fehler-/Buildtests, PE-Reproduzierbarkeit und Windows-**Ausgabe**-Mock. Siehe history-0.0.3/TESTREPORT.md und aktuelles test-report.log.

## Build und Reproduktion
```sh
./tools/build.sh --target all
./tests/smoke.sh
python3 tests/test_bitjs.py
./bitjs examples/input.bjs -o input
./input < examples/INPUT-0.0.4.txt
./bitjs examples/input-lines.bjs -o input-lines
./input-lines < examples/INPUT-LINES-0.0.4.txt
./bitjs examples/input.bjs --target windows-x86_64 -o input.exe
objdump -p input.exe
```

Windows: tools\build.cmd --target windows-x86_64, tests\smoke.cmd. Der vollständige Python-Regressionstest ist optional. Siehe WINDOWS.md.

## Grenzen und offene Abnahme

- Native Windows-Compiler-/Programmausführung, echte Console-Input-Echo/EOF/Emoji, Windows-Toolchain und Windows→Linux Cross weiterhin nicht ausgeführt. API-Mocks ≠ echter Windows-Lauf.
- Frühere Apex-One-Erkennung Cryp_Xin1 bei zwei 0.0.2-EXEs nicht unabhängig geklärt. Neue Version ebenfalls nicht AV-zertifiziert; bewusst nur Quellcode.
- Formale Verifikation, Parser-Fuzzing, unabhängige Heap-/Stack-/Leak-/ABI-Härtung weiterhin Produktionsgate. Float-Rundungsalgorithmus mit unabhängigen Vektoren getestet; keine formale Verifikation.
- Kein Raw-Key-Input, readFile/writeFile, readUInt, TryRead, Exception/Result/Option, AST/IR, Arrays/Pointer/FFI/OOP, Self-Hosting. Positive und negative Feature-Grenzen in STATUS.md, SPEZIFIKATION.md, EINGABE.md.
