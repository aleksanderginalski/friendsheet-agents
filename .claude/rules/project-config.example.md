# Project Configuration — EXAMPLE (committed)

> **Dwie role:** (1) tożsamość systemu — wartości prawdziwe, wspólne dla każdej maszyny; (2) szablon ścieżek lokalnych — skopiuj ten plik
> do `project-config.md` (ignorowany przez git) i uzupełnij tam ostatnią sekcję. **Prawdziwych ścieżek nie wpisuj tutaj.**

## Identity — committed

```yaml
project_name: "Friendsheet"
sot_repos:
  - repo: "friendsheet-agents"      # agenci, reguły, blokada danych — tu otwierasz sesje
  - repo: "friendsheet-vault"       # dokumentacja = źródło prawdy
  - repo: "friendsheet-code"        # aplikacja Flutter (Android); powstaje w ISSUE-002
language: "pl"                      # treść po polsku, nagłówki po angielsku
```

## Product invariants — committed

Fakty, których agenci **nie mogą wymyślać ani zmieniać**. Co w toku — nie tutaj, tylko w `CURRENT_STATE.md`.

```yaml
app_type: "Android, Flutter, local-first: no backend, no accounts, no analytics, no internet permission"
flutter_version_pinned: "3.41.1"    # SDK wspólne z innymi aplikacjami autora — NIE aktualizuj globalnego Fluttera bez jego decyzji
android_package: "com.friendsheet.journal"               # decyzja autora 2026-12-15 (ISSUE-002, D1); NIGDY nie zmieniać: inna nazwa = inna aplikacja bez danych
old_app_package: "com.friendsheet.app"                    # nowa aplikacja musi mieć inny identyfikator
old_app: "nietknięta razem z Firebase co najmniej trzy miesiące po przejściu (ISSUE-023); repo tylko do odczytu"
author_phone: "dostaje wyłącznie wersje z Google Play — build z innym podpisem nie zaktualizuje aplikacji z danymi"
personal_data_in_repos: "NEVER — personal-data.md"
```

## Local paths — template (fill in `project-config.md`, never here)

```yaml
vault_local_path: ""                # folder friendsheet-vault
code_local_path: ""                 # folder friendsheet-code (może jeszcze nie istnieć; nazwa folderu musi się zgadzać)
old_app_local_path: ""              # repo pierwszej wersji — tylko do odczytu: reguły par, ksywek, drzewa aktywności
grobing_local_path: ""              # folder Grobinga — tylko do odczytu: wzór kopii, odtworzenia, zdjęć i „Stanu danych”
personal_data_dir: ""               # kopia danych, spis zdjęć i lista blokady — POZA repozytoriami i workspace'em
release_keystore_dir: ""            # klucz podpisu — POZA każdym drzewem projektu; uzupełnia ISSUE-002
```

Agenci biorą stąd `{vault}`, `{code}`, `{old_app}` i `{grobing}`. **Skille nie zawierają ścieżek absolutnych.** Z tego samego pliku czyta je blokada
danych (`.claude/hooks/`). Bez pliku, z pustą ścieżką albo bez listy rdzeni blokada **zatrzymuje** commity, więc na nowej maszynie ten plik
powstaje pierwszy, a po nim `build-stems.ps1` i `install-git-hooks.ps1`.
