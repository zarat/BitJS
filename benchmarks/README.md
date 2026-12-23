# Benchmark-Suite
Siehe [BENCHMARKS.md](../docs/BENCHMARKS.md) für Eingaben, Befehle, Methodik, Vergleich und Grenzen. Originalquellen unverändert.

`./run.sh --runs 9 --baseline-compiler PFAD_ZU_0.0.19 --second-baseline-compiler PFAD_ZU_0.0.20 --compare-o0 --max-regression 5 --output result.json`

Windows analog `run.cmd`. Kein Python oder GCC nötig für Einzelprogramme mit BitJS: nur das optionale Vergleichsskript benötigt diese. Bei Gate-Fehlern werden die vollständigen Rohdaten trotzdem gespeichert. Quick-Tests messen Funktionskorrektheit, kein Performance-Gate.

0.0.22: compile_scaling.py measures paired compile wall time for generated local-variable and free-function load cases. Requires two standalone compiler binaries, no GCC for this script. See docs/BENCHMARKS.md for final results and both failed intermediate runtime gates.

0.0.23: `python benchmarks/compare_images.py --help` – vollständiger ELF/PE-Bytevergleich aller Benchmark- und Beispielwurzeln, je O0/O1, mit Vorgängerversion. Rohdaten in images-0.0.23.json und images-0.0.23.log. Separat Laufzeitgate und Compiler-Skalierung, siehe docs/BENCHMARKS.md.

0.0.24: compare_images.py --allow-o1-differences verlangt byteidentische O0-Images und protokolliert O1 bewusst geändert. Gate und Skalierung gegen 0.0.23-hotfix1, historische 0.0.19 zusätzlich in runtime gate.

0.0.26: zwei gepaarte Messläufe gegen 0.0.25 und 0.0.19 ohne
`--max-regression`-Vorgabe. Berichte enthalten auch Fälle ohne Fortschritt.
Der Parameter bleibt optional für Anwender, ist aber keine Release-Hürde.

0.0.27: XMM-residente Float-Locals und skalare XMM-Peepholes; zwei
gepaarte Messläufe gegen 0.0.26 und 0.0.19 ohne Mindestvorgabe.
Kompilierzeit und vollständiger ELF/PE-Vergleich separat dokumentiert.
Siehe docs/BENCHMARKS.md sowie gate-0.0.27.json, gate-repeat-0.0.27.json,
compile-scaling-0.0.27.json und images-0.0.27.json.

0.0.28: unveränderte Haupt-/Zusatzbenchmarks; neuer separater optionaler
Microbenchmark `python3 benchmarks/call_micro.py --baseline /pfad/0.0.27/bin/bitjs --runs 9 --output calls.json`.
Beide Varianten gegen unabhängige Prüfsumme geprüft; keine neue
Hauptbenchmark-Suite und keine Mindestbeschleunigung.
