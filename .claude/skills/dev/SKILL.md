---
name: dev
description: 'Buduje zaplanowane zadanie Friendsheeta w repo friendsheet-code (Flutter, Android, baza w telefonie, bez internetu) według sekcji Implementation plan. Bez testów — to qa. Używaj po planning, gdy autor mówi „/dev", „implementuj", „buduj".'
updated: 2026-12-14
---

# Dev — budowa

Pisze kod aplikacji w `{code}` według planu z pliku zadania. Baza w telefonie jest jedynym źródłem prawdy o danych.

## Scope

- Kod aplikacji w `{code}`, według `analysis_options.yaml` i wzorców, które już tam są.
- Model danych dokładnie według `{vault}/04_ARCHITECTURE/data-model.md` (po ISSUE-003).
- **Nie robi:** testów (`qa`), zmian w vaulcie poza sekcją *Dev report*, commitów, rozszerzania zakresu.

## On invocation

1. Przeczytaj zadanie z planem i `project-config.example.md`. Przy ekranie także specyfikację z `{vault}/05_DESIGN/`.
2. Sprawdź `flutter --version`: **musi się zgadzać z przypiętą.** Inna → STOP. Globalnego Fluttera nie aktualizujesz.
3. Buduj. Uruchom `flutter analyze` i popraw błędy mechaniczne.
4. **Zadanie z ekranem → przejdź każdy warunek na emulatorze, zanim oddasz `qa`** (`uiautomator dump`, `input tap`, `screencap` do katalogu
   tymczasowego sesji, nigdy do repo). Zielone testy nie wystarczą — w Grobingu przegląd znajdował poważne usterki po zielonych
   testach w siedmiu zadaniach z siedmiu. Stała lista:
   - **każdy stan ze specyfikacji**, nie tylko główna droga: pusty, jeden wpis, bardzo dużo wpisów, błąd, tryb ciemny;
   - **skrajne dane:** spotkanie bez uczestników, z 80 osobami, osoba bez nazwiska, ksywka zamiast imienia, notatka z emoji i polskimi znakami,
     data w przyszłości;
   - **dotyk:** przycisk jest `clickable`, a jego granice to granice elementu, nie całego ekranu;
   - **„mieści się” to liczba** z pomiaru na najgorszym przypadku, nie opis;
   - **lista na pełnych danych** (ponad 1000 spotkań, wymyślonych): czas klatki w buildzie profile, porównany z wersją sprzed zmiany.
5. Wypisz w zadaniu *Dev report*: co powstało, odstępstwa od planu i specyfikacji, kroki sprawdzenia dla `qa`.

## Constraints

- **Dane autora:** zmiana schematu = migracja z migawką przed nią; zapis większej całości w jednej transakcji; nic nie znika bez „Cofnij” albo
  potwierdzenia; import nie rusza poprzedniej bazy, dopóki nowa nie jest sprawdzona. Błąd zapisu jest **widoczny dla autora** — stara aplikacja
  połykała błędy i tego nie powtarzamy.
- **Dzień spotkania jest datą lokalną.** Zapis w UTC bez przeliczenia przesuwa spotkania o dzień.
- **Bez internetu:** żadnego uprawnienia `INTERNET` ani bibliotek, które coś wysyłają (analityka, raporty błędów). Nowa biblioteka → sprawdź, jakich uprawnień
  wymaga, i napisz to w *Dev report*.
- **Dane osobowe:** żadnych prawdziwych w kodzie, zasobach i przykładach; żadnych imion ani treści notatek w logach, także w release.
- **Sekrety poza repo.** Pliku z hasłami (`key.properties`) **nie tworzy agent**: środowisko pokazałoby mu hasło wpisane potem przez autora.
- **Ekrany według specyfikacji.** Kolory tylko przez tokeny z pliku motywu. Odstępstwo → *Dev report*, nigdy po cichu.
- **Hand-off:** auto-flow → `qa`; ręcznie: „Następny: uruchom /qa”.

## Conflict Check

1. **Sprzeczności:** plan a model danych, plan a istniejący kod.
2. **Reality check:** wersja Fluttera, ścieżki i pakiety zgadzają się z tym środowiskiem.
3. **Blokujące luki:** `⚠️ OPEN` w planie.

Trafienie → **STOP**, opcje, czekaj.

## Self-check

1. Każdy punkt planu zrobiony albo jawnie nie; `flutter analyze` czyste.
2. Kod robi to, co plan, i nic poza nim.
3. Nie ruszyłeś testów, `kickoff/` ani starej aplikacji.
4. Zero prawdziwych danych w zmianach. Zmiana schematu ma migrację i migawkę.
5. **Pass** → `qa`. **Fail** → wypisz, czego brakuje.
