# Utrzymanie instancji

Ten dokument jest runbookiem dla osoby, która utrzymuje działającą instancję Gamification Hub. Zakłada, że aplikacja została wdrożona według [deployment.md](deployment.md), a polecenia uruchamiasz z komputera z repozytorium, kluczem SSH i sekretami ([configuration.md](configuration.md#sekrety-wdrożeniowe)).

Dokument zakłada znajomość Linuksa i Dockera, ale niekoniecznie Railsów.

## Spis zadań

| Chcę…                                 | Sekcja                                                              |
| :------------------------------------ | :------------------------------------------------------------------ |
| zobaczyć, co się dzieje w aplikacji   | [Logi](#logi)                                                       |
| sprawdzić dane lub naprawić rekord    | [Konsola Rails](#konsola-rails)                                     |
| wejść do kontenera lub bazy           | [Wejście do kontenera i bazy](#wejście-do-kontenera-i-bazy)         |
| zrestartować aplikację                | [Restart](#restart)                                                 |
| zaktualizować aplikację lub system    | [Aktualizacje](#aktualizacje)                                       |
| sprawdzić podatności w zależnościach  | [Skanowanie podatności](#skanowanie-podatności)                     |
| podnieść gemy lub pakiety npm         | [Gemy i pakiety npm](#aktualizacja-gemów-i-pakietów-npm)            |
| podnieść wersję Ruby, Node lub Rails  | [Wersje Ruby, Node i Rails](#aktualizacja-ruby)                     |
| zwolnić miejsce na dysku              | [Sprzątanie dysku](#sprzątanie-dysku)                               |
| zabezpieczyć dane                     | [Kopie zapasowe](#kopie-zapasowe)                                   |
| zmienić hasło lub klucz               | [Rotacja sekretów](#rotacja-sekretów)                               |
| założyć pierwsze konta administratorów | [Pierwsi administratorzy](#pierwsi-administratorzy)                 |
| zdiagnozować awarię                   | [Typowe awarie](#typowe-awarie)                                     |

## Szybki test stanu instancji

```sh
bin/kamal details                       # wszystkie kontenery powinny mieć status "Up"
curl -sS -o /dev/null -w '%{http_code}\n' https://<twoja-domena>/up   # 200
```

## Logi

**Kroki:**

```sh
bin/kamal logs                              # aplikacja, na żywo (Ctrl+C kończy)
bin/kamal app logs --since 1h               # ostatnia godzina
bin/kamal app logs --grep "ERROR"           # tylko pasujące linie
bin/kamal app logs --roles=job              # kontener zadań w tle
bin/kamal accessory logs db                 # baza danych
bin/kamal proxy logs                        # kamal-proxy (HTTPS, trasowanie)
```

Logi aplikacji trafiają na standardowe wyjście kontenera i mają poziom `info` (zmienna `RAILS_LOG_LEVEL`). Każda linia żądania ma znacznik z identyfikatorem żądania.

**Weryfikacja:** po otwarciu dowolnej strony w przeglądarce w logach pojawia się linia `Started GET ...`.

**Gdy nie działa:** puste logi i brak kontenera w `bin/kamal details` oznaczają, że aplikacja nie jest uruchomiona (patrz [Restart](#restart)).

## Konsola Rails

Konsola pozwala przeglądać i zmieniać dane przez modele aplikacji. **Ostrożnie: zmiany są natychmiastowe i bez cofania.**

**Kroki:**

```sh
bin/kamal console
```

Przykłady:

```ruby
User.count
User.find_by(email: 'ktos@example.com')     # e-mail jest szyfrowany, ale wyszukiwanie po nim działa
StoryGroup.order(:created_at).last
Organization.all.pluck(:name, :max_members, :usos)
SolidQueue::FailedExecution.count           # zadania w tle zakończone błędem
```

**Weryfikacja:** pojawia się znak zachęty `irb(main):001>`. Wyjście: `exit`.

**Gdy nie działa:** `No such container` oznacza, że aplikacja nie jest uruchomiona.

## Wejście do kontenera i bazy

```sh
bin/kamal shell          # powłoka bash w kontenerze aplikacji (katalog /rails)
bin/kamal dbc            # psql do bazy danych z hasłem z konfiguracji
```

W `psql` możesz przełączać się między czterema bazami: `\l` (lista), `\c <nazwa>` (przełączenie). Dane aplikacji są w bazie `primary` (w produkcji: `gamification_hub_production`).

**Uwaga:** e-mail, imię i nazwisko oraz numer albumu użytkowników są **zaszyfrowane w bazie**. Zapytania SQL zobaczą tylko szyfrogram. Odczytasz je wyłącznie przez konsolę Rails.

## Restart

**Kroki:**

```sh
bin/kamal app stop && bin/kamal app boot     # pełny restart aplikacji i zadań w tle
bin/kamal accessory reboot db                # restart bazy (krótka przerwa w działaniu)
bin/kamal proxy reboot                       # restart kamal-proxy
```

Restart samej aplikacji bez przerwy w działaniu osiągniesz przez ponowne wdrożenie tej samej wersji: `bin/kamal deploy`.

Po restarcie serwera kontenery wstają same (Kamal ustawia dla nich politykę automatycznego restartu).

**Weryfikacja:** `bin/kamal details` pokazuje wszystkie kontenery jako "Up", a `/up` zwraca 200.

**Gdy nie działa:** `bin/kamal logs` pokaże przyczynę. Najczęściej problem z credentialami albo bazą (patrz [Typowe awarie](#typowe-awarie)).

## Aktualizacje

### Aplikacja

Nową wersję kodu wdrażasz według [deployment.md](deployment.md#kolejne-wdrożenia) (`bin/deploy <wersja>`).

### Skanowanie podatności

Nowe podatności są ogłaszane stale, także w kodzie, którego nie zmieniałeś. CI uruchamia skanery przy każdym pull requeście i pushu do `main` ([ci.yml](../.github/workflows/ci.yml)), ale **nie według harmonogramu**: w okresie bez zmian w repozytorium nikt nie zobaczy nowego ostrzeżenia. Dlatego uruchamiaj skanowanie ręcznie **co najmniej raz w miesiącu**, a także przed każdym wdrożeniem i po każdym czerwonym kroku `scan_ruby` lub `scan_js` w CI. Automatyczne powiadomienia (np. Dependabot) nie są skonfigurowane.

**Kroki** (w katalogu repozytorium):

```sh
bin/bundler-audit              # gemy Ruby: znane podatności (CVE)
npm audit --audit-level=high   # pakiety JavaScript: poziom high i critical
bin/brakeman --no-pager        # analiza statyczna kodu aplikacji
```

- `bin/bundler-audit` porównuje `Gemfile.lock` z bazą znanych podatności gemów. Przy każdym uruchomieniu pobiera aktualną bazę, więc wymaga dostępu do internetu. Wyjątki są w `config/bundler-audit.yml` (patrz niżej).
- `npm audit` porównuje `package-lock.json` z bazą podatności npm. Z `--audit-level=high` kończy się błędem tylko dla poziomów high i critical, a pełną listę pokaże samo `npm audit`. `npm audit --omit=dev` ogranicza wynik do pakietów trafiających do przeglądarki.
- `bin/brakeman` analizuje kod aplikacji pod kątem typowych błędów bezpieczeństwa Railsów. Nie szuka podatności w zależnościach. Sam skaner też trzeba aktualizować (`bundle update brakeman`).

Pakiety z sekcji `dependencies` w `package.json` (Turbo, Stimulus, CropperJS, SortableJS, Font Awesome) są dołączane do kodu serwowanego użytkownikom, więc ich podatności dotyczą produkcji. Pakiety z `devDependencies` (esbuild, Tailwind, ESLint, Playwright) działają tylko podczas budowania i w środowisku deweloperskim, a `node_modules` jest usuwane z obrazu produkcyjnego. Podatność w nich jest zwykle mniej pilna, ale wciąż nie zostawiaj jej bez decyzji.

**Weryfikacja:** `bin/bundler-audit` kończy się komunikatem `No vulnerabilities found`, `npm audit` komunikatem `found 0 vulnerabilities` (lub brakiem błędu przy `--audit-level=high`), a `bin/brakeman --no-pager` zero ostrzeżeń.

**Gdy nie działa:**

- Podatność w gemie lub pakiecie, który podnosisz: patrz [Aktualizacja gemów i pakietów npm](#aktualizacja-gemów-i-pakietów-npm).
- Podatność w zależności pośredniej, dla której autor biblioteki nie wydał jeszcze poprawki: poczekaj na wydanie. W razie pilnej potrzeby pomagają `overrides` w `package.json` (npm) albo zmiana ograniczenia w `Gemfile`. Nie rób tego bez uruchomienia testów.
- Podatność, która **nie dotyczy** tej aplikacji (np. dotyczy funkcji, której nie używamy): dopisz jej identyfikator do listy `ignore` w `config/bundler-audit.yml` **z komentarzem, dlaczego jest nieistotna**. Nie dodawaj wpisów „na później". Zastępczy wpis `CVE-THAT-DOES-NOT-APPLY` jest tylko przykładem z szablonu. Dla npm odpowiednika listy wyjątków nie ma: decyzję zapisz w opisie commita lub pull requesta.

### Aktualizacja gemów i pakietów npm

**Kroki:**

```sh
# gemy Ruby
bundle outdated                          # co ma nowszą wersję
bundle update <nazwa-gema> --conservative  # podnosi tylko wskazany gem, bez zmian jego zależności
bundle exec rails test
bundle exec rubocop
bin/bundler-audit

# pakiety JavaScript
npm outdated
npm audit fix                            # poprawki w zakresach wersji z package.json (bez zmian łamiących)
npm install <pakiet>@latest              # gdy poprawka jest poza zakresem z package.json
npm run build && npm run build:css       # sprawdza, czy zasoby się budują
npm audit --audit-level=high
```

Następnie zacommituj zmienione `Gemfile`, `Gemfile.lock`, `package.json` i `package-lock.json`, poczekaj na zielone CI i wdróż ([deployment.md](deployment.md#kolejne-wdrożenia)).

Zasady:

- Podnoś małymi krokami (jeden gem lub kilka powiązanych naraz), żeby w razie błędu wiedzieć, co go spowodowało. `bundle update` bez argumentów podnosi **wszystko** naraz i nie używaj go na instancji produkcyjnej.
- Ograniczenia w `Gemfile` (np. `'~> 7.2'`) nie pozwolą zainstalować wersji spoza zakresu. Jeśli poprawka jest w nowszej wersji głównej lub podrzędnej, zmień ograniczenie i przeczytaj changelog gema.
- Nie używaj `npm audit fix --force`: bez pytania podnosi pakiety o wersje główne, co zwykle psuje budowanie. Podnoś takie pakiety ręcznie.
- Podniesienie pakietu przeglądarkowego (Turbo, Stimulus, CropperJS, SortableJS) sprawdź w przeglądarce: obejrzyj ekran, na którym jest używany (np. przycinanie okładki grupy, sortowanie).
- Po zmianie `package.json` zawsze zacommituj też `package-lock.json`: obraz produkcyjny instaluje pakiety przez `npm ci`, które wymaga zgodnego pliku.

**Weryfikacja:** testy i lint przechodzą, skanery z poprzedniej sekcji nie zgłaszają problemów, a po wdrożeniu `/up` zwraca 200 i w `bin/kamal logs` nie ma nowych błędów.

**Gdy nie działa:** jeśli po aktualizacji pojawiły się błędy, których nie umiesz szybko usunąć, wróć do poprzednich plików (`git checkout -- Gemfile Gemfile.lock package.json package-lock.json`) albo, gdy zmiana jest już wdrożona, zrób [rollback](deployment.md#wycofanie-wersji-rollback).

### Aktualizacja Ruby

Ruby publikuje poprawki w obrębie linii (np. 3.4.13 → 3.4.14) i co roku (w grudniu) nową linię (np. 3.4 → 3.5). Aktualne daty końca wsparcia są na [ruby-lang.org](https://www.ruby-lang.org/en/downloads/branches/). Nie zostawaj na linii, która nie dostaje już poprawek bezpieczeństwa.

Wersja jest zapisana w kilku miejscach, które **muszą się zgadzać**:

- `.ruby-version`: pełna wersja (np. `3.4.14`).
- `ARG RUBY_VERSION` w `Dockerfile`: ta sama pełna wersja.
- `CLAUDE.md` i [development.md](development.md): tylko przy zmianie linii (np. 3.4 → 3.5).

CI czyta wersję z `.ruby-version`, więc nie wymaga osobnej zmiany.

**Kroki:**

```sh
rbenv install "$(cat .ruby-version)"     # po edycji .ruby-version; lokalnie
bundle install                           # przeinstaluje gemy z natywnymi rozszerzeniami
bundle exec rails test
bundle exec rubocop
docker build -t gamification_hub .       # sprawdza, że obraz z nową wersją się buduje
```

Następnie zacommituj, poczekaj na zielone CI i wdróż. Przy zmianie linii (nie tylko poprawki) przed edycją plików przeczytaj ogłoszenie wydania na [ruby-lang.org](https://www.ruby-lang.org/en/news/) i sprawdź, czy używane gemy (zwłaszcza z rozszerzeniami natywnymi, jak `pg`) i wersja Rubocopa ją wspierają: uruchom `bundle outdated` i podnieś te, które tego wymagają.

**Weryfikacja:** `ruby -v` lokalnie pokazuje nową wersję, CI jest zielone, a po wdrożeniu `bin/kamal app exec 'ruby -v'` zwraca tę samą wersję.

**Gdy nie działa:**

- `bundle install` nie buduje gemu: brakuje bibliotek systemowych (np. `libpq-dev`, `libyaml-dev`) lub gem nie wspiera jeszcze nowej wersji Ruby. Podnieś gem albo zostań na poprzedniej linii.
- Budowanie obrazu kończy się błędem „manifest unknown": obraz `ruby:<wersja>-slim` jeszcze nie istnieje w Docker Hub. Sprawdź dostępne tagi i użyj istniejącej wersji.
- Wersje w `.ruby-version` i `Dockerfile` się rozjechały: lokalnie i w CI działa co innego niż na produkcji. Ujednolić i wdróż ponownie.

### Aktualizacja Node.js

Node służy tu wyłącznie do **budowania zasobów** (esbuild, Tailwind) w CI, lokalnie i w etapie budowania obrazu. Obraz produkcyjny go nie zawiera, więc podatności samego Node dotyczą głównie maszyn, na których budujesz.

Używaj wersji z linii **LTS** (parzyste numery główne). Linie nieparzyste nie dostają wsparcia długoterminowego i bardzo szybko kończą wsparcie. Aktualny harmonogram jest na [nodejs.org](https://nodejs.org/en/about/previous-releases).

- `.node-version`: pełna wersja (np. `24.12.0`).
- `ARG NODE_VERSION` w `Dockerfile`: ta sama pełna wersja.
- [development.md](development.md): tylko przy zmianie linii.

CI czyta wersję z `.node-version`.

**Kroki:**

```sh
nvm install "$(cat .node-version)"       # lokalnie, po edycji .node-version
npm ci                                   # czysta instalacja pakietów
npm run build && npm run build:css       # sprawdza budowanie zasobów
bundle exec rails test
docker build -t gamification_hub .       # sprawdza obraz
```

Następnie zacommituj, poczekaj na zielone CI i wdróż.

**Weryfikacja:** `node -v` pokazuje nową wersję, `npm ci` i budowanie przechodzą bez błędów, a CI jest zielone.

**Gdy nie działa:** `npm ci` zgłasza niezgodne zależności albo pakiet nie wspiera nowej wersji Node: podnieś ten pakiet ([instrukcja wyżej](#aktualizacja-gemów-i-pakietów-npm)) albo zostań na poprzedniej linii. W obrazie wersję instaluje `node-build`: jeśli nie zna nowej wersji, budowanie obrazu zakończy się błędem. Wtedy sprawdź, czy wersja na pewno istnieje.

### Aktualizacja Rails

Rails jest przypięty w `Gemfile` zapisem `gem 'rails', '~> 8.1.4.1'`, który dopuszcza tylko wydania 8.1.4.x. **Kolejna poprawka (np. 8.1.5) nie zainstaluje się sama**: trzeba zmienić ograniczenie. Wydania bezpieczeństwa Railsów są ogłaszane na [blogu Rails](https://rubyonrails.org/blog) i w [polityce utrzymania](https://rubyonrails.org/maintenance), która mówi też, które linie dostają jeszcze poprawki. Sprawdzaj to przy okazji [skanowania podatności](#skanowanie-podatności).

**Poprawka w obrębie linii (np. 8.1.4.1 → 8.1.4.2 lub 8.1.5):**

```sh
# w Gemfile popraw ograniczenie, np. gem 'rails', '~> 8.1.5'
bundle update rails                      # podniesie też gemy Rails (activerecord, actionpack…)
bundle exec rails test
bundle exec rubocop
bin/bundler-audit
```

Przeczytaj notatki wydania (changelog Railsów). Poprawki zazwyczaj nie wymagają zmian w kodzie, ale bywają wyjątki. Zacommituj `Gemfile` i `Gemfile.lock`, poczekaj na zielone CI i wdróż.

**Nowa linia (np. 8.1 → 8.2):** to zadanie na osobny pull request, nie poprawka „przy okazji".

1. Przeczytaj [przewodnik aktualizacji](https://guides.rubyonrails.org/upgrading_ruby_on_rails.html) dla docelowej wersji. Upewnij się, że wspiera ją używana wersja Ruby (jeśli nie, najpierw [podnieś Ruby](#aktualizacja-ruby)).
2. Przed aktualizacją usuń ostrzeżenia o przestarzałych funkcjach (deprecation) z logów testów aktualnej wersji.
3. Zmień ograniczenie w `Gemfile`, uruchom `bundle update rails` i podnieś gemy, które blokują aktualizację (`bundle outdated`; dotyczy m.in. Solid Queue, Solid Cache, Solid Cable, Turbo i Kamala).
4. Uruchom `bin/rails app:update` i **po kolei** przejrzyj proponowane zmiany plików konfiguracyjnych. Nie zatwierdzaj ich hurtem: zmiany w `config/` mogą zmienić działanie aplikacji (np. szyfrowanie, ciasteczka, nagłówki).
5. Zmianę `config.load_defaults` (dziś `8.1` w `config/application.rb`) wprowadzaj osobno, po włączeniu ustawień z pliku `config/initializers/new_framework_defaults_*.rb` pojedynczo.
6. Uruchom pełny zestaw testów, w tym testy systemowe ([development.md](development.md#testy)), i ręcznie sprawdź kluczowe ścieżki, zwłaszcza logowanie przez USOS, zapis obrazów grup i zadania w tle.
7. Zaktualizuj wzmianki o wersji w `CLAUDE.md` i dokumentacji.

**Weryfikacja:** `bin/rails about` pokazuje nową wersję Railsów, CI jest zielone, a po wdrożeniu `/up` zwraca 200 i w `bin/kamal logs` nie ma nowych błędów (w tym w kontenerze `job`: `bin/kamal app logs --roles=job`).

**Gdy nie działa:** błąd po wdrożeniu naprawiasz [rollbackiem](deployment.md#wycofanie-wersji-rollback). Uwaga: jeśli aktualizacja zawierała migracje bazy, rollback kodu **nie cofa** migracji. Przy aktualizacji linii zrób wcześniej kopię bazy ([Kopie zapasowe](#kopie-zapasowe)). Klucze `active_record_encryption` zostają bez zmian (patrz [Rotacja sekretów](#rotacja-sekretów)).

### System operacyjny serwera

**Kroki** (na serwerze):

```sh
sudo apt update && sudo apt upgrade
sudo reboot          # jeśli aktualizacja tego wymaga
```

**Weryfikacja:** po restarcie `bin/kamal details` (z Twojego komputera) pokazuje kontenery jako "Up".

### Wersja PostgreSQL

Obraz bazy jest ustalony w `accessories.db.image` w `config/deploy.yml` (wersja `18.x`). Aktualizacja w obrębie wersji głównej (np. 18.4 → 18.5) polega na zmianie tagu i `bin/kamal accessory reboot db`. **Zrób wcześniej kopię bazy.** Zmiana wersji głównej wymaga migracji danych (zrzut i odtworzenie) i nie jest opisana w tym dokumencie.

## Zadania cykliczne

Zadania w tle wykonuje kontener `job`. W produkcji zdefiniowano jedno zadanie cykliczne (`config/recurring.yml`): co godzinę (o 12. minucie) czyszczone są zakończone zadania z kolejki.

Podgląd w konsoli Rails:

```ruby
SolidQueue::Job.where(finished_at: nil).count     # oczekujące
SolidQueue::FailedExecution.count                 # zakończone błędem
```

## Sprzątanie dysku

Kamal po każdym wdrożeniu zostawia na serwerze kilka ostatnich wersji kontenerów i obrazów (domyślnie 5), co umożliwia [rollback](deployment.md#wycofanie-wersji-rollback) i zajmuje miejsce.

**Kroki:**

```sh
# na serwerze: ile zajmują obrazy, kontenery i wolumeny
docker system df

# z Twojego komputera: usuń stare, nieużywane obrazy i kontenery (zostaje 5 ostatnich wersji)
bin/kamal prune all
```

**Weryfikacja:** `docker system df` na serwerze pokazuje mniejsze zużycie w wierszu `Images`.

Rosnące zużycie dysku w katalogach z danymi (`/opt/postgres`, `storage`) jest normalne i nie usuwa się go poleceniami `prune`. Nigdy nie kasuj tych katalogów.

Logi są na serwerze zarządzane przez Dockera. TODO(autor): sprawdzić na instancji, czy rotacja logów kontenerów jest skonfigurowana (limit rozmiaru w demonie Dockera), i opisać konfigurację.

## Kopie zapasowe

> **Stan obecny: automatyczne kopie zapasowe NIE są skonfigurowane.** Dane przechowywane na serwerze nie mają dziś kopii. Awaria dysku lub serwera oznacza ich utratę.

TODO(autor): zaprojektować i opisać procedurę kopii zapasowych: gdzie są składowane, jak często, jak długo przechowywane, kto ją monitoruje i jak się odtwarza dane. Poniżej jest tylko lista tego, co należy zabezpieczyć.

### Co trzeba zabezpieczyć

| Co                                | Gdzie                                                                              | Dlaczego                                                                                         |
| :-------------------------------- | :--------------------------------------------------------------------------------- | :----------------------------------------------------------------------------------------------- |
| Baza `primary`                    | PostgreSQL, katalog danych `/opt/postgres`                                         | Wszystkie dane aplikacji: użytkownicy, grupy, oceny, waluta, sklep                               |
| Pliki aplikacji                   | katalog `storage` na serwerze (`/rails/storage` w kontenerze)                      | Obrazy wgrywane przez użytkowników (np. okładki i ikony grup)                                    |
| `production.key`                  | komputer osoby wdrażającej                                                         | Bez niego nie odczytasz credentiali                                                              |
| `config/deploy_secrets/*`         | komputer osoby wdrażającej                                                         | Hasła do rejestru i bazy                                                                         |
| `config/deploy.yml`               | komputer osoby wdrażającej                                                         | Nie ma go w repozytorium: opisuje serwery, konto SSH i rejestr                                                                         |
| Klucze `active_record_encryption` | wewnątrz credentiali (`production.yml.enc`), więc wystarczy kopia `production.key` | **Bez nich zaszyfrowanych danych osobowych w bazie nie da się odczytać**, nawet mając kopię bazy |

Bazy `cache` i `cable` są odtwarzalne i nie wymagają kopii. Baza `queue` zawiera zadania w tle (utrata nie niszczy danych użytkowników).

Kopia bazy bez kopii kluczy szyfrowania jest bezużyteczna: przechowuj je razem, ale osobno od siebie.

### Przykład ręcznego zrzutu (niezautomatyzowany, niezweryfikowany)

Poniższe polecenia pokazują tylko zasadę. **Nie są wdrożoną procedurą** i przed poleganiem na nich trzeba je przetestować, łącznie z odtworzeniem na osobnym środowisku.

```sh
# na serwerze: zrzut bazy primary (<service> = pole "service" z deploy.yml)
docker exec <service>-db pg_dump -U postgres -Fc <nazwa-bazy-primary> > primary-$(date +%F).dump

# na serwerze: kopia plików
tar -czf storage-$(date +%F).tar.gz -C /opt/<aplikacja> storage
```

## Rotacja sekretów

Zasada ogólna: zmieniasz wartość w pliku źródłowym ([configuration.md](configuration.md#sekrety-wdrożeniowe)), a potem wdrażasz aplikację (`bin/kamal deploy`), żeby kontenery dostały nową wartość. Zawsze zachowaj kopię poprzednich wartości do końca operacji.

| Sekret                                        | Procedura                                                                                                                                                                                                                                 |
| :-------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Token do rejestru (`kamal_registry_password`) | Wygeneruj nowy token w rejestrze, wpisz go do pliku, wykonaj `bin/kamal deploy`, a po udanym wdrożeniu unieważnij stary.                                                                                                                  |
| Klucze USOS (`usos`)                          | `bin/rails credentials:edit --environment production`, zacommituj `production.yml.enc`, wdróż. Nowe klucze na UAM generuje się samodzielnie ([configuration.md](configuration.md#proces-uzyskania-kluczy)).                               |
| `production.key`                              | Zawartość credentiali przepisz do nowego pliku (`credentials:show`, usunięcie plików, `credentials:edit`), **zachowując te same wartości `active_record_encryption`**. Zacommituj nowy `production.yml.enc`, zachowaj nowy klucz i wdróż. |
| Nazwa uczelni (`usos.university_name`)        | **Nie zmieniaj** po pierwszych logowaniach ([configuration.md](configuration.md#klucze-usos-usos)). |
| Hasło do bazy                                 | Patrz niżej.                                                                                                                                                                                                                              |
| `active_record_encryption`                    | **Nie zmieniaj.** Zmiana bez migracji danych uniemożliwia odczyt danych osobowych.                                                                                                                                                        |

### Zmiana hasła do bazy

Zmienna `POSTGRES_PASSWORD` ustawia hasło **tylko przy pierwszym utworzeniu** katalogu danych bazy. Samo zmienienie pliku nie zmieni hasła istniejącego użytkownika.

**Kroki:**

```sh
# 1. Zmień hasło w samej bazie
bin/kamal dbc
#   w psql:  ALTER USER postgres WITH PASSWORD '<nowe-haslo>';

# 2. Wpisz to samo hasło do config/deploy_secrets/gamification_hub_database_password

# 3. Wdróż, żeby aplikacja dostała nowe hasło
bin/kamal deploy
```

**Weryfikacja:** `/up` zwraca 200 i w logach nie ma błędów `PG::ConnectionBad` ani `password authentication failed`.

**Gdy nie działa:** kroki 1 i 2 muszą się zgadzać. Jeśli aplikacja nie łączy się z bazą, przywróć stare hasło w pliku i wdróż ponownie.

## Pierwsi administratorzy

Na świeżej instancji nie ma żadnych kont. Konta studentów powstają same przy pierwszym logowaniu przez USOS ([architecture.md](architecture.md#użytkownicy-i-role)), ale uprawnienia administratora trzeba nadać ręcznie w [konsoli Rails](#konsola-rails).

### Administrator organizacji (USOS)

Administrator organizacji zarządza użytkownikami swojej organizacji. Organizacja powiązana z USOS powstaje sama przy pierwszym logowaniu przez USOS ([configuration.md](configuration.md#organizacja-usos)), więc najprościej założyć konto przez zwykłe logowanie, a następnie podnieść mu rolę.

**Kroki:**

1. Zaloguj się do aplikacji przez USOS na konto, które ma zostać administratorem. Konto powstaje z rolą *student* i zostaje przypisane do organizacji USOS.
2. Otwórz [konsolę Rails](#konsola-rails) i nadaj temu kontu rolę `organization_admin`:

   ```ruby
   user = User.find_by(email: 'admin@uczelnia.example')   # e-mail, który USOS zwrócił dla tego konta
   user.organization                                      # kontrola: powinna to być organizacja USOS
   user.organization_admin!                               # ustawia rolę i zapisuje rekord
   ```

   `organization_admin!` to metoda wygenerowana przez `enum` w modelu `User`: zmienia rolę i od razu ją zapisuje, więc osobne `save` nie jest potrzebne.

**Weryfikacja:** `user.reload.organization_admin?` zwraca `true`. Po ponownym zalogowaniu przez USOS konto ma dostęp do zarządzania użytkownikami organizacji.

**Gdy nie działa:** `nil` zamiast użytkownika oznacza, że e-mail nie zgadza się z tym, który zwrócił USOS (sprawdź `User.last`) albo że konto jeszcze nie powstało (wróć do kroku 1).

Zmiana roli nie zmienia przypisania do organizacji: konto zostaje w organizacji USOS, którą zarządza.

### Administrator globalny

Administrator globalny zarządza organizacjami. Nie musi należeć do żadnej organizacji, więc konto można założyć od razu w konsoli, bez logowania przez USOS. Zaloguj się na nie przez link logowania wysłany e-mailem (magic link), dlatego użyj własnego, działającego adresu.

**Kroki:**

1. Otwórz [konsolę Rails](#konsola-rails) i utwórz konto:

   ```ruby
   User.create!(email: 'ty@example.com', full_name: 'Imię Nazwisko', role: :global_admin)
   ```

2. Na stronie logowania podaj ten adres e-mail i kliknij w link z wiadomości (ważny 5 minut, jednorazowy).

**Weryfikacja:** `User.find_by(email: 'ty@example.com').global_admin?` zwraca `true`, a po zalogowaniu widzisz zarządzanie organizacjami.

**Gdy nie działa:** wiadomość nie przychodzi, jeśli poczta nie jest skonfigurowana ([configuration.md](configuration.md#poczta-smtp-tbd)). Link logowania zależy od poczty, a logowanie przez USOS nie.

## Dane przykładowe na produkcji

Seedy deweloperskie (`db/seeds/`) **nie uruchamiają się na produkcji**. Do wgrania przykładowej grupy („Przykładowa grupa" z neutralnym zestawem rang, odznak, przedmiotów i szablonem arkusza, budowanym przez `StarterPackBuilder`) służy osobny skrypt `db/production_seed/seed.rb`.

To skrypt jednorazowy, uruchamiany ręcznie. W obecnej postaci właścicielem grupy staje się **pierwszy użytkownik w bazie** (`User.find_by` bez warunku), więc przed użyciem zmień tę linię na konkretnego użytkownika. Najprościej wkleić zmodyfikowaną treść pliku do [konsoli Rails](#konsola-rails).

## Typowe awarie

| Objaw                                                             | Prawdopodobna przyczyna                                          | Co zrobić                                                                                                                           |
| :---------------------------------------------------------------- | :--------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------------- |
| Strona nie otwiera się, `502` / `503`                             | Kontener `web` nie działa albo nie przechodzi kontroli `/up`     | `bin/kamal details`, `bin/kamal logs`, w razie potrzeby [restart](#restart) lub [rollback](deployment.md#wycofanie-wersji-rollback) |
| Strona działa, ale logowanie przez USOS kończy się błędem         | Błędne klucze lub `app.host`                                 | [configuration.md](configuration.md#klucze-usos-usos) i wpis `USOS login failed` w logach                                       |
| Logowanie e-mailem nie działa, brak wiadomości                    | Poczta nie jest skonfigurowana (znane ograniczenie, patrz niżej) | Użyj logowania przez USOS                                                                                                           |
| Pętla przekierowań HTTPS                                          | Load balancer nie przekazuje `X-Forwarded-Proto`                 | [deployment.md](deployment.md#wariant-b-https-na-zewnętrznym-load-balancerze-ssl-false)                                             |
| `PG::ConnectionBad` w logach                                      | Baza nie działa lub zmieniło się hasło                           | `bin/kamal accessory details db`, `bin/kamal accessory logs db`, sprawdź hasło                                                      |
| Dysk pełny                                                        | Stare obrazy, rosnące logi lub dane                              | [Sprzątanie dysku](#sprzątanie-dysku)                                                                                               |
| Nie zapisują się obrazy grup                                      | Brak uprawnień lub miejsca w `storage`                           | `ls -ld` katalogu `storage` na serwerze (właściciel UID 1000) i `df -h`                                                             |
| Zadania w tle (np. wiadomości) nie są wykonywane                  | Kontener `job` nie działa                                        | `bin/kamal app logs --roles=job`, `bin/kamal details`                                                                               |
| Błędy odczytu e-maila / imienia użytkowników po przywróceniu bazy | Inne klucze `active_record_encryption` niż w dniu szyfrowania    | Przywróć właściwy `production.yml.enc` i `production.key`                                                                           |
| Wdrożenie zgłasza zablokowanie (lock)                             | Poprzednie wdrożenie zostało przerwane                           | `bin/kamal lock release`                                                                                                            |

## Znane ograniczenia

- **Poczta nie jest skonfigurowana w produkcji.** Dotyczy to linków do logowania przez e-mail, zaproszeń do grup i zaproszeń nauczycieli. Zachowanie aplikacji bez poczty nie zostało jeszcze przetestowane na produkcji (patrz [configuration.md](configuration.md#poczta-smtp-tbd)). Logowanie przez USOS działa niezależnie.
- **Brak kopii zapasowych** (patrz [Kopie zapasowe](#kopie-zapasowe)).
- **Jedna uczelnia (organizacja USOS) na instancję** ([configuration.md](configuration.md#ograniczenia)).
