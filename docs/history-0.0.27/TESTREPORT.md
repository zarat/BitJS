# Testreport – BitJS 0.0.27-xmm-codegen

Stand 22.12.2026. Linux x86-64, GNU Binutils, GCC 14.2.0. Anwender hat
0.0.25 inklusive vollständigem Smoke auf echtem Windows bestätigt.
0.0.27 unter Linux real gebaut und ausgeführt; Windows-Compiler und
PE-Targets crossgebaut, strukturell und per Win64-Host/Runtime-API-Mocks
geprüft, echter Windows-Lauf offen. Keine AV-Freigabe aus Funktionstests.
Keine Sprache-/ABI-Änderung und keine festen Mindestprozente.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O1 | 383 | 379 | 4 | 0 |
| Native O0 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 45 | 45 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| Typisierte IR v2 | 9 | 9 | 0 | 0 |
| CMD-Smoke-Guard | 4 | 4 | 0 | 0 |
| Constant Folding / DCE | 10 | 10 | 0 | 0 |
| Registerallokation / Frame-Reuse | 8 | 8 | 0 | 0 |
| Skalare Codegenerierung | 7 | 7 | 0 | 0 |
| XMM-Codegenerierung (neu) | 8 | 8 | 0 | 0 |
| **Summe** | **1289** | **1278** | **11** | **0** |

Zusätzlich Linux-Smoke mit leerem Compiler-PATH, alle bisherigen Beispiele
und neues XMM-Beispiel unter O0/O1, 248 feste Encodings gegen GNU as.
11 erwartete Skips (Plattform-/Legacy-/Native-Spezialfälle).

Gezielt neu:
- Zehn gleichzeitige float-Werte mit acht XMM-Homes und weiteren Werten
  außerhalb der XMM-Bank, unabhängiges Ergebnisorakel.
- Vollständige MOVDQU-Bytes für Save/Restore aller acht Register im ELF-
  und PE-Image; GNU-assembled unabhängiger ABI-Caller prüft sämtliche
  128 Bit anhand verschiedener Low-/High-Sentinels. Die neue Allocation
  erzeugt unveränderte Framegrößen.
- Gemischte Scope-Reuse f32/f64 und breite/managed Typen; kein voller
  XMM-Save in einem Slot, der auch u128/String beherbergt.
- f32/f64-Arithmetik-/Cast-/Ketten-Oracle: 48 deterministisch generierte
  Loops mit dyadischen Zahlen und 144 unabhängigen Werten je Stufe.
- Inf, NaN, signed zero, Schleifen und frühzeitige Rückgaben; Rekursion
  und über Calls live gehaltene Werte, identische Save/Restore-Sets.
- Windows-Compilerhost-Mock: Byte-Identität neuer Linux-Cross-PE-
  Ausgabe zur Windows-Hostausgabe in beiden O-Stufen. Windows-Runtime
  unter gemockten APIs O0/O1 ausgeführt. Echter Win32-Loader nicht getestet.
- CMD-Guard: separate O0/O1-Ausgabedateien, alte Cleanup- und Fehlerregeln.
- 148 komplette ELF-/PE-Dateien gegen 0.0.26: 74/74 O0 byteidentisch,
  66/74 O1 byteidentisch, acht beabsichtigte Änderungen. Alle bisherigen
  Tests, Grenzwerte und Stressgrößen unverändert.

Keine Behauptung formaler Compilerverifikation. Das Testen realer
Windows-Ausführung nach IT-Sicherheitsfreigabe bleibt als separater
Abnahmeschritt notwendig. Beide Benchmarkläufe und Rohläufe der
Compile-Skalierung siehe BENCHMARKS.md und benchmarks/*.json.
