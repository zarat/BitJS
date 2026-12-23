# Entwicklungsprotokoll 0.0.4-input – 20.12.2026

## Ausgangspunkt und Auftrag
0.0.3-toolchain, 181 Tests (180 bestanden / ein Windows-Skip), i128/u128, Operatoren, standardisierte PE-Toolchain und Unicode-Ausgabe. Der Anwender fragte nach einer read-Methode und bestätigte die vorgeschlagene Erweiterung. Eingabe und write() werden deshalb bewusst vor dem großen AST/IR-Umbau umgesetzt. Die bisherige Dokumentation wurde nach history-0.0.3 kopiert; Originalrelease unverändert.

## Umsetzung
1. Lexer/Token und Parser um read(), readChar(), readInt(), readFloat(), eof() (null Argumente, statische Rückgabetypen) und write(expr); erweitert. Builtin-Aufruf als Ausdruck oder eigenständige Anweisung. Verworfener read()-String wird released.
2. Programm-Eingabe vom Compiler-Whole-Source-Leser getrennt. input_fill liest nur einen Block; input_peek, input_take und input_scalar verwalten gemeinsamen stdin-Strom. eof() verbraucht kein Byte; read-Zeilen und readChar konsumieren denselben Puffer. LF/CRLF, EOF-Schlusszeilen, NUL, BOM und eingebettete Unicode-Skalare geprüft.
3. Linux nativ read-Syscall mit EINTR-Retry. Windows ReadConsoleW bei GetConsoleMode-Erfolg, 512-Codeunit-Blöcke und Übernahme eines einzelnen High-Surrogats. WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS); ReadFile für Datei/Pipe. Keine Codepage- oder Terminalmodusänderung. Kernel32-Importbibliothek um zwei API-Namen erweitert.
4. Strikte UTF-8-Dekodierung vor String-Erzeugung, über Puffergrenzen hinweg; Überlängen und ungültige Skalare abgewiesen. Fixierter 1 MiB Line-Scratch, owned String wird kopiert; numerische Eingabe arbeitet direkt am BSS-Span. Neue deterministische Codes 76–79.
5. Native readInt-Dezimalakkumulation mit unsigned mul/carry und signed-i64-Bereichsprüfung einschließlich MIN_i64. Keine implizite String-Zahlen-Konvertierung.
6. Native readFloat-Dezimalparser mit zwei 4096-Bit-Arbeitszahlen. Exakte Rationalzahl, Bitlängen-/Shift-Normalisierung, Mantisse und Rundung über ganzzahligen Restvergleich, normals/subnormals/signed zero; kein libc strtod und keine Float-Näherung. 768 signifikante Ziffern und Exponent ±1.000.000 sind bewusst dokumentierte Ressourcengrenzen.
7. bjs_write_string von bjs_print_string getrennt; write() nutzt dieselbe vorhandene Wert-zu-String-Formatierung ohne LF. Ownership für temporäre Werte beibehalten; print-Ausgabe unverändert.
8. Tests für Fehlereingaben, Unicode, Puffergrenzen, Zeilen-/Zahlgrenzen, Rückgaben/Ownership, exakte f64-Bitvektoren und i64-Oracle, offene Eingabepipe (Prompt und Eingabe ohne stdin zu schließen). Windows-Input-Mock prüft ABI, Split-Surrogate, UTF-8-Dateipfad, Broken-Pipe-EOF und Ctrl+Z. PE-Strukturtest erwartet neue echte Importdeskriptoren.
9. Aktuelle Quellen: 213 Tests (212 erfolgreich, ein nativer Windows-Test übersprungen). 1.522 f64-Bitvergleiche und 303 i64-Eingabewerte; bestehender 1.920 128-Bit-Oracle weiterhin grün. Neue Beispiele und UTF-8-Eingabedateien, erwartete Ausgaben, vollständige Dokumentation und Quellcode-ZIP. Frische ZIP-Verifikation separat im Prüfprotokoll.

## Bewusste Entscheidungen und Grenzen

- read() liest eine Zeile, nicht beliebige Dateipfade; readInt/readFloat konsumieren ganze Zeilen, keine whitespace-token-Scanner. write() dient für Prompt. eof() ist eine zusätzliche Bool-Eingabefunktion, da null/Option fehlen; EOF wird andernfalls bewusst als Trap behandelt.
- readChar() liest einen Unicode-Skalar (keine Taste/Graphemgruppe); im üblichen Terminal-Zeilenmodus bleibt Enter erforderlich. Ctrl+Z-EOF-Regel für Windows ist implementiert, echte Terminal-/Loader-Abnahme steht aus.
- Zahlformat locale-neutral, Dezimalpunkt; keine NaN/Inf, Überlauf ist Fehler, Unterlauf darf zu signed zero runden. Float-Eingabe ist bitgenau, die vorhandene Textformatierung bleibt auf sechs Nachkommastellen begrenzt. Kein readUInt/readDouble/readPrompt, keine readFile/writeFile oder tryRead-Fehlerbehandlung, kein Raw-Key-Input.
- Neue Eingabe-Builtins sind reserviert: alte eigene Funktionen gleichen Namens müssen umbenannt werden. AST/IR noch nicht implementiert.
- Static BSS-Scratch erlaubt einfachen verlässlichen Bootstrap, vergrößert den virtuellen Speicherbedarf (etwa 1 MiB auch bei Programmen ohne Eingabe). Keine Reentranz/Threads.
- Weiterhin source-only wegen früherer unbeurteilter Apex-One-Meldung; keine AV-Freigabe, keine Sicherheitsausnahmen. Native Windows-Ausführung nicht bestätigt. Benutzer hat Python 3.12.12 ohne py-Launcher; aktuelle Windows-Anleitung nutzt python direkt.
