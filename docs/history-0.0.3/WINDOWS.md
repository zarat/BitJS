# Windows-Build und Validierungsplan – 0.0.3-toolchain

## Ausgangslage

Ein dokumentierter Windows-Selbsttest des Anwenders für 0.0.2 zeigte erfolgreiche Kompilation und Ausgabe. In einem ersten Versuch war die temporäre Ausgabedatei mit WinError 32 gesperrt; ein weiterer Versuch funktionierte. UTF-8-Symbole wurden nach `chcp 65001` richtig angezeigt. Das sind Beobachtungen des Anwenders, kein vollständiger Windows-Testlauf. Apex One hatte in einer separaten Beobachtung für demo-windows.exe und ownership-windows.exe die Erkennung Cryp_Xin1 gemeldet. Die Ursache und eine mögliche Fehlklassifikation sind nicht unabhängig geklärt.

Dieses Release ist ein Quellcode-Archiv. Es enthält keine vorkompilierten Programme. Die neue PE-Toolchain dient der technischen Standardisierung; sie ist keine nachgewiesene Lösung der Erkennung. Die Sicherung eines Projektes oder Signierung würde allein keine Unbedenklichkeit beweisen. Bei einem Fund die Unternehmens-IT/Sicherheitsstelle einbeziehen; nicht eigenmächtig ausführen oder Schutzmaßnahmen umgehen.

## Voraussetzungen und Installation (CMD)

1. Native x64-Python-Installation (mind. 3.10).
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
   py -3 --version
   ```
   GNU ld muss i386pep unterstützen; keine Verwechslung mit MSVC link.exe oder 32-Bit-Binutils.
4. Kompiler lokal aus dem Assembly-Quellcode bauen:
   ```bat
   py -3 tools\build.py --target windows-x86_64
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

GetConsoleMode prüft das stdout-/stderr-Handle. Bei Erfolg schreibt die Runtime UTF-16 mit WriteConsoleW: UTF-8 wird in maximal 512 Byte großen, an Skalargrenzen geschnittenen Blöcken mittels MultiByteToWideChar (CP_UTF8, MB_ERR_INVALID_CHARS) konvertiert. Teilwrites werden weitergeführt. Bei Datei-/Pipe-Handles bleibt WriteFile mit unveränderten UTF-8-Bytes aktiv. Kein globaler Codepage-Wechsel, kein Terminal-spezifischer Objekttyp. Das tatsächliche Terminalverhalten wurde für 0.0.3 noch nicht auf Windows geprüft.

Direkte und umgeleitete Ausgabe vergleichen:

```bat
console.exe
console.exe > console.txt
py -3 -c "from pathlib import Path; print(Path('console.txt').read_bytes().decode('utf-8'))"
```

Der letzte Python-Befehl liest die Bytes als UTF-8; die Darstellung von Python selbst hängt vom verwendeten Terminal ab. Der direkte BitJS-Konsolenpfad ist davon unabhängig. Nicht jedes Pseudoterminal liefert ein echtes Console-Handle.

## Sharing violation / WinError 32 oder 33

Der Build schreibt zunächst temporäre Assembly-, Objekt- und Linkartefakte in ein Unterverzeichnis am Zielpfad und versucht erst am Ende, die Zieldatei atomar zu ersetzen. Wenn die Datei durch einen anderen Prozess offen gehalten wird, gibt es jetzt einen erklärenden Fehler. Eine laufende Programm-Instanz beenden, Protokolle prüfen und ggf. IT kontaktieren. Die Ausgabedatei nicht durch Schutzumgehung erzwingen. Es gibt keinen automatischen Wiederholungs-/Umgehungsmechanismus für Dateisperren.

## Toolchain

- Windows: GNU as erzeugt standardmäßig COFF auf einer passenden MinGW/UCRT64-Toolchain; GNU ld -m i386pep linkt eine reguläre PE32+-Console-Anwendung.
- Linux Cross: GNU as kann ELF-Objekte liefern; in der hier getesteten GNU-Binutils-2.44-Umgebung kann GNU ld i386pep diese zu PE-Images linken. Andere GNU-Binutils-Builds können abweichen; dann MinGW-Cross-Binutils verwenden.
- Importbibliothek aus runtime/kernel32.def: dlltool, wenn verfügbar; sonst erzeugt GNU ld aus einer temporären, nicht ausgeführten Exportnamen-Datei ein Importarchiv. Die temporäre DLL wird weder geladen noch verteilt. Die finalen Exporte werden aus der **System-KERNEL32.dll** aufgelöst. Die Testprüfung liest die tatsächlichen PE-Importdeskriptoren und bestätigt die API-Namen.
- Konfigurationsvariablen: BITJS_AS, BITJS_LD, BITJS_DLLTOOL, optional BITJS_WINDOWS_IMPORT_LIB (Pfad zu passender x64-KERNEL32-Importbibliothek); BITJS_ELF_AS und BITJS_ELF_LD für ELF.
- Compiler, Runtime und Programme benötigen keine C-Runtime. Die interne BitJS-ABI ist nicht die öffentliche Microsoft-x64-ABI.

## Abnahmetests auf Windows (noch offen)

```bat
py -3 tests\test_bitjs.py
```

Die Suite prüft sowohl native Programme als auch Byte-Ausgabe, negative Diagnosen und PE-Importe. Für Linux-Cross-Tests vom Windows-Host wird zusätzlich eine passende ELF-Toolchain benötigt; ohne diese werden Cross-Tests übersprungen. Konsoleninteraktion (direkte sichtbare Ausgabe, mehrere UTF-8-Grenzfälle) ist zusätzlich manuell zu prüfen. Bei Auftreten von Security-Meldungen den Lauf nach lokaler Richtlinie abbrechen.

Status im Release: Linux-Ausführung bestanden, PE-Cross-Build/Struktur und mock-basierte Aufrufprüfung bestanden, Windows-Loader/-Runtime und Windows-Host-Binutils-Pfad nicht tatsächlich ausgeführt. Keine Sicherheits- oder Kompatibilitätszertifizierung.

## API-Referenzen

- Microsoft Learn: [WriteConsole](https://learn.microsoft.com/windows/console/writeconsole)
- Microsoft Learn: [GetConsoleMode](https://learn.microsoft.com/windows/console/getconsolemode)
- Microsoft Learn: [MultiByteToWideChar](https://learn.microsoft.com/windows/win32/api/stringapiset/nf-stringapiset-multibytetowidechar)
- Microsoft Learn: [x64 calling convention](https://learn.microsoft.com/cpp/build/x64-calling-convention)
