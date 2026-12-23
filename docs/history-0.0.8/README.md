# BitJS
**0.0.8-arrays · 20. Dezember 2026 · x86-64**

BitJS ist eine nativ kompilierte, statisch typisierte Systemsprache im Aufbau. Der Bootstrap-Compiler, der Kommandozeilentreiber, das x86-64-Backend und die Runtime sind handgeschriebenes Assembly. Version 0.0.6 führte den eigenständigen Compiler ein; 0.0.7 korrigierte dessen Windows-PE-Layout; 0.0.8 ergänzt typisierte Arrays mit Wertsemantik. Der eigenständige Compiler übernimmt die normale Übersetzung: Es liest .bjs, erzeugt Maschinencode, löst Sprünge und Referenzen auf und erzeugt direkt ELF64 oder PE32+. Kein Python, kein Assembler/Linker-Prozess, kein Shellskript, keine externe Runtime-Datei bei der Benutzung. Windows benutzt reguläre OS-APIs in KERNEL32; Linux direkte Syscalls.

## Sofort benutzen – eigenständige Compiler-Dateien

Das separate Binärarchiv enthält bitjs.exe (Windows x64) und bitjs (Linux x86-64) mit Beispielen. In ein neues Verzeichnis entpacken; keine alten Release-Dateien darüberkopieren.

Windows CMD:
```bat
bitjs.exe --version
bitjs.exe examples\hello.bjs -o hello.exe
hello.exe
bitjs.exe examples\input.bjs -o input.exe
input.exe
```

Linux:
```sh
chmod +x bitjs
./bitjs --version
./bitjs examples/hello.bjs -o hello
./hello
./bitjs examples/input.bjs -o input
./input < examples/INPUT-0.0.4.txt
```

Cross-Target:
```sh
./bitjs examples/wide.bjs --target windows-x86_64 -o wide.exe
./bitjs examples/wide.bjs --target linux-x86_64 -o wide
```

Der Compiler braucht keine zusätzlichen Dateien außer der gewünschten .bjs-Quelle. Er legt keine Assembly- oder Objektdateien an. Das Zielverzeichnis muss existieren. Ein temporärer Geschwisterpfad wird nur zur Veröffentlichung der fertigen Datei benutzt. Ausgabe-Programm ist eigenständig, abgesehen vom normalen Betriebssystem.

**PE-Hotfix:** 0.0.6 erzeugte ein Windows-Image mit einer nicht zulässigen RVA-Lücke vor .bjs. 0.0.7 platziert die Code-Sektion direkt hinter der Runtime, prüft die Adjazenz und validiert die Startup-Referenz. Anwenderscreenshot: Compiler aus Quellen gestartet, hello.exe vom Loader abgelehnt. Anwender bestätigt am 20.12.2026, dass 0.0.7 auf Linux und Windows funktioniert. Keine vollständige Windows-Testsuite vorliegend.

**Windows-Grenze:** Die PE-Binärdateien wurden unter Linux gebaut und strukturell geprüft. Die Windows-Host-API-Aufrufe wurden zusätzlich in einem Linux-Mock geprüft, die echten Windows-Loader-/Konsolen-/Dateisperrpfade dieser neuen Version aber nicht ausgeführt. Die Grundfunktion von 0.0.7 ist vom Anwender auf beiden Plattformen bestätigt. Eine frühere Apex-One-Erkennung von 0.0.2 wurde nicht unabhängig geklärt. Keine AV-Freigabe; lokale Sicherheitsrichtlinie beachten, ggf. mit IT aus Quellen prüfen. Weder Schutzabschaltung noch Ausnahmeregeln sind nötig oder empfohlen.

## Compiler selbst aus Quellen bauen (einmaliger Bootstrap)

Nur für den Bau des Compiler-Executables aus handgeschriebenem Assembly sind GNU Binutils und Shellwerkzeuge nötig. Der normale Programmcompiler braucht sie danach nicht.

Linux x86-64 (GNU as/ld mit elf_x86_64 und i386pep, oder passende Cross-Binutils):
```sh
chmod +x tools/*.sh
./tools/build-native.sh
./bin/bitjs examples/hello.bjs -o hello
./hello
```
Erzeugt bin/bitjs und bin/bitjs.exe. Beide enthalten die beiden Runtime-Templates.

Windows x64, MSYS2 UCRT64 GNU Binutils (as, ld, dlltool), nativer CMD-Bootstrap:
```bat
set "PATH=C:\msys64\ucrt64\bin;%PATH%"
tools\build-native.cmd
bin\bitjs.exe examples\hello.bjs -o hello.exe
hello.exe
```
Der Windows-Bootstrap benutzt die reproduzierbare, textuelle Runtime-Template-Momentaufnahme runtime/native_templates.inc. Der Windows-COFF-Bootstrap von 0.0.6 wurde durch den Anwender mit MinGW64 GNU Binutils 2.45.1 erfolgreich ausgeführt. 0.0.7 wurde vom Anwender auf beiden Plattformen als funktionierend bestätigt. Neue Version 0.0.8 mit Arrays erneut auf Windows prüfen. Änderungen an der Runtime müssen aus den Quellen mit tools/refresh-native-templates.sh auf Linux neu erzeugt werden. Der Linux-Bootstrap erzeugt die Templates stets frisch. Optionaler Maintainer-Generator der statischen Opcode-Tabelle in tests/; kein Python im normalen Bootstrap.

## CLI und Umfang

- source.bjs, -o OUTPUT, --target linux-x86_64|windows-x86_64, --target=..., -O0/-O 0, --version, --help/-h.
- --emit-ir gibt die interne ASM-Zwischenrepräsentation aus, nicht eine eigenständig assemblierbare Runtime-Quelle. Standalone -S/-c (vollständiges GNU-Assembly bzw. ELF-Objekt) sind noch nicht implementiert.
- Der vorherige GNU-Backend-Pfad ist explizit als bitjs-legacy / bitjs-legacy.cmd weiterhin vorhanden und nutzt tools/build.sh / tools/build.cmd. Dort bleiben -S/-c und die GNU-Toolchain (jetzt Version 0.0.8-arrays-legacy) erhalten, damit Regressionen vergleichbar bleiben. Er ist **nicht** der normale 0.0.8-Compiler.
- Noch kein Self-Hosting: GNU as/ld sind für die Erstellung des Compilers selbst aus seinen Assembly-Quellen erforderlich; nicht für die Erstellung eines BitJS-Programms. Kein allgemeiner Assembler/Linker, keine Modulobjekte, keine Debug-Informationen. Der Encoder unterstützt genau die vom BitJS-Frontend emittierten Instruktionen.
- Sprachstand 0.0.4/0.0.5 vollständig erhalten, mit Typen bis i128/u128, Unicode-Strings/Ownership, Kontrollstrukturen und read(), readChar(), readInt(), readFloat(), eof(), write()/print(). Die Float-Literal-Konvertierung verwendet exakte rationale Arithmetik mit direkter f32-/f64-Rundung. Literale mit mehr als 768 signifikanten Ziffern, Exponent außerhalb ±1.000.000 oder Überlauf werden abgewiesen. Neu: T[N] (1–4096), Arrayliterale, Indexlesen/-zuweisung, length, sizeof/alignof, Parameter/Rückgaben mit COW-Wertsemantik. Dynamische und verschachtelte Arrays, Pointer, OOP, Module, FFI und Self-Hosting bleiben offen.

```typescript
function main(): i32 {
    write("Wie heisst du? ");
    let name: string = read();
    print(`Hallo ${name}!`);
    return 0;
}
```

## Arrays (neu)

```typescript
function main(): i32 {
    let a: i32[3] = [10, 20, 30];
    let b = a;
    b[1] = 99;
    print(a[1]); // 20
    print(b[1]); // 99
    print(a.length); // 3
    return 0;
}
```

`bin\bitjs.exe examples\arrays.bjs -o arrays.exe` (Windows) bzw.
`./bin/bitjs examples/arrays.bjs -o arrays` (Linux).
Alle primitiven Elementtypen außer void, exakte Elementtyp-/Längenprüfung,
automatische Freigabe und Bereichsprüfung (Status 80). Kopien sind unabhängig
veränderbar; intern Copy-on-Write. Details: docs/ARRAYS.md.

## Verifikation und Dokumentation

- 228 Regressionstests im nativen Modus: 224 bestanden, 4 Skips (alter Core-Cache, Werkzeugfehler, -c sowie nativer Windows-Lauf).
- 10 Standalone-Tests bestanden, insbesondere leerer PATH, kopierter Compiler ohne Projektdateien, ELF-/PE-Link direkt, genaue f32-Literale, deterministische Ausgabe, Fehler und Pfade mit Leerzeichen.
- 4 Linux-Windows-Host-/Runtime-API-Mocks mit Microsoft-x64-Aufrufkonvention bestanden (kein echter Windows-Test).
- Legacy-Regression: 227 von 228 bestanden, 1 Windows-Skip.
- Vollständige Quellen und Testberichte im Quellcodearchiv; Binärarchiv separat. Optionaler Python-Testprozess (nicht Teil des Compilers):
```sh
BITJS_TEST_NATIVE=1 python3 tests/test_bitjs.py
python3 tests/test_native_backend.py
python3 tests/test_windows_native_mock.py
python3 tests/test_bitjs.py
```
Siehe docs/NATIVE-BACKEND.md, docs/TOOLCHAIN.md, docs/WINDOWS.md, docs/SPEZIFIKATION.md, docs/STATUS.md, docs/TESTREPORT.md. Historie der vorherigen Releases bleibt erhalten.
