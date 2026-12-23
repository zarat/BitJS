# Entwicklungsprotokoll 0.0.2 – 19.12.2026

Ausgang: 0.0.1-seed (67 Tests, 66 bestanden, Windows-Ausführung übersprungen). Ziel: primitive Typen und vollwertigere String-Runtime real implementieren; Seed-ZIP und Dokumentation erhalten.

1. Ownership-Design und Headerwechsel: rc + Byte-Länge + Bytes + NUL. Native Allocator-Wrapper, aktive Objektzahl und Compiler-Cleanup bei normalem Scope-Ende, return, break, continue, Zuweisung und ungenutztem Funktionsresultat. Frame-Größen aus Slots abgeleitet.
2. Methodentabelle mit Typ-/Aritätsprüfung, UTF-8-Skalarzugriff, Suche, Substrings, Wiederholung, Unicode-Trim, replace/replaceAll, padStart/End. Keine manuelle Speicherfreigabe in Beispielen.
3. Neue signed/unsigned Typen, Aliase, Integerliterale inkl. Basis/Suffix, Bereichsprüfung, Integer-Promotion, checked Float→Integer und char-Casts, sizeof/alignof. Erste Build-Probleme (Label beim Refactor) korrigiert, ursprüngliche Regressionen erneut ausgeführt.
4. Unicode 15.0.0: Offline-Tabellen, native binäre Suche und Final-Sigma-Kontext. Fehler bei vorwärts definierten GAS-Konstanten (als Speicheroperand statt Immediate) entdeckt, mit OFFSET FLAT korrigiert und 200 randomisierte Casing-Cases gegen CPython validiert.
5. Templates mit mehreren Zeilen, Escape-Dollar/Backtick und verschachtelter Interpolation, primitive toString()-Konvertierung. Formatter für float/char gemeinsam mit print, altes Ausgabeformat beibehalten.
6. 136 Tests: 135 bestanden, 1 übersprungen. Windows weiterhin nur Cross-Build/Struktur. Speicherstress mit RLIMIT_AS 128 MiB und 1200 Durchläufen erfolgreich. strace-Versuch durch ptrace-Berechtigungsgrenze blockiert (kein unabhängiger Syscalltrace). Linux und Windows PE-Compiler und Beispielprogramme neu gebaut.
7. Neuer Versionsname 0.0.2-ownership, neue ZIP-Datei, frühere Sprachreferenz und Testreport archiviert. Kein vollständiger 0.1-Claim: i128/u128, split/c_str, komplexe Operatoren, FFI und OOP offen.

### Designentscheidungen
- Alias byte ist u8, short i16; usize/isize auf x64 64 Bit. Positive unsuffigierte Literalwerte behalten Seed-Inferenz, kontextuell nur bei tatsächlicher Darstellbarkeit. Typ-Suffixe erlauben exakte Breiten. Mixed signedness ohne vorhandenen breiteren signed Typ ist Fehler statt unerwarteter JS-Promotion.
- UTF-8-Index zählt Unicode-Skalare, charAt liefert einen String und [] char. Strict bounds für slice/substring; padding fordert expliziten Füllstring. Locale-neutrale Unicode-Daten statt ASCII-Casing. Feste Formatierung von Floats nach Seed, keine Roundtrip-Formatierung.
- Einfacher Page-Allocator und nichtatomare RC ohne Threads; bewusste Performance-/64-MiB-Grenzen. Heapallokationen sind nativ, Python keine Laufzeit. Runtime-Traps ohne Unwind.
- Fenster- und Native-FFI-Plattformtests bleiben ein Gate; niemals PE-Strukturprüfung als Windows-Laufzeitpass ausgeben.
