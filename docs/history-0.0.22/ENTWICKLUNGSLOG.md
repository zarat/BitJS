# Entwicklungsprotokoll 0.0.20-quality – 21.12.2026

Ausgangspunkt: externes Compilerreview des Anwenders mit reproduzierten Integer-Minimalwert-, Arraykontext-, Floatformatierungs- und Architekturproblemen. Der Anwender lieferte sieben unveränderte C/BitJS-Benchmarkpaare. Priorisierung geändert: Compilerqualität vor weiteren OOP-Features, direkte primitive Arraypfade als nächster Meilenstein.

Implementiert: INTMINLIT, kontextuelle Literaltypen, präzise f32-Quellkonvertierung, gemeinsame exakte Dezimalarithmetik beider Compilerpfade, direkte Bitwertemission, wissenschaftliche Formatierung mit privaten Bignum-Puffern. Der erste Legacy-Test deckte eine Unterschiedlichkeit der GNU-Assembler-Rundung auf; direkte IEEE-Bitwertemission behebt sie. Die kontextuelle Konstruktion eines neuen A[] aus B-Objekten ist sicher; der alte Negativtest wurde auf die weiterhin unzulässige Umwandlung eines bereits bestehenden B[] in A[] umgestellt. Altes i64[2]-Literal-Negativbeispiel wird jetzt positiv getestet und der Negativtest nutzt einen tatsächlichen Narrowing-Überlauf. Keine Tests entfernt.

Performance: Originalprogramme unter benchmarks/, eigener optionaler Runner statt nicht gelieferter Messskripte. Baseline 0.0.19, 0.0.20 und getrennt abwechselnder Versionsvergleich, unabhängige Referenzen. Resultate bestätigen Array-Engpass; keine allgemeine Laufzeitverbesserung versprochen.

Dokumentation: QUALITY.md, BENCHMARKS.md, Kapitel 28, normative Spezifikation, Architektur und Roadmap angepasst; vollständiger vorheriger Dokumentationsstand in history-0.0.19. Windows PE, API-Mocks und Bootstrap-Artefakte geprüft, echter Windows-Lauf durch Anwender erforderlich.

## 22.12.2026 – 0.0.21-array-fastpath

Regression 0.0.19/20 untersucht: Fibonacci-ASM gleich, Matrix-Float-Literale geändert; keine isolierte kausale Zuordnung der Zeiten. O1 direkte gepackte primitive Arrayloads/-stores mit konservativer Elision des Root-Snapshots, unsigned Bounds, RC==1 und COW-Fallback. Exact-Sequence-Peephole, O0-Schalter, Native-Encoder und Runtime-Template synchronisiert. Neue Differentialsuite, Win64-Mock, reproduzierbarer Drei-Versionen-Vergleich und Gate. Details OPTIMIZATION.md / BENCHMARKS.md.

## 22.12.2026 – 0.0.22-declarations

0.0.21 Windows vom Anwender bestätigt. Deklarationssuche, Hash-Indizes und reine Layoutauflösung umgesetzt. Der erste Performance-Gate deckte eine Fibonacci-Regression trotz identischem ASM-IR auf; Cacheline-Ausrichtung und kleiner Stackprobe-Pfad wurden korrigiert. Alle Messungen sind im Benchmarkverzeichnis erhalten. Vollständiger OOP-Layoutpass und typisierte IR bleiben bewusst nächste Schritte.
