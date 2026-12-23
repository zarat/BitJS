# Testreport – BitJS 0.0.29-runtime-linking

Stand 22.12.2026. Der Anwender hat 0.0.28-call-codegen vollständig auf
Windows und WSL/Linux bestätigt (Build, Smoke, Call O0/O1).
0.0.29 unter Linux real gebaut und ausgeführt; Windows-Compiler und
PE32+-Zielprogramme crossgebaut, Formatstrukturen und Win64-Host/Runtime-
API-Mocks geprüft. Echter Windows-Loader-Lauf von 0.0.29 bleibt offen.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O1 | 383 | 379 | 4 | 0 |
| Native O0 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 47 | 47 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| Typisierte IR v2 | 9 | 9 | 0 | 0 |
| CMD-Smoke-Guard | 4 | 4 | 0 | 0 |
| Constant Folding / DCE | 10 | 10 | 0 | 0 |
| Registerallokation / Frame-Reuse | 8 | 8 | 0 | 0 |
| Skalare Codegenerierung | 7 | 7 | 0 | 0 |
| XMM-Codegenerierung | 8 | 8 | 0 | 0 |
| Call-Codegenerierung | 9 | 9 | 0 | 0 |
| Runtime-Linking (neu) | 5 | 5 | 0 | 0 |
| **Summe** | **1305** | **1294** | **11** | **0** |

11 erwartete Skips (Plattform-/Legacy-/Native-Spezialfälle).

Zusätzlich:
- 251 feste Encoderformen gegen GNU as.
- Vollständiger Linux-Smoke mit leerem Compiler-PATH; vier Profile
  jeweils mit O0 und O1, exakter Vergleich der Ausgaben (inkl. Unicode),
  Größenprüfung des skalaren Profils.
- CMD-Smoke mit denselben Profilfällen für echte Windows-Ausführung;
  statischer Guard für eindeutige Outputs und Temp-Verzeichnis-Lebensdauer
  bestanden. Windows-Host-Mock erzeugt für alle vier Profile dieselben
  PE-Dateien wie Linux-Cross, aus dem tatsächlichen Textsnapshot.
- Alle 168 vollständigen Images im Vergleich 0.0.28/0.0.29:
  84/84 O0 byteidentisch, 4/84 O1 identisch (Vollprofil), 80/84 O1
  absichtlich kleiner. Reproduzierbare Rohdaten in
  benchmarks/images-0.0.29.json.
- Fünf neue Testmethoden einschließlich 4 Profile × 2 Stufen × 2 Targets,
  Null-/Nichtnull-Slot-Prüfung aller Runtime-Exporte gegen das Manifest,
  RX-Exportadressprüfung, PE-Loaderstruktur, Trap-/Ownership-/Global-/Input-
  Parität und konservativer Vollprofil-Fallback bei unaufgerufener,
  aber emittierter Funktion. Standardstufe O1 geprüft.
- Laufzeitmessung: 405 gemessene Ausführungen, alle mit korrektem Ergebnis;
  siehe BENCHMARKS.md.

Initialer Testfehler: isolierter Windows-Input-Bridge-Mock assemblierte
input.s ohne program.s und erhielt dadurch keine RUNTIME_PROFILE-Konstante.
Explizites Defaultprofil 4 in input.s ergänzt. Vollständige Native-O0,
Native-O1 und Legacy-Suites anschließend erneut ausgeführt und bestanden;
kein Test entfernt, keine Erwartung geändert.

Keine formale Verifikation, keine allgemeine Funktionserreichbarkeit,
keine FFI. Kein AV-Workaround und keine Freigabe durch Funktionstests.
