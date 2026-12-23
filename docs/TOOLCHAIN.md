# Toolchain 0.0.14-oop-access-static

| Vorgang | Linux x86-64 | Windows x64 | Externe Werkzeuge? |
|---|---|---|---|
| Fertigen Compiler starten | bitjs | bitjs.exe | Nein (OS) |
| BitJS → ELF64/PE32+ | direkt im Executable | direkt im Executable | Nein |
| Fertiges Programm starten | ELF64 | PE32+ | Nein (OS) |
| Compiler selbst aus Assembly neu bauen | tools/build-native.sh | tools/build-native.cmd | GNU Binutils einmalig; Shell/CMD |
| Runtime-Templates regenerieren | tools/refresh-native-templates.sh | Linux-Bootstrap benötigt | GNU Binutils, Shellwerkzeuge |
| Vollständige Regression | tests/test_bitjs.py usw. | optional | Python nur Testwerkzeug |
| Legacy -S/-c | bitjs-legacy | bitjs-legacy.cmd | GNU Binutils |

Normale Programmkompilierung: keine Python-, GNU as/ld/dlltool-, Shell- oder Runtime-Datei-Abhängigkeit. Das OS-Executable enthält den Parser, Opcode-Encoder, ELF-/PE-Image-Erzeuger und Runtime-Templates. Es startet keine Prozesse. Beide Targets verfügbar.

Linux-Quellbootstrap GNU as/ld mit ELF und i386pep, ggf. BITJS_ELF_AS/LD, BITJS_AS/LD, BITJS_DLLTOOL, BITJS_WINDOWS_IMPORT_LIB; für den Compiler muss letztere alle Funktionen aus native_kernel32.def enthalten. Standard-Importbibliothek wird automatisch erzeugt. Windows-Bootstrap GNU MinGW/UCRT64 as/ld/dlltool und textuelle Template-Momentaufnahme; Windows-Ausführung noch zu prüfen.

CLI: --target TARGET, --target=TARGET, -o OUTPUT, -O0/-O 0, -O1/-O 1 (Standard), --version, --help/-h, --emit-ir. -S/-c ausdrücklich nur Legacy. Neue Version verwendet keine automatische Core-Cache-Orchestrierung. Alte Dateien nicht in das neue Verzeichnis mischen.

Beispiele, Commands und Downloadpakete: README.md. Architekturspezifikation: NATIVE-BACKEND.md. 0.0.7 vom Anwender auf Linux/Windows als funktionierend bestätigt; 0.0.8-Funktion bestätigt; 0.0.13 vom Anwender unter Windows getestet und als funktionierend bestätigt; reale Abnahme 0.0.14 offen.

## 0.0.30

Linux-Quellbootstrap verwendet zusätzlich GNU nm und objdump aus
dem bestehenden Binutils-Paket sowie AWK zur Erstellung des
Relokationsmanifests. Windows CMD verwendet den geprüften Textsnapshot,
as, ld, dlltool wie zuvor. Der normale eigenständige Compiler benötigt
keines dieser Buildwerkzeuge. Kein Python im Bootstrap oder im Betrieb.
