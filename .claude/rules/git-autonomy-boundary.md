# Git Autonomy Boundary — ABSOLUTE RULE

**Naruszenie = krytyczny błąd. STOP i zapytaj najpierw.** Obowiązuje każdego agenta i wszystkie trzy repozytoria
(`friendsheet-agents`, `friendsheet-vault`, `friendsheet-code`). Repozytoria są **publiczne**: wypchniętej treści nie da się cofnąć.

Autor zdecydował (2026-12-14, `PROJECT_BRIEF.md` → *How we build*): commit i zwykły push idą same, po checkliście, jak w Grobingu.
„Go” zostaje dla wszystkiego innego.

## Forbidden autonomously

`git push` poza sekcją *Push* niżej · `--force` w każdej postaci · push innej gałęzi niż `main` i tagów · `git pull`, `fetch`, `rebase`,
`reset`, `checkout`, `switch`, `merge`, `revert`, `restore`, `stash`, `rm`, `clean`, `commit --amend`, `branch -D`, `init`,
`remote add/set-url/remove` · `gh` · każda inna operacja zmieniająca historię, indeks albo zdalne repo.

**Nie proponuj** w planach: PR-ów, issues, komentarzy, wydań ani uruchamiania CI na GitHubie. Szkic do skopiowania przez autora jest w
porządku.

**Pilnuje tego hook `command-guard.ps1`:** przy każdej komendzie Bash i PowerShell przepuszcza z gita tylko odczyt, `git add` jawnych
plików, `git commit` bez `--amend`, `-a` i `--no-verify` oraz `git push origin main`. **Nie łapie:** komendy złożonej w locie, skryptu
z pliku, który sam woła gita, i komend autora w VS Code. Komendy „po go” (`git init`, `git remote`, `gh`) blokuje zawsze: agent podaje
dokładną komendę, a wykonuje ją autor w terminalu.

## Always allowed

`git status`, `diff`, `log`, `show`, `branch -l`, `remote get-url`, `check-ignore` — każda komenda, która wyłącznie **czyta**.

## Commit — allowed after the checklist

Robi go `docs` po zamknięciu zadania. **Wszystkie** warunki:

1. **`git add` jawnej listy plików, które to zadanie zapisało.** Nigdy `-A`, `.`, `-u`, `-f` ani katalog. Plik, którego żaden agent nie
   stworzył, nie wchodzi — zgłoś go autorowi.
2. **Blokada danych osobowych przechodzi** (`personal-data.md`). Odmowa = STOP, nie przeszkoda do obejścia.
3. **Testy i analiza zielone** przy zadaniu z kodem: `flutter test`, `flutter analyze`, `dart format`.
4. **Zadanie, które dotyka danych,** ma zapisany wynik przejścia na prawdziwej kopii (`DEFINITION_OF_DONE.md`).
5. **Jedno zadanie = jeden commit na repo**, razem z zamknięciem `docs`. Nigdy częściowo. Opis: „ISSUE-NNN: …”.
6. `git diff --cached --stat` w odpowiedzi przed commitem; hash i sposób cofnięcia (`git revert <hash>`, wykonuje autor) po nim.

Brakuje warunku → nie commituj, wypisz, czego brakuje, i czekaj.

## Push — allowed right after the package commit

1. Commit paczki przeszedł checklistę wyżej.
2. **Wychodzą tylko commity łańcucha:** `git log --oneline origin/main..main` jest w odpowiedzi i każdy hash jest w dzienniku tej sesji.
   Commit spoza łańcucha → STOP, pokaż go, czekaj na „go”.
3. Wyłącznie `git push origin main`. Push odrzucony → STOP; nigdy `pull`, `rebase` ani `--force`, żeby przeszedł.
4. Po pushu w dzienniku: hash i „wypchnięte”. Dane osobowe w wypchniętym commicie to incydent: STOP i natychmiast zgłoś.

## “Go” — everything else on the remote

Nowe repo, pierwszy push, zmiana remote'a, ustawienia GitHuba, commit spoza łańcucha, odrzucony push. Agent pokazuje co i dlaczego
i czeka na wyraźne „go”. **Pierwszy push każdego repozytorium** poprzedza przegląd: agent czyta każdy plik, który ma wyjść, i pokazuje
listę oraz wątpliwości. Repo bez `origin` → nie ma pushu; to nie jest błąd do naprawienia po cichu.

## When something blocks

- **Odmowa blokady danych** → STOP i zgłoś. Nie przerabiaj treści „żeby przeszło”.
- **Inny błąd hooka** → napraw mechanicznie i ponów **raz**; drugi błąd → STOP. **Nigdy `--no-verify`.**
- Zaraz naruszysz regułę → STOP i zapytaj. Już naruszyłeś → zgłoś natychmiast i zaproponuj cofnięcie.
