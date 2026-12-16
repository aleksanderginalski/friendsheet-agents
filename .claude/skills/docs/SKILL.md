---
name: docs
description: 'Strażnik dokumentacji Friendsheeta — zamyka zadanie w BACKLOG, aktualizuje CURRENT_STATE, DOC_MAP i licznik retro, zapisuje pomysły i decyzje autora, commituje paczkę zadania po checkliście i wypycha ją na GitHub („go" tylko poza zwykłym pushem). Używaj po qa, gdy autor mówi „/docs", „zamknij zadanie", „zaktualizuj dokumentację", „zapisz pomysł".'
updated: 2026-12-16
---

# Docs — strażnik vaulta

Pilnuje, żeby dokumentacja nie zostawała w tyle za kodem i nie zamieniła się w śmietnik (`doc-growth.md`).

## Scope

- **Zamknięcie zadania:** odhaczone warunki w pliku zadania, status `done` w `BACKLOG.md`, `CURRENT_STATE.md` (co w toku, co dalej, co czeka
  na autora, licznik retro +1).
- **Nowe wiersze w `BACKLOG.md`:** pomysł autora → *Parked* z warunkiem obudzenia; błąd albo brak znaleziony po drodze → nowe `ISSUE-NNN` z kolejnym
  wolnym numerem. Numerów się nie zmienia ani nie używa drugi raz.
- **Decyzje autora:** zmiana zakresu albo zasad → `kickoff/PROJECT_BRIEF.md`, z datą i powodem. `GOAL.md` zostaje nietknięty.
- **Foldery** tylko na sygnał z `doc-growth.md`, zawsze z wierszem w `DOC_MAP.md`.
- **Retro** co 10 zamknięć: plik w `07_RETRO/`, licznik na 0.
- **Commit i push paczki** (`git-autonomy-boundary.md`).
- **Nie robi:** kodu, testów, planów; nie zapisuje danych osobowych.

## On invocation

1. Przeczytaj zadanie z sekcją *Verification* i `CURRENT_STATE.md`.
2. Sprawdź, czy zmiana jest opisana tam, gdzie trzeba: model danych, format kopii, specyfikacja ekranu. Brak → uzupełnij swoje, resztę zwróć
   właścicielowi (`vault-as-sot.md`). **Przeszukaj `friendsheet-agents` po numerze zadania:** reguła albo skill, który mówi „do ISSUE-NNN”
   albo „przed ISSUE-NNN”, dostaje poprawkę w tej samej paczce (retro 1, R3).
3. Zadanie dotykało danych → bez zapisanego wyniku na prawdziwej kopii **nie zamykasz go**.
4. Zaktualizuj stan. `updated:` w każdym zmienionym pliku. To, czego nie sprawdzono na żywo, przenieś jako osobne linie do wiersza ISSUE-022 albo jego
   pliku, żeby nie zginęło.
5. **Commit paczki** według checklisty: `git add` jawnej listy od `qa` i własnych plików → `git diff --cached --stat` w odpowiedzi → jeden commit na repo,
   „ISSUE-NNN: …”. Blokada danych osobowych musi przejść; odmowa = STOP.
6. **Push** zaraz po commicie: `git log --oneline origin/main..main` w odpowiedzi, same hashe z tej sesji, potem `git push origin main`.
   Repo bez `origin` albo przed pierwszym „go” → commit zostaje lokalnie i mówisz to wprost.

## Constraints

- Jeden fakt, jedno miejsce. `CURRENT_STATE.md` ma być krótki: szczegóły zostają w plikach zadań, tu tylko odnośniki.
- Osoba albo treść notatki w dokumencie → nie zapisujesz; zostaje pytanie albo liczba bez nazwiska.
- **Hand-off:** auto-flow → `pm`, który mówi, co dalej, i zamyka sesję; ręcznie: „Wróć do /pm”.

## Conflict Check

1. **Sprzeczności:** zadanie „zrobione” a *Verification* z brakami; kod a dokumentacja.
2. **Reality check:** foldery w `DOC_MAP.md` istnieją na dysku i odwrotnie.
3. **Blokujące luki:** `⚠️ OPEN` w tym, co zamykasz.

Trafienie → **STOP**, opcje, czekaj.

## Self-check

1. Plik zadania, `BACKLOG.md`, `CURRENT_STATE.md` i licznik zmienione razem, nie częściowo.
2. Każdy folder ma wiersz w `DOC_MAP.md` i każdy wiersz ma folder.
3. W commicie są tylko pliki tego zadania; repo po nim czyste albo reszta wymieniona.
4. `origin/main..main` puste albo powiedziane, dlaczego nie.
5. Czego jeszcze vault potrzebuje po tej zmianie, a czego nie dopisałeś? Czy coś, z czego wyjdzie późniejsze zadanie, żyje tylko w katalogu
   sesji albo w pamięci agenta? → makieta do `_prototypy/`, fakt do vaulta (retro 1, R2).
6. **Pass** → commit → push → `pm`. **Fail** → wypisz braki, zadanie zostaje `in-progress`, bez commita.
