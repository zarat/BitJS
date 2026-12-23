# BitJS 0.0.23 – Windows-Publish-Hotfix 1

Stand: 22.12.2026. Native Versionskennung: 0.0.23-typed-ir-hotfix1.

## Fehlerbild und Analyse

Anwender meldete für 0.0.23:

    bitjs: error: cannot publish output; verify path, permissions and file locks
    FAIL: native Windows smoke test at "examples\array-fastpath.bjs -O1".

Der CMD-Test kompiliert und startet in einer FOR-Schleife beide Versionen
in denselben Dateinamen fastpath.exe. Für -O1 muss der Compiler folglich
die gerade ausgeführte -O0-EXE ersetzen. Windows kann eine solche Ersetzung
bei noch bestehenden Datei-/Image-Handles verweigern. Der alte Compiler
meldet weder den konkreten API-Aufruf noch GetLastError, weshalb die genaue
Windows-Ursache auf dem Anwenderrechner noch nicht bewiesen ist.
Der bereits behobene Cleanup-Fehler aus 0.0.22 ist hier nicht vorhanden.

## Änderungen

- tests/smoke-native.cmd: O0/O1 verwenden getrennte Ausgabedateien
  fastpath-O0.exe/fastpath-O1.exe und entsprechende Textausgaben.
  Jede Variante wird weiterhin kompiliert, ausgeführt und byteverglichen.
  Cleanup weiterhin ausschließlich nach vollständig erfolgreicher Suite.
- src/native_cli.s: Bei fehlgeschlagenen CreateFileW-, WriteFile-,
  CloseHandle- und MoveFileExW-Aufrufen wird GetLastError unmittelbar
  gespeichert; Ausgabe nennt API, numerischen Win32-Code und Zielpfad.
  Ein erfolgreicher WriteFile ohne Fortschritt wird als ERROR_WRITE_FAULT
  mit eigenem Stagentext behandelt.
- Bei fehlgeschlagenem MoveFileExW wegen ERROR_ACCESS_DENIED (5),
  ERROR_SHARING_VIOLATION (32) oder ERROR_LOCK_VIOLATION (33) maximal
  fünf Wiederholungen mit Wartezeiten 50/100/200/400/800 ms per Sleep,
  insgesamt 1550 ms Wartezeit zusätzlich zur Zeit der API-Aufrufe.
  Andere Fehler scheitern sofort. ERROR_ACCESS_DENIED kann auch permanent
  sein; der Compiler ändert niemals Berechtigungen oder Schutzmaßnahmen.
- Bestehendes Ziel wird niemals vorzeitig gelöscht. Gleicher atomarer
  MoveFileExW-Pfad mit REPLACE_EXISTING | WRITE_THROUGH; keine alternative
  Veröffentlichung durch direktes Überschreiben des Ziels. Nur die eigene
  mit CREATE_NEW angelegte temporäre Datei darf bei Fehlern gelöscht werden.
  Scheitert Cleanup, wird der temporäre Pfad zusätzlich ausgegeben und
  der ursprüngliche Fehlercode erhalten.
- runtime/native_kernel32.def: Sleep nur als zusätzliche normale
  Host-Compiler-API. Keine Runtime-/Sprach-/IR-/Codegenerierungsänderung.
  GNU-Bootstrap weiterhin nur beim Compilerbau; normaler Compiler nativ.

## Einspielen

Dieses Patch-Archiv in das bestehende BitJS-0.0.23-Projektverzeichnis
entpacken, nicht in einen Unterordner, Überschreiben der betroffenen
Dateien bestätigen. Die gesetzte native Versionskennung dient zur
eindeutigen Kontrolle. Das ursprüngliche Release-ZIP bleibt historisch
unverändert. HOTFIX1-SHA256SUMS.txt beschreibt die neuen Patch-Dateien;
die alte SHA256SUMS.txt beschreibt nur den Originalstand vor dem Patch.

Windows CMD:

    tools\build-native.cmd
    bin\bitjs.exe --version
    tests\smoke-native.cmd

Erwartete Versionskennung: BitJS 0.0.23-typed-ir-hotfix1 (standalone backend).

Optionaler Entwickler-Test auf echtem Windows (PowerShell vorhanden,
keine Voraussetzung des Compilers oder des CMD-Smokes):

    powershell -NoProfile -File tests\windows-publish.ps1

Dieser hält ein vorhandenes Ziel geöffnet, prüft Failure/Win32-Code und
unveränderten Inhalt, gibt die Sperre frei und kompiliert erneut an den
gleichen Pfad. Er wurde hier nicht auf echtem Windows ausgeführt.
Falls ein Fehler erneut auftritt: vollständigen neuen Meldungstext mit
API, Win32-Code und Zielpfad senden. Keine Änderungen an AV, ACLs oder
Systemschutz erforderlich.

## Verifikation

Die nativen Assembly-Routinen wurden mit echten Fehlerpfaden im
Windows-API-Mock getestet. Der Mock emuliert die API-Rückgaben, aber
nicht den Windows-Kernel. Sieben neue Fälle: vorübergehende Sharing-,
Lock- und Access-Denied-Fehler, dauerhafte Sharing-/Access-Denied-Fehler,
nicht wiederholbarer Fehler, fehlendes Zielverzeichnis.
Der Mock überprüft auch die genaue Zahl von MoveFileExW-Aufrufen und
Sleep-Zeiten, den Originalcode nach Cleanup und unveränderte Zieldateien.
Statischer CMD-Guard prüft jetzt anhand beider expandierter Schleifenpfade
eindeutige Zieldateinamen, einschließlich Negativtest des alten Skripts.
Die reale Windows-Abnahme bleibt erforderlich.

Ergebnis: 869 Testläufe (766 native O0/O1, 25 Backend, 9 Typed IR,
24 Module, 42 Windows-Mocks, 3 CMD-Guards), 861 bestanden, 8
plattformbedingte Skips, 0 Fehler. Linux-Smoke mit leerem Compiler-PATH
bestanden. 132/132 vollständige ELF- und PE-Ausgaben byteidentisch
gegenüber dem ursprünglichen 0.0.23. Damit kein Codegenerierungs- oder
Programmperformance-Umbau in dieser Korrektur.
