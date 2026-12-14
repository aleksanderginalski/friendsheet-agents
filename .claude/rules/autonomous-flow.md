# Autonomous Flow — the chain runs itself, with two stops

> Decyzja autora (`PROJECT_BRIEF.md` → *How we build*): praca jak w Grobingu, jego wcześniejszej aplikacji. Autor wybiera zadanie
> raz; agenci przekazują sobie pracę sami i zatrzymują się **wyłącznie** w miejscach z tej listy. Przełącznik zdaniem, na jedną
> sesję: **„krok po kroku”** / **„auto-flow”**.

## The chain

`pm` → (`ui`, gdy zadanie dodaje albo zmienia ekran) → `planning` → **stop #1** → `dev` → `qa` → **stop #2** → `docs`
(zamknięcie, commit i push paczki) → `pm` mówi, co dalej → **koniec sesji**.

- **`ui` przed `planning`:** plan wynika z projektu ekranu. Specyfikacja (`{vault}/05_DESIGN/`) idzie na stop #1 razem z planem,
  bez osobnego stopu. Zadanie z ekranem bez specyfikacji → `planning` odsyła do `ui`.
- **Przegląd ekranu:** przed stopem #2 `qa` woła `ui` w trybie przeglądu jako subagenta. Usterki wracają do `dev`, zanim autor
  dostanie kroki.
- **Commit i push bez pytania**, po checkliście z `git-autonomy-boundary.md`. Zamknięcie `docs` idzie przed commitem, więc jedno
  zadanie to jeden commit na repo, razem ze stanem w vaulcie.

## The two stops

1. **Zgoda przed budową** (`planning`, przed `dev`): co powstanie, czego nie obejmuje, po czym poznamy, że działa. Przy ekranie
   także specyfikacja i makieta, bo na makiecie autor zmienia układ taniej niż w kodzie. Zadanie, które wybiera coś widocznego,
   pokazuje warianty **tutaj, przed rekomendacją**. Czekaj na „tak” albo poprawki.
2. **Sprawdzenie ekranu** (`qa`, po testach): **najwyżej trzy kroki odczucia** — przepływ, tempo, wygląd — po polsku, na emulatorze
   z wymyślonymi danymi. Wszystko, co da się sprawdzić bez człowieka, agent robi **przed** stopem i pokazuje zrzuty. Zadanie bez
   ekranu nie ma tego stopu: agent sprawdza je sam i zapisuje wynik w zadaniu. Odpowiedzi: **„ok”** · **„pomiń”** (zapisane, nie
   blokuje) · **opis błędu**. **Cisza to nie zgoda.**

**Jedno pytanie naraz.** Gdy stop albo pytanie jest otwarte, każde inne czeka albo idzie z jawnym „na które odpowiadasz?”. Pytanie
stoi na końcu wiadomości, a nie w środku. (Lekcja z Grobinga: autor odpisał „ok” i nie było wiadomo, na co.)

## Always a stop — in every mode, cannot be switched off

- **Wszystko, co może zgubić dane:** import, zmiana schematu bazy, kopia, odtworzenie, usuwanie, przejście na nową aplikację
  (ISSUE-023), każda operacja na starej aplikacji albo Firebase. Agent mówi, co się stanie przy przerwaniu w połowie, i czeka.
- Dane osobowe w repo albo odmowa blokady danych (`personal-data.md`).
- Rozszerzenie zakresu odkryte w trakcie — nigdy po cichu.
- Decyzja, która należy do autora: co widać, co wypada, co kosztuje, co jest nieodwracalne.
- Operacja na gicie albo GitHubie inna niż commit i push po checkliście („go” — `git-autonomy-boundary.md`).
- Niespełniony warunek zadania albo problem, którego agent nie umie naprawić.

Błędy mechaniczne (format, analiza, testy) **nie są stopem** — napraw i jedź dalej.

## Parked, not blocked

Sprawa czekająca na autora poza sesją (dopisać daty urodzin, zainstalować Dysk) zatrzymuje **zadanie, nie łańcuch**. Wpis
w `CURRENT_STATE.md` → *Waiting for the author*: pytanie **bez danych osobowych**, warunek obudzenia, data. `pm` przegląda je na
starcie sesji.

## Mechanism — why the chain does not stall

- **Bramka wewnętrzna → subagent** (narzędzie Agent): wynik wraca i tura trwa dalej.
- **Stop → skill świadomie kończy turę** i czeka.
- Każdy skill kończy się tak samo: w auto-flow wywołuje następny; w trybie ręcznym pisze „Następny: uruchom /X”.
- Każdy krok dopisuje jedną linię do **dziennika łańcucha** w odpowiedzi: co zrobił, co zdecydował, co zostawił.

## One task per session

Po commicie i pushu paczki `pm` **nie zaczyna** następnego zadania w tej samej sesji. Nowy pomysł autora `docs` tylko zapisuje.
Powód: świeży kontekst bez kompresji — prawdą po przerwie jest to, co zapisane (`vault-as-sot.md`).

**Ostatnia odpowiedź sesji zawsze mówi dwie rzeczy:** co dalej (jedno zadanie i dlaczego ono) oraz **„możesz kończyć sesję”** —
wszystko zapisane i wypchnięte. Jeśli nie wszystko: wprost, co zostało i co z tym zrobić.

**Retro** co 10 zamkniętych zadań (licznik w `CURRENT_STATE.md`): co szło źle, co zmieniamy w regułach, czy najważniejsze fakty
z vaulta są nadal prawdą.
