# Testreport – BitJS 0.0.28-call-codegen

Stand 22.12.2026. Linux x86-64, GNU Binutils, GCC 14.2.0. 0.0.27 wurde
durch den Anwender auf echtem Windows und unter WSL/Linux vollständig
gebaut und getestet (Smoke sowie identische erwartete XMM-O0/O1-
Ausgabe). 0.0.28 real unter Linux gebaut/ausgeführt, Windows-Compiler
und PE-Targets crossgebaut; Win64-Host/Runtime-API-Mocks bestanden.
Echte Windows-Ausführung dieser neuen Version separat offen. Keine
AV-Freigabe aus Funktionstests, kein Schutz-Workaround.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O1 | 383 | 379 | 4 | 0 |
| Native O0 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 46 | 46 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| Typisierte IR v2 | 9 | 9 | 0 | 0 |
| CMD-Smoke-Guard | 4 | 4 | 0 | 0 |
| Constant Folding / DCE | 10 | 10 | 0 | 0 |
| Registerallokation / Frame-Reuse | 8 | 8 | 0 | 0 |
| Skalare Codegenerierung | 7 | 7 | 0 | 0 |
| XMM-Codegenerierung | 8 | 8 | 0 | 0 |
| Call-Codegenerierung (neu) | 9 | 9 | 0 | 0 |
| **Summe** | **1299** | **1288** | **11** | **0** |

11 erwartete Skips (Plattform-/Legacy-/Native-Spezialfälle).
Zusätzlich Linux-Smoke mit leerem Compiler-PATH, alle bisherigen
repräsentativen Beispiele und neues Call-Beispiel unter O0/O1;
251 feste Encoderformen gegen GNU as. Neue CMD-Smoke-Pfade eindeutig
und vor Cleanup vollständig geprüft. Windows-API-Mock: neuer Call-
Smoke mit bytegleichen O0/O1-PE-Images aus Linux-Cross und gemocktem
Windows-Compilerhost, dazu echte Ausführung derselben abgesenkten
Programme mit gemockten Win64-APIs unter Linux.

Gezielte Fälle:
- Forward-Calls, Rekursion; zwei oder mehrere in verschachtelten
  Expressions ausgewertete Argumente, globale Initialisierer und
  main-Wrapper mit beobachtbarem Exitcode.
- 224 unabhängige Integer-Orakelwerte je O-Stufe (8 Vorzeichen-/Breitentypen,
  Grenzwerte und deterministische Zufallswerte).
- Float-Argument, schmaler Parameter / breiter oder verwalteter Return,
  breite und verwaltete Stack-Argumente, virtuelle Klasse.
- Framedimension >4096 Byte; R8-Argument nach unverändertem
  Stackprobe-Helper erhalten.
- Codeform: O1 entfernt Stackargument-Paar und Cleanup, Call bei
  rekursivem Body bleibt; neue MOV-Bytes in echten PE-/ELF-Images.
- Inline-Form: konstante Funktion, Identität, Addition und Quadrat,
  kein Call am Aufrufort; Side-Effects, Branches, Stacklokale oder
  Division bleiben normale Calls; Division-by-zero-Trap O0/O1 identisch.
- Seiteneffekte bei nicht verwendeten Argumenten bleiben genau einmalig.
- 152 vollständige Vergleichsdateien gegen 0.0.27, 76/76 O0
  byteidentisch, 62/76 O1 byteidentisch. Sieben geänderte O1-
  Programme auf jeweils zwei Targets; alle 6 anderen Original-
  Benchmark-/Zusatzfälle (außer Fibonacci) byteidentisch.

Initialer Testfehler: Der neu hinzugefügte Windows-Mock las versehentlich
die bisherige EXPECTED-XMM-CODEGEN.txt statt EXPECTED-CALL-CODEGEN.txt.
Erzeugte Ausgabe war bereits exakt die korrekte Call-Ausgabe. Erwartungs-
dateiname im Mock korrigiert, alle 46 Tests erneut ausgeführt und
bestanden; ursprünglicher Log initial-call-windows-mock.log bleibt
erhalten. Keine funktionale Compilerkorrektur durch Änderung des Orakels.

Keine formale Compilerverifikation und keine öffentliche FFI. Die neue
interne O1-Aufrufkonvention (genau ein schmaler primitiver Parameter)
und das gefilterte Leaf-Inlining sind bewusst Teilimplementierungen.
Benchmarkläufe, Compiler-Skalierung und vollständige Image-Rohdaten:
BENCHMARKS.md und benchmarks/*.json. 
