# BitJS 0.0.29 – Selektive Runtime-Einbindung (historisches Profil-Linking)

**Abgelöst in 0.0.30 durch FUNCTION-LINKING.md.** Die folgenden Details dokumentieren den damaligen Stand.

Stand: 22. Dezember 2026. Ziel: kleine native Programme, ohne Änderungen
an Sprachsyntax, Ownership, Grenzprüfungen, Fehlercodes oder Betriebssystem-ABI.

## Was eingebaut ist

Der eigenständige Compiler wählt in der Standardstufe `-O1` die kleinste
der vier vordefinierten, abhängigkeitsgeschlossenen Runtime-Varianten,
die alle tatsächlich im abgesenkten Programm referenzierten Runtime-Einstiege
enthält. `-O0` bleibt beim vollständigen Referenz-Image. Der GNU-Legacy-Pfad
bleibt unverändert. Kein externes Linkerprogramm wird zur Benutzung gestartet.

| Profil | Enthaltene Einstiege/Abhängigkeiten |
|---|---|
| 1 – Skalar | Integer bis 128 Bit, skalare Casts, Division/Potenz, bool/Integer-Ausgabe, char-Prüfung, numerische und char-Eingabe, EOF, globale skalare Slots, Stackprobe, OS-I/O/Heap und Ownership-Traps |
| 2 – Text | Profil 1 + Strings (UTF-8, übliche Stringoperationen, read), Ausgabe/Umwandlung von char, Float und breiten Integern; **ohne** split und Unicode-Casing |
| 3 – Aggregate | Profil 2 + Arrays (auch split), Structs, Klassen, Interfaces, Dispatch, Pfade, COW und RC |
| 4 – Voll | Profil 3 + Unicode-15-Casing, `toLowerCase()`, `toUpperCase()` inklusive Final-Sigma und Mappingtabellen |

Unicode/UTF-8-Unterstützung bleibt auch in den kleineren Profilen vollständig
für die enthaltenen Operationen. Die entfernten Unicode-Daten betreffen
ausschließlich vollständige Groß-/Kleinschreibung. Nur eine der Varianten
wird in ein Zielprogramm eingebettet.

## Architektur und Invarianten

- `runtime/native_exports.inc`: unveränderte Reihenfolge der privaten
  Entry-relative-rel32-Slots; zusätzlich Mindestprofil je Einstieg. Beide
  Assembler-Makros verwenden denselben Manifest-Eintrag. Abwesende Einstiege
  besitzen exakt den Wert Null.
- `runtime/program.s`, `int128.s`, `input.s`, `string.s`, `array.s`,
  `record.s`, `path.s`: bedingte Assembly-Gruppen mit gemeinsamen
  Implementierungen, keine Kopien der Algorithmen. Alle Startup- und
  Ownership-Invarianten bleiben auch bei Profil 1 aktiv.
- `tools/common.sh`: Unicode-Daten werden ab Profil 4 assembliert.
  `tools/build-native.sh` baut jede Auswahl tatsächlich für ELF64 und PE32+,
  mit unverändertem Entry, Import- und Nutzcode-Layoutverfahren.
  Die GNU-Linker prüfen alle verbleibenden Relokationen und undefinierten
  Symbole der Gruppen beim Bootstrap. Kein dynamischer OS-Library-Linker wird
  vom Compiler für die Auswahl verwendet.
- `src/native_backend.s`: Pass 1 benutzt immer das vollständige Image,
  speichert ausschließlich nutzcode-relative Label-/Frameinformationen und
  ermittelt das Maximum der Mindestprofile bei der normalen, exakten
  Runtime-Symbolauflösung. **Keine String-Suche über den Quelltext.**
  Vor Pass 2 wird bei O1 das gewählte Image eingerichtet; alle disp32/rel32
  Referenzen werden erneut gegen dessen tatsächliche Adressen encodiert.
  Der Vergleich der beiden Nutzcodegrößen ist relativ zum Sectionstart,
  nicht zum temporären Ausgabepuffer. Ein referenzierter Null-Export ist
  ein interner Fehler (keine Veröffentlichung einer unvollständigen Datei).
- `src/native_image.s`: die acht unveränderlichen Images liegen in
  Read-only-Daten; PE-/ELF-Validierung und W^X-Layout bleiben bestehen.
  Alle bestehenden Header-/Nutzsection-Patches erfolgen gegen das ausgewählte
  Image. Native Windows-Quellbuilds benutzen die mitgelieferte, unter Linux
  reproduzierbare Text-Snapshot-Datei `runtime/native_templates.inc`.
- `tools/refresh-native-templates.sh`: aktualisiert die vollständige
  Text-Snapshot-Datei aller Varianten; für normale .bjs-Übersetzung
  oder Windows-Quellbootstrap nicht aufrufen.

## Bewusste Grenzen und Kompromisse

Dies ist ein **Profil-Linker, kein allgemeiner Funktions-Linker**.
Die konservative Auswahl umfasst alle ausgegebenen Funktionen
(einschließlich unaufgerufener Funktionen). Es gibt noch keine globale
Erreichbarkeitsanalyse über User-Funktionen, keine freie Kombination
einzelner Runtime-Abschnitte, keine selektiven Importlisten und keinen
allgemeinen ELF/COFF-Objektlinker. Auch enthält Profil 1 beispielsweise die
numerische Eingabe, selbst wenn nur `print(42)` verwendet wird.
Die gemeinsame BSS-Reservierung bleibt bestehen. Enthaltene Routinen
und Daten werden tatsächlich aus den kleineren Images entfernt, nicht
bloß übersprungen; gleiche Runtime-ABI für alle Varianten.
Das Compilerprogramm wächst durch mehrere vorverlinkte Images.
O0 und Vollprofil können nicht kleiner werden; es gibt keine garantierte
Laufzeitbeschleunigung. Die Dateigröße ist von Laufzeit zu unterscheiden.

## Reproduktion

Windows CMD (binutils nur für Compiler-Quellbootstrap):

```cmd
tools\build-native.cmd
bin\bitjs.exe --version
tests\smoke-native.cmd
bin\bitjs.exe examples\runtime-linking.bjs -O0 -o full.exe
bin\bitjs.exe examples\runtime-linking.bjs -O1 -o small.exe
full.exe
small.exe
dir full.exe small.exe
```

Linux:

```sh
chmod +x tools/*.sh tests/*.sh
./tools/build-native.sh
./bin/bitjs --version
./tests/smoke-native.sh
./bin/bitjs examples/runtime-linking.bjs -O0 -o full
./bin/bitjs examples/runtime-linking.bjs -O1 -o small
./full
./small
wc -c full small
```

Beide Programme geben genau 42 aus. Zusätzliche Beispiele:
`runtime-linking-text.bjs`, `runtime-linking-aggregate.bjs`,
`runtime-linking-unicode.bjs` (alle im Smoke für O0/O1).

Automatisierte Profilexport-/Layout-/Trap-/Paritätstests:
`python tests/test_runtime_linking.py -v` (optionales Entwicklungswerkzeug);
Windows-Host-Snapshot-Mock: `python tests/test_windows_native_mock.py -v`.
Die Windows-Images wurden hier strukturell und im Host-Mock geprüft, nicht
mit einem echten Windows-Loader ausgeführt. Funktionstests sind keine
Sicherheitsfreigabe; kein AV-Workaround und keine Ausschlussregel.
