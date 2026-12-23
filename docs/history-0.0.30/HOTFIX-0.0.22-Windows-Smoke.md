# BitJS 0.0.22 – Windows-Smoke-Hotfix

## Fehlerbericht

Der Anwender hat den nativen Windows-Quellbootstrap, die Versionsausgabe und
das Deklarationsbeispiel erfolgreich bestätigt (7, 9, true, false, 1).
Der anschließende Lauf von tests\smoke-native.cmd scheiterte reproduzierbar:

    bitjs: error: cannot publish output; verify path, permissions and file locks

## Ursache und Änderung

Im ausgelieferten Skript steht `rd /s /q "%tmp%"` unmittelbar vor dem
letzten neuen Deklarationstest. Dadurch wird dessen Ausgabeordner gelöscht,
bevor der Compiler die EXE veröffentlichen kann. Der Fehler liegt im
Test-Harness, nicht in der nativen Ausgabeimplementierung des Compilers.

- Cleanup erst nach der letzten erfolgreichen Bytevergleichsprüfung.
- Fehlermeldung benennt die aktive Testphase; Fehlerpfad behält
  Diagnoseverzeichnis bei.
- Cleanup-Fehler nach erfolgreich abgeschlossenen Tests werden separat
  gemeldet.
- Optionaler statischer Regressionstest tests/test_smoke_cmd.py prüft die
  Verzeichnislebensdauer und erkennt auch die bisherige Fehlreihenfolge.

Keine Änderungen am Compiler, an der Runtime, an der Sprache oder an den
Benchmarkprogrammen. Die Versionsnummer bleibt 0.0.22-declarations.
Python ist lediglich für den optionalen Regressionstest erforderlich.

## Installation

Dieses Archiv in das vorhandene BitJS-0.0.22-Projektverzeichnis entpacken
(z. B. C:\chroot\bitjs), Überschreiben von tests\smoke-native.cmd bestätigen.
Die Dateien unter tests/ und docs/ sind relativ zum Projektstamm.

Danach in CMD:

    tests\smoke-native.cmd

Kein Neubau des Compilers erforderlich. Die ursprüngliche Quellcode-ZIP
bleibt ein unverändertes historisches Release. Ihre SHA256SUMS.txt beschreibt
den Originalstand; die korrigierte Testdatei weicht bewusst davon ab.
Die Hotfix-Dateien werden separat in HOTFIX-SHA256SUMS.txt verifiziert.

## Prüfung und Abnahme

- Originalskript aus dem Releasearchiv: neuer statischer Guard erkennt
  falsche Reihenfolge.
- Fehlendes Zielverzeichnis mit dem unveränderten Compiler auf Linux
  (Windows-Crosstarget): exakt dieselbe Fehlermeldung und Exitcode 1.
- Erneuter Compile mit vorhandenem Verzeichnis: erfolgreich, PE-Ausgabe.
- Korrekte Ausführung des Deklarationsbeispiels auf Linux.
- Beide neuen statischen Tests bestanden; Linux-Standalone-Smoke bestanden.
- Beide Compilerdateien sind byteidentisch mit dem bisherigen Release.
- Der korrigierte CMD-Smoke-Test ist hier nicht unter echtem Windows
  ausgeführt worden. Die abschließende Abnahme erfolgt auf dem
  Windows-Rechner des Anwenders.
