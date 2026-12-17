# Personal Data — never in any repo

> Decyzja autora z 2026-12-14: aplikacja jest na GitHubie, żeby się nią chwalić, a danych na GitHubie nie ma. **Nie da się tego obniżyć
> etapem ani wyjątkiem.** Push do publicznego repo jest nieodwracalny: treść zostaje w historii i w wyszukiwarkach.

## The rule

**Żadne repozytorium Friendsheet nie zawiera prawdziwych danych:** imion, nazwisk i ksywek, nazw spotkań, notatek, tematów do rozmowy,
dat urodzin, zdjęć i ich spisu, plików kopii i baz, lokalnej strony z zestawieniem, kluczy i haseł.

**Gdzie dane żyją:** w aplikacji na telefonie · w zaszyfrowanej kopii na Dysku autora · w `personal_data_dir` na tym komputerze (kopia
z Firebase, spis zdjęć, lista blokady). Ten folder leży poza repozytoriami i poza workspace'em; jego ścieżka jest tylko
w `project-config.md`.

## What this means for each agent

| Agent | Konkretnie |
|---|---|
| `dev` · `qa` · `ui` | Testy, makiety, przykłady i zrzuty wyłącznie z **wymyślonymi** osobami. Nazwiska tylko z rdzeni jawnie wymyślonych — „Wymyśl-”, „Zmyśl-”, „Testow-”, „Przykład-” — nigdy prawdopodobne, bo pospolite nazwisko może należeć do kogoś z dziennika |
| `dev` · `qa` przy prawdziwej kopii | Skrypt albo test uruchamiany lokalnie wypisuje **liczby i „zgodne / niezgodne”, nigdy nazwy ani treść**. Do repo trafia sam wynik. Zrzuty ekranu z prawdziwymi danymi nie powstają |
| `docs` · `planning` | W vaulcie tylko pytanie albo liczba, nigdy osoba ani cytat z notatki |
| każdy | Nie czyta treści plików z `personal_data_dir` bez wyraźnej prośby autora w tej sesji. Kształt danych (nazwy pól, liczby) wolno. Co agent przeczyta, trafia do Anthropic — autor o tym wie i dlatego ma być tego jak najmniej |
| każdy | Widzi prawdziwe dane w repo, także nieśledzone → zgłasza na początku odpowiedzi i proponuje przeniesienie do `personal_data_dir` |

## The lock — what works and what each part does NOT catch

Ten sam strażnik, `.claude/hooks/personal-data-guard.ps1`, działa w dwóch miejscach. Przy własnym błędzie, braku listy albo konfiguracji
**blokuje**.

| Mechanizm | Co robi | Czego NIE łapie |
|---|---|---|
| **hooki gita** `pre-commit` i `commit-msg` w każdym repo | Sprawdzają **każdy** commit, także autora z VS Code: typ i miejsce pliku, pliki binarne, treść dodanych linii, nazwy plików, opis commita | commita z `--no-verify` · historii i tego, co już wypchnięte · repozytorium, w którym hooków nie zainstalowano (patrz *New repo*) |
| **hook Claude'a** `PreToolUse` | Wcześniej i z lepszym komunikatem: odmawia zapisu plików z listy typów, `git add -f` oraz `git add`/`commit`, gdy w którymś z repo czekają dane. Odmawia też, gdy repo nie ma hooków gita | zapisu zwykłą komendą powłoki w chwili zapisu — łapie go dopiero commit |
| **`.gitignore`** w trzech repo, wspólny blok z `.claude/hooks/personal-data.gitignore` | Ukrywa bazy, kopie, eksporty, tabele, zdjęcia i klucze | treści · pliku dodanego siłą |
| **lista rdzeni** `rdzenie-blokady.txt` w `personal_data_dir` | Pary imię + nazwisko (także odmienione, w JSON-ie i w dwóch liniach), nazwiska, ksywki, pierwsze słowa nazw spotkań, notatek i tematów | samego imienia · krótkiej notatki · osoby spoza kopii · literówki · rdzenia z listy wyjątków |
| **przegląd przed pierwszym pushem** | Agent czyta każdy plik i pokazuje wątpliwości | — |

Dwa wyjątki od listy typów, oba tylko w `friendsheet-code`:

1. **Ikony:** obrazy w `android/app/src/main/res/` (ISSUE-002).
2. **Zrzuty do README** w `docs/screenshots/` (ISSUE-034, decyzja autora D3): wyłącznie PNG o wymiarach **540 × 1200**, z nazwą z małych
   liter, cyfr i łączników, bez podfolderów. Strażnik czyta nagłówek pliku: przy commicie z indeksu, przy `git add` z indeksu i z dysku.
   Zdjęcie ani pełny zrzut z telefonu nie mają tego rozmiaru. **Treści zrzutu nie czyta nic:** zrzuty robi agent na emulatorze
   z wymyśloną kopią (`tool/write_fake_copy.dart --showcase`, kroki w README kodu → *Zrzuty w README*), a autor ogląda każdy przed pushem.
   Zrzut z prawdziwymi danymi celowo przeskalowany do 540 × 1200 przeszedłby.

Następny wyjątek (np. zrzuty do sklepu, ISSUE-022) dopisuje się po decyzji autora w trzech miejscach: w strażniku, w `.gitignore` i w testach.

## Using the lock

- **Odmowa** podaje plik, linię i numer linii listy, nigdy słowo. Popraw miejsce. Nie obchodź i nie zgaduj, o kogo chodzi.
- **Fałszywe trafienie** (zwykłe słowo, które jest też nazwiskiem): zgłoś autorowi „plik:linia, linia N listy” i tekst **własnej** linii.
  Za jego zgodą wyjątek dopisuje **agent**: kopiuje wskazane linie listy do `rdzenie-wyjatki.txt` obok po numerze (np. `awk 'NR==N'`),
  sprawdza tylko ich kształt i nie wypisuje słów, potem buduje listę od nowa i ponawia `git add` (retro 1, R4). Samej listy nie edytuje
  się ręcznie, a treści nie przerabia się, „żeby przeszło”.
- **Świeża kopia danych** (ISSUE-023 i każda wcześniejsza) → od razu nowa lista:
  `powershell -NoProfile -ExecutionPolicy Bypass -File .claude/hooks/build-stems.ps1`. Wypisuje same liczby.
- **New repo** — po `git init` albo świeżym klonie: `… -File .claude/hooks/install-git-hooks.ps1`. Hooki nie są wersjonowane, więc bez tego
  commity spoza Claude'a byłyby niechronione. Strażnik odmawia agentom, dopóki ich nie ma.
- **Zmiana strażnika** → testy `.claude/hooks/tests/` zielone przed commitem.
- **Całość od ręki:** `… -File .claude/hooks/personal-data-guard.ps1 -ScanTracked` sprawdza wszystkie śledzone pliki.
