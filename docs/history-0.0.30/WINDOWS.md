# Windows-Build und Validierungsplan – 0.0.14-oop-access-static

## Ausgangslage

Ein dokumentierter Windows-Selbsttest des Anwenders für 0.0.2 zeigte erfolgreiche Kompilation und Ausgabe. In einem ersten Versuch war die temporäre Ausgabedatei mit WinError 32 gesperrt; ein weiterer Versuch funktionierte. UTF-8-Symbole wurden nach `chcp 65001` richtig angezeigt. Das sind Beobachtungen des Anwenders, kein vollständiger Windows-Testlauf. Apex One hatte in einer separaten Beobachtung für demo-windows.exe und ownership-windows.exe die Erkennung Cryp_Xin1 gemeldet. Die Ursache und eine mögliche Fehlklassifikation sind nicht unabhängig geklärt.

Das Quellcode-Archiv enthält keine ausführbaren Programmdateien. Ein separates Binärarchiv enthält die nativen Compilerdateien für die direkte Nutzung; die Quellcodeprüfung und der lokale Bootstrap bleiben möglich. Die neue PE-Toolchain dient der technischen Standardisierung; sie ist keine nachgewiesene Lösung der Erkennung. Die Sicherung eines Projektes oder Signierung würde allein keine Unbedenklichkeit beweisen. Bei einem Fund die Unternehmens-IT/Sicherheitsstelle einbeziehen; nicht eigenmächtig ausführen oder Schutzmaßnahmen umgehen.

## Anwenderbefund und Hotfix

0.0.6: Compiler-Build und --version auf Windows erfolgreich, erzeugtes hello.exe vom Loader abgelehnt. In der PE-Datei wurde eine nicht adjazente Usersektion festgestellt (.idata RVA 0x113000, .bjs RVA 0x400000). 0.0.7 platziert .bjs bei RVA 0x114000; dies korrigiert einen konkreten PE-Spezifikationsverstoß. Der Anwender hat am 20.12.2026 die Grundfunktion von 0.0.7 auf Linux und Windows bestätigt. Der genaue Umfang der getesteten Programme ist nicht angegeben.

Nach Quellcode-Update: tools\build-native.cmd, bin\bitjs.exe --version (0.0.14-oop-access-static), bin\bitjs.exe examples\hello.bjs -o hello-fixed.exe, hello-fixed.exe. Weitere Prüfung: tests\smoke-native.cmd. Bei Fehler objdump -f hello-fixed.exe und objdump -h hello-fixed.exe ausführen und die Ausgabe übermitteln.

## Eigenständiger Compiler (CMD)

Aus dem separaten Binärarchiv bitjs.exe und Beispiele in ein neues Verzeichnis nach lokaler Freigabe entpacken.

```bat
bitjs.exe --version
bitjs.exe examples\hello.bjs -o hello.exe
hello.exe
bitjs.exe examples\input.bjs -o input.exe
input.exe
```
Kein Python, kein as/ld/dlltool, kein CMD-Skript, kein WSL für normales Kompilieren. CMD ist hier nur das interaktive Terminal zum Starten des Executables.

Optionaler einmaliger Quellbootstrap:
```bat
set "PATH=C:\msys64\ucrt64\bin;%PATH%"
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\hello.bjs -o hello.exe
```
GNU UCRT64 x64-Binutils erforderlich, Runtime-Templates als reproduzierbare textuelle Momentaufnahme mitgeliefert. Windows-COFF-Bootstrap von 0.0.6 mit MinGW64 Binutils 2.45.1 vom Anwender erfolgreich durchgeführt; 0.0.7-Grundfunktion bestätigt; 0.0.8-Funktion bestätigt, 0.0.9 erneut zu prüfen. Linux-Quellbootstrap erzeugt beide Compiler aus Assembly und erstellt die Templates frisch. Siehe NATIVE-BACKEND.md.

## Unicode und Umleitungen

GetConsoleMode prüft das stdout-/stderr-Handle. Bei Erfolg schreibt die Runtime UTF-16 mit WriteConsoleW: UTF-8 wird in maximal 512 Byte großen, an Skalargrenzen geschnittenen Blöcken mittels MultiByteToWideChar (CP_UTF8, MB_ERR_INVALID_CHARS) konvertiert. Teilwrites werden weitergeführt. Bei Datei-/Pipe-Handles bleibt WriteFile mit unveränderten UTF-8-Bytes aktiv. Kein globaler Codepage-Wechsel, kein Terminal-spezifischer Objekttyp. Das tatsächliche Terminalverhalten wurde für 0.0.6 noch nicht auf Windows geprüft.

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
bitjs.exe examples\input.bjs -o input.exe
input.exe
input.exe < examples\INPUT-0.0.4.txt
bitjs.exe examples\input-lines.bjs -o input-lines.exe
input-lines.exe < examples\INPUT-LINES-0.0.4.txt
```

Python, GNU Binutils und Shellskripte sind im regulären bitjs.exe-Pfad nicht erforderlich. Eingabedateien müssen UTF-8 sein; Windows-CMD-Umleitungen übernehmen Datei-Bytes ohne Re-Encoding. Bei anderen Shells Encoding ihrer Pipeline prüfen. Erwartete Ausgaben: examples/EXPECTED-0.0.4.txt. Die Linux-Mockprüfung ist keine reale Windows-API-/Konsolenprüfung. Weitere Regeln: EINGABE.md.

## Sharing violation / WinError 32 oder 33

Der Build schreibt zunächst temporäre Assembly-, Objekt- und Linkartefakte in ein Unterverzeichnis am Zielpfad und versucht erst am Ende, mit MoveFileExW die Zieldatei zu ersetzen. Ein Fehler während der vorherigen Compile-/Link-Phasen lässt alte Ausgabe unverändert; tatsächliche Windows-Dateisperren und Austauschsemantik sind noch nicht verifiziert. Eine laufende Programm-Instanz beenden, Protokolle prüfen und ggf. IT kontaktieren. Die Ausgabedatei nicht durch Schutzumgehung erzwingen. Es gibt keinen automatischen Wiederholungs-/Umgehungsmechanismus für Dateisperren.

## Toolchain

- Windows: GNU as erzeugt standardmäßig COFF auf einer passenden MinGW/UCRT64-Toolchain; GNU ld -m i386pep linkt eine reguläre PE32+-Console-Anwendung.
- Linux Cross: GNU as kann ELF-Objekte liefern; in der hier getesteten GNU-Binutils-2.44-Umgebung kann GNU ld i386pep diese zu PE-Images linken. Andere GNU-Binutils-Builds können abweichen; dann MinGW-Cross-Binutils verwenden.
- Importbibliothek aus runtime/kernel32.def: dlltool unter Windows; unter Linux falls dlltool fehlt, erzeugt GNU ld aus einer temporären, nicht ausgeführten Exportnamen-Datei ein Importarchiv. Die temporäre DLL wird weder geladen noch verteilt. Die finalen Exporte werden aus der **System-KERNEL32.dll** aufgelöst. Die Testprüfung liest die tatsächlichen PE-Importdeskriptoren und bestätigt die API-Namen.
- Konfigurationsvariablen: BITJS_AS, BITJS_LD, BITJS_DLLTOOL, optional BITJS_WINDOWS_IMPORT_LIB (Pfad zu passender x64-KERNEL32-Importbibliothek); BITJS_ELF_AS und BITJS_ELF_LD für ELF, zusätzlich BITJS_ELF_OBJDUMP für -c unter Windows.
- Compiler, Runtime und Programme benötigen keine C-Runtime. Die interne BitJS-ABI ist nicht die öffentliche Microsoft-x64-ABI.

## Abnahmetests auf Windows (noch offen)

```bat
set BITJS_TEST_NATIVE=1
python tests\test_bitjs.py
python tests\test_native_backend.py
```

Der optionale Python-Test prüft sowohl native Programme als auch Byte-Ausgabe, negative Diagnosen und PE-Importe. Für Linux-Cross-Tests vom Windows-Host wird zusätzlich eine passende ELF-Toolchain benötigt; ohne diese werden Cross-Tests übersprungen. Konsoleninteraktion (direkte sichtbare Ausgabe, mehrere UTF-8-Grenzfälle) ist zusätzlich manuell zu prüfen. Bei Auftreten von Security-Meldungen den Lauf nach lokaler Richtlinie abbrechen.

Status im Release: Linux-Ausführung bestanden, PE-Cross-Build/Struktur und mock-basierte Aufrufprüfung bestanden, Windows-Loader/-Runtime und Windows-Host-Binutils-Pfad der neuen 0.0.14 hier nicht tatsächlich ausgeführt. Windows-native CLI-API-Mock auf Linux (Pfad mit Leerzeichen, Handle-I/O, ABI-Ausrichtung) bestanden, ersetzt keine echte Windows-Abnahme. Keine Sicherheits- oder Kompatibilitätszertifizierung.

## API-Referenzen

- Microsoft Learn: [WriteConsole](https://learn.microsoft.com/windows/console/writeconsole)
- Microsoft Learn: [GetConsoleMode](https://learn.microsoft.com/windows/console/getconsolemode)
- Microsoft Learn: [MultiByteToWideChar](https://learn.microsoft.com/windows/win32/api/stringapiset/nf-stringapiset-multibytetowidechar)
- Microsoft Learn: [x64 calling convention](https://learn.microsoft.com/cpp/build/x64-calling-convention)

- Microsoft Learn: [ReadConsole](https://learn.microsoft.com/windows/console/readconsole)
- Microsoft Learn: [WideCharToMultiByte](https://learn.microsoft.com/windows/win32/api/stringapiset/nf-stringapiset-widechartomultibyte)

0.0.8: tests\smoke-native.cmd prüft zusätzlich Arrays einschließlich COW/String/u128. Win64-Heap-Mock auf Linux prüft VirtualAlloc/VirtualFree-ABI und Allokationsbilanz.

0.0.9: tests\smoke-native.cmd prüft zusätzlich dynamische Arrays und Unicode-Split; neuer Host-/Heap-Mock für diese Features bestanden. Anwenderbestätigung 0.0.8 vorhanden, realer Lauf 0.0.9 noch offen.

0.0.10: tests\smoke-native.cmd prüft zusätzlich examples\records.bjs bytegenau gegen EXPECTED-RECORDS.txt. Drei neue Mocktests für Struct/Enum-Compilerhost, WINDOWS=1 Runtime und PE-Snapshot-Vergleich bestanden. Realer Windows-Lauf weiterhin offen.

0.0.11: Smoke-Test erweitert um aggregates.bjs/EXPECTED-AGGREGATES.txt; drei zusätzliche Windows-Host-/Runtime-Mocks; realer Windows-Lauf offen.

0.0.12: Smoke-Test erweitert um examples/classes.bjs und EXPECTED-CLASSES.txt, drei zusätzliche Windows-Host-/Runtime-ABI-Mocks. Testen aus Projektwurzel: tools\build-native.cmd, bin\bitjs.exe examples\classes.bjs -o classes.exe, classes.exe, tests\smoke-native.cmd. Reale Windows-Ausführung nicht in dieser Linux-Prüfumgebung erfolgt.

0.0.13: Zusätzlich examples\scaling.bjs und EXPECTED-SCALING.txt im Smoke-Test. Der Quellbootstrap bindet src\memory.s und runtime\heap.s ein, aktualisierte Snapshot-Templates verwenden die verbreiterten Deskriptoren. Test in CMD: bin\bitjs.exe examples\scaling.bjs -o scaling.exe, scaling.exe. Win64-Host-Mock über >1 MiB PE-Ausgabe bestanden; reale Windows-Ausführung weiterhin offen.

0.0.14: Anwender bestätigt reale Windows-Ausführung des Vorgängerreleases 0.0.13 (20.12.2026). Neuer Win64-Mock für statische Feld-Lifetime und Bytegleichheit des Cross-PE, plus negativer Zugriffstest. Reale Abnahme 0.0.14: tools\build-native.cmd, bin\bitjs.exe examples\oop-access-static.bjs -o oop.exe, oop.exe, tests\smoke-native.cmd.

## 0.0.25 – Anwenderbestätigung und Cleanup

0.0.24 Build und vollständiger CMD-Smoke, O0/O1-Folding-Programm sowie
Linux/WSL-Smoke wurden vom Anwender bestätigt. Die einmalige Cleanup-Warnung
trat nach bestandenen Tests auf. 0.0.25 prüft nach rd die tatsächliche
Existenz des eindeutigen Testverzeichnisses und versucht die Entfernung
höchstens dreimal. Beständige Sperren bleiben als Warnung sichtbar.
Kein Eingriff in Sicherheitssoftware. Die Publisher-Sicherungen aus
0.0.23-hotfix1 bleiben unverändert. 0.0.25 auf echtem Windows vom Anwender per vollständigem Smoke bestätigt.

## 0.0.26

Native PE-Ausgabe und Win64-Host/Runtime-Mocks; echte Windows-Abnahme offen. Smoke führt das neue Scalar-Beispiel unter O0/O1 mit getrennten Namen aus. Der frühere Apex-One-Befund bleibt unabhängig von funktionalen Tests offen, keine Umgehung.

## 0.0.27

Neue XMM-Homes sichern die vollen 128 Bit; Windows-Host-/Runtime-Mocks und PE-Encoder-Prüfungen. Echter Windows-Lauf offen. CMD-Suite vergleicht neue eindeutige O0/O1-Ausgaben. Kein AV-Workaround.


## 0.0.28

Anwender: 0.0.27 Windows/WSL-Build und Smoke, XMM-O0/O1 erfolgreich.
0.0.28 nutzt R8 nur in der internen BitJS-Aufrufkonvention; OS-ABI,
Runtime-Imports, Win64-Stack-/Shadow-Space-Regeln bleiben unverändert.
PE-Cross-Build und Windows-API-Mocks sind Entwicklerprüfungen, keine
echte Windows-Abnahme. Neue CMD-Smoke-Dateien je O-Stufe eindeutig.
Der frühere Securitybefund ist separat und keine Sicherheitsfreigabe.

## 0.0.29

Anwender bestätigt 0.0.28-Build, Smoke und Call-O0/O1 auf echtem Windows
und WSL. Vier neue Runtime-Profile im reproduzierbaren
`runtime/native_templates.inc`-Snapshot; Windows-Quellbootstrap unverändert.
Smoke kompiliert und vergleicht nun alle vier Profile mit beiden O-Stufen
und prüft die kleinere Skalar-EXE. Echte Windows-Ausführung von 0.0.29
bleibt offen. Tests belegen keine Freigabe durch Endpoint-Security.

## 0.0.30

Anwender hat 0.0.29-Build/Smoke/Größenvergleich exakt bestätigt. Windows-
Bootstrap verwendet ab 0.0.30 zwei vollständige Templates mit
Relokationsmanifesten im Snapshot. Native O1 baut das Importverzeichnis
und ILT/IAT selektiv neu, Windows-ABI unverändert. Actual-PE-Win64-Mock
unter Linux zusätzlich zur statischen Strukturprüfung. Echter
Windows-Loader-Lauf von 0.0.30 steht noch aus. Keine AV-Freigabe.
