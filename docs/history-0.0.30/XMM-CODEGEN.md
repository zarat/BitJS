# BitJS 0.0.27 – XMM-Register und skalare Gleitkomma-Codegenerierung

Stand 22. Dezember 2026. **Keine Änderung der Sprachsyntax, kein implizites main, keine Änderung der Aufrufkonvention.** Der normale Compiler bleibt vollständig eigenständig (Assembly, direkter ELF-/PE-Encoder) und benötigt weder Python noch GCC. Alle neuen Optimierungen laufen ausschließlich in native O1; O0 und GNU-Legacy dienen als Referenz.

## 1. Architektur und Motivation

Zuvor wurden float-Locals ebenso wie Integer als Bitmuster in RAX/RDX und (in O1 teilweise) GPR R12–R15 gehalten. Gleitkommaoperationen wechselten zwischen GPR und XMM0/XMM1. Gerade zusammenhängende float-Schleifen verloren Zeit durch Transfers und Speicherzugriffe. Der neue Pass nutzt bereits vorhandene SSE2-Register des x86-64-Baseline-ISA, ohne AVX-Pflicht, FMA, Vektorisierung oder Fast-Math.

Die Implementierung hat zwei Schritte:

1. `src/register_allocator.s`: physische Register für nachweislich float-exklusive lokale Slots. Die GPR-Allokation bleibt für andere Slots verfügbar.
2. `src/xmm_optimizer.s`: begrenzte, exakt erkannte lineare Folgen nach der Allokation zusammenführen. Keine globale SSA-/Liveness-Analyse.

## 2. Float-exklusive Slots

Der Parser führt pro Funktionsrecord zwei 32-Bit-Masken (`F_FLOAT_SLOTS` und `F_OTHER_SLOTS` in core.s). Jede Bindung in den ersten 32 physischen Slots wird anhand ihres Typs erfasst. Auch Parameter und alle späteren Belegungen desselben physischen Slots nach lexikalischer Wiederverwendung werden erfasst. Kandidat ist ausschließlich eine Slotnummer, die mindestens einmal mit f32/f64 und nie mit einem anderen Typ belegt war. Keine globale, statische, nominale, breite oder verwaltete Bindung. Masken werden beim Funktionsbeginn zurückgesetzt; der ID-basierte Registerpass liest den passenden Funktionsrecord.

Wie bisher zählen statische Low-Lane-Referenzen und die Schleifen-Kostenheuristik; mit der gleichen Mindestzahl von Zugriffen (5 ohne, 2 mit Rückkanten-Hinweis) werden bis zu acht float-exklusive Slots in XMM8–XMM15 gewählt. Die verbleibenden Slots konkurrieren um die vier GPR R12–R15. Niedrige Referenzhäufigkeit, gemischte Typbelegung, Slotnummern über 32 oder mehr Kandidaten als Register fallen auf den bisherigen Codepfad zurück. Nicht jedes Float wird promoviert. Scope-/Ownership-Regeln bleiben unverändert.

### Aufrufkonvention und Frame

Für jede gewählte XMM-Home wird der **gesamte 128-Bit-Inhalt** des eingehenden Registers mit MOVDQU in den ursprünglichen 16-Byte-Frame-Slot gesichert. Schmale float-Werte benötigen den Slot nicht mehr, high lane war bereits in 0.0.26 tot. Alle normalen LEAVE-Epiloge restaurieren genau denselben Registerinhalt; die eigentliche Frame-Größe, Alignment-, Stackprobe- und Argumentoffset-Regeln bleiben identisch. Rekursion und verschachtelte Aufrufe sind zugelassen.

Für die interne ABI wird die XMM8–XMM15-Bank als callee-saved behandelt. Die eigene Runtime benutzt nur niedrige XMM-Register; unter Win64 sind die hohen XMM-Register auch für OS-API-Aufrufe nonvolatile. Es gibt noch keine öffentliche FFI; deren späteres SysV-ABI-Design muss diese interne Konvention explizit berücksichtigen. Keine Behauptung eines vollständigen ABI-Generators.

## 3. Lineare XMM-Peepholes

Verifizierte Lowering-Folgen für f32/f64 (+, -, *, /) werden ausschließlich bei passenden benachbarten Instruktionen erkannt:

- Ein residenter XMM-Wert oder das vorhergehende XMM0-Ergebnis kann direkt als LHS nach XMM0 übernommen werden, statt XMM → RAX → XMM. Identischer arithmetischer Endwert in RAX durch die folgende originale Ergebniskonvertierung.
- Wenn der rechte Operand bereits in XMM8–XMM15 liegt, verwendet ADD/SUB/MUL/DIV ihn direkt, ohne den Umweg über XMM1. Der ursprüngliche RCX-Load bleibt erhalten (konservative Erhaltung von RCX).
- Das vorherige XMM0-Ergebnis wird bei unmittelbar passender weiterer Operation weiterbenutzt. Der Zwischenweg über RAX entfällt.
- Bei 64-Bit-Resultat und direkt folgendem Store in eine XMM-Home kann der Transfer zusammengefasst werden, aber nur falls die nächste bekannte Instruktion RAX unabhängig überschreibt. f32-Stores behalten ausdrücklich die kanonische Zero-Extension via MOVD EAX,XMM0.

Nicht geändert: unerkannte Folgen, Calls, Labels, unbekannte Instruktionen, Heap-/Arrayzugriff, Vergleichssemantik, Auswertungsreihenfolge und Trap-Regeln. Die ursprüngliche Reihenfolge und Genauigkeit der SSE-Operationen bleiben erhalten, insbesondere keine Reassociation, keine Verschmelzung von Multiplikation/Additionen, keine Änderung an NaN, Inf, signed zero, f32/f64-Rundung. Keine SIMD-Vektorisierung. XMM0/1 sind weiterhin transiente Ausdrucksregister.

## 4. Mandelbrot-Beispiel

Die beiden Quadrate im inneren Loop werden z. B. als folgende Instruktionen übersetzt:

```asm
    movq xmm0,xmm8
    movq rcx,xmm8
    mulsd xmm0,xmm8
    movq xmm10,xmm0
    movq xmm0,xmm9
    movq rcx,xmm9
    mulsd xmm0,xmm9
    movq xmm11,xmm0
```

Der ursprüngliche Code enthielt mehrere GPR-Transfers und Speicherzugriffe. Sieben float-Locals können in Mandelbrot resident gehalten werden. RCX bleibt absichtlich materialisiert; es gibt noch weitere Optimierungsmöglichkeiten. Ganzzahl-Benchmarks behalten den bisherigen Maschinencode (siehe Image-Vergleich).

## 5. Encoder

MOVDQU-Save/Restore nutzt neue dynamische Encodings (signed frame displacement, REX.R für xmm8..15). Die zusätzlichen festen Encodings werden separat in einer kleinen XMM-Tabelle gesucht, nur bei entsprechender Mnemonik; gewöhnliche dynamische Encodings durchsuchen die neue Tabelle nicht. Alle festen Opcode-Bytes werden unabhängig von GNU as überprüft. Die dynamischen MOVDQU-Bytes werden durch die gezielten vollständigen ELF-/PE-Image-Prüfungen überprüft.

## 6. Prüfung

```cmd
tools\build-native.cmd
bin\bitjs.exe --version
tests\smoke-native.cmd
bin\bitjs.exe examples\xmm-codegen.bjs -O0 -o xmm-O0.exe
bin\bitjs.exe examples\xmm-codegen.bjs -O1 -o xmm-O1.exe
xmm-O0.exe
xmm-O1.exe
```

```sh
./tools/build-native.sh
./bin/bitjs --version
./tests/smoke-native.sh
./bin/bitjs examples/xmm-codegen.bjs -O0 -o xmm-O0
./bin/bitjs examples/xmm-codegen.bjs -O1 -o xmm-O1
./xmm-O0
./xmm-O1
```

Die erwartete Ausgabe befindet sich in examples/EXPECTED-XMM-CODEGEN.txt. Entwicklerprüfungen: test_xmm_codegen.py, test_windows_native_mock.py, generate_native_encodings.py --check. Der gezielte ABI-Caller-Oracle prüft die volle 128-Bit-Sicherung (verschiedene Low-/High-Sentinels für alle acht XMM-Register). Neue Smoke-Ausgaben verwenden getrennte Dateinamen.

Real ausgeführte Windows-Abnahme dieser Version bleibt offen; PE-Clitest und Win64-API-Mocks laufen auf Linux. Der frühere Securitybefund ist unabhängig von funktionalen Tests nicht abschließend geklärt; keine Änderung dient der Umgehung von Endpunktschutz. Keine pauschale Performance-Mindestvorgabe. Tatsächliche Vergleichsmessungen, Kompilierzeit, Rohdaten und Grenzen: BENCHMARKS.md. Regressionen und Details: TESTREPORT.md.
