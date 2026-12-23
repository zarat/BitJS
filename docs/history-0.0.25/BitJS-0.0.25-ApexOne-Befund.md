# BitJS – Apex One: Befund zum Smoke-Test
Datum: 22.12.2026

**Status: Verdacht auf False Positive; keine abschließende Sicherheitsfreigabe.**

## Beobachtung

Der Anwender hat eine Apex-One-Meldung für `typed.exe` aus dem nativen Smoke-Test gemeldet. Die sichtbare Erkennung lautet `Troj.Win32.TRX.XXPE50...` (abgeschnitten), das Ergebnis lautet `Cleaned`, Scan-Typ `DCS`. Der exakte vollständige Erkennungsname, der SHA-256 der tatsächlich betroffenen Datei sowie Pattern-/Engine-Versionen liegen nicht vor. Kein Zugriff auf das betroffene Windows-System.

Trend Micro beschreibt Erkennungsnamen mit .XXPE oder .XXBP als Predictive Machine Learning; DCS ist der Damage Cleanup Service. Aus der Anzeige allein kann nicht geschlossen werden, ob die Datei tatsächlich schädlich ist oder legitim fehlklassifiziert wurde.

## Reproduktion auf einem getrennten Linux-Entwicklungssystem

Die CMD-Smoke-Suite erzeugt die Datei regulär aus `examples/typed-ir.bjs`. Der Quelltext besteht aus einer main-Funktion mit sechs print-Aufrufen für arithmetische bzw. boolesche Typprüfungen. Keine Netzwerk- oder Prozessfunktion im Beispiel.

Mit den bereits gebauten, lokalen Compilern 0.0.24-constant-folding und 0.0.25-register-allocation wurde das Beispiel nativ für windows-x86_64 kompiliert. Der Quelltext ist in beiden Versionen byteidentisch. Die beiden erzeugten PE-Dateien und eine unabhängige Wiederholung mit 0.0.25 sind vollständig byteidentisch.

- Dateigröße: 68.608 Byte
- SHA-256: e2ce5f39ea5ef9b8e637aaafffd83c2bf7758e283fc070f1f789690b126dc306
- Format: PE32+, x86-64, Console; fünf Sektionen
- Sektionen: .text, .rdata, .bss, .idata, .bjs
- Importtabelle: KERNEL32.dll, zwölf Importe
- Der geprüfte Runtime-Heap-Code fordert für VirtualAlloc PAGE_READWRITE, nicht ausführbare Seiten, an.
- Die Release-Artefakt-Prüfsummen aus 0.0.25 stimmen lokal weiterhin.

Die neue Registerallokation verändert das reproduzierte Beispiel nicht. Dies ist ein Hinweis gegen einen ausschließlich durch diesen Release-Wechsel verursachten Codefehler. Es beweist weder, dass die tatsächlich auf dem Endgerät betroffene Datei dieselben Bytes hat, noch dass alle Bestandteile des Compilers oder der Runtime frei von Sicherheitsmängeln sind. Die reproduzierten Windows-Dateien wurden nicht auf einem Windows-PC ausgeführt oder mit dem betroffenen Apex-One-Agenten gescannt.

## Empfohlener weiterer Ablauf

1. Keine Deaktivierung, Ausnahme, Wiederherstellung oder erneute Ausführung der beanstandeten Datei auf dem betroffenen Endgerät ohne Freigabe durch die zuständige IT-Security.
2. In der zentralen Konsole vollständigen Erkennungsnamen, SHA-256 (falls vorhanden), Pattern-/Engine-Versionen und Aktion ermitteln. Hash mit der Reproduktion vergleichen.
3. Über den autorisierten Trend-Micro-Support eine False-Positive-Prüfung anfragen; Proben nur über den genehmigten internen Prozess bereitstellen. Bereits bereinigte oder quarantänisierte Dateien nicht eigenmächtig wiederherstellen.
4. Windows-Abnahme der neuen Version erst nach autorisierter Klärung abschließen. Keine Änderung des Compilers mit dem Ziel, einen Virenscanner zu umgehen.

## Herstellerquellen

- Trend Micro: Reporting a false positive issue that occurs in OfficeScan/Apex One, Solution ID KA-0006659: https://success.trendmicro.com/en-US/solution/KA-0006659
- Trend Micro: Usage of Damage Cleanup Service (DCS) in Apex One, Solution ID KA-0002144: https://success.trendmicro.com/en-US/solution/KA-0002144

Die Reproduktion und Hashwerte sind lokale technische Prüfergebnisse, keine Aussage des Herstellers über diese konkrete Datei.
