# Entwicklungsprotokoll 0.0.5-no-python – 20.12.2026

Ausgangspunkt: 0.0.4-input, 213 Tests (212 bestanden), Python-CLI und -Build. Der Anwender hat diese Abhängigkeit beanstandet. Das ist berechtigt: Ein Assembly-Kern allein war kein Python-freier Compiler.

1. Python-Build und Python-CLI aus den regulären Aufrufen entfernt. Linux: /bin/sh-Treiber und Buildskript. Windows: CMD-Treiber und Buildskript, keine Python-, PowerShell- oder WSL-Aufrufe.
2. Source-UTF-8-Prüfung einschließlich NUL-Verbot in src/core.s verschoben. Quelle wird vor Lexer validiert, Fehlerspalte bytebasiert.
3. GNU as, ld, dlltool bzw. Importarchiv bleiben für den Bau erforderlich. Die fertigen Programme sind native ELF/PE ohne diese Tools.
4. Vorhandene Python-Tests auf den echten Driver umgestellt; Python-Assembler-Hilfen ausschließlich als Test-Fixture. Optionaler Unicode-Generator nach tests/ verschoben; Tabelle mitgeliefert.
5. Python-freie Smoke-Tests für Linux und Windows; Linux mit eingeschränktem PATH geprüft. 216 Regressionstests: 215 erfolgreich, ein nativer Windows-Test übersprungen.
6. Source-only ZIP, Beispiel- und Dokumentationsupdates; alte 0.0.4-Dokumente im history-Verzeichnis. Keine AV-Freigabe.

Bewusste Grenze: Der Kommandozeilentreiber selbst ist ein OS-Shellskript, noch kein eigenständiges Assembly-BitJS-CLI-Executable. Kein eigener Assembler/Linker. Kein neuer Sprachumfang; der bis 0.0.4 implementierte Funktionsstand bleibt erhalten. CMD-Pfad ist implementiert, aber hier nicht auf Windows ausgeführt. Kein Versprechen über Windows-Sicherheitsprodukte oder Loader-Kompatibilität. Details und Abhängigkeiten in TOOLCHAIN.md.
