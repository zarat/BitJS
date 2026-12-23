# BitJS – Performance-Review nach 0.0.25
Stand: 22.12.2026

## Zusammenfassung

Die erheblichen Laufzeitgewinne gegenüber 0.0.19 gehen hauptsächlich auf die direkten, weiterhin sicheren Array-Fastpaths in 0.0.21 zurück. Die danach durchgeführten Architekturarbeiten sind wertvoll, haben aber im Verhältnis zum Aufwand wenig zusätzliche Laufzeitperformance geliefert. Der letzte Release erhöht laut seinem Compile-Skalierungstest die Kompilierzeit um geometrisch 7,9 %. Die folgende direkte Paarmessung vergleicht 0.0.21 und 0.0.25 in derselben Umgebung, nicht Mediane aus verschiedenen Release-Messläufen.

## Direkter Vergleich 0.0.21/0.0.25

Linux x86-64, unveränderte sieben Originalbenchmarkquellen (fünf Hauptfälle hier getestet); beide native Compiler O1, ein Warmup, neun Läufe pro Variante, wechselnde Reihenfolge, ein logischer CPU-Kern. Alle Ausgaben gegen erwartete Werte verglichen; Laufzeit enthält Prozessstart/I/O, nicht Kompilierzeit. Zeiten als Median.

| Programm | Eingabe | 0.0.21 (ms) | 0.0.25 (ms) | Laufzeitänderung |
|---|---:|---:|---:|---:|
| Fibonacci | 36 | 159.095 | 157.824 | -0.8 % |
| Sieb | 5000000 | 48.477 | 35.603 | -26.6 % |
| Matrix | 256 | 89.534 | 82.251 | -8.1 % |
| Quicksort | 300000 | 78.694 | 73.656 | -6.4 % |
| Mandelbrot | 512 | 181.811 | 184.240 | +1.3 % |

Geometrisches Mittel der relativen Laufzeiten: 0.9131 (8,7 % weniger Laufzeit; 1,095-facher Speedup). Kein Nachweis einer stabilen kleinen individuellen Regression, da Messrauschen möglich ist.

## Code-Inspektion: Warum die Registerallokation noch nicht ausreicht

Die O1-Ausgabe aus dem vorhandenen Release enthält im Count-Benchmark innerhalb der Schleife unter anderem:

```asm
    mov rax,r12
    mov rdx,[rbp-24]
    mov rcx,[rbp-16]
    mov rdx,[rbp-8]
    cmp rax,rcx
    setl al
    movzx eax,al
    test rax,rax
    jz .LB1
    mov rax,r12
    mov rdx,[rbp-24]
    inc rax
    mov r12,rax
    mov [rbp-24],rdx
    jmp .LB0
```

Drei gesonderte Optimierungskandidaten: High-Lane-Loads/Stores für nachgewiesen nichtweite Werte vermeiden; Vergleich direkt als Branch absenken statt die Bool-Repräsentation zu materialisieren; Schleifeninvarianten und Akkumulatoren über Iterationen im Register halten. Diese Veränderungen müssen typ- und effektgeprüft werden, insbesondere bei 128 Bit, Float/NaN, Calls und Ownership.

Fibonacci reserviert auch für jede kurze rekursive Aktivierung einen Frame, ruft die Stackprobe auf, übergibt das 64-Bit-Argument in zwei Stack-Qwords und lädt den High-Lane-Wert. Mandelbrot verschiebt Double-Werte wiederholt zwischen RAX/RCX, Stack und XMM-Registern. Eine statische Codeinspektion ist kein Hardwareprofil; perf/valgrind standen nicht zur Verfügung.

## Zwei gezielte Laborversuche (kein neues Compilerrelease)

Aus vorhandener nativer 0.0.25 O1-ASM-Ausgabe wurden zwei auf genau diese Programme zugeschnittene Vergleichsvarianten von Hand erstellt. Unoptimierte Referenz hier bedeutet unveränderte 0.0.25-O1-ASM, nicht die BitJS-O0-Stufe. Beide Fassungen wurden separat mit GNU as/ld und identischer Linux-Runtime (emit_program aus tools/common.sh) übersetzt. Das ist ausschließlich ein Entwicklerversuch; der produktive BitJS-Compiler bleibt eigenständig und unverändert.

### Summe der ganzen Zahlen

Originale Schleife durch folgendes Fragment ersetzt; Prolog, IO, Eingabe- und Rückgabepfade blieben unverändert:

```asm
    mov rcx,[rbp-16]
    mov rax,[rbp-48]
.LB0:
    cmp r12,rcx
    jge .LB1
    add rax,r12
    inc r12
    jmp .LB0
.LB1:
    mov [rbp-48],rax
```

Anschließend ursprünglicher Print-/Epilogpfad. Keine geschlossene Summenformel, dieselbe Iteration über 50.000.000 Werte.

### Fibonacci

Öffentlicher Eintritt bleibt mit existierender Stack-ABI kompatibel; lokale rekursive interne Routine nimmt n in RDI entgegen, benutzt RBX gesichert für einen Zwischenspeicher und verzichtet im zugeschnittenen Beispiel auf einen separaten regulären lokalen Frame.

```asm
.LF0:
    mov rdi,[rsp+8]
.Lfib_reg:
    cmp rdi,2
    jl .Lfib_base
    push rbx
    lea rbx,[rdi-2]
    dec rdi
    call .Lfib_reg
    xchg rbx,rax
    mov rdi,rax
    call .Lfib_reg
    add rax,rbx
    pop rbx
    ret
.Lfib_base:
    mov rax,rdi
    ret
```

Keine Memoisierung, gleiche rekursive Definition. Der handgeschriebene Sonderfall ist ausdrücklich keine allgemeine neue ABI, kein Nachweis allgemeiner Stack-/Guard-/Unwind-Sicherheit und keine Auslieferung für andere Programme.

## Messung der Laborversuche

Ein Warmup, neun Läufe je Variante, rotierende Reihenfolge, ein CPU-Kern, Prozessstart/I/O enthalten, alle Ausgaben exakt geprüft.

| Programm | Native 0.0.25 (ms) | Unveränderte O1-ASM über GNU as/ld (ms) | Handoptimierte Variante über gleiche Toolchain (ms) | Speedup vs gleiche Toolchain |
|---|---:|---:|---:|---:|
| Sum | 58.325 | 59.276 | 16.991 | 3.49× |
| Fibonacci | 161.988 | 164.566 | 73.220 | 2.25× |

Die handgeschriebenen Varianten belegen Potenzial für diese zwei Fälle, nicht einen bereits erreichten Compiler-Speedup. Kein Windows-Lauf, keine Änderung des Releases, keine Übertragung der speziellen Optimierungen ohne Verifier und Regressionstests.

## Geänderte Prioritäten (Vorschlag)

1. Vor einem Architekturumbau: kleines reproduzierbares Experiment mit identischen Algorithmen und erwarteten Outputs; Laufzeit, Codegröße, Compilezeit messen.
2. Priorität auf typgeprüfter Entfernung redundanter High-Lane-Zugriffe, direkter Branch-Absenkung und Registerverbleib von skalaren Schleifenwerten.
3. Schneller direkter interner Call-Pfad für einfache skalare Funktionen, keine Aufweichung der Guard- und Ownership-Verträge. Danach ggf. Inlining und XMM-Liveness.
4. Architekturarbeiten separat nach Wartbarkeit, Korrektheit und Compile-Skalierung bewerten; nicht als Laufzeitgewinn vermarkten.
5. Als vorgeschlagenes Releaseziel bei Performance-Arbeiten mindestens 20 % geringere Laufzeit im konkret anvisierten Benchmark, wiederholbare Paarmessungen, höchstens 5 % akzeptierter Rückschritt je anderem Hauptfall und vollständige O0/O1-/Cross-Target-Regression. Keine Garantie, dass jeder Benchmark bei jedem Release schneller wird.
6. Alle Sicherheitsgarantien und der werkzeugfreie normale Übersetzungsweg bleiben verbindlich. Keine Änderungen zum Umgehen von Endpoint-Sicherheit.

