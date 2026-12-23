# Testreport – BitJS 0.0.2-ownership

**Stand:** 19. Dezember 2026  
**Host:** Linux x86-64, GNU Binutils 2.44, Python 3.12.16; UCD 15.0.0

| Metrik | Ergebnis |
|---|---:|
| Testfälle insgesamt | 136 |
| bestanden | 135 |
| fehlgeschlagen | 0 |
| übersprungen | 1 |

Befehl: python3 tests/test_bitjs.py. Das vollständige Rohprotokoll steht in test-report.log. Beide Assembly-Compiler werden vor den automatisierten Tests aus Quellen gebaut. 67 Seed-Testfälle sind in aktualisierter Form erhalten (zwei frühere Unsupported-Tests wurden zu erwarteter neuer Funktion bzw. weiter offenem Typ geändert; Versionsstring angepasst). 69 neue Testfälle.

## Plattformmatrix
| Nachweis | Linux | Windows |
|---|---|---|
| Compiler aus Assembly gebaut | bestanden | bestanden (Cross-Build auf Linux) |
| Compiler tatsächlich ausgeführt | bestanden | nicht ausgeführt |
| Programme nativ erzeugt | ELF64 bestanden | PE32+ bestanden |
| Programme ausgeführt | bestanden | nicht ausgeführt |
| Header / Architektur / X/RW-Sections / Imports | bestanden | bestanden, VirtualAlloc/VirtualFree geprüft |
| Linux → Windows Cross-Build | – | bestanden (kein Runtime-Test) |
| Windows → Linux Cross-Build | nicht getestet | nicht getestet |
| ELF64 -c | bestanden | COFF nicht implementiert |
| libc-Abhängigkeit | keine Dynamic Section | KERNEL32.dll-Importtabelle; Windows-Laufzeit nicht geprüft |

## Abdeckung

Vorherige Funktionen: native Programme, i32/i64, f32/f64 IEEE-754, bool, statische Strings, Kontrollfluss, Rekursion, Scopes, Diagnosen, ELF/PE-Strukturen.

Neu: alle Breiten 8/16/32/64 inkl. Aliase, signed/unsigned Overflow, Integerbasis/Suffix, verlustfreie Promotion, Suffix-/Literalbereiche, Narrowing-Negativtests, Casts, sizeof/alignof, unsigned Division und signed MIN/−1, Float→Integer (NaN/Inf/Bereiche), char inkl. UTF-8/invalid surrogate/Bounds, dynamische UTF-8-Strings, exakte Stringmethoden, Unicode-Trim/Case-Expansion/Final Sigma, Template-Mehrzeiler, verschachtelte Interpolation, primitive toString(). Dynamische Frame-Größe. Alle neuen Runtime-Traps getestet.

Unicode: 200 deterministisch randomisierte Strings, jeweils Lower- und Upper-Case gegen CPython UCD 15.0.0 (400 Vergleichsausgaben), direkte Case-Expansion-/Kontextfälle.

Ownership: Alias, Self-Assignment, Parameter/Return, verworfene Resultate, Rekursion, nested return, for-init/break/continue, while/do-while, Short-Circuit. Stress: 1200 Durchläufe, 256-KiB-Root, 1200 t- und 600 zusätzliche u-Allokationen, über 450 MiB kumulierte Payload (nicht gleichzeitig), RLIMIT_AS 128 MiB. Status 0, erwartete Ausgabe 314574000, keine verbleibenden Heap-Objekte laut Laufzeitzähler.

**Zusätzlicher unabhängiger Testversuch:** strace -e trace=mmap,munmap auf ownership-Beispiel wurde durch ptrace-Berechtigungsgrenze des Ausführungsumfelds abgelehnt (Operation not permitted). Daher kein unabhängiger mmap/munmap-Trace und keine vollständige Leak-/UAF-Zertifizierung behauptet. Kein Windows-Heap- oder API-Ausführungstest.

## Manuelle Smoke-Checks
- examples/ownership.bjs und examples/types.bjs auf Linux gebaut und ausgeführt; erwartete Ausgabe in examples/EXPECTED.txt.
- GNU file meldet native, statisch gelinkte ELF64 x86-64-Programme und Compiler; Windows-Compiler und Ownership-Demo sind PE32+ x86-64 Console mit 2 Sections; Linux Ganzprogrammobjekt ist ELF64 relocatable.
- readelf -d für Linux-Compiler und Ownership-Demo: keine Dynamic Section.
- objdump -p des Windows Ownership-Programms meldet PE32+ Magic 0x20b, NX_COMPAT, KERNEL32.dll, VirtualAlloc und VirtualFree (zusätzlich zu bisherigen I/O-Importen).
- Einfache Unicode-Strings, Vorzeichen- und Grenzwertarithmetik, dynamische RC und Template-Strings laufen nativ auf Linux.

## Bekannte Einschränkungen
- Windows/Windows→Linux nicht auszuführen in dieser Umgebung, ein Windows-Skip explizit. PE-Aufbau ist nicht Loader-/Windows-Kompatibilitäts-Zertifizierung.
- i128/u128, split/c_str, komplexe Operatoren, Arrays/Pointer/FFI/OOP, AST/IR, Debug/Release, eigene Objektwriter, Threads und weitere Zielmerkmale fehlen. Siehe STATUS.md.
- Page-per-string-Allocator und Referenzzählung ohne Atomics: korrektheitsorientierter Bootstrap, nicht performante Produktionsruntime. 64 MiB pro dynamischem String. Kein Unwind, ASLR, formales Ownership-Verifier, keine umfassende Fuzzing-/Race-/ABI-Suite. Unicode-Default-Casing nicht locale-spezifisch; Float-ToString feste 6 Nachkommastellen, große endliche Werte als Platzhaltertext gemäß bestehender Semantik.

Der Nachweis gilt für diesen Releaseumfang, nicht für das vollständige Gesamtbriefing.
