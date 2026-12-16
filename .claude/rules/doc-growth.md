# Doc Growth — how the vault grows without becoming a dump

Vault **nigdy nie ma pustych folderów**. Folder powstaje wtedy, gdy praca go potrzebuje, i **w tej samej zmianie** dostaje wiersz
w `{vault}/00_START_HERE/DOC_MAP.md` z powodem.

## Triggers — signal → folder

| Sygnał w pracy | Folder | Co tam trafia |
|---|---|---|
| Model danych (ISSUE-003), format kopii, decyzja techniczna, której zmiana byłaby droga | `04_ARCHITECTURE/` | `data-model.md`, format kopii, `decisions/ADR-NNN` (co najmniej trzy opcje, po akceptacji tylko dopisywanie) |
| Pierwsza specyfikacja ekranu (stało się przy ISSUE-005) | `05_DESIGN/` | specyfikacje ekranów; od ISSUE-008 `brand/` na wytyczne stylu i postać przewodnią |
| Pierwsze retro (stało się 2026-12-16) | `07_RETRO/` | retro co 10 zamkniętych zadań, `RRRR-MM-DD-retro-NN.md` |
| Pomysł autora spoza bieżącej pracy | — | wiersz w `BACKLOG.md` → *Parked*, z warunkiem obudzenia |

Numer jest etykietą, nie obietnicą: brak `02` i `03` niczego nie oznacza. Nowego folderu spoza tabeli nie zakłada się po cichu —
propozycja trafia do `docs`, a sygnał dopisuje się tutaj.

## Rules

1. **Nowy folder = nowy wiersz w DOC_MAP w tej samej zmianie.** Folder bez wiersza i wiersz bez folderu to pierwsze objawy śmietnika.
2. **Najpierw szukaj, potem twórz** (DOC_MAP i wyszukiwanie). Duplikat jest przyszłą sprzecznością.
3. **Jeden fakt, jedno miejsce** (`vault-as-sot.md`).
4. **Żadnych danych osobowych** w żadnym folderze (`personal-data.md`).
5. **Foldery i DOC_MAP zakłada `docs`.** Inny agent prosi go o to w swojej liście plików do zamknięcia.

**Czego ta reguła nie złapie:** nieaktualnej treści we właściwym folderze i decyzji, której nikt nie zapisał. Na to jest pytanie o fakty
przy retro.
