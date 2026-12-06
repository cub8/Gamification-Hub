# Konfiguracja instancji

Ten dokument opisuje wszystko, co konfiguruje instancję Gamification Hub **niezależnie od tego, na jakim serwerze działa**: credentiale Rails (klucze USOS, uczelnia, domena instancji, zaufane proxy), sekrety wdrożeniowe i zmienne środowiskowe. Pola specyficzne dla serwera (hosty, konto SSH, rejestr obrazów) opisuje [deployment.md](deployment.md).

> **Ograniczenie.** Aplikacja obsługuje logowanie przez USOS **jednej uczelni na instancję** (patrz [Ograniczenia](#ograniczenia)). Własną uczelnię, domenę i proxy ustawiasz w credentialach.

## Spis konfiguracji

| Co                     | Gdzie                                                               | Opis                                                                                |
| :--------------------- | :------------------------------------------------------------------ | :---------------------------------------------------------------------------------- |
| Credentiale Rails      | `config/credentials/production.yml.enc` + `production.key`          | Klucze USOS, uczelnia, domena i proxy, klucze szyfrowania danych, `secret_key_base` |
| Sekrety wdrożeniowe    | `.kamal/secrets` + `config/deploy_secrets/`                         | Hasło do rejestru obrazów, hasło do bazy                                            |
| Konfiguracja wdrożenia | `config/deploy.yml` (kopia `config/deploy.yml.example`, poza gitem) | Serwery, konto SSH, rejestr, wolumeny (patrz [deployment.md](deployment.md))        |
| Zmienne środowiskowe   | `config/deploy.yml` (`env`)                                         | Strojenie wydajności i logów, host bazy                                             |
| Organizacja USOS       | baza danych                                                         | Organizacja bez limitu członków dla użytkowników z USOS                             |

## Credentiale Rails

Wszystkie dane wrażliwe aplikacji są w zaszyfrowanym pliku YAML. Plik jest bezpieczny w repozytorium, ale **klucz do jego odszyfrowania nie jest**.

| Plik                                    | W repozytorium?        | Rola                  |
| :-------------------------------------- | :--------------------- | :-------------------- |
| `config/credentials/production.yml.enc` | tak                    | zaszyfrowane wartości |
| `config/credentials/production.key`     | **nie** (`.gitignore`) | klucz deszyfrujący    |

Przy wdrożeniu Kamal czyta `production.key` i przekazuje go do kontenera jako zmienną `RAILS_MASTER_KEY` (patrz [Sekrety wdrożeniowe](#sekrety-wdrożeniowe)).

> Repozytorium zawiera plik `production.yml.enc` należący do pierwotnej instancji. **Nie da się go odszyfrować bez jej klucza**, więc własna instancja musi mieć własne credentiale (kroki poniżej).

### Klucze credentiali

| Klucz                      | Podklucze                                                        | Do czego                                                                                                                       |
| :------------------------- | :--------------------------------------------------------------- | :----------------------------------------------------------------------------------------------------------------------------- |
| `secret_key_base`          | –                                                                | Podpisywanie sesji i ciasteczek                                                                                                |
| `active_record_encryption` | `primary_key`, `deterministic_key`, `key_derivation_salt`        | Szyfrowanie w bazie: e-maila, imienia i nazwiska oraz numeru albumu użytkowników                                               |
| `usos`                     | `consumer_key`, `consumer_secret`, `base_url`, `university_name` | Logowanie przez USOS ([niżej](#klucze-usos-usos)). **Opcjonalny**: bez niego działa tylko logowanie przez e-mail               |
| `app`                      | `host`, `trusted_proxies`                                        | Domena instancji i zaufane proxy ([niżej](#ustawienia-instancji-app)). `host` jest wymagany w produkcji, `trusted_proxies` nie |

Poczta (`smtp`) nie jest skonfigurowana (patrz [Poczta](#poczta-smtp-tbd)).

> **Klucze `active_record_encryption` są krytyczne.** Dane osobowe w bazie są zaszyfrowane tymi kluczami. Po ich utracie lub zmianie istniejących danych nie da się odczytać, a logowanie i wyszukiwanie użytkowników po e-mailu przestaje działać. Zrób ich kopię w bezpiecznym miejscu **przed** pierwszym użyciem produkcyjnym i nigdy ich nie zmieniaj na działającej instancji.

### Utworzenie credentiali dla nowej instancji

**Wymagania:** sklonowane repozytorium, zainstalowane zależności Ruby (patrz [development.md](development.md)).

**Kroki:**

```sh
# 1. Usuń credentiale pierwotnej instancji (i klucz, jeśli istnieje)
rm -f config/credentials/production.yml.enc config/credentials/production.key

# 2. Wygeneruj wartości, które za chwilę wkleisz
bin/rails secret                  # -> secret_key_base
bin/rails db:encryption:init      # -> active_record_encryption

# 3. Utwórz nowy plik. Rails wygeneruje wtedy production.key.
EDITOR="vim" bin/rails credentials:edit --environment production
```

W otwartym edytorze wklej:

```yaml
secret_key_base: <wynik bin/rails secret>

active_record_encryption:
  primary_key: <z db:encryption:init>
  deterministic_key: <z db:encryption:init>
  key_derivation_salt: <z db:encryption:init>

usos:                       # opcjonalne: bez tej sekcji nie działa logowanie przez USOS
  consumer_key: <klucz konsumencki USOS>
  consumer_secret: <sekret konsumencki USOS>
  base_url: https://usosapps.<twoja-uczelnia>
  university_name: <pełna nazwa uczelni>

app:
  host: <twoja-domena>      # bez https:// i bez końcowego /
  # trusted_proxies:        # tylko gdy przed aplikacją stoi proxy z publicznym adresem IP
  #   - <adres-ip-proxy>
```

Edytor musi czekać na zamknięcie pliku. Dla VS Code użyj `EDITOR="code --wait"`.

**Weryfikacja:**

```sh
ls config/credentials/production.key config/credentials/production.yml.enc
bin/rails credentials:show --environment production   # UWAGA: wypisuje sekrety na ekran
```

Polecenie `credentials:show` powinno wypisać Twoje wartości, a nie błąd.

**Gdy nie działa:**

| Objaw                                                    | Przyczyna                                                                                                                 |
| :------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------ |
| `ActiveSupport::MessageEncryptor::InvalidMessage`        | Klucz `production.key` nie pasuje do pliku `.yml.enc`. Usuń oba pliki i zacznij od początku albo przywróć właściwy klucz. |
| `Missing encryption key to decrypt file`                 | Brak `config/credentials/production.key`.                                                                                 |
| Aplikacja w kontenerze nie startuje z błędem credentiali | `RAILS_MASTER_KEY` przekazany przez Kamal jest inny niż klucz, którym zaszyfrowano plik. Sprawdź `.kamal/secrets`.        |

Po wygenerowaniu **zrób kopię `production.key`** w menedżerze haseł. Bez niego nie odczytasz credentiali, a plik `production.yml.enc` trzeba będzie utworzyć od nowa, co oznacza utratę dostępu do zaszyfrowanych danych w bazie.

### Edycja istniejących credentiali

```sh
EDITOR="vim" bin/rails credentials:edit --environment production
```

Po zmianie zacommituj `production.yml.enc` i **wdróż aplikację ponownie** ([deployment.md](deployment.md)), bo credentiale trafiają do obrazu razem z kodem.

## Klucze USOS (`usos`)

Logowanie przez USOS używa protokołu OAuth 1.0a. Aplikacja jest po stronie USOS zarejestrowana jako „konsument" i dostaje parę kluczy.

**Klucze są ważne tylko w jednej instalacji USOS**, czyli na serwerze USOS API jednej uczelni. Sposób ich uzyskania zależy od uczelni: na części instalacji generuje się je samodzielnie, na innych wydają je administratorzy USOS. Na UAM każdy może wygenerować klucze sam, bez pośrednictwa administratorów ([niżej](#proces-uzyskania-kluczy)). Sekcja `usos` jest opcjonalna: bez niej aplikacja działa, ale logowanie przez USOS nie. (Logowanie przez e-mail jest osobnym mechanizmem).

### Parametry

| Pole                              | Opis                                                                                                                                                                                  |
| :-------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `consumer_key`, `consumer_secret` | Para kluczy uzyskana w instalacji USOS Twojej uczelni (patrz [niżej](#proces-uzyskania-kluczy)).                                                                                      |
| `base_url`                        | Adres instalacji USOS API Twojej uczelni (bez końcowego `/`). Lista instalacji: patrz [niżej](#proces-uzyskania-kluczy).                                                              |
| `university_name`                 | Pełna nazwa uczelni, np. `Uniwersytet im. Adama Mickiewicza`. Nazwa tworzonej automatycznie [organizacji USOS](#organizacja-usos) i uczelni zapisywanej każdemu użytkownikowi z USOS. |

Adresu, na który USOS odsyła użytkownika po zalogowaniu (callback), **nie wpisujesz tutaj**: aplikacja buduje go z `app.host` ([niżej](#ustawienia-instancji-app)).

> **Nie zmieniaj `university_name` po pierwszych logowaniach.** Każdy użytkownik z USOS ma zapisaną tę nazwę, użytkownika identyfikuje para (`usos_id`, `university_name`), a część funkcji dopasowuje konta po nazwie uczelni (np. lista nauczycieli do dodania do grupy). Po zmianie nowe konta dostałyby inną nazwę niż dotychczasowe. Jeśli musisz ją zmienić, zmień też nazwę organizacji USOS i `university_name` istniejących użytkowników w [konsoli Rails](maintenance.md#konsola-rails).

Aplikacja używa następujących elementów USOS API (`config/initializers/omniauth.rb`, `app/services/usos_api_client.rb`):

| Element          | Wartość                                                                                  |
| :--------------- | :--------------------------------------------------------------------------------------- |
| Request token    | `<base_url>/services/oauth/request_token`                                                |
| Authorize        | `<base_url>/services/oauth/authorize`                                                    |
| Access token     | `<base_url>/services/oauth/access_token`                                                 |
| Zakresy (scopes) | `email\|studies`                                                                         |
| Dane użytkownika | `<base_url>/services/users/user?fields=id\|first_name\|last_name\|email\|student_number` |

Z tego wynika, że aplikacja potrzebuje dostępu do adresu e-mail i danych studenta (numer albumu), a adres callback ma postać `https://<app.host>/auth/usos/callback` (`app.host` opisano [niżej](#ustawienia-instancji-app)). Zakresy i adres callback aplikacja podaje sama przy każdym logowaniu, więc na UAM nie zgłasza się ich przy generowaniu kluczy. Na innej uczelni procedura może wymagać ich podania: wpisz wtedy dokładnie ten adres.

### Proces uzyskania kluczy

Każda uczelnia ma własną instalację USOS API i **własne klucze**: klucze z jednej instalacji nie działają w innej.

1. Znajdź instalację swojej uczelni na [liście instalacji USOS API](https://usosapps.amu.edu.pl/developers/api/definitions/installations/). Pole „Address" to wartość `base_url`. Przy instalacji podano też adres dokumentacji i kontakt do administratorów.
2. Wejdź na stronę dla deweloperów swojej instalacji (`<base_url>/developers/`) i sprawdź, czy pozwala wygenerować klucze samodzielnie. Jeśli nie, skontaktuj się z administratorami z listy.

**UAM:** klucze generuje się samodzielnie na stronie <https://usosapps.amu.edu.pl/developers/>, w formularzu „Sign up for an API key". Formularz wymaga:

- nazwy aplikacji (widocznej dla użytkowników),
- adresu e-mail (niewidocznego dla użytkowników). Musi należeć do działającego konta, bo może posłużyć do późniejszego resetowania sekretu,
- opcjonalnie adresu strony aplikacji.

Po wysłaniu formularza dostaniesz `consumer_key` i `consumer_secret`. **Zapisz je od razu** w menedżerze haseł i w credentialach. Ta sama strona ma formularz „Revoke an existing API key", który unieważnia klucz, a o unieważnieniu informuje e-mail przypisany do klucza.

### Weryfikacja

1. Otwórz stronę logowania aplikacji i kliknij przycisk logowania przez USOS.
2. Powinno nastąpić przekierowanie na stronę logowania Twojego USOS, a po zalogowaniu powrót do aplikacji.
3. W logu aplikacji nie powinno być wpisu `USOS login failed`.

Brak sekcji `usos` w credentialach nie blokuje startu aplikacji. W logu pojawia się tylko ostrzeżenie `No USOS credentials found!`, a logowanie przez USOS nie działa. Sekcja, w której brakuje któregoś pola (np. `university_name`), jest błędem: aplikacja zgłasza wtedy `KeyError` z nazwą pola (przy starcie albo przy pierwszym użyciu).

### Gdy nie działa

| Objaw                                                    | Co sprawdzić                                                                                                                                                                                                          |
| :------------------------------------------------------- | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Komunikat „Nie udało się zalogować przez USOS"           | Log aplikacji: wpis `USOS login failed: <komunikat>`.                                                                                                                                                                 |
| USOS zgłasza błędny callback                             | `app.host` w credentialach jest błędny albo go brak (wtedy domena pochodzi z nagłówka żądania), albo Twoja instalacja USOS wymaga zarejestrowania callbacku `https://<app.host>/auth/usos/callback` razem z kluczami. |
| USOS odrzuca klucz                                       | Klucze pochodzą z innej instalacji USOS niż `base_url` albo zostały unieważnione.                                                                                                                                     |
| Po zalogowaniu aplikacja wraca na stronę główną z błędem | Brak wymaganych danych (np. e-mail) z USOS: sprawdź, czy instalacja udostępnia zakresy `email` i `studies`.                                                                                                           |

## Ustawienia instancji (`app`)

Sekcja `app` w credentialach mówi, pod jakim adresem i za jakimi serwerami działa instancja. Odczytuje ją jeden plik, `config/instance_settings.rb`.

| Pole              | Wymagane    | Opis                                                                                                                                                                                                                                                                                                 |
| :---------------- | :---------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `host`            | w produkcji | Publiczna domena instancji, bez schematu i końcowego `/` (np. `gamification.uczelnia.pl`). Służy za host w linkach z wiadomości e-mail oraz w adresie callback USOS (`https://<host>/auth/usos/callback`). Schemat to `https`, bo produkcja wymusza SSL.                                             |
| `trusted_proxies` | nie         | Lista adresów IP lub zakresów CIDR proxy albo load balancera stojącego przed aplikacją, np. `["203.0.113.7", "198.51.100.0/24"]`. Od niej zależy odczyt adresu IP klienta (limity prób logowania, logi). Rails ufa domyślnie sieciom prywatnym, więc dopisz tylko adresy publiczne. Bez proxy pomiń. |

**Bez `host`** aplikacja startuje (także przy budowaniu obrazu, które odbywa się bez credentiali), ale:

- wysyłka wiadomości z linkami kończy się błędem,
- adres callback USOS jest budowany z nagłówka `Host` żądania. Klient może go podrobić, jeśli żadne proxy go nie sprawdza.

**Weryfikacja** (po wdrożeniu, `bin/kamal console`):

```ruby
InstanceSettings.app_url          # => "https://<twoja-domena>"
InstanceSettings.trusted_proxies  # => lista adresów albo []
```

## Organizacja USOS

Jedna organizacja w bazie jest powiązana z logowaniem przez USOS (kolumna `usos` w tabeli `organizations`). Taka organizacja:

- nie ma limitu członków (`max_members` jest puste),
- nie może zostać usunięta,
- może istnieć **tylko jedna** (unikalny indeks na kolumnie `usos`).

Użytkownik logujący się przez USOS, który nie należy jeszcze do żadnej organizacji, jest do niej przypisywany. Pomijani są administratorzy organizacji i administratorzy globalni. Użytkownicy, którzy mają już organizację, zostają w niej.

Organizacja jest tworzona automatycznie (`Organization.usos`) przy pierwszym logowaniu przez USOS. Można ją też utworzyć wcześniej, z konsoli Rails (patrz [maintenance.md](maintenance.md#konsola-rails)):

```ruby
Organization.create!(usos: true, name: 'Uniwersytet im. Adama Mickiewicza')   # dokładnie jak usos.university_name
```

Jeśli jej nie utworzysz ręcznie, dostanie nazwę z `usos.university_name`. Przy ręcznym tworzeniu wpisz **dokładnie tę samą nazwę**: konta dodawane przez administratora organizacji dostają nazwę uczelni równą nazwie organizacji, a konta z USOS nazwę z credentiali. Rozbieżność rozdzieliłaby je, np. na liście nauczycieli do dodania do grupy.

## Sekrety wdrożeniowe

Kamal pobiera sekrety z pliku `.kamal/secrets`, który **nie zawiera wartości**, tylko wskazuje, skąd je czytać. Wartości leżą w plikach lokalnych, których nie ma w repozytorium (`.gitignore`).

| Zmienna                              | Źródło                                                     | Do czego                                                                                            |
| :----------------------------------- | :--------------------------------------------------------- | :-------------------------------------------------------------------------------------------------- |
| `RAILS_MASTER_KEY`                   | `config/credentials/production.key`                        | Odszyfrowanie credentiali w kontenerze aplikacji                                                    |
| `KAMAL_REGISTRY_PASSWORD`            | `config/deploy_secrets/kamal_registry_password`            | Hasło (lub token) do rejestru obrazów Docker                                                        |
| `GAMIFICATION_HUB_DATABASE_PASSWORD` | `config/deploy_secrets/gamification_hub_database_password` | Hasło, którym aplikacja łączy się z PostgreSQL                                                      |
| `POSTGRES_PASSWORD`                  | `config/deploy_secrets/gamification_hub_database_password` | Hasło użytkownika `postgres` w kontenerze bazy (to samo źródło, więc obie wartości są zawsze równe) |

### Przygotowanie plików

**Kroki:**

```sh
mkdir -p config/deploy_secrets

# Hasło lub token do rejestru obrazów (Docker Hub: Access Token)
printf '%s' '<token-rejestru>' > config/deploy_secrets/kamal_registry_password

# Silne hasło do bazy danych
openssl rand -base64 32 | tr -d '\n=/+' > config/deploy_secrets/gamification_hub_database_password

chmod 600 config/deploy_secrets/*
```

Użyj `printf '%s'` albo `tr -d '\n'`, żeby w pliku **nie było znaku nowej linii** na końcu. Obecny w haśle powoduje trudne do zdiagnozowania błędy logowania.

**Weryfikacja:**

```sh
bin/kamal secrets print        # wypisuje wartości. UWAGA: pokazuje sekrety na ekranie
git status --short             # plików z config/deploy_secrets/ nie może być na liście
```

**Gdy nie działa:** `No such file or directory @ rb_sysopen` oznacza brak jednego z plików. Sprawdź nazwy dokładnie tak, jak w tabeli.

### Kopie sekretów

Sekretów nie da się odtworzyć z repozytorium. **Przechowuj kopię** `production.key`, plików z `config/deploy_secrets/` oraz lokalnego `config/deploy.yml` (nie ma go w repozytorium) w menedżerze haseł. Przy zmianie osoby zajmującej się wdrożeniami przekazujesz właśnie te pliki. Rotację sekretów opisuje [maintenance.md](maintenance.md#rotacja-sekretów).

## Zmienne środowiskowe

Ustawiane w sekcji `env` pliku `config/deploy.yml`. Wszystkie są opcjonalne.

| Zmienna               | Domyślnie                | Opis                                                                                                                                                                                      |
| :-------------------- | :----------------------- | :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `RAILS_MAX_THREADS`   | `3` (Puma)               | Liczba wątków serwera. Wpływa też na pulę połączeń z bazą.                                                                                                                                |
| `JOB_CONCURRENCY`     | `1`                      | Liczba procesów roboczych zadań w tle (Solid Queue).                                                                                                                                      |
| `SOLID_QUEUE_IN_PUMA` | `false` (w `deploy.yml`) | Czy zadania w tle uruchamiać wewnątrz procesu serwera. W produkcji działają w osobnym kontenerze, więc zostaw `false`.                                                                    |
| `RAILS_LOG_LEVEL`     | `info`                   | Poziom logów (`debug`, `info`, `warn`, `error`).                                                                                                                                          |
| `DB_HOST`             | `gamification_hub-db`    | Host bazy danych. Domyślnie nazwa kontenera bazy w Kamalu (`<service>-db`). Ustaw, gdy zmieniasz `service` w `deploy.yml` albo baza działa gdzie indziej. Lokalnie domyślnie `localhost`. |

## Poczta (SMTP): TBD

W produkcji wysyłka poczty **nie jest skonfigurowana**: w `config/environments/production.rb` ustawienia SMTP są zakomentowane. Aplikacja wysyła wiadomości w trzech sytuacjach: link do logowania przez e-mail, zaproszenie do grupy i zaproszenie nauczyciela.

Nie sprawdzaliśmy jeszcze na produkcji, jak aplikacja zachowuje się bez poczty, więc ten temat jest otwarty. Logowanie przez USOS od poczty nie zależy.

TODO(autor): po wybraniu serwera SMTP opisać: klucze `smtp` w credentialach, odkomentowanie i uzupełnienie `config.action_mailer.smtp_settings`, adres nadawcy (dziś wpisany na sztywno jako `from@example.com` w `ApplicationMailer`, docelowo z credentiali) oraz sposób testu (wysłanie wiadomości z konsoli).

## Ograniczenia

- **Jedna uczelnia USOS na instancję.** W bazie może być **tylko jedna organizacja USOS**, więc jedna instancja obsługuje logowanie przez USOS tylko jednej uczelni. Obsługa wielu uczelni na jednej instancji wymagałaby zmian w kodzie.
- **Adres nadawcy wiadomości** jest wpisany w kodzie (`app/mailers/application_mailer.rb`, `from@example.com`). Zmieni się razem z konfiguracją poczty ([Poczta](#poczta-smtp-tbd)).
- **Nazwa dostawcy logowania** (`usos`, czyli ścieżki `/auth/usos` i `/auth/usos/callback`) jest stała (`InstanceSettings::USOS_PROVIDER`). Nie zależy od uczelni, ale jeśli Twój USOS wymaga rejestracji callbacku, użyj dokładnie tej ścieżki.
