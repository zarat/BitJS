# Toolchain 0.0.5-no-python

## Was genau ist unabhängig?

| Vorgang | Linux x86-64 | Windows x64 | Python |
|---|---|---|---|
| Compiler bauen | tools/build.sh, GNU as/ld, Shell/Coreutils | tools\build.cmd, GNU as/ld/dlltool, CMD | Nein |
| BitJS übersetzen | ./bitjs, nativer ELF-Kern, GNU as/ld | bitjs.cmd, nativer PE-Kern, GNU as/ld/dlltool | Nein |
| -S (vollständige ASM-Quelle) | Shell + Kern | CMD + Kern | Nein |
| Programm ausführen | Linux-Kernel | Windows-Kernel/System-KERNEL32 | Nein |
| Smoke-Test | tests/smoke.sh | tests\smoke.cmd | Nein |
| Vollständige Regression / Datenpflege | tests/test_bitjs.py, tests/generate_unicode.py | dieselben optionalen Entwicklungswerkzeuge | Nur dafür |

Erforderlich ist noch ein externer Assembler/Linker. Die Shellskripte sind Driver, nicht der Compilerkern. Eine komplett selbstenthaltene einzelne bitjs.exe wird noch nicht geliefert. Das ist ausdrücklich keine Self-Hosting-Freigabe. Die Entfernung einer Python-Abhängigkeit entspricht nicht der Entfernung aller Build-Abhängigkeiten.

## Linux

```sh
chmod +x bitjs tools/*.sh tests/smoke.sh
./tools/build.sh --target linux-x86_64
./bitjs examples/input.bjs -o input
./input < examples/INPUT-0.0.4.txt
./tests/smoke.sh
```

Der Driver benötigt /bin/sh, uname, dirname, cat, sha256sum, mktemp, mkdir, rm, mv, chmod, realpath und für -c od/tr. (Smoke zusätzlich cmp.) GNU Coreutils wird vorausgesetzt. Passende GNU-Binutils im PATH, alternativ BITJS_ELF_AS/LD. Cross PE: BITJS_AS/LD, optional dlltool bzw. BITJS_WINDOWS_IMPORT_LIB; GNU ld i386pep im getesteten Linux-Host. Linux-Build default all, unter Windows default Windows-Target.

## Windows CMD

```bat
set "PATH=C:\msys64\ucrt64\bin;%PATH%"
tools\build.cmd --target windows-x86_64
bitjs.cmd examples\input.bjs -o input.exe
input.exe < examples\INPUT-0.0.4.txt
tests\smoke.cmd
```

GNU x64-Binutils aus MSYS2 UCRT64; CMD-Builtins übernehmen Argumente, temporäre Ordner, Dateien und Cache. Windows benötigt dlltool oder BITJS_WINDOWS_IMPORT_LIB. Für Cross ELF passende ELF-as/ld/objdump konfigurieren. Natives Windows wurde nicht in dieser Umgebung ausgeführt. Siehe WINDOWS.md. Meldungen des Virenschutzes sind nicht als Fehlalarm bestätigt; keine Schutzumgehung.

## Native Quellvalidierung

Der Compiler liest Rohbytes über seine OS-Schicht, prüft max. 256 KiB und durchläuft danach vor dem Lexer alle UTF-8-Skalare. Ungültige Lead-/Continuation-Bytes, Overlong-Codierungen, U+D800..U+DFFF, Werte über U+10FFFF und abgeschnittene Sequenzen werden abgelehnt. Eingebettetes NUL ist verboten. Der erste fehlerhafte Skalar wird mit Zeile und Byte-Spalte gemeldet. Die Scanner- und Parsersemantik bleibt unverändert. BOM-Regel unverändert (kein Strip im Driver).

## Cache / Fehler

Linux: SHA-256 über zusammengefügte Compilerquelle, Importdefinition und Shell-Buildskripte. Windows: Bytevergleich (fc /b) der zusammengefügten Quellen, Importdefinition und CMD-Driver. Bei fehlendem Marker oder geändertem Inhalt wird neu gebaut. Bei explizitem build immer Neubau. Kein Marker ist ein Signatur- oder Vertrauensnachweis. Ausgaben werden in temporären Unterverzeichnissen vorbereitet. Vor Veröffentlichung auftretende Fehler erhalten eine alte Ausgabe. Linux prüft auch Hardlink-/Symlink-Aliase zum Quellpfad; CMD prüft die normalisierte vollqualifizierte Schreibweise, keine vollständige Dateiidentitätsprüfung. Ein gesperrtes Ziel nicht erzwingen. Native Windows-Cache-/Lock- und Pfadtests stehen aus.

## Nächste Schritte

1. Windows-Treiber auf einem echten Windows-x64-Host abnehmen (inkl. Dateipfade mit Leerzeichen, I/O, Cache, Lock, negative Diagnosen).
2. Nativen CLI-Driver als Assembly-Executable bauen: argv, Dateien, Target, Diagnose und Prozessstart.
3. ABI-/IR-/Objektwriter-Meilensteine; eigene ELF-/COFF-/PE-Erzeugung und Linker als eigenständige Entwicklung.
