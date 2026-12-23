# Testreport – BitJS 0.0.30-function-linking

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
