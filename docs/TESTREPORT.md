# Testreport – BitJS 0.0.31-overloads

Stand 22.12.2026. **Anwender-Abnahme 0.0.30 vollständig:** Build,
Smoke, Ausgabe 42 und exakte Dateigrößen auf Windows und WSL/Linux.
0.0.31 real auf Linux x86-64 gebaut und ausgeführt; Windows-Compiler
crossgebaut, PE-Targets strukturell und per tatsächlichem PE-Maschinencode
unter Linux mit Win64-API-Mocks geprüft. Keine echte Windows-Ausführung
von 0.0.31 in der Entwicklungsumgebung.

| Suite | Gesamt | Erfolgreich | Übersprungen | Fehler |
|---|---:|---:|---:|---:|
| Native O0 | 383 | 379 | 4 | 0 |
| Native O1 | 383 | 379 | 4 | 0 |
| GNU-Legacy | 383 | 380 | 3 | 0 |
| Native Backend | 25 | 25 | 0 | 0 |
| Windows-Host-Mock | 47 | 47 | 0 | 0 |
| Module | 24 | 24 | 0 | 0 |
| Typisierte IR | 9 | 9 | 0 | 0 |
| CMD-Smoke-Guard | 4 | 4 | 0 | 0 |
| Constant Folding / DCE | 10 | 10 | 0 | 0 |
| Registerallokation | 8 | 8 | 0 | 0 |
| Skalare Codegenerierung | 7 | 7 | 0 | 0 |
| XMM-Codegenerierung | 8 | 8 | 0 | 0 |
| Call-Codegen | 9 | 9 | 0 | 0 |
| Runtime-Linking | 7 | 7 | 0 | 0 |
| Tatsächliche PE-Maschinencodes (Linux-Mock) | 3 | 3 | 0 | 0 |
| Überladungen | 19 | 19 | 0 | 0 |
| **Summe** | **1329** | **1318** | **11** | **0** |

Gezählt werden Testmethoden, nicht jede Subtest-Kombination oder jeder
einzelne Programmstart; die übersprungenen Tests entsprechen den
plattform-/Backend-spezifischen vorhandenen Skips.

- Linux-Smoke mit leerem Compiler-PATH: PASS, einschließlich neuer
  overloads.bjs-Demo jeweils O0 und O1.
- Legacy-Demo ebenfalls bytegenaue Sollausgabe.
- 100 zufällig angeordnete konkrete Integer-Paarsignaturen, 300 gestagte
  Parameter einschließlich 128-Bit-Widening, rekursive/verschachtelte Calls,
  Links-nach-rechts-Auswertung, Klasse/Interface/Array/Struct-Ownership,
  virtuelle/geerbte Kandidaten, Modulalias und negative Diagnosen geprüft.
- Vollständige 168/168 bisherige ELF-/PE-Images byteidentisch zu 0.0.30
  (42 Quellen × 2 Targets × 2 Stufen); overloads.bjs erst ab 0.0.31.
- Ausführliche Einzelprotokolle: docs/overloads-test-report.log;
  Vergleich: benchmarks/images-0.0.31.json und .log.
- Keine vollständige Verifikation des Compilers, kein realer Windows-Lauf
  dieser Version. Windows-Smoke-Skript enthält neue getrennte Exe-Namen.

---

## Historischer Prüfstand 0.0.30


Stand 22.12.2026. Anwender-Abnahme 0.0.29: Build, vollständiger Smoke
und exakte O0/O1-Größen auf echtem Windows und WSL/Linux erfolgreich.
0.0.30 real unter Linux gebaut/ausgeführt, Windows-Compiler/PE-Targets
crossgebaut; Win64-Host/Runtime-Mocks, PE-Struktur und tatsächliche
PE-Maschinencodes mit Win64-API-Mocks ausgeführt. Echter Windows-Loader-
Lauf von 0.0.30 noch offen.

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
| Runtime-Linking (Graph-/Byteoracle) | 7 | 7 | 0 | 0 |
| Actual-PE-Win64-Mock (neu) | 3 | 3 | 0 | 0 |
| **Summe** | **1310** | **1299** | **11** | **0** |

11 erwartete Skips (Plattform-/Legacy-/Native-Spezialfälle).

Zusätzlich:
- 251 statische Encoderformen gegen GNU as.
- Vollständiger Linux-Smoke mit leerem Compiler-PATH; CMD-Smoke
  vorbereitet und statische Tests für eindeutige Outputs/Temp-Lifetime.
- 42 Beispiel-/Benchmarkquellen × 2 Targets × 2 Stufen:
  168 vollständige Images gegen 0.0.29 verglichen. 0/168 byteidentisch,
  beabsichtigt aufgrund des geänderten Runtime-Layouts. Alle 84
  O0/O1-Nutzcode-IR-Dumps sind byteidentisch; kein User-Codegen-Wechsel.
- Unabhängiger Python-Oracle für alle 42 Quellen pro Target:
  Graphabschluss aus tatsächlichen O1-IR-Exportwurzeln, Vergleich ALLER
  gepackten Code-/Datenbytes gegen vollständiges O0-Bild, separat
  nachgerechnete Relokations-/Exportwerte und PE-ILT/IAT. Exakte
  selektive Imports für print(42), Runtime-Traps, Unicode, numerische
  Eingabe, globale Slots und konservative Wurzeln unaufgerufener
  emittierter Funktionen.
- Neue Actual-PE-Mock-Suite: 12 Beispielprogramme, 2 Inputprogramme,
  1 Runtime-Trap × O0/O1 = 30 tatsächliche PE-Maschinencodeläufe in
  separaten Linux-Testprozessen. Die eigentlichen PE-Sections werden
  mit ihren W^X-Permissions gemappt; IAT mit Win64-ABI-Mocks belegt.
  Das ist keine echte Windows-Loader-/Console-Ausführung.
- Windows-Compilerhost-Mock mit Textsnapshot-Quellstartup erzeugt
  byteidentische PE-Targets wie Linux-Cross. Separate frühere
  Windows-Console-/Heap-/Input-Mocks weiterhin getestet.

Erstfehler beim neuen Bootstrap: GNU objcopy setzte beim Strippen des PE
einen aktuellen Zeitstempel ein, obwohl GNU ld das ungestrippte Image
deterministisch erzeugt hatte. Das gestrippte Image wird jetzt explizit
erneut mit GNU ld --no-insert-timestamp gelinkt. Die 15 entsprechenden
PE-Strukturtests je O-Stufe sind nach der Korrektur bestanden.

Erstfehler im neuen Actual-PE-Test: der Mock GetStdHandle gab für STDIN
Linux-fd 0 zurück, was im Win32-Vertrag ein ungültiger NULL-Handle ist.
Mock-Handles auf gültige künstliche Nichtnull-Werte umgestellt;
30 Testläufe bestanden. Kein Eingriff in die Runtime-Logik erforderlich.

Das Testorakel für alle Imports aus 0.0.29 wurde für O1 sinnvoll auf
selektive Imports umgestellt: bekannte Imports und ExitProcess,
mit separatem vollständigem graphbasiertem Sollvergleich; die O0- und
Legacy-All-Imports-Checks bleiben bestehen. Keine alten Funktionstests
entfernt. Keine formale Verifikation oder AV-Freigabe.

Zwei gepaarte Laufzeitmessreihen: jeweils 405 gemessene Ausführungen,
insgesamt 810 korrekte Referenzresultate. Siehe BENCHMARKS.md; Laufzeit
gegen 0.0.29 im geometrischen Mittel +4,5% / +1,0%, kein Speedup-Claim.
