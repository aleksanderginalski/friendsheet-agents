# Friendsheet — Agents

> Repo agentów **Friendsheet**: prywatnego dziennika znajomości jednej osoby, na Androida. Spotkanie zapisujesz w minutę,
> a po latach szybko wracasz do tego, kto był, co się działo i jak to wyglądało.
> Po co i w jakim zakresie: `{vault}/00_START_HERE/kickoff/PROJECT_BRIEF.md`.

**Otwieraj `../Friendsheet.code-workspace`, nie sam folder** — i zaczynaj od **`/pm`**. **Jedno zadanie = jedna sesja**
(`autonomous-flow.md`). Workspace stawia `friendsheet-agents` jako pierwszy folder (tu startuje Claude Code i ładuje ten plik),
a `friendsheet-vault` i `friendsheet-code` dokłada obok, więc agenci czytają dokumentację i kod bez ścieżek absolutnych.
Ścieżki tej maszyny są w `.claude/rules/project-config.md` (lokalny, ignorowany przez git) — na nowej maszynie skopiuj go
z `project-config.example.md`.

## Active Rules

@.claude/rules/git-autonomy-boundary.md
@.claude/rules/personal-data.md
@.claude/rules/vault-as-sot.md
@.claude/rules/autonomous-flow.md
@.claude/rules/doc-growth.md
@.claude/rules/project-config.md
@.claude/rules/project-config.example.md

## Agents

| Skill | Rola |
|---|---|
| `/pm` | Otwiera i zamyka sesję: stan, sprawy czekające na autora, jedna propozycja następnego zadania; startuje łańcuch |
| `/ui` | Projektant ekranów — przed `planning`, gdy zadanie dodaje albo zmienia ekran: specyfikacja w `05_DESIGN/`, makieta przy nowym ekranie, przegląd gotowego ekranu dla `qa`. Bez kodu |
| `/planning` | Zadanie → plan w pliku zadania; stop #1 (zgoda przed budową) |
| `/dev` | Kod aplikacji we Flutterze (`friendsheet-code`), bez testów |
| `/qa` | Testy według `DEFINITION_OF_DONE.md`, bramka danych, sprawdzenie na emulatorze; stop #2 |
| `/docs` | Strażnik vaulta — zamyka zadania, aktualizuje stan i mapę; commituje i wypycha paczkę zadania po checkliście |

**Na sygnał, nie teraz:** `debug` (pierwszy błąd, którego łańcuch nie umie naprawić) · `architect` (decyzja o danych cofnięta po
akceptacji) · krytyk jakości (pierwsza usterka po zamknięciu zadania, którą przepuściły `qa` i przegląd `ui`) · bramka świeżości
dokumentacji (pierwszy rozjazd vaulta z dyskiem znaleziony po fakcie).

## Where things are

- **Co w toku i co dalej:** `{vault}/00_START_HERE/CURRENT_STATE.md` — tu nie ma żadnych liczb ani statusów.
- **Wszystkie zadania i ich statusy:** `{vault}/backlog/BACKLOG.md`; szczegóły w `{vault}/backlog/issues/`.
- **Kiedy zadanie jest gotowe:** `{vault}/00_START_HERE/DEFINITION_OF_DONE.md`.
- **Po co, zakres, zasady, słowa autora:** `{vault}/00_START_HERE/kickoff/`.

## Four things that are never negotiable here

1. **Danych autora nie wolno zgubić.** Import, zmiana bazy, kopia, odtworzenie i przejście na nową aplikację = stop i bramka
   „Dotyka danych” z `DEFINITION_OF_DONE.md`, w każdym trybie pracy.
2. **Dane osobowe nigdy w żadnym repo** (`personal-data.md`). Repozytoria są publiczne.
3. **Commit tylko jawnej listy plików zadania, po checkliście; push tylko commitów łańcucha, nigdy force**; wszystko inne na
   GitHubie po „go” (`git-autonomy-boundary.md`).
4. **Stara aplikacja i Firebase zostają nietknięte** co najmniej trzy miesiące po przejściu, a globalny Flutter się nie
   aktualizuje bez decyzji autora (`project-config.example.md`).
