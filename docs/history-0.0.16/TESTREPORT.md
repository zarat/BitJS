# Testreport – BitJS 0.0.16-global-bindings

Datum: 21.12.2026 · x86-64 Linux-Testhost, Windows-Cross-Target und Win64-API-Mocks.
Anwender hat 0.0.14 auf realem Windows und Linux/WSL aus Quellen gebaut und ausgeführt. Die aktuelle Version benötigt eine erneute reale Windows-Abnahme.

| Suite | Ergebnis |
|---|---:|
| Native Sprachregressionen | 329 bestanden / 333 (4 Skips) |
| GNU-Legacy-Sprachregressionen | 330 bestanden / 333 (3 Skips) |
| Standalone-/PE-Tests | 17/17 bestanden |
| Windows-Host-/Runtime-Mocks unter Linux | 25/25 bestanden |
| Automatisierte Tests gesamt | 701 bestanden / 708 (7 Skips) |
| Vollständige Sprachreferenz-Beispiele | 32/32 ELF und PE kompiliert; Linux ausgeführt |
| Python-freier Smoke-Test | bestanden, Compiler-PATH leer |

12 neue Sprachtestmethoden einschließlich zahlreicher Unterfälle: vollständiges Beispiel, alle primitiven Defaulttypen inklusive beide 128-Bit-Slots/Float/Char, lokale Defaults und lexikalische Shadowing-Regeln, globale ++/--/Compound-/for-Updates, globale Initialisierung mit gemischten statischen Klassenfeldern und Seiteneffekten, globale const-Klassenreferenzen, managed Reassignments, RC/COW, mehrdimensionale Festarrays, Enum-/Struct-/Felddefaults, Leere Klassenarrays, rekursive Ownership, Defaultallokationen in 1000 Schleifeniterationen samt frühem Return, 1.000.000-Element-Festarray ohne entsprechenden Ausdrucksstack, 1100 freie globale Slots, Exitcode-Erhalt, Namenskollisionen in beiden Deklarationsreihenfolgen, Selbst-/Vorwärtsbezug, const ohne Initialisierer, fehlende Typannotation, Klasse ohne Objekt und PE-Cross-Target.

Alle 321 alten Testmethoden erhalten. Vier vorher negativ geprüfte Subfälle zu fehlenden Enum-/Struct-/Festarray-Initialisierern in Klassen/Statics wurden aufgrund der neuen gewollten Default-Semantik entfernt; positive Fälle in test_global_binding_default_class_and_static_fields überprüfen das neue Verhalten. Native und Legacy stimmen bei allen durchgeführten Regressionen überein. Ein zusätzlicher isolierter Standalone-Test; zwei Win64-Mocks: bytegleiches PE aus Windows-Compilerhost-Mock vs. Linux-Cross, WINDOWS=1 Runtime mit globalen Slots/Festarray-Fill und kompletter OS-Heap-Freigabe. 30 alte Handbuchcodeblöcke bytegenau wie 0.0.15; zwei neue vollständig geprüft (Anwenderbeispiel und Release-Beispiel).
Skips betreffen Host-/Backend-spezifische Tests. Kein echter Windows-Loader-Lauf hier; PE-Strukturprüfung und Mocks ersetzen keine Windows-Abnahme.

Originalprotokolle: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log, handbook-test.log. Das separat ausgelieferte Prüfprotokoll enthält zusätzlich die Paketprüfung.
