# Native Eingabe und Ausgabe – BitJS 0.0.14-oop-access-static

## Schnittstelle

| Builtin | Rückgabe | Verhalten |
|---|---|---|
| read() | string | Liest eine UTF-8-Zeile (ohne LF bzw. CRLF) |
| readChar() | char | Liest den nächsten Unicode-Skalarwert, auch NUL/CR/LF |
| readInt() | i64 | Liest eine Zeile und parst eine signed Dezimal-Ganzzahl |
| readFloat() | f64 | Liest eine Zeile und parst eine IEEE-754 binary64-Dezimalzahl |
| eof() | bool | Prüft das Eingabeende ohne Verbrauch, ggf. blockierend |
| write(expr); | – | Gleiche Formatierung wie print, ohne angehängtes LF |
| print(expr); | – | Gleiche Formatierung wie bisher, mit genau einem angehängten LF |

Die fünf Eingabebuiltins erwarten null Argumente und sind reservierte Namen. Sie können als Ausdruck oder eigenständige Anweisung verwendet werden. Ein verworfenes read()-Resultat wird automatisch freigegeben. write und print sind Anweisungen, keine Wertfunktionen; sie akzeptieren einen primitiven Nicht-void-Wert. String-Ownership bleibt unverändert; Arrays können nicht direkt geschrieben, ihre Elemente aber ausgegeben werden.

```typescript
function main(): i32 {
    write("Name: ");
    let name: string = read();
    write("Alter: ");
    let age: i64 = readInt();
    print(`Hallo ${name}, Alter: ${age}`);
    return 0;
}
```

## Zeilen, Unicode und EOF

- read() liest bis LF, entfernt dieses und ggf. genau ein unmittelbar vorhergehendes CR. Eine letzte nichtleere Zeile ohne LF wird zurückgegeben; dabei bleibt ein abschließendes CR erhalten. Eine leere Zeile ist ein gültiger leerer String.
- Zeilenlimit: 1 MiB UTF-8 vor LF (einschließlich eines ggf. vorhandenen CR), nicht die allgemeine Stringgrenze von 64 MiB. Bei Überschreitung Status 79.
- Alle Eingabefunktionen teilen einen gepufferten stdin-Strom (kein Mehrfachlesen durch separate Puffer). readChar() konsumiert einen Skalar, nicht ein Graphem und nicht eine physische Taste. Insbesondere zählen CR und LF als separate Skalare. Wenn danach read() aufgerufen wird, liest es den Rest der aktuellen Zeile.
- UTF-8 wird streng geprüft, einschließlich mehrbyteiger Sequenzen über Puffergrenzen, ungültigen Fortsetzungsbytes, Overlongs, Surrogaten und Werten >U+10FFFF. Ungültige Eingabe beendet das Programm mit Status 78. Gültige NUL-Bytes und ein etwaiger UTF-8-BOM werden als normale Zeichen behandelt.
- eof() ist true, wenn kein weiteres Byte verfügbar ist, nachdem die OS-Eingabe EOF gemeldet hat; es verbraucht nichts und kann blockieren, bis Daten oder EOF vorliegen. Es ist kein Polling-API. Sobald EOF beobachtet wurde, bleibt der Status gesetzt. read()/readChar()/readInt()/readFloat() ohne weitere Daten: Status 76. Dadurch ist eine leere Zeile nicht mit EOF identisch.
- Für Linux-TTYs bleibt die Terminalkonfiguration unverändert (normalerweise Canonical-Modus, Enter löst Eingabelieferung aus). Ctrl+D am leeren Prompt liefert normalerweise EOF. Windows: native Console-Handles nutzen ReadConsoleW; führendes Ctrl+Z am Beginn eines Console-Read wird als EOF behandelt. Ctrl+Z mit Enter ist der vorgesehene Test, das tatsächliche Verhalten hängt vom Console-Modus ab und wurde noch nicht auf Windows geprüft. Dateien/Pipes behandeln U+001A als normales Zeichen.
- Keine raw-key/echo/Terminal-Modus-API, keine asynchrone Eingabe, keine Dateihandles auf Sprachebene.

## Zahlen

Beide Zahlenfunktionen lesen **genau eine ganze Zeile** und entfernen ASCII-Leerraum (Space, Tab sowie U+0009..U+000D) an Anfang/Ende. Mehrere Zahlen in derselben Zeile, innere Leerzeichen, BOM, NUL, Leerzeile oder weitere unerlaubte Zeichen werden abgelehnt. Keine Locale-Abhängigkeit.

### readInt
Grammatik: `[+-]?[0-9]+`, führende Nullen erlaubt. Bereich −9223372036854775808 bis 9223372036854775807. Exakter Overflow-Check während der Ziffernakkumulation. Kein Hex-, Binär-, Oktalformat, keine automatische i128/u128-Erweiterung.

### readFloat
Grammatik: `[+-]?([0-9]+(\.[0-9]*)?|\.[0-9]+)([eE][+-]?[0-9]+)?`. Dezimalpunkt, kein Komma/Hex/NaN/Inf/Suffix. Beispiele: 3.125, -0, .5, 2., +1e3.
- Ergebnis ist exakt gemäß IEEE-754 round-to-nearest ties-to-even aus der dezimalen Rationalzahl gerundet, einschließlich subnormaler Werte und negativer Null. Eine zu kleine Magnitude kann zu +/-0 runden. Ein zu großer Wert, der zu Infinity runden würde, ist Status 77.
- Ressourcenbegrenzung: maximal 768 signifikante Dezimalziffern (ab erster Nichtnull, einschließlich nachfolgender Nullen); expliziter Exponent betragsmäßig max. 1.000.000; Zeilenlimit wie oben. Nullwerte mit führenden Nullen werden nicht künstlich durch die Signifikanzgrenze gekürzt. Diese Grenzen sind Designentscheidungen für den Bootstrap.
- Native Assembly: 4096-Bit-Arbeitszahlen (64 Little-Endian-u64-Limbs) für Zähler und Nenner; dezimale Ziffernakkumulation und Potenzen von 10; Normalisierung auf [1,2), binäre Mantissenbits per Shift/Subtraktion, exakte Restprüfung für Rundung und Packen von Exponent/Fraction. Kein Aufruf von strtod, keine C-Runtime und keine Float-Näherung beim Parsen.
- Wichtig: der bestehende **Ausgabeformatierer** von print/write/toString verwendet im gewöhnlichen Bereich weiter sechs Nachkommastellen; für sehr kleine und große endliche Nichtnullwerte seit 0.0.20 wissenschaftliche Notation. Das Festformat beschränkt die Darstellung, nicht die Genauigkeit von readFloat. Raw-bit-Tests prüfen die vollständige binary64-Repräsentation.

## Laufzeitcodes

| Code | Fehler |
|---:|---|
| 74 | OS-I/O fehlgeschlagen |
| 76 | EOF bei angeforderter Eingabe |
| 77 | Ungültige Zahl oder Zahlenbereich/Ressourcengrenze |
| 78 | Ungültige Unicode-Eingabe |
| 79 | Eingabezeile größer als 1 MiB |

Fehler sind deterministische Prozess-Traps mit stderr; keine Exceptions, kein tryRead/Option/Result oder automatische Eingabewiederholung in 0.0.4.

## Native Implementierung
- runtime/input.s: read-ahead, EOF, UTF-8 validieren/kodieren, Zeilenpuffer, Dezimal-i64, OS-Eingabe und Diagnosen.
- runtime/input_float.s: exakter Dezimal-zu-f64-Parser und bounded Limb-Arithmetik.
- runtime/data.s: etwa 1 MiB zusätzlicher BSS-Zeilenpuffer, 4 KiB Read-ahead, zwei 512-Byte-Bigint-Arbeitsbereiche, unter Windows 1024 Byte UTF-16-Puffer sowie Statuswörter. BSS wird vom Betriebssystem zero-fill reserviert, nicht als 1 MiB im Dateikörper gespeichert. Kein dynamischer Eingabe-Allocator außer neu erzeugten owned Strings.
- Windows: GetStdHandle(STD_INPUT_HANDLE), GetConsoleMode; ReadConsoleW für Konsolen, WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS) mit vollständigen Surrogatpaaren (High-Surrogat am Blockende wird in nächsten Read übernommen); ReadFile für Datei/Pipe. Linux: read-Syscall, EINTR-Retry. Kein Codepage-Wechsel.
- write() benutzt vorhandene Wert-zu-String-Formatierung, gibt owned temporäre Handles frei und hängt kein LF an. Compiler-Whole-Source-read_input bleibt separat.
- Single-threaded, nicht reentrant; keine native Windows-Ausführung hier. Der Windows-Mock testet die Aufrufkonvention, Eingabepuffer, Surrogatgrenzen, Ctrl+Z, Datei-/Pipe-Splitting und Broken-Pipe-EOF, nicht die echte Windows-API.

## Manuelle Tests

Linux:
```sh
./bin/bitjs examples/input.bjs -o input
./input
./input < examples/INPUT-0.0.4.txt
./bin/bitjs examples/input-lines.bjs -o input-lines
./input-lines < examples/INPUT-LINES-0.0.4.txt
```

Windows CMD:
```bat
tools\build-native.cmd
bin\bitjs.exe examples\input.bjs -o input.exe
input.exe
input.exe < examples\INPUT-0.0.4.txt
bin\bitjs.exe examples\input-lines.bjs -o input-lines.exe
input-lines.exe < examples\INPUT-LINES-0.0.4.txt
```

Erwartete Ausgaben ohne Terminalecho: examples/EXPECTED-0.0.4.txt. Bei einer tatsächlich interaktiven Konsole ist Eingabe-Echo vom Betriebssystem sichtbar. Eventuelle Sicherheitsmeldungen nach Unternehmensrichtlinie behandeln, Schutz nicht abschalten. Die Testdateien sind UTF-8 ohne BOM.
