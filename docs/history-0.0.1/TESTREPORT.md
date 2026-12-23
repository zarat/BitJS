# Testreport – BitJS 0.0.1-seed

**Stand:** 19. Dezember 2026  
**Host:** Linux x86-64, GNU Binutils 2.44, Python 3.12.16

## Automatisierte Regression

Befehl: `python3 tests/test_bitjs.py`

| Metrik | Ergebnis |
|---|---:|
| Testfälle insgesamt | 67 |
| Bestanden | 66 |
| Fehlgeschlagen | 0 |
| Übersprungen | 1 |

Das vollständige Originalprotokoll ist in test-report.log enthalten. Die Testklasse baut beide Compiler vor den Tests aus den Assembly-Quellen neu.

| Nachweis | Linux | Windows |
|---|---|---|
| Compiler aus Assembly-Quellen gebaut | bestanden | bestanden (Cross-Build auf Linux) |
| Compiler tatsächlich ausgeführt | bestanden | **nicht ausgeführt** |
| BitJS-Programme als native Executables erzeugt | ELF64 bestanden | PE32+ bestanden |
| Erzeugte Programme ausgeführt | bestanden | **nicht ausgeführt** |
| Header / Architektur / Abschnittsrechte / Imports geprüft | bestanden | bestanden |
| Cross-Compilation Linux → Windows | – | bestanden (Build und Struktur, keine Ausführung) |
| Cross-Compilation Windows → Linux | **nicht getestet** | **nicht getestet** |
| ELF64 Relocatable `-c` | bestanden | nicht implementiert |
| libc-Abhängigkeit | keine Dynamic Section | KERNEL32.dll-Importtabelle; Windows-Laufzeit nicht geprüft |

## Testumfang

Positive Ausführung: skalare Typen, Typinferenz, Zuweisung und const, i32/i64-Überlauf/Bitoperationen, Präzedenz, signed Division/Modulo, Vergleiche, Short-Circuit, IEEE-754-f32/f64 inkl. NaN und ±Inf, UTF-8-Literale/Unicode-Länge/Byte-Länge/embedded NUL/Escapes, String-Parameter/Rückgabe, lexikalische Scopes, if-else-if, while/for/do-while und verschachtelte Schleifen, break/continue, Rekursion, 8 Parameter, Reihenfolge und verschachtelte Aufrufe, Exitstatus, Kommentare.

Negative Tests: fehlerhafte Syntax, Typfehler, unzulässige Narrowing-/Float-Typmischung, bool-Bedingung, const-Zuweisung, doppelte/unbekannte Namen, Vorwärtsaufruf, Argumentanzahl/-typ, fehlende Rückgabe/main, ungültiges break, nicht unterstützter Typ/String-Concatenation, Scoperegeln der for-Schleife, unvollständiges Literal/Kommentar, ungültige Escape-Sequenz/UTF-8/NUL-Quelle, Literaloverflow, Compiler-Ressourcenlimits; Nichtüberschreiben bestehenden Outputs bei Fehlern.

Runtime-Negativtests: signed Division durch Null und MIN/−1 (i32/i64), definierte Diagnose/stderr und Exitstatus 70.

Build-Tests: Version, -S, ELF64-Objekt, ELF64-Programm, PE32+-Compiler und PE32+-Programm (MZ/PE-Signatur, x86-64, Magic 0x20B, Entry RVA, SizeOfImage, zwei Sections RX/RW und Importnamen).

## Zusätzliche manuelle Smoke-Checks

- hello.bjs, control.bjs und demo.bjs separat gebaut und auf Linux ausgeführt; Ausgabe stimmt mit examples/EXPECTED.txt überein.
- GNU `file`: Linux-Compiler und Demo sind ELF 64-bit LSB x86-64 statically linked; Windows-Compiler und Demo sind PE32+ x86-64 console, 2 sections; Linux-Objekt ist ELF64 relocatable.
- `readelf -d` für Linux-Compiler und Demo: „There is no dynamic section in this file.“
- GNU `objdump -p` für Windows-Demo: Magic 0x20b, NX_COMPAT, KERNEL32.dll, GetStdHandle, ReadFile, WriteFile, ExitProcess und GetLastError.

## Nicht getestete Bereiche und bekannte Einschränkungen

Keine Windows-Testumgebung, daher ist test_windows_execution übersprungen; weder Windows-Hostbetrieb noch Windows-Programmablauf sind als verifiziert auszugeben. Die APIs und Header wurden strukturell und im Quellcode geprüft. Keine Ausführung unter Wine.

Keine umfassende Speicherleak-Prüfung mit Heap-Tools: Der Seed verwendet für Strings keine dynamische Speicherallokation; er nutzt statische Literale und Stackframes. Kein Claim über spätere Heap-/RC-Features. Keine allgemeine ABI-Interop-Suite, kein FFI, kein Windows-Unwind/ASLR, keine Fuzzing-Vollabdeckung. Diese Freigabegates gehören zu späteren Phasen. Der Compiler-/Programmstack ist begrenzt; der Seed ist nicht für untrusted production workloads gehärtet.

Die Ergebnisse belegen einen realen Bootstrap-Stand, nicht die Vollständigkeit des gesamten BitJS-Briefings.
