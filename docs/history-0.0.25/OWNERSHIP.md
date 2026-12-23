# String-, Array-, Struct- und Klassen-Ownership – BitJS 0.0.12

## Datenlayout und Invariante

| Offset | Feld |
|---:|---|
| 0 | i64 Referenzzähler: -1 statisch/literal, >0 live dynamisch |
| 8 | u64 Byte-Länge |
| 16 | UTF-8-Daten, Byte-Länge Bytes, danach NUL |

Handle ist eine interne 64-Bit-Adresse auf den Header; nicht öffentliches Pointer-ABI. Inhalt immutable. Literal im RX-Segment, Lookup-/Case-Tabellen ebenfalls read-only. Heapdaten RW, nicht ausführbar. Normale Stringoperationen bedürfen weder free noch GC.

Jedes String-Ausdrucksergebnis besitzt genau eine Referenz; ein Literal ist immortal, retain/release sind Noops. Der Compiler emittiert Retain beim Lesen einer lokalen Stringbindung, übernimmt Ownership bei Initialisierung, wertet RHS vor Release des alten Handles bei Zuweisung aus. Ein Aufruf überträgt Stringargumente an Parameterslots des Callee, Rückgabe überträgt owned Ergebnis an Caller. Ein ungenutztes String-Aufrufergebnis wird freigegeben. Runtime-Methoden konsumieren owned Argumente; Ergebnis ist owned bzw. ein skalarer Wert. String-Vergleich/print/Länge/Index konsumieren ihre temporären Handles. String-Identität transferiert denselben Handle ohne zusätzliches retain. Short-Circuit überspringt RHS komplett. Bei ?: wird nur der ausgewählte Zweig evaluiert; string += string liest und retained zunächst den alten Wert und ersetzt ihn nach erfolgreicher Konkatenation. Ab 0.0.3 sind lokale und Parameterslots 16 Byte breit, der String-Handle bleibt 64 Bit. 128-Bit-Returnwerte werden vollständig vor einem String-Cleanup gesichert.

Seit 0.0.4: read() kopiert die Bytes der validierten Zeile in ein unabhängiges owned Stringobjekt. Der statische Eingabepuffer selbst wird nie als Stringhandle ausgegeben. Ein verworfenes read() wird released; write() konsumiert das temporäre Formatierungsergebnis einschließlich string-Retain/Transfer. readChar, readInt, readFloat, eof liefern Skalare, keinen Heap-Handle. Die numerische Eingabe benutzt BSS-Scratch und benötigt keine temporären dynamischen Strings.

## Cleanup-Edges

| Edge | Generierter Vorgang |
|---|---|
| Block-Fallthrough | drop_locals ab beim Eintritt gespeicherter Symbolzahl |
| return | Rückgabewert zuerst vollständig auswerten, auf Maschinenstack sichern, alle aktiven Bindungen inkl. Parameter reverse-droppen, Ergebnis wiederherstellen, leave/ret |
| void-Fallthrough | Blockdrops, danach Parameterslots, Rückgabe 0 |
| break/continue | drop_locals ab Schleifen-Entry (bei for nach Init); break springt hinter Körper, continue zu Bedingung/Update |
| for-Ende | drop_locals für Init-Scope nach Schleifenende, auch bei break |
| Zuweisung | RHS owned, alten Slot releasen, neuen Slot übernehmen |

Der Compiler verändert beim Erzeugen einer Cleanup-Kante die Symboltabelle nicht; reguläre Blockauflösung setzt lokale Symbolzahl zurück. Der statische Kontrollfluss entscheidet, welcher Cleanup-Code ausgeführt wird. Temporäre String-Werte auf dem Ausdrucksstack werden durch die nachfolgenden Operatoren/Konsumenten übernommen. Self-Assignment alias-sicher: retain des RHS geschieht vor release des LHS. Keine Ausnahmebehandlung/Unwind; bei Laufzeittrap wird Prozess beendet und OS räumt dessen Adressraum auf.

## Runtime-Allocator

str_new prüft Payload ≤64 MiB, alloziert exakt Payload+17 Bytes logisch, initialisiert rc=1, len und NUL; OS rundet auf Seiten. Linux mmap/munmap (private anonymous, read/write); Windows VirtualAlloc(MEM_RESERVE|MEM_COMMIT, PAGE_READWRITE) und VirtualFree(MEM_RELEASE, size=0). Ein OS-Mapping je String ist absichtlich einfach und prüfbar, aber nicht performanter allgemeiner Heap-Allocator. Refs sind nicht atomar; Threading/Sharing fehlt. retain prüft positiven Zähler und Overflow. release dekrementiert, free bei Null, Free-Fehler führt zu Status 71. Ein globaler Zähler live_strings zählt dynamische Objekte, nicht Referenzen. Normaler Programmabschluss verlangt Zähler=0. Das erkennt verbliebene Heap-Objekte, aber ist kein vollständiger Use-after-free-/Leak-/Race-Detektor.

## Validierung
Regressionen: Alias/Self-Assignment, Parameter-/Return-Transfer, verworfene Resultate, Rekursion, verschachtelte Return-Scopes, for-init/break/continue, while/do-while, Short-Circuit, dynamische Unicode-Methoden. Stresstest: Root 256 KiB, 1200 Schleifeniterationen mit 1200 temporären t und 600 zusätzlichen u; über 450 MiB logisch erzeugte String-Payloads unter 128 MiB RLIMIT_AS; 0 Restobjekte bei normalem Ende. strace-Systemcalltrace wurde versucht, ptrace von Sandbox verweigert; keine unabhängige Mapping-Trace-Verifikation. Keine Windows-Laufzeit- oder Heapprüfung, keine Valgrind-/ASan-Zertifizierung.

Ziel: generalisierter Allocator (kleine Objekte, Alignment, Ressourcenlimits), strukturierte Ownership-IR, atomare/Thread-Transfer-Semantik erst mit Threading, dokumentiertes FFI-Lifetime-Modell. split ist seit 0.0.9 verfügbar, c_str benötigt weiter Pointer-/Lifetime-Konvention.

Seit 0.0.8 verwaltet der Compiler zusätzlich Array-Handles und die Runtime besitzt Stringreferenzen pro Arrayzelle. Scope-Drops, Discard, Parameter/Return und Zuweisung sind für Arrays erweitert; COW erhält Wertsemantik. Details und neue Invariante live_arrays: ARRAYS.md.

Seit 0.0.9 zählt bei Arrays nur [0,length) als besitzend; Kapazitätszellen besitzen keine Werte. Push transferiert den RHS-Wert; Pop transferiert den letzten Wert an den Caller (Discard eines Stringwerts released ihn). COW bei geteiltem Array retained ausschließlich aktive Stringzellen. Freigabe nutzt kapazitätsbasierte Allokationsgröße; Split baut owned string[] auf. Details: DYNAMIC-ARRAYS.md.

## Struct-Werte (0.0.10)

Structs sind RC/COW-Werte, keine Klasseninstanzen. Lesen eines Feldes konsumiert den temporären Struct-Haltegriff und besitzt ein Stringresultat separat. Mutation einer benannten mutable Structbindung wertet RHS vor dem Slotzugriff vollständig aus, detach bei RC>1, release altes Stringfeld, transfer RHS. Ganzstructzuweisung, Funktionsargumente/Rückgabe, Discard und Scope-Exit analog Array-Ownership; Live-Record-Zähler bei normalem Ende null. Enumwerte sind primitive Daten ohne RC. Das seit 0.0.12 implementierte Klassenmodell hat Referenzsemantik, siehe CLASSES.md. Details: RECORDS-ENUMS.md.

## Verschachtelte Aggregate (0.0.11)

Array- und Struct-Zellen können verwaltete String-, Struct- oder Arrayhandles besitzen. RC-Drops rekursiv entlang der azyklischen Typen; COW kopiert Eltern bei geteilter Ownership und retained jedes managed Kind. Pfadmutation detach von oben nach unten, transferiert das jeweilige Kind und schreibt die aktualisierten Handles beim Rücksprung in Elternzellen. Der Root-Slot bekommt genau eine aktualisierte Referenz. Resize über verschachtelte Pfade liefert Resultat getrennt; Discard gibt es frei. Kein Zyklus, keine atomare RC. Details AGGREGATES.md.

## Klassen (0.0.12)

Ein Objekt-Handle besitzt genau eine RC-Referenz wie ein Record-Handle, aber keine Copy-on-Write-Semantik. Deskriptorbit 7 markiert Klasse. Der versteckte this-Parameter besitzt eine Transferreferenz, new behält ein separates Ergebnis. Alias- und Methodengleichheit ist Identität; bjs_record_eq konsumiert beide Referenzen. Bei letzter Freigabe werden managed Felder rekursiv freigegeben. Klassen dürfen andere vollständig deklarierte Typen enthalten; self-/Mutual-Felder und null fehlen bewusst, damit keine Zyklen entstehen. Ein COW-Container mit Klassenreferenz detachiert seine eigene Payload, nicht das referenzierte Objekt. Scope-Cleanup/Discard wie bisher. Kein atomarer RC, Destruktor-Callback oder Unwinding. Compound-Pfadlesen behält den Root-Snapshot zusätzlich, ohne Indizes neu auszuwerten; Update release Snapshot vor COW. Vollständiger Vertrag: CLASSES.md.

## Vererbung (0.0.15)
Upcasts behalten denselben owned Handle und denselben dynamischen Descriptor. Virtuelle Aufrufe übertragen this und Argumente wie bisher. Die neue Untertypsemantik kann starke Referenzzyklen über zuvor deklarierte Basistypen ermöglichen; vor einer neuen Kante prüft der Laufzeit-Zyklusguard alle Klassen-Vorfahren des mutierten Pfades auf Erreichbarkeit aus dem RHS-Graphen. Zyklus = Laufzeitfehler 81; geteilte nichtzyklische Graphen sind zulässig. Kein GC/weak, Rekursion bei Freigabe und Zyklusprüfung weiterhin durch realen Stack begrenzt. Siehe OOP-INHERITANCE.md.

## Globale Slots und Defaults (0.0.16)
Prozess-Lifetime-Slots besitzen jeweils genau eine Referenz auf managed Werte; statische Klassenfelder und globale Bindungen werden zusammen in Quellreihenfolge initialisiert, beim normalen Ende in umgekehrter Reihenfolge gedroppt. Lesen und Neubindung wie lokale Slots. Default-Structs und Arrays erzeugen gültige owned Handles; Festarray-Fill retained den Elementprototyp einmal pro Zelle und gibt seine temporäre Referenz frei. COW erhält unabhängige Wertsemantik. Kein null-Handle; Klasse braucht expliziten Initialisierer.

## Interface-Referenzen (0.0.17)
Derselbe besitzende Record-Handle wie bei Klassen. Aufwärtskonvertierung ohne neue Allokation; checked cast erhält den Griff, instanceof verbraucht eine owned temporäre Referenz. Interface-Dispatch verbraucht den Receiver wie eine normale Klassenmethode. Arrays/Structs halten Interface-Griffe per RC, Zyklusguard verwendet reale Objektidentität. Kein implizites null, keine tracing GC. Details OOP-INTERFACES.md.

## Generische Werte (0.0.18)
Monomorphisierung nutzt die tatsächlichen konkreten Typen. Keine zusätzliche Wrapper-Allokation oder dynamische Typbox: bestehende Struct-COW-, Klassen-/Interface-RC-, Array- und String-Ownership. Statische Slots pro Spezialisierung, in Reihenfolge der ersten Instanziierung initialisiert, bei regulärem Ende rückwärts freigegeben. Zyklusguard arbeitet unverändert. Siehe GENERICS.md.

## Modulübergreifende Ownership (0.0.19)

Modulaliases teilen den ursprünglichen Prozessslot bzw. nominalen Typ, keine zusätzliche Runtime-Kopie. Abhängigkeiten erscheinen vor ihren Importern in der Deklarationsreihenfolge; globale und statische Slots werden genau einmal initialisiert und bei regulärem Ende rückwärts gedroppt. Generische statische Slots gehören zur kanonischen konkreten Spezialisierung. Bestehende COW-/RC-/Zyklusregeln gelten dateiunabhängig.
