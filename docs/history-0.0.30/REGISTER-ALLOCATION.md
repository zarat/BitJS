# BitJS 0.0.25 – Registerallokation und Stack-Slot-Wiederverwendung

Stand 22.12.2026. **Keine Änderung der Sprachsemantik.** Native Standardstufe
`-O1` erhält zwei neue Optimierungen; `-O0` sowie der GNU-Legacy-Pfad bleiben
Referenzimplementierungen. Compiler, Runtime und Codegenerator bleiben
handgeschriebenes x86-64 Assembly. Python ist nur optionales Testwerkzeug.

## 1. Stack-Slot-Wiederverwendung

Bisher reservierte jede lokale Deklaration pro Funktion dauerhaft einen
eigenen 16-Byte-Slot (Low/High-Qword). Die Lexikalscope-Symboltabelle hat
inaktive Bindungen bereits entfernt, aber die nächste Slotnummer blieb
monoton steigend. Das führte zu Frames proportional zur gesamten Anzahl
Deklarationen, statt zur maximalen Anzahl gleichzeitig sichtbarer Bindungen.

In src/symbols.s / src/hash.s / src/statements.s / src/storage.s:

- `next_slot`: aktuelle Allokationsposition, bei O1 gleich Anzahl aktiver
  lokaler Bindungen/Parameter. `frame_peak`: größter erreichter Slotindex.
- Deklaration reserviert den nächsten Slot; Initialisierungsregeln, Shadowing,
  Datentyp und Ownership bleiben unverändert.
- `parse_block` und das Ende eines for-Headers rufen zuerst `drop_locals`
  auf, danach `local_rewind`. Der bestehende Hash-Stack stellt dabei die
  verdrängten Bindungen wieder her. O1 setzt zusätzlich `next_slot` zurück.
  Ein Return/break/continue emittiert seine Cleanup-Kante wie zuvor;
  `drop_locals` selbst ändert die Compilezeit-Symboltabelle nicht.
- Das Prolog-/Frame-Label hängt von `frame_peak` ab, nicht vom am Funktionsende
  verbleibenden Slotcursor. 16-Byte-Ausrichtung und Stack-Guard-Probing gelten
  unverändert. `next_slot` und Peak werden für jede Funktionsdefinition,
  auch Methoden und generische Instanziierungen, neu initialisiert.
- O0/Legacy setzen nur den aktiven Symbolcount zurück; Peak ist dort gleich
  dem bisherigen monotonen next_slot.

Zulässig, weil lokale Slots weder als Pointer noch über By-Reference-Parameter
adressierbar sind. Dynamische Strings, Arrays, Structs und Klassenreferenzen
werden weiterhin vor Ablauf ihrer Binding-Lebensdauer nach dem alten
Ownershipvertrag behandelt. Referenzen auf *Objekte* sind nicht Referenzen
auf die Stack-Speicherzelle eines lokalen Bindings. Keine Stack-Slot-Elision
für gleichzeitig aktive Variablen: konservative lexikalische, nicht allgemeine
Liveness-Analyse.

Beispiel: eine äußere Variable plus 400 nacheinander ausgeführte Blöcke mit je
zwei lokalen Variablen benötigt O0 `16*(1+2*400)=12.816` Byte Frame; O1
`16*(1+2)=48` Byte. Ergebnis beider Programme: 80200.

## 2. Physische Registerallokation (erste Ausbaustufe)

`src/register_allocator.s` ist ein später native-O1-Pass **nach**
Typprüfung, Folding, Lowering und den bisherigen Peepholes, aber **vor**
dem nativen Encoder. Der Pass arbeitet auf einer unveränderlichen Kopie
des abgesenkten ASM-Stroms; Ersatzspans werden in einen separaten dynamischen
Puffer geschrieben. Keine Codeausführung zur Compilezeit.

### Auswahl

1. Erkenne eine reguläre BitJS-Funktion am .LF-Label und am exakten
   Stack-Prolog; Funktion endet bei .set .Lframe.
2. Zähle für die ersten 32 Frame-Slots die exakten Low-Lane-Referenzen
   `mov rax,[rbp-N]`, `mov rcx,[rbp-N]` und `mov [rbp-N],rax`
   (N positiv, durch 16 teilbar). Code von globalen Initialisierern,
   Default-Hilfsroutinen und Datenlabels wird nicht allokiert.
3. Belege höchstens vier Slots mit physischen Registern R12, R13, R14, R15.
   Statische Häufigkeit, mindestens fünf Referenzen; bei gleicher Häufigkeit
   kleinerer Slotoffset zuerst. Diese feste Heuristik ist deterministisch,
   keine Profilierung. Niedrigere Häufigkeit oder Slotindex >32 bleibt im
   Frame. Ein Slot behält seine physische Zuordnung für die ganze Funktion;
   zeitlich getrennte Variablen im selben wiederverwendeten Slot nutzen
   automatisch dieselbe Zuordnung.

### Register- und Stackvertrag

Jeder ausgewählte Slot hat eine Low-Qword-Zelle, die vorher den Wert trug.
Nach Prolog/Stackprobe speichert der Callee dort den eingehenden Wert des
gewählten nonvolatile Registers. Der eigentliche Low-Wert lebt nun in
diesem Register. Der High-Qword bleibt im Frame: dadurch bleiben 128-Bit-Werte
und auch der bisherige RDX-Vertrag schmaler Werte unverändert.

```asm
; nach sub rsp, OFFSET FLAT:.Lframe0
mov [rbp-32],r12 ; eingehendes R12 sichern
; bisher mov [rbp-32],rax
mov r12,rax
; bisher mov rax,[rbp-32]
mov rax,r12
; bisher mov rcx,[rbp-32]
mov rcx,r12
; an JEDEM tatsächlich emittierten LEAVE
mov r12,[rbp-32]
leave
ret
```

Der ursprüngliche Slot belegt weiter 16 Bytes. Die physische Registerallokation
allein verkleinert den Frame **nicht**; dafür ist die vorherige lexikalische
Slot-Wiederverwendung zuständig. Keine zusätzliche Framegröße, keine
zusätzlichen PUSH/POP, kein veränderter Argumentoffset oder Alignment.
Sicherungs-/Restore-MOVs verändern keine EFLAGS bzw. RAX/RDX-Rückgabe.
Auch bei Rekursion hat jede Aktivierung ihre eigenen Sicherungszellen.

Die private BitJS-ABI und Runtime-Verträge erhalten R12–R15, RBX und RBP.
Die bisherigen Generatorpfade schreiben keine R12–R15 im erzeugten
Funktionsbody. Der native Encoder erhält 12 genaue Register-MOV-Formen
sowie gesicherte R12–R15-Frame-Loads/-Stores mit disp32. Beide Zielformate
verwenden dieselben x86-64-Instruktionen. Der optionale Wartungscheck tests/generate_native_encodings.py --check prüft
alle 141 festen Encodings gegen GNU as. Der frühere String-Scraper konnte
seit Hybrid-IR auch Diagnosefragmente als Assembly interpretieren; das
geprüfte Instruktionsmanifest ist jetzt explizite Quelle für den Generator.
Windows-APIs laufen wie bisher
über die Runtime-Bridges; PE-/Runtime-Templates bleiben unverändert.

Registerzuordnung kann auch einen String-/Array-/Record-Handle umfassen,
weil sie nur dessen Speicherort ändert. Kein Retain/Release, kein COW,
kein Bounds-Check und kein Runtime-Trap wird deshalb entfernt. Der
Array-Fastpath profitiert, wenn Arrayroot oder Indexwerte im Register liegen.
Der Vertrag muss vor Einführung von lokalen Adressen, byref, Inline-ASM,
unbekannten Clobbern oder andersartigen Stackzugriffen erneut überprüft werden.

## 3. Ausgaben und Grenzen

- `--emit-ir -O1`: zeigt die tatsächlichen Register-MOVs und Framegrößen.
- `--emit-ir -O0`: bisherige Stack-Zugriffe und monotone Slots.
- `--emit-typed-ir`: weiterhin skalare Hybrid-IR v2 vor spätem Registerpass;
  bei O1 können die rohen ASM-Fragmente bereits wiederverwendete
  Frame-Offsets enthalten. Es ist kein Importformat.
- Kein SSA-Allocator, keine Interferenzgraphen, keine CFG-Liveness, keine
  loopgewichtete Auswahl, keine XMM-Registerallokation, kein vollständiger
  Spill-/Reload-Scheduler, kein Inlining oder ABI-Wechsel. Keine neue
  Optimierungsstufe O2/O3. Ein kalter kurzer Funktionspfad kann wegen
  Save/Restore mehr Instruktionen haben; die Heuristik amortisiert nur anhand
  statischer Zugriffe. Fibonacci und andere rekursive Fälle separat messen.

## 4. Abnahme

```sh
./tools/build-native.sh
./bin/bitjs --version
./tests/smoke-native.sh
./bin/bitjs examples/register-allocation.bjs -O1 --emit-ir -o regs.ir
./bin/bitjs examples/register-allocation.bjs -O1 -o regs
./regs
```

Unter Windows CMD: `tools\build-native.cmd`, `tests\smoke-native.cmd`,
`bin\bitjs.exe examples\register-allocation.bjs -O1 --emit-ir -o regs.ir`.
Die CMD-Suite benutzt für jede Stufe eigene Dateinamen. Als Reaktion auf die
Cleanup-Warnung aus 0.0.24 wird der tatsächliche Verzeichnisbestand anstelle
des möglicherweise alten ERRORLEVEL geprüft und bis zu drei Mal entfernt,
mit kurzer Pause dazwischen. Persistenter Cleanup-Fehler bleibt eine Warnung
nach erfolgreich durchlaufenen Tests (Exit 0); Diagnoseordner bei echtem
Testfehler bleibt vollständig erhalten. Die konkrete Ursache der damaligen
Warnung ist aus dem Konsolenprotokoll nicht nachweisbar.

Testwerkzeuge: `python tests/test_register_allocation.py -v`,
`python tests/test_windows_native_mock.py -v`. Testreport, vollständige
Rohdaten, Image- und Benchmarkvergleiche siehe TESTREPORT.md und BENCHMARKS.md.

## 0.0.26: Heuristik und High-Lanes

Die ursprünglichen Aussagen gelten für 0.0.25. In 0.0.26 nutzt O1 bei
eindeutig schmalen primitiven Locals keine High-Lane; Umfang des Frames,
ABI-/Ownership-Regeln und die breiten 128-Bit-Lanes bleiben erhalten.
Eine Backedge-Kostenheuristik senkt die Mindestanzahl der statischen Zugriffe.
Details SCALAR-CODEGEN.md.

## 0.0.27: XMM-Bank

Überprüfte float-exklusive lokale Slots können in acht nonvolatile XMM-Register umgelegt werden. Vollständige 128-Bit-Sicherung im bisherigen Frame-Slot. Details und Grenzen in XMM-CODEGEN.md.


## 0.0.28: Interne Registerargumente

Ein R8-Parameter wird nach ursprünglicher Stackprobe in den regulären
Low-Slot kopiert, danach gelten unveränderte RA-Homes und Save/Restore.
Keine Änderung an Nonvolatile-Registern oder Stack-Alignment.
