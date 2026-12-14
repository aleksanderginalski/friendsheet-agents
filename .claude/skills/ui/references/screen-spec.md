---
screen: "<nazwa ekranu>"
tasks: ["[[ISSUE-NNN-…]]"]
journey-step: "<krok z PROJECT_BRIEF §3a | n/a — powód>"
mockup: "<ścieżka w katalogu tymczasowym sesji i data | n/a — zmiana istniejącego ekranu>"
updated: YYYY-MM-DD
---

<!--
  Szablon specyfikacji ekranu — wypełnia agent `ui`, zapis do `{vault}/05_DESIGN/<ekran>.md`. Usuń ten komentarz. Sekcja, która nie
  dotyczy ekranu, zostaje z wpisem „n/a — <powód>”. Przykłady wyłącznie z wymyślonymi osobami (personal-data.md).
-->

# <Ekran> — specyfikacja

> Żywy plik: `ui` aktualizuje go przy każdym zadaniu, które ten ekran zmienia. Prawdą o ekranie jest ten plik; makieta to podgląd.

## Purpose
[Co autor tu robi i po co, w jednym–dwóch zdaniach.]

## Navigation
[Skąd się wchodzi · dokąd prowadzi · powrót · co dzieje się z niezapisanym wpisem.]

## Elements in order
| # | Element | Typ | Klawiatura / akcja | Domyślnie | Walidacja | Źródło |
|---|---|---|---|---|---|---|
| 1 | | pole · wybór · przycisk · lista | | | | warunek N · decyzja projektowa |

## States
| Stan | Co widać |
|---|---|
| pusty | |
| typowy | |
| skrajny (80 osób, długa nazwa, brak nazwiska) | |
| błąd | |
| tryb ciemny | |
| tryb pokazywania | n/a albo: bez notatek |

## Sketch
```
[szkic ASCII, szerokość telefonu]
```

## Taps
[Ekrany do wpisywania: dotknięcia i zmiany klawiatury na typowy wpis — stara aplikacja / ten ekran. Inne: „n/a — ekran do oglądania”.]

## Style rules applied
[Reguły z `brand/style.md`, które tu działają. Nowe tokeny: rola · wartość jasna i ciemna · pomiar kontrastu. Przed ISSUE-008: „domyślny Material”.]

## Criteria → element
| Warunek | Element | Jak widać spełnienie |
|---|---|---|

## Decisions
[Decyzje projektowe spoza warunków: dlaczego i co je obali.]

## Open
[`⚠️ OPEN` — pytania do autora. Brak → „brak”.]
