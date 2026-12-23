# Entwicklungsprotokoll 0.0.31-overloads – 22.12.2026

Ausgangspunkt: Anwender bestätigte 0.0.30 auf Windows und WSL/Linux
inklusive Smoke und Größenvergleich. Umsetzung des Roadmap-Meilensteins
Überladung. Stabile Gruppenrecords, Signaturwahl mit statischen
Konversionskosten, Vererbungs- und Interfaceabgleich; keine Änderung
der Runtime. Neue Encoderformen für 128-Bit-Erweiterung gestagter Args.
19 gezielte Testgruppen, 168 frühere ELF/PE-Images byteidentisch.
Echte Windows-Abnahme 0.0.31 noch offen. Weitere Details OVERLOADS.md.

# Entwicklungsprotokoll 0.0.20-quality – 21.12.2026

Ausgangspunkt: externes Compilerreview des Anwenders mit reproduzierten Integer-Minimalwert-, Arraykontext-, Floatformatierungs- und Architekturproblemen. Der Anwender lieferte sieben unveränderte C/BitJS-Benchmarkpaare. Priorisierung geändert: Compilerqualität vor weiteren OOP-Features, direkte primitive Arraypfade als nächster Meilenstein.

Implementiert: INTMINLIT, kontextuelle Literaltypen, präzise f32-Quellkonvertierung, gemeinsame exakte Dezimalarithmetik beider Compilerpfade, direkte Bitwertemission, wissenschaftliche Formatierung mit privaten Bignum-Puffern. Der erste Legacy-Test deckte eine Unterschiedlichkeit der GNU-Assembler-Rundung auf; direkte IEEE-Bitwertemission behebt sie. Die kontextuelle Konstruktion eines neuen A[] aus B-Objekten ist sicher; der alte Negativtest wurde auf die weiterhin unzulässige Umwandlung eines bereits bestehenden B[] in A[] umgestellt. Altes i64[2]-Literal-Negativbeispiel wird jetzt positiv getestet und der Negativtest nutzt einen tatsächlichen Narrowing-Überlauf. Keine Tests entfernt.

Performance: Originalprogramme unter benchmarks/, eigener optionaler Runner statt nicht gelieferter Messskripte. Baseline 0.0.19, 0.0.20 und getrennt abwechselnder Versionsvergleich, unabhängige Referenzen. Resultate bestätigen Array-Engpass; keine allgemeine Laufzeitverbesserung versprochen.

Dokumentation: QUALITY.md, BENCHMARKS.md, Kapitel 28, normative Spezifikation, Architektur und Roadmap angepasst; vollständiger vorheriger Dokumentationsstand in history-0.0.19. Windows PE, API-Mocks und Bootstrap-Artefakte geprüft, echter Windows-Lauf durch Anwender erforderlich.

## 22.12.2026 – 0.0.21-array-fastpath

Regression 0.0.19/20 untersucht: Fibonacci-ASM gleich, Matrix-Float-Literale geändert; keine isolierte kausale Zuordnung der Zeiten. O1 direkte gepackte primitive Arrayloads/-stores mit konservativer Elision des Root-Snapshots, unsigned Bounds, RC==1 und COW-Fallback. Exact-Sequence-Peephole, O0-Schalter, Native-Encoder und Runtime-Template synchronisiert. Neue Differentialsuite, Win64-Mock, reproduzierbarer Drei-Versionen-Vergleich und Gate. Details OPTIMIZATION.md / BENCHMARKS.md.

## 22.12.2026 – 0.0.22-declarations

0.0.21 Windows vom Anwender bestätigt. Deklarationssuche, Hash-Indizes und reine Layoutauflösung umgesetzt. Der erste Performance-Gate deckte eine Fibonacci-Regression trotz identischem ASM-IR auf; Cacheline-Ausrichtung und kleiner Stackprobe-Pfad wurden korrigiert. Alle Messungen sind im Benchmarkverzeichnis erhalten. Vollständiger OOP-Layoutpass und typisierte IR bleiben bewusst nächste Schritte.

## 22.12.2026 – 0.0.23-typed-ir

Anwender bestätigt den CMD-Smoke-Hotfix für 0.0.22. Hotfix übernommen. Migration inkrementell statt vollständigem Parser-Neubau: fester Record-Vektor mit symbolischen Feldern, stabile Indexanker, Typvertrag aus bisheriger Binärtypisierung herausgelöst, später skalare Absenkung. Exakte Floatkontextrundung nimmt zuletzt erzeugten Record kontrolliert zurück. Die Array-Fastpaths prüfen Aufrufeffekte auch in der Hybrid-IR. Bestehende Sprach- und Runtime-ABI unverändert. 9 neue IR-Tests einschließlich realer Verifier-Mutationsfixture, 510 Integer-Oracle-Ausdrücke je O0/O1; frühere Suites plus CMD-Guard und Windows-Mock. 132/132 vollständige images gegen 0.0.22 identisch. Siehe TYPED-IR.md, TESTREPORT.md und BENCHMARKS.md. Noch keine allgemeine Optimierung und kein vollständiger CFG-/SSA-Verifier.

## 22.12.2026 – 0.0.24-constant-folding

Anwender bestätigt 0.0.23-typed-ir-hotfix1 mit realer vollständiger CMD-Smoke-Suite. Folgeversion übernimmt sämtliche Publish-Fixes. Typisierte Saves, Integer-/Bool-Unary und Statement-Branches ergänzt; in-place Regionfaltung verifiziert Originalanker und Records, faltet nur nachgewiesene zusammenhängende skalare Regionen und bewahrt Traps. Intra-Ausdruck-Konstantenweitergabe, lokales DCE nach JMP mit Label-/Direktivenbarrieren. 68/68 O0-Images byteidentisch gegen Vorversion. Zwei alte Stresstests mit konstant unerreichbarer Codegeneratorlast werden auf dynamische Bedingungen/Operanden umgestellt, Imagegrößenassertions unverändert. 10 neue Tests (verschachtelte Zufallsorakel, Trap-, Bool-/Char-, Side-Effect- und ASM-Prüfungen); sechs zusätzliche IR-Mutationsfälle. Weitere Details in CONSTANT-FOLDING.md, TESTREPORT.md und BENCHMARKS.md.

## 22.12.2026 – 0.0.25-register-allocation

Anwender bestätigt echte Windows- und WSL/Linux-Smokes 0.0.24, O0/O1-Folding-Ausgabe identisch. Cleanup-Warnung: Existenzcheck statt potentiell alten ERRORLEVEL und drei begrenzte Versuche. Lexikalischer Slotcursor separat vom Frame-Peak. Physischer Pass nach Lowering/Peepholes, maximal vier nonvolatile Register, ursprüngliche Low-Slots dienen als Save-Zellen; RDX-High-Lane und Ownership bleiben. Neuer Encoder für MOV, keine Runtime-Änderung. Neue gezielte Tests, Vergleich aller Originalbenchmarks gegen 0.0.24 und 0.0.19. Details REGISTER-ALLOCATION.md.

## 22.12.2026 – 0.0.26-scalar-codegen

Anwender bestätigt 0.0.25 auf Windows; fordert tatsächliche Performance statt aufwendiger Änderungen und lehnt starres 20%-Ziel ab. Low-only Slot-Emission, verifizierte Compare-Branch-Fusion, Loop-Kostenheuristik, Inline-Stackprobe. Originalbenchmarkvergleich 0.0.25/0.0.19. Kein Windows-AV-Workaround; frühere Meldung separat dokumentiert.

## 22.12.2026 – 0.0.27-xmm-codegen

Fortsetzung der gezielten Performancearbeit nach 0.0.26. XMM-Typmasken, Registerbank, Transfer-Peepholes und neue Encoderformen. Kein implizites main auf Anwenderwunsch. Unveränderte Originalbenchmarks; keine feste Laufzeitvorgabe.


## 22.12.2026 – 0.0.28-call-codegen

Anwender bestätigt 0.0.27 auf echtem Windows und Linux/WSL:
Build und Smoke erfolgreich, identische erwartete XMM-Ausgabe O0/O1.
0.0.28: gezielte interne Einzelargument-Konvention und konservatives
Leaf-Inlining; komplexe Calls bleiben unverändert. Keine neuen
Sprachfeatures und keine feste Mindestlaufzeit.

## 22.12.2026 – 0.0.29-runtime-linking

0.0.28 vom Anwender real auf Windows und Linux/WSL bestätigt.
Runtime-Profile statt riskantem vollständigen Objektlinker:
Mindestprofil im gemeinsamen Exportmanifest, bedingte Assembly-Gruppen,
acht neu verlinkte Templates, selection zwischen den beiden Encoderpässen,
Null-Export-Check und größenrelative Verifikation. Erste Regression im
isolierten Input-Mock: RUNTIME_PROFILE war nicht definiert, Default 4
für den isolierten Assembler ergänzt. Keine Tests entfernt. Die vier
Profile, Kontrollflüsse, Bounds-/Divisionstraps, globalen Slots,
Windows-Snapshot und -O0-Identität separat geprüft. Historische Doku in
history-0.0.28. Profil-Linking ist kein beliebiger per-Funktion-Linker;
Compilergröße steigt, Nutzprogrammgröße sinkt. Details RUNTIME-LINKING.md.

## 22.12.2026 – 0.0.30-function-linking

0.0.29 durch Anwender real auf Windows und WSL/Linux vollständig bestätigt.
Auf Anwenderwunsch die Profilduplikate durch funktionsbasierten nativen
Runtime-Linker ersetzt: 158 verschiebbare Einheiten/Target, echte
Assembler-PC32-Relokationen, graphbasierte Auswahl, erneutes PE-/ELF-
Layout, selektives PE-IAT/ILT. O0 vollständig mit neuem Layout.
Initiale Tests deckten PE-Zeitstempel von objcopy auf: gestripptes
Referenzimage direkt erneut mit GNU ld --no-insert-timestamp gelinkt.
Test-Mock musste für STD_INPUT_HANDLE einen nichtnull Win32-Handle
zurückgeben (Linux fd 0 ist kein gültiger Win32-Handle). Beide Ursachen
korrigiert, Tests erneut erfolgreich ausgeführt. Alte Profilexport-
Erwartung durch unabhängigen Graph-/Byte-/Importoracle ersetzt;
alle bisherigen Funktionstests erhalten.
