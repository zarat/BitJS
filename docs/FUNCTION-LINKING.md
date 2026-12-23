# BitJS 0.0.30 – Funktionsbasiertes natives Runtime-Linking

Stand: 22. Dezember 2026. Anwender-Abnahme 0.0.29: Build,
vollständiger Smoke und Größenvergleich unter echtem Windows und WSL/Linux
erfolgreich (69677/12323 Byte ELF, 68608/9216 Byte PE).

## Ziel und Ergebnis

Der Compiler enthält nicht länger acht vorverlinkte Runtime-Profile.
Es gibt **eine vollständige Runtime pro Zielsystem** (ELF64 und PE32+)
als eindeutige Quelle der Code-/Datenbytes und ein kompaktes Manifest
ihrer Fragmente und Relokationen. Der native Codepfad ist vollständig
handgeschriebenes x86-64 Assembly. Die normalen Anwendungen brauchen
keine Laufzeitinstallation, Python, externen Assembler oder Linker.

O1 (Standard) bestimmt beim Kompilieren alle tatsächlich referenzierten
Runtime-Exporte und deren transitive Abhängigkeiten. Er packt nur
erreichbare Fragmente und verlegt deren Referenzen. In einem Fragment
können Funktionen enthalten sein, die sich Einstiegspunkte, lokale Daten
oder Fallthrough teilen. O0 bindet die vollständige Referenzruntime ein.
Auch O0 verwendet ab diesem Release das neue vollständige Layout;
seine Binärdateien sind daher nicht byteidentisch zu 0.0.29. Die
abgesenkte User-IR ist bei beiden Optimierungsstufen unverändert.

## Fragmentierung und Metadaten

- 158 Runtime-Code-/Dateneinheiten pro Ziel, 94 öffentliche interne
  Runtime-Exporte. Die Abhängigkeiten beruhen auf den tatsächlich
  vom GNU-Assembler erzeugten Relokationen, nicht auf einem Parser
  für Mnemonics oder einer Disassembler-Heuristik.
- `RT_PART` in runtime/program.s: aktiv ausschließlich bei Bootstrap
  mit RUNTIME_LINK_PARTS. Die Legacy-Pfade und Runtime-Teile im
  Compilerhost behalten die unfragmentierte Assembly. Jeder sichere
  Einstiegspunkt/Verbund erhält eine eigene .text.rt_*-Section.
  Explizit zusammenhängende Routinen mit Fallthrough, Inline-Daten
  oder gemeinsamen Tabellen bleiben eine Einheit. Die Unicode-Daten
  bilden einen gemeinsamen Block; beide Case-Richtungen benutzen sie.
- Der Entry und ABI-Exporttabelle bleiben am Anfang von .text.
  Startup führt weiterhin alle Ownership-Kontrollen aus.
- tools/build-native.sh assembliert pro Target einmal und linkt
  mit GNU ld eine ungestrippte Symbolreferenz sowie ein vollständiges
  gestripptes Image mit gleichem Layout. PE-Zeitstempel bleibt Null.
  tools/runtime-link-meta.sh nutzt GNU objdump/nm und AWK,
  validiert Codeabschnitte, Exportziele, PC32/PLT32-Relokationen,
  Zielklassifikation, Ausrichtung, Grenzen. Unbekannte Typen brechen
  den Bootstrap ab. Kein Python erforderlich.
- Manifest pro Ziel:
  Header: Anzahl Fragmente, Exporte, Relokationen, mögliche Imports
  (u32). Fragmentrecords: relative alte Adresse, Größe, Alignment,
  erster Relokationsindex, Anzahl (5 × u32). Exportmap: Fragment-ID
  je Export. Relokation: Quelloffset/Target-ID (2 × i32).
  Target ≥ 0: Fragment; -1: festes Ziel (BSS oder Userentry);
  ≤ -2: Windows-IAT-Eintrag, Index = -2 − Target.
  ELF 471, PE 506 Relokationen (Exporttable-Records nicht mitgezählt).
- tools/refresh-native-templates.sh generiert aus den gleichen
  Quellen den Textsnapshot für Windows CMD inklusive Manifesten.
  Windows-Quellbootstrap nutzt wie bisher as, ld, dlltool,
  keine Python-Abhängigkeit.

## Native Linkphase

src/native_backend.s / src/runtime_linker.s / src/native_image.s:

1. Erster User-Encoder-Pass mit vollständigem Image. Markiere exakt
   die in diesem Pass aufgelösten Runtime-Exporte. Alle Userlabels
   sind relativ zur Nutzsection. O0 überspringt den Linkschritt.
2. O1: Wurzeln sind der Entry plus die tatsächlich aufgelösten
   Exporte. Transitiver Graphabschluss über die Relokationstabelle;
   Zustand 0=unmarkiert, 1=ausstehend, 2=besucht. Zyklen terminieren.
   Exporte selbst sind keine automatischen Wurzeln.
3. Packe erreichbare Fragmente in ursprünglicher Reihenfolge,
   mit der ursprünglichen Fragmentausrichtung (bis 64 Byte).
4. Rekonstruiere das Zielformat. Alte BSS- und Nutzcode-VA bleiben
   fest. ELF: .text PT_LOAD p_filesz/p_memsz werden verkleinert,
   .bjs-Fileoffset neu seitenaligned. PE: Runtime-.text-raw
   verkleinern; restliche in der Datei folgende Sections verschieben,
   raw offsets und SizeOfCode aktualisieren. Runtime-.text-VirtualSize
   bleibt erhalten, damit die RVAs der restlichen Sections unverändert
   bleiben. Kein W+X, ursprüngliche OS-Permissions bleiben erhalten.
5. PE: selektive Imports. KERNEL32.dll-Descriptor + Null-Descriptor,
   kompakte ILT/IAT mit ausschließlich erreichbaren Imports und
   NUL-Terminatoren. Kopiere die erforderlichen Hint-/Name-Records.
   Aktualisiere Import- und IAT-DataDirectories. Die .idata-RVA
   und Raw-/Virtual-Reservierung bleiben bestehen.
6. Patche assemblergemeldete Relokationen. Ursprüngliches disp32 =
   S + A − P. Neu = alt + (S_neu − S_alt) − (P_neu − P_alt).
   Für Imports (A=-4 verifiziert) wird das disp32 direkt gegen
   den neuen IAT-Slot errechnet. Same-fragment-Referenzen bewegen
   sich gemeinsam und bleiben unverändert. Signiertes disp32 und
   Fragmentgrenzen werden geprüft.
7. Exporttable überprüfen und neu schreiben; nicht erreichbare
   Exportpositionen werden Null, gültige Exporte verweisen auf
   die neu gepackten Fragmente. Null-Export bei zweiter Auflösung
   ist ein interner Fehler, kein ungültig publiziertes Ziel.
8. Zweiter Nutzcode-Encoder-Pass gegen neue Exportoffsets.
   Die Nutzcodegröße muss gleich bleiben. Der bestehende native
   PE-/ELF-Writer publiziert erst nach erfolgreicher Verifikation.

Für print(42): Windows importiert nur ExitProcess, GetStdHandle,
WriteFile, GetConsoleMode, MultiByteToWideChar, WriteConsoleW.
Lesen, Heap-Allokation und Unicode-Casing sind nicht enthalten.
Fehlerausgabe bleibt erreichbar, weil Startup seine Ownership-Invarianten
auch bei ansonsten minimalem Programm kontrolliert.

## Bewusste Grenzen

- Kein allgemeiner ELF/COFF-Objektlinker für fremde .o/.obj/.a/.lib.
  Keine Änderung der privaten BitJS-ABI, keine FFI.
- Granularität ist die unabhängig verschiebbare Funktions-/Dateneinheit,
  nicht jeder einzelne Basisblock oder jede Konstante. Die Unicode-
  Casing-Tabellen bleiben ein zusammenhängender gemeinsamer Block.
- Die User-Funktionen werden konservativ vollständig ausgegeben;
  auch ein nicht aufgerufenes, aber emittiertes User-Fragment kann
  Runtime-Wurzeln erzeugen. Keine globale User-Funktions-DCE.
- BSS und restliche virtuelle Layoutreservierungen bleiben bestehen;
  dies ist eine Datei-/Codegrößenoptimierung, keine Garantie über
  reservierten virtuellen Speicher. PE .idata-Rohreservierung/RVA
  bleibt erhalten, die Importliste selbst wird wirklich neu erzeugt.
- Je Target existiert weiterhin ein vollständiges Image, weil O0
  die volle Runtime benötigt und O1 daraus die Fragmentbytes kopiert.
  Es gibt keine mehrfach gespeicherten Varianten pro Target.
- Keine garantierte Laufzeitsenkung. Andere Layoutadressen können
  sich auf Messungen auswirken, siehe BENCHMARKS.md.

## Testen

Windows CMD:

```cmd
tools\build-native.cmd
bin\bitjs.exe --version
tests\smoke-native.cmd
bin\bitjs.exe examples\runtime-linking.bjs -O0 -o rt30-O0.exe
bin\bitjs.exe examples\runtime-linking.bjs -O1 -o rt30-O1.exe
rt30-O0.exe
rt30-O1.exe
dir rt30-O0.exe rt30-O1.exe
```

Linux:

```sh
chmod +x tools/*.sh tests/*.sh
./tools/build-native.sh
./bin/bitjs --version
./tests/smoke-native.sh
./bin/bitjs examples/runtime-linking.bjs -O0 -o rt30-O0
./bin/bitjs examples/runtime-linking.bjs -O1 -o rt30-O1
./rt30-O0
./rt30-O1
wc -c rt30-O0 rt30-O1
```

Beide geben 42 aus. Entwicklungsprüfungen (Python/GCC optional):
tests/test_runtime_linking.py rekonstruiert für beide Ziele den Graphabschluss
und jede ausgewählte Bytefolge inkl. aller Relokationen aus dem
vollständigen O0-Bild, dem Manifest und den O1-User-IR-Wurzeln.
tests/test_linked_pe.py führt tatsächliche PE-Maschinencodes auf Linux
mit umgeleiteten Win64-ABI-I/O-/Heap-Mocks aus. Kein echter Windows-Loader,
kein echter Console-API-Betrieb im Test. Vollständige Windows-Abnahme
der neuen Version durch den Anwender bleibt offen. Kein AV-Workaround
und keine Sicherheitsfreigabe durch Funktionstests.
