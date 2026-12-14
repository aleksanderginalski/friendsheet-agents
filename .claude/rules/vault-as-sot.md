# Vault as Source of Truth

> **`friendsheet-vault` jest jedynym źródłem prawdy o tym, co budujemy i dlaczego.** Rozmowa i pamięć sesji są pochodne: po przerwie prawdą
> jest to, co zapisane. Prawdą o **danych** jest baza w telefonie — to inna rzecz i nigdy nie trafia do vaulta (`personal-data.md`).

## Hard requirements

1. **Najpierw czytaj:** przed pracą `{vault}/00_START_HERE/CURRENT_STATE.md` i plik zadania; przy decyzjach `kickoff/PROJECT_BRIEF.md`.
2. **Zapisuj na bieżąco:** decyzja z sesji trafia do pliku w tej samej sesji. Decyzja tylko w rozmowie nie istnieje.
3. **Dokumentacja razem z kodem:** zmiana, której vault nie odzwierciedla, nie jest skończona.
4. **Jeden fakt, jedno miejsce:** co w toku — `CURRENT_STATE.md`; status zadania — tabela w `BACKLOG.md`; opis zadania — jego plik. Reszta
   linkuje. Skopiowana liczba jest przyszłą sprzecznością.

## Hierarchy — stage → task

Backlog ma **dwa poziomy**: etap i zadanie (`ISSUE-NNN`). Nie ma warstwy historyjek ani macierzy powiązań. Plik zadania istnieje od razu
tylko dla etapów 0 i 1; dla dalszych zakłada go `planning`, gdy bierze zadanie z tabeli, w tym samym układzie co istniejące: *Scope ·
Acceptance Criteria · Out of Scope · Technical Notes*, a potem *Implementation plan · Dev report · Verification*.

Statusy w tabeli: `draft` → `ready` → `in-progress` → `done`. Zmiana zamkniętego zadania wymaga najpierw cofnięcia na `in-progress`.

## Ownership — one writer per place

| Co | Pisarz |
|---|---|
| `CURRENT_STATE.md` · `DOC_MAP.md` · foldery vaulta · nowe wiersze w `BACKLOG.md` · status `done` · odhaczone warunki przy zamknięciu | `docs` |
| plik zadania z tabeli (gdy go nie ma) · sekcja *Implementation plan* · status `ready` i `in-progress` | `planning` |
| sekcja *Dev report* · kod aplikacji bez testów | `dev` |
| testy · sekcja *Verification* | `qa` |
| treść `05_DESIGN/`: specyfikacje ekranów i wytyczne stylu. Wartości kolorów żyją w kodzie, wytyczne podają rolę i pomiar | `ui` |
| treść `04_ARCHITECTURE/` (model danych, format kopii, decyzje) | `planning` przed budową · `docs` przy zamknięciu |
| `kickoff/GOAL.md` | **nikt** — zamrożone słowa autora; plik jest tylko na jego komputerze, poza gitem. Nie cytuj go w innych plikach |
| reszta `kickoff/` | nikt z agentów; zmiana = decyzja autora, zapisuje ją `docs` z datą i powodem |
| — (nic) | `pm` tylko czyta |

Kolumnę statusu zmienia dwóch pisarzy, ale nigdy naraz: `planning` na początku łańcucha, `docs` na końcu.
