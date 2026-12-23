# Entwicklungsprotokoll 0.0.7-pe-layout – 20.12.2026

**Windows-Anwendertest:** MinGW64 GNU Binutils 2.45.1, x86_64-w64-mingw32, i386pep/i386pe. tools/build-native.cmd meldete erfolgreichen Bau; bin/bitjs.exe --version meldete 0.0.6-native. Kompilation von examples/hello.bjs erzeugte hello.exe, aber Start wurde mit „Diese App kann auf dem PC nicht ausgeführt werden“ abgelehnt. Der Build des Compilers selbst ist damit auf diesem Windows-Host bestätigt, nicht das erzeugte Programm.

**Konkreter Befund:** 0.0.6-PE hatte .idata bei RVA 0x113000 mit VirtualSize 0x204; nächste erlaubte RVA ist ab 0x114000. .bjs stand bei RVA 0x400000. Microsoft PE/COFF fordert aufsteigende, unmittelbar benachbarte, ausgerichtete Image-Sektionen (siehe https://learn.microsoft.com/en-us/windows/win32/debug/pe-format#section-table-section-headers). Das ist ein belegter Formatfehler im ausgelieferten Image, eine plausible Ursache der Loader-Ablehnung, nicht die endgültig bestätigte einzige Ursache.

**Korrektur:** dynamisch ermittelte nächste RVA im Linux-Template-Bootstrap, Relink; natives Validieren des PE-Headers, Raw-Ranges und Sektionsadjazenz; user-RVA aus Template statt hardcodierter Konstante; SizeOfImage anhand realer RVA. Windows-Template-Momentaufnahme neu erzeugt. Start-to-main-Rel32 und Größe über mehrere Seiten geprüft. Windows-Host-Mocks verwenden nun dieselbe textuelle Momentaufnahme wie COFF-Bootstrap; Standardtarget Windows liefert bytegleiches PE zum Linux-Cross-Compiler. Neuer Windows-Smoke-Test ohne Python. Keine neuen BitJS-Sprachfeatures.

**Prüfung:** 212/216 native Regressionen, 9/9 Standalone-Tests, 2/2 Windows-Host-Mocks, 215/216 Legacy-Regressionen. Der reale Windows-Loader-Test nach dem Fix steht aus. Keine Antivirus-Freigabe.

Die 0.0.6-Dokumentation ist in docs/history-0.0.6 erhalten.
