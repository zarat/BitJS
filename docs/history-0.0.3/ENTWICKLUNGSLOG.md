# Entwicklungsprotokoll 0.0.3-toolchain – 19.12.2026

## Ausgangspunkt
0.0.2-ownership mit 136 Tests (135 pass/1 Windows-Skip), dynamischen UTF-8-Strings, Integer bis 64 Bit und Hand-PE-Header. Der Anwender beobachtete auf seinem Windows-Rechner erfolgreiche Kompilation nach einem vorübergehenden Dateisperrenfehler und korrekte Emoji-Ausgabe mit Codepage 65001. Separate Apex-One-Erkennung Cryp_Xin1 blieb ungeklärt. Vorherigen Stand als history-0.0.2 dokumentiert; Originalrelease unverändert.

## Umgesetzte Arbeitsschritte

1. GNU ld i386pep auf Linux untersucht und mit echten KERNEL32-Importdeskriptoren geprüft. Flat-PE-Pfad durch Standard-GNU-Linker ersetzt. Alte Header in history-0.0.2/legacy-pe archiviert. Compiler-/Runtime-BSS vereinheitlicht. Importbibliothek aus kernel32.def via dlltool oder GNU-ld-Fallback; temporäre Exportnamen-Datei nie ausgeführt, nicht ausgeliefert.
2. Windows-Ausgabe mit GetConsoleMode verzweigt: MultiByteToWideChar + WriteConsoleW für echte Konsole, WriteFile für Pipes/Dateien. Shadow Space/Stackalignment separat hergestellt, Blockgrenzen an UTF-8-Skalaren und Teilwrites berücksichtigt. Keine Änderung der globalen Codepage.
3. Lexer um **, ++, --, ? und Compound-Token erweitert. Präzedenzparser implementiert rechtsassoziative Integer-Potenz und bedingten Ausdruck; nur gewählter ?: Zweig wird ausgeführt. Prä-/Postfixupdate auf benannten mutable Integern und Compiler-Assignment-Helfer auch für for-Updates ergänzt. String += übernimmt Ownership korrekt.
4. i128/u128 in Typ-/Token-/Breitentabelle und Literal-Lexing implementiert. Exakte positive Magnitude bis 2^128−1 durch Carry- und Overflowprüfung; alte unsuffigierte i64-Grenze beibehalten. Stackslot-/Parameterkonvention auf 16 Byte erweitert, Zweiwort-Rückgabe in RDX:RAX und Cleanup gesichert; Integer-Promotion/Cast und Ausgabepfade angepasst.
5. Native 128-Bit-Arithmetik in runtime/int128.s: Kreuzprodukte, Wortshifts, signed/unsigned Compare, 128-stufige restoring Division, Signbehandlung, Remainder und Overflow-Trap, Exponentiation und Dezimaldarstellung per Wortdivision. Kein BigInt/Float-Ersatz, keine Auswertung in Python. Compiler emittiert Addition/Subtraktion/Bitoperationen direkt.
6. Negativ-/Grenzwerttests, 1.920 128-Bit-Rechenergebnisse gegen Python-Ganzzahlen, PE-Importdeskriptor-Prüfung, reproduzierbarer PE-Link, Linux-Mock der Windows-Console-API mit Teilwrites und UTF-16-Argumentprüfung, lange UTF-8-Umleitung. Alte Funktionstests beibehalten, nur Tests für nun implementierte Typen, Versionsnummer und PE-Struktur aktualisiert.
7. Compiler-Cache über Quell-/Versionssignature gegen versehentliche Wiederverwendung einer alten Binärdatei abgesichert. Dateisperrenfehler (WinError 32/33) erklären; vorhandenes Ziel bei fehlgeschlagenem Ersetzen erhalten. Mocktest bildet Sharing Violation nach. Kein automatischer Versuch, Endpoint-Protection zu umgehen.
8. Neue Beispiele, erwartete Ausgaben, README, Windows-Validierungsplan, normative Sprachreferenz, Architektur, Ownership, Roadmap, Status, Testreport und Changelog aktualisiert. Quellcode-only ZIP und SHA-256-Manifest gewählt; keine EXE, ELF, .o, import .a/.dll oder Stamps im Archiv.
9. Abschließender Test: 181 Tests, 180 bestanden/1 Windows-Skip. Vollständiges Archiv unabhängig vom bestehenden Build-Verzeichnis neu bauen und testen (siehe externe Verifikation).

## Bewusste Designentscheidungen

- ** hat höhere Priorität als * und ist rechtsassoziativ; unary bindet noch stärker. Negative signed Exponenten Laufzeitstatus 75. Modulo-Arithmetik zur bisherigen Integer-Semantik passend. Float-Potenz noch nicht.
- Compound-Zuweisung ist Anweisung, nicht Expression; kein implizites verlustbehaftetes Narrowing. ++/-- auf einer mutable Integerbindung, nicht auf allgemeinen Lvalues/char/float. ?: braucht identische Zweigtypen und bool; keine nullable-Operatoren ohne Typmodell für null.
- Uniforme private 16-Byte-Slots reduzieren Komplexität des Bootstrap-Compilers, kosten aber für kleine Typen zusätzlichen Stack-/Speicherplatz. Interne ABI gegenüber 0.0.2 nicht binärkompatibel; Programme immer komplett neu übersetzen. 128-Bit↔Float-Casts noch nicht, weil exakte Rundungs-/Range-Regeln gesondert implementiert werden müssen.
- Standardlinker bedeutet keine garantierte Sicherheitsfreigabe. Quellcode-Release statt Binärdistribution; Windows-Abnahme, tatsächliche ASLR/Unwind/SEH, Signierung und vollständige Produktionshärtung offen. Linux-API-Mock ist kein Windows-Loader-Test.
- Kein AST/IR-Refactor parallel in diesen Release gezwungen. Als nächste strukturelle Arbeit vorgesehen, um Arrays/Slices, Pointer und deren Ownership-/ABI-Verträge nicht in den einpassigen Parser hinein zu verkomplizieren.
