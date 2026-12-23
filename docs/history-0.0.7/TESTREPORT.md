# Testreport – BitJS 0.0.7-pe-layout

Datum: 20.12.2026. Host Linux x86-64, GNU Binutils 2.44, optional Python 3.12.16 für Testreferenzen.

| Suite | Gesamt | Bestanden | Skips | Fehler |
|---|---:|---:|---:|---:|
| Native Backend (ursprüngliche Regressionen) | 216 | 212 | 4 | 0 |
| Standalone-Prüfungen | 9 | 9 | 0 | 0 |
| Windows-Compiler-Host-ABI-Mocks auf Linux | 2 | 2 | 0 | 0 |
| Legacy-Backend-Vergleich | 216 | 215 | 1 | 0 |

Native Skips: echter Windows-Lauf, Legacy-Objektmodus -c, Legacy-Cache, Legacy-externer-Assembler-Ausfall. Legacy Skip: echter Windows-Lauf. Die native Suite nutzt --emit-ir statt -S für Frame- und Assembly-IR-Prüfung. Das alte ausführliche 0.0.5-Protokoll ist in history-0.0.5 erhalten.

Native Standalone: Compiler in ein anderes temporäres Verzeichnis kopiert (ohne Runtime- oder Projektdateien), leerer PATH, direkte Subprocess-Ausführung ohne Shell. Linux-Programm läuft; beide Targets erzeugt. Headerprüfungen: ELF PT_LOAD- und PE-Section-Grenzen, RX-User-Code, keine W+X-Sektion, PE-Alignment/SizeOfImage, Importtabellen, NX, Entry, BSS. Keine dynamische ELF-Abhängigkeit. Native Fehler bei Ausgabe/Quellalias erhalten alte Datei. Unicode-Eingabe, Pfade mit Leerzeichen, Default-Namen, deterministische ELF/PE-Ausgabe, Optionsprüfung. f32-Literaltest genau an und knapp oberhalb einer Halbwegsgrenze, plus Subnormal/Unterlauf.

Windows-Host-Mock: WINDOWS=1 Compiler-Quellen mit Linux-ELF-API-Mocks statt echten DLL-Imports; GetCommandLineW/UTF-16-Konvertierung/Datei-API/Win64-Stackausrichtung, Pfade mit Leerzeichen, nativer ELF-Zielcode ausgeführt. ASCII-Pfade im Mock; keine echte Windows-Semantik oder PE-Ausführung. Zusätzlich vorherige Windows-Eingabe-/Ausgabe-Mocks erhalten.

Vollständige Logdateien: test-report.log, native-standalone.log, windows-host-mock.log, legacy-test-report.log. Frisch entpackter Source-Bootstrap und isolierter Binärpaket-Test sind im separaten Prüfprotokoll aufgezeichnet. Keine Windows-Laufzeit-, vollständige ASLR-/Unwind- oder Antivirus-Freigabe.

### PE-Regression 0.0.7

Realer 0.0.6-Windows-Quellbootstrap mit GNU Binutils 2.45.1 erfolgreich; hello.exe vom Windows-Loader abgelehnt (Anwenderscreenshot). Der alte Output enthält eine nicht adjazente Usersektion. Native und Legacy-PE-Tests prüfen nun alle Sektionen auf unmittelbar anschließende RVAs, Raw-Alignment und SizeOfImage. Standalone-Test prüft .bjs bis über 8 KiB, den Eintrittssprung und die Runtime-main-Referenz. Windows-Host-Mocks verwenden die mitgelieferte Template-Momentaufnahme und prüfen den Windows-Default-Target-PE-Output bytegenau gegen Linux-Cross. Echte erneute Windows-Ausführung nicht bestätigt.
