# BitJS 0.0.28 – Funktionsaufrufe und gezieltes Leaf-Inlining

Stand 22.12.2026. **Interne O1-ABI-Erweiterung, keine Sprach- oder
OS-ABI-Änderung.** Benutzerabnahme von 0.0.27: realer Windows-Build und
Smoke, WSL/Linux-Build und Smoke, neue XMM-Beispiele unter O0/O1 mit
genau erwarteter Ausgabe. 0.0.28 ist hier real unter Linux und in
Windows-Host-/Runtime-Mocks und PE-Cross-Build geprüft. Echter
Windows-Lauf dieser Version bleibt offen.

## 1. Registerargument für freie Funktionen

Der gemeinsame Signaturtest `fast_single_arg` in src/statements.s:
- native O1 (Legacy und O0 unverändert);
- F_OWNER = 0 (freie Funktion), F_ARGC = 1;
- Parameter ist i8/i16/i32/i64, u8/u16/u32/u64, bool, char, f32 oder f64.
  Keine nominalen Typen, breite Integer, Strings, Arrays, Objekte oder
  Methoden. Rückgabe beliebiger bisher unterstützter Typen.

Nach der typgeprüften Argumentauswertung (einschließlich kompatibler
Konvertierung) wird RAX in R8 übertragen. Das alte Paar
`push rdx; push rax` und das anschließende `add rsp,16` entfallen. Das
Argument ist exakt einmal ausgewertet. R8 ist ein volatiles internes
Argumentregister und wird vom bisherigen Stackprobe-Helper nicht verändert,
auch bei Frames >4096 Byte; nach Probe und Allokation kopiert die Funktion
R8 in RAX und in den normalen 16-Byte-Slot (Low-Lane). Erst danach beginnen
Body, weitere Calls und Runtimeoperationen. Registerallokation kann diesen
Slot wie bisher zu R12–R15 oder XMM8–15 umlegen. Breite und verwaltete
Rückgaben behalten ihren vollständigen RAX/RDX-Vertrag.

Beide Seiten verwenden dieselbe geprüfte Signatur, auch bei Forward-/Mutual-
Calls, generischer Spezialisierung und globalen Initialisierern. Keine
Änderung an Argumentevaluation/Seiteneffekten, Stack-Alignment (genau 16
Byte weniger Übergabefläche), Stack-Guard, nonvolatile Register oder
OS-APIs. Nur diese interne ABI ändert sich; Programme werden vollständig
in einem Compilerlauf übersetzt, es gibt keine getrennt erzeugten
Objektdateien/Funktionspointer/öffentliche FFI. O0 und O1 können nicht
auf dieser Basis binär gemischt werden.

Fibonacci-Aufruf vorher:

```asm
    push rdx
    push rax
    call .LF0
    add rsp,16
```

Jetzt:

```asm
    mov r8,rax
    call .LF0
```

## 2. Konservativer Tiny-Leaf-Inliner

src/call_optimizer.s nach nativer Peephole, vor GPR-/XMM-Allokation.
Kandidaten: freie Funktionen mit null oder einem nicht-Float
primitiven Parameter und entsprechend schmalem Rückgabewert, außer main.
Alle Kandidaten werden im vollständigen ASM-Strom vor der Rewritephase
entdeckt (Forward-Aufrufe eingeschlossen). Geprüft werden das genaue
Prolog- und Parameterkopierformat, identische Funktions-/Frame-ID, genau
0/16 Byte Frame, genau ein Return mit dem üblichen nachfolgenden
Default-Epilog, sowie jede Body-Instruktion. Bis zu acht Instruktionen.
Erlaubt: unmittelbare Integer-MOVs, unveränderliche Argumentloads,
Add/Sub/Mul/Bitops, einfache Unary-Operationen und schmale
Sign-/Zero-Extension. Keine unbekannten Instruktionen, Sprünge, Calls,
Stores, Speicherzugriffe außer diesem Argument, Float-Arithmetik,
wide/managed/nominale Werte, Division/Modulo (Trap), Flags konsumierende
Operationen oder temporäre Stackwerte. Keine allgemeine Reinheitsanalyse.
Das Original bleibt im Image; kein Funktions-DCE.

Beim direkten Aufruf wird der exakt geprüfte Body statt CALL ausgegeben;
Argumentloads nutzen R8. Ist die unmittelbar vorangehende Staging-
Instruktion nachweislich noch im unveränderten Copy-Span, kann der erste
RAX-Load entfallen, weil RAX den Wert bereits enthält. R8-Staging entfällt
nur, wenn kein weiterer Body-Load R8 benötigt. Die Argumentauswertung
selbst wird auch bei ungenutztem Parameter nie entfernt. Schmaler
Rückgabewert in RAX wie vorher; RDX ist für diese Rückgabe keine High-Lane.
Inline-Kandidaten ändern keine verwalteten Werte, Bounds, Traps oder
beobachtbaren Effekte. Die Kopie enthält keine Callee-Frame-Referenzen,
womit auch keine zusätzliche Stackprobe/Return-Adresse für sie notwendig
ist. Verbleibende Originalfunktionen und komplexe Calls behalten ihre
Stackprobe. Kein Inlining-Attribut und keine tiefe rekursive Expansion.

```typescript
function inc(x:i64):i64 { return x+1; }
function main():void { print(inc(41)); }
```

O1 am Aufrufort: `mov eax,41; mov ecx,1; add rax,rcx; call bjs_print_int`.
Die Funktion selbst verbleibt im erzeugten Image. O0 behält den Aufruf.
Keine allgemeine IR-DCE, kein Mehrargument-Register-ABI, keine
Tail-Call-Optimierung, keine Methoden-/Interface-Devirtualisierung und
keine Garantie einer Beschleunigung für alle Programme. Ein zusätzlicher
Pass kann Kompilierzeit oder Codegröße erhöhen.

## 3. Abnahme

```cmd
tools\build-native.cmd
bin\bitjs.exe --version
tests\smoke-native.cmd
bin\bitjs.exe examples\call-codegen.bjs -O0 -o call-O0.exe
bin\bitjs.exe examples\call-codegen.bjs -O1 -o call-O1.exe
call-O0.exe
call-O1.exe
```

```sh
chmod +x tools/*.sh tests/*.sh
./tools/build-native.sh
./bin/bitjs --version
./tests/smoke-native.sh
./bin/bitjs examples/call-codegen.bjs -O0 -o call-O0
./bin/bitjs examples/call-codegen.bjs -O1 -o call-O1
./call-O0
./call-O1
```

Beide Ausgaben bytegenau examples/EXPECTED-CALL-CODEGEN.txt.
`--emit-ir -O1` zeigt den optimierten Body; `--emit-typed-ir` zeigt die
Hybrid-Records und die jeweiligen Raw-ASM-Fragmente vor dieser
späten Optimierung. Zusätzliche optionale Entwicklerprüfungen:
`python tests/test_call_codegen.py -v`,
`python tests/test_windows_native_mock.py -v`,
`python tests/generate_native_encodings.py --check`.

Die fünf ursprünglichen Benchmarks und zwei ergänzenden Schleifenfälle
werden unverändert verglichen. Separater Microbenchmark mit kleinen
Aufrufen in einer Schleife illustriert gezielt den neuen Inliner, ist
kein Ersatz für die Hauptfälle. Keine künstliche Mindestbeschleunigung;
Messdaten, Kompilierzeit und Codegröße siehe BENCHMARKS.md.

Früherer Securitybefund unabhängig von funktionalen Tests nicht abschließend
geklärt; diese Änderungen dienen nicht der Umgehung von Endpunktschutz.
