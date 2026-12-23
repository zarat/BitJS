# BitJS 0.0.19 – Module, Import und Export

Normativer Sprachvertrag für 0.0.19-modules. Die bisherige statisch typisierte Sprache einschließlich Klassen, Interfaces, Referenzsemantik und Generics (GENERICS.md) bleibt erhalten. Der native Compiler übersetzt jetzt zusätzlich einen Graphen aus .bjs-Quelldateien zu **einem** ELF64- oder PE32+-Programm. Die Benutzer benötigen weder Python noch einen externen Assembler, Linker, Präprozessor oder Paketmanager.

## 1. Syntax

```bjs
import { User, Role } from "./models.bjs";
import { List as Collection } from "./collections/list.bjs";
import "./startup.bjs";
```

- Importanweisungen gehören an den Anfang einer Datei, vor ihre erste Deklaration. Kommentare und Leerraum sind zulässig.
- In geschweiften Klammern stehen null oder mehr exportierte Namen, durch Kommas getrennt. Ein abschließendes Komma ist möglich. `as` legt einen lokalen Alias fest. Ein leerer Import (`import {} from "./file.bjs";`) hat die gleiche Lade-/Initialisierungssemantik wie der reine Seiteneffektimport.
- `export` steht unmittelbar vor einer Deklaration auf Dateiebene: `class`, `abstract class`, `final class`, `struct`, `enum`, `interface`, `function`, `let` oder `const`. Auch generische Varianten dieser Typen/Funktionen können exportiert werden.
- `import` und `export` sind reservierte Wörter. `from` und `as` sind kontextuelle Schlüsselwörter bei Imports; sie bleiben sonst normale Bezeichner. Die Präfixe `__bjs_m_` und `__bjs_g_` sind in Modulquellen für Compiler-intern erzeugte Namen reserviert.
- Semikolons am Ende jedes Imports und der Bindungsdeklarationen sind Pflicht. Die Syntax für Typen und Funktionen ändert sich sonst nicht.

## 2. Namensauflösung und Typidentität

Jede geladene Datei bildet einen eigenen Modulnamensraum. Ohne explizites export bleiben freie Deklarationen privat für die Datei. Andere Dateien müssen die exportierten Namen ausdrücklich importieren. Ein Import ist kein Re-Export. Ein Modul kann einen eigenen exportierten Adapter bzw. eine eigene Wrapper-Funktion definieren, um einen Vertrag weiterzugeben.

Zwei Module dürfen denselben privaten oder exportierten Bezeichner verwenden. Bei Importen in dieselbe Datei sind dafür unterschiedliche lokale Aliase erforderlich. Kollisionen zwischen zwei Imports oder zwischen Imports und eigenen Dateiscope-Deklarationen sind Fehler. In Modulen teilen sich freie Typ-, Funktions- und Bindungsnamen einen Dateiscope-Namensraum. Lokale Variablen und Parameter dürfen diesen wie bisher lexikalisch verdecken; Klassenmember gehören weiter zum jeweiligen Klassenscope. Klassen-Zugriffsschutz bleibt unverändert: Ein exportierter Typ macht seine private/protected Member nicht öffentlich.

Ein Alias verweist auf genau dieselbe Deklaration, denselben nominalen Typ oder denselben globalen Slot. Er erzeugt keine Kopie. Zwei unabhängig deklarierte Klassen/Structs/Enums/Interfaces mit gleichem Namen und gleicher Definition sind weiterhin unterschiedliche nominale Typen. Importierte mutable globale let-Bindungen sind les- und schreibbar; bei const bleiben die normalen Unveränderlichkeitsregeln bestehen. Lokale Schattenvariablen sind unabhängig.

Nur die parameterlose main-Funktion der als CLI-Eingabe angegebenen Wurzeldatei ist der Programmeinstieg. Eine importierte Funktion namens main kann (sofern exportiert) unter anderem Namen importiert und normal aufgerufen werden. Sie ersetzt nicht die main-Funktion der Wurzeldatei. Wie zuvor muss der Einstieg i32, i64 oder void zurückgeben.

## 3. Pfade und Modulgraph

- Importpfade sind doppelt gequotete, relative UTF-8-Dateipfade mit explizitem `./` oder `../` und kleingeschriebener Endung `.bjs`. Immer / als Trenner, auch auf Windows. Pfade mit Leerzeichen und Unicode sind möglich; Backslash, Doppelpunkt, rohe Steuerzeichen und Escapes sind unzulässig. Keine absolute Pfade, Paketnamen oder URL-Imports. Der zusammengesetzte Pfad einschließlich abschließender NUL darf höchstens 4064 Bytes umfassen (zusätzliche OS-Grenzen möglich).
- Auflösung relativ zum Verzeichnis des importierenden Moduls, nicht zum Arbeitsverzeichnis. Eine Quelle in models darf z. B. `import { X } from "../common.bjs";` verwenden. Der Compiler kollabiert .. nicht lexikalisch über Symlinks; das Betriebssystem löst den Pfad auf.
- Quelldateien müssen gültiges UTF-8 ohne rohe NUL-Bytes sein. Jede importierte Quelle wird ebenso validiert wie die Wurzel. Reguläre Quelldateien, keine FIFOs/Verzeichnisse. Eine fehlende/nicht lesbare Datei oder ein fehlender Export beendet die Kompilation mit Fehler.
- Deduplication anhand tatsächlicher Dateiidentität (Linux device/inode; Windows volume/file index), nicht bloßer Pfadschreibweise: Mehrfachimporte, z. B. über einen Diamond-Graphen, erzeugen nur eine Deklarationsmenge und eine Initialisierung. Der Loader kann dieselbe Datei erneut öffnen, um ihre Identität festzustellen.
- Zyklen im Importgraphen werden gemeldet (auch reine Typimporte). Maximal 128 gleichzeitig aktive Module inkl. Wurzel als Schutz des Compiler-Stacks; keine feste Gesamtzahl an Modulen. Beliebige getrennte Abhängigkeiten bis Ressourcen-/Imagegrenzen. Compiler ist noch nicht zur Verarbeitung nichtvertrauenswürdiger Quellen freigegeben; relative Imports können bewusst das Projektverzeichnis verlassen.
- Der Compiler prüft Eingabe-/Ausgabeidentität auch für importierte Dateien, damit kein Ausgabeprogramm eine Quelldatei überschreibt. Fehlgeschlagene Kompilationen veröffentlichen keine neue Ausgabe.

## 4. Initialisierungsreihenfolge und Ownership

Abhängigkeiten werden tiefenorientiert in Importreihenfolge verarbeitet: jede Datei erst nach ihren Abhängigkeiten und dann ihre freien Deklarationen in Quellreihenfolge. Für eine Datei A, die B und C importiert, wobei beide D importieren, ist die Initialisierungsreihenfolge D, B, C, A. Globale let/const-Bindungen und statische Klassenfelder werden wie vorher vor main genau einmal initialisiert. Beim normalen Programmende werden verwaltete Werte in umgekehrter Slot-Reihenfolge freigegeben. Ein Seiteneffektimport führt keine frei stehenden Anweisungen aus (diese sind nicht erlaubt); er erfasst die Deklarationen und deren Initialisierer. Auch nicht referenzierte globale Initialisierer einer geladenen Datei laufen.

Die bisherigen Regeln für Deklarationsreihenfolge, sichere Defaults (insbesondere keine implizit null-initialisierten Klassenreferenzen), COW-Werttypen, RC-Referenzen und Zyklen in Objektgraphen gelten unverändert. Imports lösen keine allgemeinen Forward-Deklarationen innerhalb einer Datei ein. Generische statische Felder werden bei der jeweiligen konkreten Spezialisierung in die geordnete Slotliste aufgenommen; die generische Vorlage selbst allokiert keine statischen Slots.

## 5. Vollständiges OOP-Projekt

Im mitgelieferten examples/modules/ liegen drei Quelltexte:

### models/user.bjs

```bjs
function normalize(value: string): string {
    return value;
}
export class User {
    private userName: string;
    constructor(name: string) { this.userName = normalize(name); }
    name(): string { return this.userName; }
}
```

### collections/list.bjs

```bjs
export class List<T> {
    private items: T[] = [];
    push(value: T): void { this.items.push(value); }
    get(index: i64): T { return this.items[index]; }
    count(): i64 { return this.items.length; }
}
```

### main.bjs

```bjs
import { User } from "./models/user.bjs";
import { List as Collection } from "./collections/list.bjs";

function normalize(value: string): string {
    return value + "!";
}
function main(): void {
    let users = new Collection<User>();
    users.push(new User(normalize("Nadine")));
    users.push(new User("Manuel"));
    print(users.get(0).name());
    print(users.get(1).name());
    print(users.count());
}
```

Ausgabe:

```text
Nadine!
Manuel
2
```

Die private freie Funktion normalize in models/user.bjs und gleichnamige Funktion in main.bjs haben getrennte Identitäten. Die Klasse User bindet ihre eigene normalize; der Aufruf in main bindet die lokale Version. Die generische Klasse List<T> steht in einer dritten Datei. Collection ist ein Alias derselben Klasse, keine zweite Vorlage.

Windows CMD (Quellarchiv, im bitjs-Verzeichnis):

```cmd
where as.exe && where ld.exe && where dlltool.exe
tools\build-native.cmd
bin\bitjs.exe --version
bin\bitjs.exe examples\modules\main.bjs -o modules.exe
modules.exe
tests\smoke-native.cmd
```

Linux (Quellarchiv, im bitjs-Verzeichnis):

```sh
command -v as ld
./tools/build-native.sh
./bin/bitjs --version
./bin/bitjs examples/modules/main.bjs -o modules
./modules
./tests/smoke-native.sh
```

Beim Binärarchiv entfällt der Bootstrap: unter Windows `bitjs.exe examples\modules\main.bjs -o modules.exe`; unter Linux nach `chmod +x bitjs` der Aufruf `./bitjs examples/modules/main.bjs -o modules`. Nur die Wurzel wird auf der CLI angegeben; Abhängigkeiten werden automatisch gefunden. Cross-Target mit --target windows-x86_64 bzw. linux-x86_64.

## 6. Kombination mit Generics

Exportierte generische Klassen, Structs, Interfaces und freie Funktionen sind normale importierbare Symbole. Konkrete Argumente werden an der Nutzungsstelle in deren Modulnamensraum aufgelöst; der Vorlagenkörper behält den Namensraum seiner Deklarationsdatei. Beispielsweise bedeutet Box<X> in A dasselbe wie Box<Y> in B, wenn X und Y Aliasnamen desselben User-Typs sind und Box dieselbe exportierte Vorlage ist. Ein gleichnamiger User aus einem unabhängigen Modul erzeugt eine getrennte Spezialisierung. Jede Spezialisierung besitzt ihre eigenen statischen Felder; Aliasnamen derselben Spezialisierung teilen die Felder. Private Nominaltypen aus der Vorlagendatei werden nicht durch bloßes Nennen im importierenden Modul sichtbar.

Die allgemeinen Einschränkungen der Generics (explizite Typargumente, keine eigenen Methodentypparameter, Instanziierungsreihenfolge, keine Constraints und keine allgemeine Forward-Typauflösung) bleiben bestehen.

## 7. Diagnose und Tests

Fehlermeldungen behalten ursprünglichen Dateipfad, Zeile und Spalte, auch bei einer spezialisierten Vorlage aus einer importierten Datei. Ladefehler nennen den betroffenen Pfad. Negativfälle: fehlender Export, doppelte lokale Names, unzulässige Pfade, spätere Imports, zyklische Imports, falsche nominale Typen, unzulässige const-Zuweisung und Schutz der Quellen.

`python tests/test_modules.py` führt optionale ausführliche native Regressionstests aus. Für den Compiler oder die Shell-/CMD-Smoke-Tests ist Python nicht erforderlich. Der Testreport dokumentiert getrennt Linux-Ausführung, PE-Struktur und Windows-API-Mocks; diese ersetzen keine echte Windows-Abnahme.

## 8. Implementierungsdetails und Grenzen

src/modules.s lädt Dateien über vorhandene native OS-Routinen, erfasst ihre Deklarationsnamen und Exporte, ermittelt Abhängigkeiten, bildet einen dynamischen Symbol-/Modulgraphen und erzeugt eine kompilierinterne, nach Abhängigkeiten geordnete Quellansicht. Imports und Exportpräfixe werden positionsgetreu durch Leerraum ersetzt. Anders als bei textuellem Include werden Namen unter ihren eigenen kanonischen Identitäten registriert und aufgelöst. Die ursprünglichen Dateiquellen und eine Positionsabbildung bleiben für Diagnosen erhalten. src/generics.s verwendet die kanonische Vorlagen- und Typargumentidentität im Spezialisierungscache; die vorhandene Generic-Positionsabbildung wird mit der Modulabbildung kombiniert. src/records.s, src/symbols.s und src/statements.s verwenden die kontextuelle Dateiscope-Auflösung. Lookup und Identitätssuche sind momentan linear; kein fester Gesamtmodulzähler. Der bisherige Typ-/Layout-/Codegenerator und direkte ELF-/PE-Imagewriter bleiben in Verwendung; keine neuen Runtime-Exporte und keine zusätzlichen OS-Imports.

Nicht implementiert: Default-Exports, Wildcard-/Namespace-Imports, Re-Exports, dynamische Imports, Paketmanager/Standardbibliotheksmodule, getrennte Objektdateien/inkrementielle Modullinks, allgemeine Forward-Auflösung und Importzyklen. Modulsyntax ist im nativen Compiler vorhanden; der optionale GNU-Legacy-STDIN-Backendpfad unterstützt sie mangels Dateikontext nicht. Normale Ein-Datei-Programme bleiben kompatibel, abgesehen von den neuen reservierten Wörtern. Diese Version wurde unter Linux real sowie für Windows mit PE- und Win64-Mock-Tests geprüft; reale Windows-Ausführung bleibt offen.


**Aktualisierung 0.0.22:** DECLARATIONS.md ist normativ und ersetzt ältere Reihenfolgeregeln für freie Funktionen und reine Struct-/Enum-Typen. Klassen-/Interface-Layouts und direkte globale Bindungen bleiben geordnet.
