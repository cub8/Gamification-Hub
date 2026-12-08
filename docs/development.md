# Środowisko lokalne

Ten dokument opisuje, jak uruchomić Gamification Hub na swoim komputerze: do rozwoju aplikacji, testowania zmian albo zapoznania się z nią przed wdrożeniem.

Wdrożenie na serwerze opisuje [deployment.md](deployment.md), a konfigurację instancji [configuration.md](configuration.md).

## Wymagania

| Narzędzie                                              | Wersja        | Uwagi                                                                 |
| :----------------------------------------------------- | :------------ | :-------------------------------------------------------------------- |
| <img src="images/ruby.png" height="15"> Ruby           | 3.4           | Dokładna wersja jest w pliku `.ruby-version`. Polecany `rbenv`.       |
| <img src="images/node.png" height="20"> Node.js        | 25            | Dokładna wersja jest w pliku `.node-version`. Polecany `nvm`.         |
| Yarn                                                   | 1.x (classic) | Używa go `Procfile.dev` (`yarn build:dev`, `yarn watch:css`).         |
| <img src="images/postgres.png" height="18"> PostgreSQL | 18            | Taka sama główna wersja jak na produkcji (patrz `config/deploy.yml.example`). |
| <img src="images/overmind.png" height="18"> Overmind   | najnowsza     | Uruchamia procesy z `Procfile.dev`. Wymaga zainstalowanego `tmux`.    |

### Ruby

Zainstaluj Ruby przez `rbenv` razem z pluginem `ruby-build`. **Nie instaluj `rbenv` z menedżera pakietów systemu** (np. `apt`), bo dostaniesz nieaktualną wersję bez pluginu. Użyj instalacji z Gita.

```sh
rbenv install "$(cat .ruby-version)"
rbenv local "$(cat .ruby-version)"
```

- [rbenv: Basic Git Checkout](https://github.com/rbenv/rbenv?tab=readme-ov-file#basic-git-checkout)
- [rbenv: Installing Ruby versions](https://github.com/rbenv/rbenv?tab=readme-ov-file#installing-ruby-versions)

### Node.js i Yarn

```sh
nvm install 25
nvm use 25
npm install --global yarn
```

- [nvm: Install & Update Script](https://github.com/nvm-sh/nvm?tab=readme-ov-file#install--update-script)

### PostgreSQL

Domyślna konfiguracja (`config/database.yml`) zakłada, że baza działa na `localhost`, a użytkownik to `postgres` **bez hasła**. Jeśli masz inaczej, nie edytuj tego pliku: inny host ustaw zmienną środowiskową `DB_HOST`, a inny host, użytkownika lub hasło zmienną `DATABASE_URL`.

- [Instalacja PostgreSQL na Ubuntu](https://ubuntu.com/server/docs/how-to/databases/install-postgresql/)

### Overmind

To nie jest zależność aplikacji, więc nie ma jej w `Gemfile`. Instalujemy ją osobno:

```sh
gem install overmind
```

## Pierwsze uruchomienie

### Kroki

```sh
bin/setup
```

Opcje:

- `--reset` – po przygotowaniu bazy robi jej pełny reset (usuwa dane, tworzy ponownie, uruchamia seedy),
- `--skip-server` – nie uruchamia aplikacji po zakończeniu.

Skrypt `bin/setup`:

1. instaluje zależności Ruby (`bundle install`) i JavaScript (`npm install`),
2. kopiuje przykładowe credentiale (`config/credentials/{development,test}.yml.enc.example`), jeśli właściwych plików jeszcze nie ma,
3. przygotowuje bazy danych (`bin/rails db:prepare`: tworzy bazy, uruchamia migracje i seedy na świeżej bazie),
4. czyści logi i pliki tymczasowe,
5. uruchamia aplikację (`overmind start`), chyba że podano `--skip-server`.

Później aplikację uruchamiasz poleceniem:

```sh
overmind start
```

Overmind czyta `.overmind.env` (port `3000`) i `Procfile.dev`, który uruchamia cztery procesy:

| Proces | Co robi                                                  |
| :----- | :------------------------------------------------------- |
| `web`  | serwer Rails (Puma)                                      |
| `js`   | budowanie JavaScriptu (esbuild, tryb obserwowania zmian) |
| `css`  | budowanie CSS (Tailwind, tryb obserwowania zmian)        |
| `jobs` | worker zadań w tle (Solid Queue, `bin/jobs`)             |

### Weryfikacja

- Otwórz <http://localhost:3000>. Powinna pojawić się strona logowania.
- Otwórz <http://localhost:3000/up>. Powinna zwrócić zieloną stronę (health check Rails).

### Gdy nie działa

| Objaw                                                  | Co sprawdzić                                                                                              |
| :----------------------------------------------------- | :-------------------------------------------------------------------------------------------------------- |
| `PG::ConnectionBad` / `role "postgres" does not exist` | Czy PostgreSQL działa i czy użytkownik/hasło zgadzają się z `config/database.yml`.                        |
| `overmind: command not found`                          | `gem install overmind` i upewnij się, że katalog z gemami jest w `PATH`.                                  |
| `can't find tmux`                                      | Zainstaluj `tmux`.                                                                                        |
| `yarn: command not found` w procesach `js` / `css`     | Zainstaluj Yarn (`npm install --global yarn`).                                                            |
| Brak stylów lub skryptów na stronie                    | Procesy `js` i `css` nie zbudowały jeszcze plików do `app/assets/builds/`. Zobacz ich logi w Overmindzie. |
| `Missing encryption key` / błędy credentiali           | Czy istnieją `config/credentials/development.yml.enc` i `development.key` (patrz niżej).                  |
| Przycisk logowania przez USOS nie działa               | Brak kluczy USOS w credentialach. Patrz [Logowanie przez USOS](#logowanie-przez-usos-w-development).      |

## Logowanie w development

### Logowanie przez e-mail (magic link)

Bez dodatkowej konfiguracji działa tylko logowanie przez e-mail. W development wiadomości nie wychodzą na zewnątrz, tylko trafiają do [letter_opener](https://github.com/ryanb/letter_opener):

1. Na stronie logowania podaj jeden z adresów z sekcji [Konta testowe](#konta-testowe).
2. Otwórz <http://localhost:3000/letter_opener>.
3. Kliknij w link logowania w najnowszej wiadomości.

Link jest ważny 5 minut i można go użyć jeden raz. Na WSL linki nie otwierają się automatycznie w przeglądarce, dlatego trzeba wejść na adres skrzynki ręcznie.

### Logowanie przez USOS w development

Świeża instalacja nie ma kluczy USOS, więc przycisk logowania przez USOS nie zadziała. (Aplikacja startuje normalnie i tylko zapisuje ostrzeżenie w logu).

Aby go włączyć, dopisz w credentialach development sekcje `usos` i `app`:

```sh
EDITOR="code --wait" bin/rails credentials:edit --environment development
```

```yaml
usos:
  consumer_key: ...
  consumer_secret: ...
  base_url: https://usosapps.<twoja-uczelnia>
  university_name: <pełna nazwa uczelni>

app:
  host: localhost:3000
```

`app.host` to adres, pod którym otwierasz aplikację lokalnie (razem z portem). Aplikacja buduje z niego adres callback USOS (`http://localhost:3000/auth/usos/callback`). Jeśli Twój USOS wymaga rejestracji callbacku, podaj go przy kluczach. Opis pól: [configuration.md](configuration.md#klucze-credentiali).

Klucze uzyskuje się w instalacji USOS swojej uczelni. Na UAM generujesz je sam, na innych uczelniach może to wymagać kontaktu z administratorami USOS. Proces opisano w [configuration.md](configuration.md#proces-uzyskania-kluczy).

## Credentiale

Credentiale to zaszyfrowane pliki YAML w `config/credentials/`, w których trzymamy wszystko, co wrażliwe lub zależne od instancji (klucze USOS, nazwa uczelni, domena, klucze szyfrowania danych). Szczegóły i lista kluczy: [configuration.md](configuration.md#credentiale-rails).

W repozytorium znajdują się pliki `*.yml.enc.example` z wartościami domyślnymi dla `development` i `test`. `bin/setup` kopiuje je do właściwych plików. Klucze deszyfrujące `development.key` i `test.key` są commitowane celowo, bo chronią wyłącznie dane lokalne i testowe. Klucz produkcyjny (`production.key`) **nigdy** nie trafia do repozytorium.

Jeśli w swoim feature'ze dodajesz nowy klucz do credentiali, **dopisz go też do plików `.example`**. Nie commituj prawdziwych kluczy API.

Credentiale testowe **muszą zawierać sekcję `usos`** (z `university_name`): test logowania przez USOS (`test/controllers/auth/usos_controller_test.rb`) uruchamia prawdziwy middleware OmniAuth, który bez tej sekcji w ogóle nie jest montowany.

Edycja:

```sh
EDITOR="<edytor>" bin/rails credentials:edit --environment <development|test>
```

Edytor musi czekać na zamknięcie pliku, np. `EDITOR="code --wait"` dla VS Code albo `EDITOR="nvim"`.

## Dane testowe (seedy)

Seedy tworzą kompletne dane demonstracyjne do pracy lokalnej. Są **wyłącznie dla środowiska development**: `db/seeds.rb` kończy działanie, gdy `Rails.env` jest inne niż `development`. Korzystają z fabryk FactoryBot (`test/factories/`).

Uruchomienie:

| Polecenie                                    | Efekt                                                                              |
| :------------------------------------------- | :--------------------------------------------------------------------------------- |
| `bin/rails db:prepare`                       | Na **nowej** bazie tworzy ją, migruje i uruchamia seedy (robi to też `bin/setup`). |
| `bin/rails db:seed`                          | Dosiewa dane. Seedy są idempotentne i pomijają to, co już istnieje.                |
| `bin/rails db:reset` lub `bin/setup --reset` | Usuwa bazę, tworzy ją na nowo i seeduje. **Kasuje wszystkie dane lokalne.**        |

Co powstaje (kolejność jak w `db/seeds.rb`):

| Seed                     | Zawartość                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| :----------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Users`                  | 19 studentów, 5 nauczycieli, 1 administrator organizacji i 1 administrator globalny. Wszyscy z domeną `example.com`.                                                                                                                                                                                                                                                                                                                                                                                                 |
| `Organizations`          | Organizacje „Example university" (limit 50 członków) i „Politechnika Przykładowa" (limit 20) oraz, gdy w credentialach development jest sekcja `usos`, organizacja USOS o nazwie z `usos.university_name` (patrz [configuration.md](configuration.md#organizacja-usos)). Użytkownicy z nazwą uczelni „Example university" trafiają do pierwszej z nich. Administratorami „Example university" są `pawel.wisniewski@example.com` i `zofia.nowicka@example.com` (ta druga ma jeszcze nieukończone konto, czyli bez imienia i nazwiska, więc przy pierwszym logowaniu zobaczysz formularz uzupełnienia konta). |
| `StoryGroups`            | Jedna grupa „Przykładowa grupa" z walutą „Punktów" i 3 życiami domyślnie. Jej zawartość (cztery kolejne wiersze) tworzy `StarterPackBuilder` z zestawu `neutral` dla 12 zajęć, czyli tak samo jak kreator nowej grupy.                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| ↳ rangi                  | 5 rang (od „Nowicjusz" do „Mistrz").                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| ↳ odznaki                | 6 odznak.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| ↳ przedmioty               | 6 przedmiotów do sklepu grupy (z cenami i warunkami odblokowania).                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| ↳ szablon arkusza        | 1 szablon arkusza ocen „Zajęcia" z 8 kategoriami.                                                                                                                                                                                                                                                                                                                                                                                                                                                             |

Seed nie dodaje ikony grupy ani ikony waluty.

### Konta testowe

Hasła nie istnieją. Logujesz się przez e-mail ([magic link](#logowanie-przez-e-mail-magic-link)).

**Administratorzy**

| E-mail                               | Rola                                                                            |
| :----------------------------------- | :------------------------------------------------------------------------------ |
| `pawel.wisniewski@example.com`       | administrator organizacji „Example university"                                  |
| `zofia.nowicka@example.com`          | administrator organizacji „Example university" (konto bez uzupełnionych danych) |
| `malgorzata.lewandowska@example.com` | administrator globalny                                                          |

**Nauczyciele**

| E-mail                          | Rola w grupie „Przykładowa grupa" |
| :------------------------------ | :-------------------------------- |
| `tomasz.nowakowski@example.com` | właściciel                        |
| `barbara.kowalczyk@example.com` | nauczyciel wspomagający           |
| `andrzej.wozniak@example.com`   | nauczyciel wspomagający           |
| `elzbieta.mazur@example.com`    | poza grupą                        |
| `mariusz.kaczmarek@example.com` | dodany do grupy jako student      |

**Studenci**

W grupie „Przykładowa grupa" jest pierwszych 15 studentów z poniższej listy (od `jan.nowak@…` do `marcin.stepien@…`). Pozostałych czworo (od `weronika.wojcik@…` do `krzysztof.adamczyk@…`) nie należy do żadnej grupy, co przydaje się do testowania dołączania przez zaproszenie.

```text
jan.nowak@example.com               jacek.kowalski@example.com
monika.szczepaniak@example.com      filip.jaskolka@example.com
julia.kaznodzieja@example.com       anna.wisniewska@example.com
piotr.zielinski@example.com         katarzyna.wozniak@example.com
marek.lewandowski@example.com       magdalena.dabrowska@example.com
tomasz.mazur@example.com            agnieszka.kwiatkowska@example.com
lukasz.krawczyk@example.com         barbara.kaczmarek@example.com
marcin.stepien@example.com          weronika.wojcik@example.com
michal.pajak@example.com            karolina.duda@example.com
krzysztof.adamczyk@example.com
```

## Testy

### Testy jednostkowe i integracyjne (Minitest)

Używają osobnej bazy `gamification_hub_test`.

```sh
bundle exec rails test                        # wszystkie
bundle exec rails test test/models            # katalog
bundle exec rails test test/models/user_test.rb:12   # jeden test
```

`bundle exec` gwarantuje uruchomienie w kontekście projektu, a nie globalnych gemów.

Pojedyncze testy możesz też uruchamiać z poziomu VS Code z rozszerzeniem [Ruby LSP](https://marketplace.visualstudio.com/items?itemName=Shopify.ruby-lsp):

![Uruchamianie testu w VS Code: Run i Run in terminal](images/run-test.png)

### Testy E2E (Playwright)

Testy end-to-end (`e2e/tests/`) sterują przeglądarką Chromium. Serwer testowy startuje sam na porcie `5017` z własną bazą `gamification_hub_test_e2e` (patrz `playwright.config.ts`). Testy kasują dane w tej bazie, więc nie wpływają na bazę development.

```sh
npm install
npx playwright install chromium      # jednorazowo
npm run build && npm run build:css   # zbudowane pliki są potrzebne serwerowi
npm run test:e2e
```

Szczegóły działania i raport z nieudanych testów: katalog `tmp/playwright/`.

## Lintery

| Narzędzie | Język                                               | Konfiguracja        | Uruchomienie                      |
| :-------- | :-------------------------------------------------- | :------------------ | :-------------------------------- |
| Rubocop   | <img src="images/ruby.png" height="14"> Ruby        | `.rubocop.yml`      | `bundle exec rubocop`             |
| haml-lint | <img src="images/haml.png" height="20"> HAML        | `.haml-lint.yml`    | `bundle exec haml-lint app/views` |
| ESLint    | <img src="images/typescript.png" height="14"> JS/TS | `eslint.config.mjs` | `npx eslint .`                    |

Rubocop z automatyczną poprawą (`-A`) uruchamiaj tylko na zmienionych plikach:

```sh
bundle exec rubocop -A app/models/user.rb
```

Zalecane rozszerzenia VS Code: [Ruby LSP](https://marketplace.visualstudio.com/items?itemName=Shopify.ruby-lsp) i [ESLint](https://marketplace.visualstudio.com/items?itemName=dbaeumer.vscode-eslint).

## Audyty bezpieczeństwa

Te same kontrole uruchamia CI (`.github/workflows/ci.yml`):

```sh
bin/brakeman --no-pager     # analiza statyczna kodu Rails
bin/bundler-audit           # znane podatności w gemach
npm audit --audit-level=high
```
