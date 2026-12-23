# BitJS 0.0.26 – Skalare Codegenerierung

Stand: 22. Dezember 2026. **Keine neue Sprache, kein neues ABI.** Die native Standardstufe O1 wird gezielt optimiert; O0 und GNU-Legacy dienen weiterhin als Referenz. Alle Compileränderungen sind Assembly; Python ist nur optional für Entwicklungstests/Messungen. Der Anwender hat 0.0.25 auf echtem Windows mit vollständigem Smoke bestätigt. Diese Version wurde unter Linux gebaut und ausgeführt; Windows-Host und -Runtime mit API-Mocks sowie PE-Encoder geprüft. Echter Windows-Lauf von 0.0.26 steht aus.

## 1. Ziel und Entscheidungen

Nach der Performance-Review von 0.0.25 werden keine festen Mindestprozente für einen Benchmark verlangt. Gemessen wird mit denselben Quellpaaren, Eingaben und unabhängigen Orakeln, nicht mit auf die Optimierung zugeschnittenen Algorithmen. Schwächere oder unveränderte Ergebnisse werden ebenfalls ausgewiesen. Priorität haben Korrektheit und tatsächliche Laufzeitverbesserungen, nicht die Anzahl neu implementierter Passes. Vollständiges Calling-Convention-Redesign, allgemeines Funktions-Inlining, XMM-Allokation und selektives Runtime-Linking bleiben offen.

## 2. Schmale skalare lokale Slots

Die bisherige uniforme Darstellung eines lokalen Slots (16 Byte, RAX low, RDX high) bleibt als reservierter Speicher und in der Argumentkonvention bestehen. Bei O1 wird für aktive, eindeutig aufgelöste lokale primitive skalare Bindungen bis 64 Bit nur die Low-Lane gespeichert bzw. geladen. `local_narrow_slot` in symbols.s prüft die aktive lokale Tabelle, Slotnummer und Typ. Keine Anwendung auf globale/statische Bindungen, nominale Typen, Strings, Arrays, Objektreferenzen oder 128-Bit-Werte. Die explizite Argumentkopie in statements.s überspringt bei solchen Parametern auch den ungenutzten eingehenden High-Load. RDX ist für schmale Zwischenwerte nicht Teil ihres Werts; Typkonvertierung auf breite Integer rekonstruiert die High-Lane durch Sign-/Zero-Extension. Keine Änderung an der Breite gespeicherter Aggregate, Heap-Layouts oder Aufrufargument-Slots.

Der Reset eines Slots bei Scope-Wechsel hängt weiter von Slot-Reuse und der vorhandenen Ownership-Bereinigung ab. Der spätere Registerpass behandelt weiterhin ausschließlich Low-Lanes, mit Save/Restore in den ursprünglichen Speicherzellen. Der Peephole-Pass akzeptiert nun auch den Low-only-Fall und kürzt `push rax / mov rax,[rbp-N] / mov rcx,rax / pop rax` zu einem direkten RHS-Load nach RCX. Breite und früher unterstützte Formen behalten ihre jeweiligen Regeln.

## 3. Direkte Vergleichssprünge

`src/compare_branch.s`: Verifier-geprüftes BINARY mit Vergleich und unmittelbar folgender verifizierter Statement-BRANCH (keine Raw-ASM-Spannen dazwischen) werden bei O1 zusammen abgesenkt. Die boolesche Materialisierung ist auf beiden Kanten tot. Bei Integer/Bool/Char bis 64 Bit gelten x86-CC passend zur Signedness. Bei f32/f64-Relationen nutzt O1 UCOMISS/UCOMISD und JA/JAE, für < bzw. <= mit vertauschten Operanden; bei ungeordnetem Vergleich (NaN) sind diese Bedingungen false. Branch-on-false invertiert den CC. Floating ==/!= und 128-Bit-Vergleiche behalten die bisherige Absenkung. In Ausdrücken mit gespeichertem, weiterverwendetem, zurückgegebenem oder gedrucktem Bool bleibt dessen Materialisierung bestehen. Kurzschlusslogik, Ternary, Trap-Reihenfolge und Ownership werden nicht über Raw-ASM-Grenzen optimiert.

`--emit-typed-ir` ist weiterhin der Diagnosemodus der verifizierten Hybrid-IR v2, keine neue IR-Version. Der fusionierte Vergleich ist in `--emit-ir -O1` sichtbar. Die neuen Encoderformen sind durch unabhängige GNU-as-Referenzen geprüft.

## 4. Registerheuristik bei Schleifen

`src/register_allocator.s`: Eine Rückkante auf eine bereits ausgegebene numerische Branchmarke (konservative Kostenheuristik anhand bisher größter Label-ID) senkt für diese Funktion die statische Mindestanzahl der Low-Lane-Zugriffe von fünf auf zwei. Die Rangfolge bleibt anhand exakter statischer Zugriffszahlen; maximal vier R12–R15. Eine Fehlklassifikation ändert ausschließlich die Kostenentscheidung, nicht die Legalität. Keine dynamische Schleifenanalyse, kein Spill-Scheduling oder CFG-Liveness. Gerade in Summen- und Array-Schleifen können dadurch wenig im Quellcode, aber häufig zur Laufzeit verwendete Bindungen im Register verbleiben.

## 5. Kleiner Frame: Inline-Stackprobe

Der bestehende `bjs_stack_probe`-Pfad für 1–4096 Byte prüft den Endpunkt vor der Frame-Allokation. Bei bekanntem O1-Frame dieser Größe ersetzt der Registerpass den Helper-Call durch `lea rdx,[rsp-N]; test byte ptr [rdx],0` unmittelbar vor dem unveränderten SUB RSP. Identischer geprüfter Endpunkt, identische RDX-Adresse, RAX/RCX bleiben erhalten; SUB setzt anschließend die Flags. Bei 0 Byte gibt es keine zu prüfende Frame-Seite. Größere Frames verwenden weiter den seitenweisen Helper. **Die Speicherprüfung wird nicht entfernt.** Linux und Windows verwenden denselben Lowering-Pfad. Keine neue Calling Convention; Argumente werden weiterhin in 16-Byte-Slots übergeben, und nonvolatile Register weiterhin gesichert.

## 6. Beispiel: Summe

0.0.26, innere Schleife von benchmarks/sum.bjs (O1-Dump; drei Register für i, s, n):

```asm
.LB0:
    mov rax,r12
    mov rcx,r14
    cmp rax,rcx
    jge .LB1
    mov rax,r13
    mov rcx,r12
    add rax,rcx
    mov r13,rax
    mov rax,r12
    inc rax
    mov r12,rax
    jmp .LB0
```

Der Code enthält noch vermeidbare Register-MOVs. Diese nicht ohne Nachweis der RAX/RCX-Liveness entfernen. Die Runtime wird weiterhin als Ganzes eingebettet; kleine Programme werden nur um ihren reduzierten Codeanteil kleiner.

## 7. Abnahme

```cmd
tools\build-native.cmd
bin\bitjs.exe --version
tests\smoke-native.cmd
bin\bitjs.exe examples\scalar-codegen.bjs -O0 -o scalar-O0.exe
bin\bitjs.exe examples\scalar-codegen.bjs -O1 -o scalar-O1.exe
scalar-O0.exe
scalar-O1.exe
```

```sh
./tools/build-native.sh
./bin/bitjs --version
./tests/smoke-native.sh
./bin/bitjs examples/scalar-codegen.bjs -O0 -o scalar-O0
./bin/bitjs examples/scalar-codegen.bjs -O1 -o scalar-O1
./scalar-O0
./scalar-O1
```

Die erwartete Ausgabe steht in examples/EXPECTED-SCALAR-CODEGEN.txt. Separate Entwickler-Tests: `python tests/test_scalar_codegen.py -v`, `python tests/test_windows_native_mock.py -v`, `python tests/generate_native_encodings.py --check`. Die Tests prüfen unter anderem signed/unsigned Vergleiche, boolesche Materialisierung, NaN, infinities und signed zero, 128-Bit-Widening, Typwechsel bei Slot-Reuse, 0/16/4096/4112-Byte-Frames und die zugehörigen ELF-/PE-Maschinenbytes. Die CMD-Suite bleibt bei eindeutig getrennten Ausgabedateien, begrenzten Cleanup-Versuchen und Diagnoseordner bei Fehlern.

Der frühere Apex-One-Befund bei typed.exe ist unabhängig von der funktionalen Abnahme und nicht abschließend geklärt (siehe history-0.0.25/BitJS-0.0.25-ApexOne-Befund.md). Diese Optimierungen dienen ausschließlich Codequalität/Performance; keine Änderungen zur Umgehung von Sicherheitssoftware. Auf verwalteten Windows-Rechnern Tests nur im Einklang mit der IT-Sicherheitsfreigabe durchführen.

Messdaten und Grenzen: BENCHMARKS.md. Teststatus: TESTREPORT.md.
