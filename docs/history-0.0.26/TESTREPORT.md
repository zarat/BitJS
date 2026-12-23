# Testreport – BitJS 0.0.26-scalar-codegen

Stand 22.12.2026. Linux x86-64, GNU Binutils, GCC 14.2.0. Anwender hat 0.0.25
inklusive vollständigem Smoke auf echtem Windows bestätigt. 0.0.26:
Linux-Build und reale ELF64-Ausführung; Windows-Compiler und PE-Targets
crossgebaut, strukturell und per Win64-Host/Runtime-API-Mocks geprüft;
echter Windows-Lauf offen. Keine AV-Freigabe aus Funktionstests ableitbar.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O1 | 383 | 379 | 4 | 0 |
| Native O0 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 44 | 44 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| Typisierte IR v2 | 9 | 9 | 0 | 0 |
| CMD-Smoke-Guard | 4 | 4 | 0 | 0 |
| Constant Folding / DCE | 10 | 10 | 0 | 0 |
| Registerallokation / Frame-Reuse | 8 | 8 | 0 | 0 |
| Skalare Codegenerierung (neu) | 7 | 7 | 0 | 0 |
| **Summe** | **1280** | **1269** | **11** | **0** |

Zusätzlich: Linux-Smoke mit leerem Compiler-PATH und allen bisherigen
Beispielen, neue Scalar-Demo in O0 und O1, 144 feste Encodings gegen GNU as.
11 erwartete Skips (Plattform-/Legacy-/Native-Spezialfälle).

Neue gezielte Prüfungen:
- 10 Integer-Typen (alle signed/unsigned 8–128 Bit), 70 Grenzwert- und
  deterministische Zufalls-Wertepaare, sämtliche sechs Vergleichsoperatoren,
  420 erwartete Boolean-Ausgaben pro Optimierungsstufe.
- f32/f64: 98 geordnete/ungeordnete Wertepaare mit +0/-0, Endlich, ±Inf, NaN,
  jeweils sechs Operatoren: 588 unabhängige Ergebniskontrollen pro Stufe.
- O0/O1 gemischte Argumente, negative/unsigned Extremwerte, implizites und
  explizites Widening, Typwechsel bei Scope-Reuse, String-Cleanup.
- Direkte Jcc statt Boolean-Materialisierung ausschließlich an geeigneten
  Statement-Branches; weiterverwendete Boolesche Werte bleiben erhalten.
- 0-, 16-, 4096- und 4112-Byte-Frame: Probedispatch und vollständiger
  ELF/PE-Bytecheck der kleinen Inline-Probe; bestehende große Frame- und
  Stressfälle unverändert ausgeführt.
- Windows-Compilerhost-Mock: PE-Images der neuen Demo identisch zur
  Linux-Cross-Ausgabe; Windows-Runtime unter gemockten APIs O0/O1 ausgeführt.
- CMD-Guard: neue getrennte Namen für beide Stufen; Cleanup-Diagnostik erhalten.

144 komplette ELF/PE-Vergleiche mit 0.0.25: 72/72 O0 byteidentisch,
0/72 O1 byteidentisch (alle Prologe/Frames werden entsprechend optimiert).
Compilermessungen und Rohdaten siehe BENCHMARKS.md.

Eine bestehende Typed-IR-Testannahme (gesamter Hybrid-Dump O0/O1 identisch)
schlug in der ersten Suite fehl: O1 entfernt absichtlich rohe High-Lane-
MOVs schon beim Parsen. Korrigierter Test verlangt weiterhin exakt gleiche
typisierte Records und prüft zusätzlich die absichtliche Low-only-Differenz
in den rohen Fragmenten. Alle Verifier-Mutationen und semantischen Tests
bleiben bestehen. Initial-Fehlerlog erhalten; Retest 9/9 erfolgreich.
Keine anderen bisherigen Tests entfernt oder Stressgrößen verkleinert.

Die Tests sind kein formaler Korrektheitsbeweis. Für echte Windows-Abnahme
nach IT-Sicherheitsfreigabe siehe SCALAR-CODEGEN.md.
