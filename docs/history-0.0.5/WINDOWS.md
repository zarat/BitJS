# Windows-Build und Validierungsplan – 0.0.5-no-python

## Ausgangslage

Ein dokumentierter Windows-Selbsttest des Anwenders für 0.0.2 zeigte erfolgreiche Kompilation und Ausgabe. In einem ersten Versuch war die temporäre Ausgabedatei mit WinError 32 gesperrt; ein weiterer Versuch funktionierte. UTF-8-Symbole wurden nach `chcp 65001` richtig angezeigt. Das sind Beobachtungen des Anwenders, kein vollständiger Windows-Testlauf. Apex One hatte in einer separaten Beobachtung für demo-windows.exe und ownership-windows.exe die Erkennung Cryp_Xin1 gemeldet. Die Ursache und eine mögliche Fehlklassifikation sind nicht unabhängig geklärt.

Dieses Release ist ein Quellcode-Archiv. Es enthält keine vorkompilierten Programme. Die neue PE-Toolchain dient der technischen Standardisierung; sie ist keine nachgewiesene Lösung der Erkennung. Die Sicherung eines Projektes oder Signierung würde allein keine Unbedenklichkeit beweisen. Bei einem Fund die Unternehmens-IT/Sicherheitsstelle einbeziehen; nicht eigenmächtig ausführen oder Schutzmaßnahmen umgehen.

## Voraussetzungen und Installation (CMD)

1. Keine Python-Installation erforderlich. CMD ist der Driver.
2. MSYS2 UCRT64 mit GNU Binutils. Im UCRT64-Terminal:
   ```sh
   pacman -S mingw-w64-ucrt-x86_64-binutils
   ```
3. In CMD (Beispielpfade anpassen):
   ```bat
   set "PATH=C:\msys64\ucrt64\bin;%PATH%"
   cd C:\chroot\bitjs
   where as
   where ld
   where dlltool
   as --version
   ld -V
   ```
   GNU ld muss i386pep unterstützen; keine Verwechslung mit MSVC link.exe oder 32-Bit-Binutils.
4. Kompiler lokal aus dem Assembly-Quellcode bauen:
   ```bat
   tools\build.cmd --target windows-x86_64
   bitjs.cmd --version
   ```
5. Nach Freigabe durch die lokale Sicherheitsrichtlinie:
   ```bat
   bitjs.cmd examples\wide.bjs -o wide.exe
   wide.exe
   bitjs.cmd examples\operators.bjs -o operators.exe
   operators.exe
   bitjs.cmd examples\console.bjs -o console.exe
   console.exe
   ```
   Erwartete Ausgaben: examples/EXPECTED-0.0.3.txt. Bei einer fehlenden Schrift oder grauen Kästchen ist die Darstellung vom Terminal und Font abhängig, unabhängig von korrekter Unicode-Übertragung.

## Unicode und Umleitungen

GetConsoleMode prüft das stdout-/stderr-Handle. Bei Erfolg schreibt die Runtime UTF-16 mit WriteConsoleW: UTF-8 wird in maximal 512 Byte großen, an Skalargrenzen geschnittenen Blöcken mittels MultiByteToWideChar (CP_UTF8, MB_ERR_INVALID_CHARS) konvertiert. Teilwrites werden weitergeführt. Bei Datei-/Pipe-Handles bleibt WriteFile mit unveränderten UTF-8-Bytes aktiv. Kein globaler Codepage-Wechsel, kein Terminal-spezifischer Objekttyp. Das tatsächliche Terminalverhalten wurde für 0.0.5 noch nicht auf Windows geprüft.

Direkte und umgeleitete Ausgabe vergleichen:

```bat
console.exe
console.exe > console.txt
notepad console.txt
```

Im Editor UTF-8 als Encoding verwenden. Der direkte BitJS-Konsolenpfad ist davon unabhängig. Nicht jedes Pseudoterminal liefert ein echtes Console-Handle.

## Native Unicode-Eingabe (0.0.4)

GetConsoleMode unterscheidet stdin-Konsolen von Datei-/Pipe-Handles. Auf echten Konsolen ReadConsoleW (UTF-16), blockweise WideCharToMultiByte mit CP_UTF8 und WC_ERR_INVALID_CHARS; High-Surrogat am Blockende wird in den nächsten Read übernommen. Für Datei/Pipe ReadFile liefert unveränderte UTF-8-Bytes. Keine Codepage-Umschaltung. readChar() liest einen Unicode-Skalar aus dem Strom (kein Keypress-Modus); Enter ist im normalen Console-Line-Mode erforderlich. Anfang eines Console-Read mit Ctrl+Z gilt als EOF. Diese echte Windows-Interaktion muss noch geprüft werden.

```bat
tools\build.cmd --target windows-x86_64
bitjs.cmd examples\input.bjs -o input.exe
input.exe
input.exe < examples\INPUT-0.0.4.txt
bitjs.cmd examples\input-lines.bjs -o input-lines.exe
input-lines.exe < examples\INPUT-LINES-0.0.4.txt
```

Python und py sind nicht erforderlich; bitjs.cmd enthält nur CMD-Befehle und Aufrufe des nativen Compilers und der GNU-Binutils. Eingabedateien müssen UTF-8 sein; Windows-CMD-Umleitungen übernehmen Datei-Bytes ohne Re-Encoding. Bei anderen Shells Encoding ihrer Pipeline prüfen. Erwartete Ausgaben: examples/EXPECTED-0.0.4.txt. Die Linux-Mockprüfung ist keine reale Windows-API-/Konsolenprüfung. Weitere Regeln: EINGABE.md.

## Sharing violation / WinError 32 oder 33

Der Build schreibt zunächst temporäre Assembly-, Objekt- und Linkartefakte in ein Unterverzeichnis am Zielpfad und versucht erst am Ende, mit move /Y die Zieldatei zu ersetzen. Ein Fehler während der vorherigen Compile-/Link-Phasen lässt alte Ausgabe unverändert; tatsächliche Windows-Dateisperren und Austauschsemantik sind noch nicht verifiziert. Eine laufende Programm-Instanz beenden, Protokolle prüfen und ggf. IT kontaktieren. Die Ausgabedatei nicht durch Schutzumgehung erzwingen. Es gibt keinen automatischen Wiederholungs-/Umgehungsmechanismus für Dateisperren.

## Toolchain

- Windows: GNU as erzeugt standardmäßig COFF auf einer passenden MinGW/UCRT64-Toolchain; GNU ld -m i386pep linkt eine reguläre PE32+-Console-Anwendung.
- Linux Cross: GNU as kann ELF-Objekte liefern; in der hier getesteten GNU-Binutils-2.44-Umgebung kann GNU ld i386pep diese zu PE-Images linken. Andere GNU-Binutils-Builds können abweichen; dann MinGW-Cross-Binutils verwenden.
- Importbibliothek aus runtime/kernel32.def: dlltool unter Windows; unter Linux falls dlltool fehlt, erzeugt GNU ld aus einer temporären, nicht ausgeführten Exportnamen-Datei ein Importarchiv. Die temporäre DLL wird weder geladen noch verteilt. Die finalen Exporte werden aus der **System-KERNEL32.dll** aufgelöst. Die Testprüfung liest die tatsächlichen PE-Importdeskriptoren und bestätigt die API-Namen.
- Konfigurationsvariablen: BITJS_AS, BITJS_LD, BITJS_DLLTOOL, optional BITJS_WINDOWS_IMPORT_LIB (Pfad zu passender x64-KERNEL32-Importbibliothek); BITJS_ELF_AS und BITJS_ELF_LD für ELF, zusätzlich BITJS_ELF_OBJDUMP für -c unter Windows.
- Compiler, Runtime und Programme benötigen keine C-Runtime. Die interne BitJS-ABI ist nicht die öffentliche Microsoft-x64-ABI.

## Abnahmetests auf Windows (noch offen)

```bat
tests\smoke.cmd
REM Optionaler ausführlicher Entwicklertest (Python nur dafür):
python tests\test_bitjs.py
```

Der optionale Python-Test prüft sowohl native Programme als auch Byte-Ausgabe, negative Diagnosen und PE-Importe. Für Linux-Cross-Tests vom Windows-Host wird zusätzlich eine passende ELF-Toolchain benötigt; ohne diese werden Cross-Tests übersprungen. Konsoleninteraktion (direkte sichtbare Ausgabe, mehrere UTF-8-Grenzfälle) ist zusätzlich manuell zu prüfen. Bei Auftreten von Security-Meldungen den Lauf nach lokaler Richtlinie abbrechen.

Status im Release: Linux-Ausführung bestanden, PE-Cross-Build/Struktur und mock-basierte Aufrufprüfung bestanden, Windows-Loader/-Runtime und Windows-Host-Binutils-Pfad nicht tatsächlich ausgeführt. Keine Sicherheits- oder Kompatibilitätszertifizierung.

## API-Referenzen

- Microsoft Learn: [WriteConsole](https://learn.microsoft.com/windows/console/writeconsole)
- Microsoft Learn: [GetConsoleMode](https://learn.microsoft.com/windows/console/getconsolemode)
- Microsoft Learn: [MultiByteToWideChar](https://learn.microsoft.com/windows/win32/api/stringapiset/nf-stringapiset-multibytetowidechar)
- Microsoft Learn: [x64 calling convention](https://learn.microsoft.com/cpp/build/x64-calling-convention)

- Microsoft Learn: [ReadConsole](https://learn.microsoft.com/windows/console/readconsole)
- Microsoft Learn: [WideCharToMultiByte](https://learn.microsoft.com/windows/win32/api/stringapiset/nf-stringapiset-widechartomultibyte)
