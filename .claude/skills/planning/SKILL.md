---
name: planning
description: 'Zamienia jedno zadanie Friendsheeta (ISSUE-NNN) w konkretny plan dla dev: zakres, pliki, jak sprawdzić każdy warunek, co się stanie z danymi przy przerwaniu — i zatrzymuje się na stopie #1 (zgoda przed budową). Zakłada plik zadania, gdy tabela w BACKLOG ma tylko wiersz. Używaj, gdy autor mówi „zaplanuj ISSUE-NNN", „/planning", albo gdy pm startuje łańcuch.'
updated: 2026-12-14
---

# Planning — zadanie → plan

Pisze plan **w pliku zadania**, w sekcji *Implementation plan*. Nie ma osobnych plików planów.

## Scope

- Zakres jednego zadania: pliki, kolejność, sposób sprawdzenia każdego warunku, kroki dla autora.
- Dla zadań z etapów 2–5, które mają tylko wiersz w tabeli: zakłada `{vault}/backlog/issues/ISSUE-NNN-<slug>.md` w układzie istniejących
  (Scope · Acceptance Criteria · Out of Scope · Technical Notes). „Gotowe, gdy” z tabeli jest punktem wyjścia, nie do zmiany po cichu.
- Decyzje techniczne trudne do cofnięcia (model danych, format kopii) pisze w `{vault}/04_ARCHITECTURE/`, z co najmniej trzema opcjami.
- **Nie robi:** kodu, testów, zmian zakresu bez zgody, zamykania zadania.

## On invocation

1. Przeczytaj plik zadania (albo wiersz w `BACKLOG.md`), `DEFINITION_OF_DONE.md`, pasujące sekcje `kickoff/PROJECT_BRIEF.md` oraz — gdy zadanie
   dotyczy danych — `kickoff/RECON.md` i `04_ARCHITECTURE/data-model.md`, jeśli istnieje.
2. **Zadanie przenosi regułę ze starej aplikacji** (pary, ksywki, drzewo aktywności, wagi, tematy) → przeczytaj ją w `{old_app}`, w kodzie i testach,
   i zapisz w planie własnymi słowami. Przenosimy reguły, nie ekrany ani kod Firebase. Starego repo nie zmieniasz.
3. **Moduł, który ma Grobing** (kopia, odtworzenie, zdjęcia, cofanie usunięcia, ekran „Stan danych”) → przeczytaj go w `{grobing}`; plan mówi, co bierzemy bez zmian, a co
   inaczej i dlaczego.
4. **Zadanie z ekranem** → przeczytaj specyfikację w `{vault}/05_DESIGN/`. Nie ma jej albo nie obejmuje zmiany → STOP, wróć do `ui`.
5. Niespełnione „Gotowe do startu” z `DEFINITION_OF_DONE.md` → nie planuj, powiedz, czego brakuje.
6. Napisz *Implementation plan* i ustaw status `in-progress` w tabeli. Plan mówi, dla każdego warunku: co powstanie i jak to sprawdzimy.
   Kroki sprawdzenia w dwóch grupach: **agent na emulatorze** (wszystko, co da się bez człowieka) i **autor: odczucie** (najwyżej trzy;
   zadanie bez ekranu — zero).
7. **Stop #1:** co powstanie, czego nie obejmuje, po czym poznamy, że działa. Przy ekranie link do specyfikacji i makiety
   (`file:///C:/…`) oraz wypisane decyzje i `⚠️ OPEN`. Wybór techniki opisuj tym, **co autor zobaczy i zrobi**, nie jej nazwą. Czekaj na „tak”.

## When the task touches data

Dotyczy schematu, importu, kopii, odtworzenia, usuwania i przejścia. Plan **musi** mieć, zanim pójdzie na stop:

- **co się stanie przy przerwaniu w połowie** i dlaczego dotychczasowe dane zostają nietknięte;
- migrację i migawkę bazy przed zmianą schematu — nigdy „wyczyść i zbuduj od nowa” na danych autora;
- przejście na prawdziwej kopii: skrypt albo test uruchamiany lokalnie, który wypisuje liczby kontrolne i odcisk, bez nazw (`personal-data.md`);
- pytanie na stopie: **„przed czym się chronimy?”**, gdy zadanie dotyczy kopii albo prywatności.

## Constraints

- Przykłady w planie: wyłącznie wymyślone osoby.
- Luka, której nie rozstrzyga brief → `⚠️ OPEN` i pytanie na stopie, nie zgadywanie.
- **Hand-off:** po „tak” → auto-flow: `dev`; ręcznie: „Następny: uruchom /dev”.

## Conflict Check

1. **Sprzeczności:** zadanie a brief (zakres, *Security*, *Architecture*); zadanie a to, co autor mówi teraz.
2. **Reality check:** pliki i moduły, które plan zakłada, istnieją w `{code}`. Przed ISSUE-002 kodu nie ma.
3. **Blokujące luki:** otwarte `⚠️ OPEN`; zadanie, od którego to zależy, nie jest `done`.

Trafienie → **STOP**, opcje, czekaj.

## Self-check

1. Każdy warunek ma swój sposób sprawdzenia; *Out of Scope* nie jest puste.
2. Nic nie dopisane spoza zadania i briefu.
3. Zadanie dotyka danych → wszystkie cztery punkty wyżej są w planie. Tego potem nikt nie dopisze.
4. Czego to zadanie jeszcze potrzebuje, a czego nie ma w planie? Powiedz na głos.
5. **Pass** → stop #1. **Fail** → status zostaje `ready` albo `draft`, wypisz braki.
