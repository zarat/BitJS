# Testreport – BitJS 0.0.25-register-allocation

Stand 22.12.2026. Linux x86-64, GNU Binutils, GCC 14.2.0.
Anwender hat 0.0.24 sowohl unter echtem Windows als auch Linux/WSL mit
vollständigem Smoke und übereinstimmenden O0/O1-Folding-Ausgaben bestätigt.
0.0.25: Linux real ausgeführt; Windows-Compiler und PE-Targets crossgebaut,
strukturell und per Win64-Host-Mocks geprüft; echter Windows-Lauf offen.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O1 | 383 | 379 | 4 | 0 |
| Native O0 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 43 | 43 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| Typisierte IR v2 | 9 | 9 | 0 | 0 |
| CMD-Smoke-Guard | 4 | 4 | 0 | 0 |
| Constant Folding / DCE | 10 | 10 | 0 | 0 |
| Registerallokation / Frame-Reuse | 8 | 8 | 0 | 0 |
| **Summe** | **1272** | **1261** | **11** | **0** |

Zusätzlich Linux-Smoke mit leerem Compiler-PATH und allen bisherigen Beispielen,
neues Register-/Frame-Beispiel unter O0/O1. Bisherige Tests und Grenzwerte
unverändert, alte Orakel- und Verifier-Mutationen beibehalten.

Neue gezielte Tests:
- 400 sequenzielle Scopes (Peak 48 vs 12.816 B), 50 gleichzeitig aktive Locals
  (keine illegale Reuse), Shadowing, COW und Typwechsel bei Frame-Reuse.
- Vier gleichzeitig belegte physische Register, Rekursion bei mehreren
  Rückgabepfaden, Save/Restore aller echten LEAVE-Epiloge.
- 48 deterministisch generierte Loops mit je sieben live u64-Werten und
  Shadowing, 336 unabhängige Ergebniswerte je Stufe, Wrap-Oracle in Python.
- i128/u128 High-/Low-Lanes, Strings, Arrayaliases, Cleanup und Bounds-Traps.
- Native ELF-/PE-Maschinenbytes für tatsächlich ausgewählte R12–R15 Save/Restore;
  alle 141 festen Encodings (einschließlich der zwölf neuen MOVs)
  unabhängig mit GNU as verglichen. Der optionale Generator wurde gegen
  das bereits seit Hybrid-IR vorhandene Diagnosefragment-Problem gehärtet.
- Windows-Compilerhost-Mock: identische PE-Dateien des Registerbeispiels mit
  Windows- und Linux-Hostpfaden, in beiden Stufen.
- CMD-Guard: neue eindeutige Outputnamen und max. drei Cleanup-Versuche,
  Existenzcheck statt alter ERRORLEVEL-Warnung, erfolgreiche Tests bleiben Exit 0.

140 vollständige ELF/PE-Vergleiche; 70/70 O0 byteidentisch, 16/70 O1
byteidentisch, 54/70 absichtlich verändert. Beide Laufzeitgates bestanden.
Compile-Skalierung und Rohdaten siehe BENCHMARKS.md; zusätzlicher Compileaufwand
wird ausgewiesen. Diese Tests sind keine allgemeine formale Verifikation und
keine Garantie für jedes denkbare Programm.

Windows-Abnahme:
```cmd
tools\build-native.cmd
bin\bitjs.exe --version
tests\smoke-native.cmd
bin\bitjs.exe examples\register-allocation.bjs -O0 -o reg-O0.exe
bin\bitjs.exe examples\register-allocation.bjs -O1 -o reg-O1.exe
reg-O0.exe
reg-O1.exe
```
Die neue Version benötigt beim normalen Übersetzen weiterhin keine externen
Buildwerkzeuge. Python nur für optionale Entwickler-Tests.
