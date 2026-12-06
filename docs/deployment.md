# Wdrożenie

Ten dokument opisuje wdrożenie Gamification Hub **od zera na dowolnym serwerze**. Aplikacja jest wdrażana jako kontenery Docker przez [Kamal](https://kamal-deploy.org). Kamal buduje obraz na Twoim komputerze, wysyła go do rejestru, a następnie łączy się z serwerem po SSH i uruchamia kontenery.

Konkretna konfiguracja działającej instancji uczelnianej jest w [uam.md](uam.md). To jedna z możliwych konfiguracji, a nie wzorzec.

Przed wdrożeniem przeczytaj [configuration.md](configuration.md): potrzebujesz credentiali (w tym domeny i uczelni USOS) oraz sekretów. Wszystko, co dotyczy Twojej instancji, jest w credentialach i w `config/deploy.yml`.

## Co zostanie uruchomione

```mermaid
flowchart TB
    U[Użytkownik] -->|HTTPS| LB["Terminacja HTTPS<br/>(kamal-proxy albo zewnętrzny load balancer)"]
    LB --> P[kamal-proxy]
    subgraph S[Serwer]
        P --> W["web<br/>Thruster + Puma"]
        J["job<br/>Solid Queue (bin/jobs)"]
        D[("db<br/>PostgreSQL 18<br/>4 bazy")]
        W --> D
        J --> D
        W --- V1[/"wolumen: storage<br/>(pliki Active Storage)"/]
        J --- V1
        D --- V2[/"wolumen: dane PostgreSQL"/]
    end
    W -.->|OAuth 1.0a| USOS[USOS]
```

| Kontener      | Rola                                                                                                                |
| :------------ | :------------------------------------------------------------------------------------------------------------------ |
| `web`         | Aplikacja: Thruster (kompresja, cache zasobów) przed serwerem Puma. Nasłuchuje na porcie 80 w kontenerze.           |
| `job`         | Ten sam obraz, polecenie `bin/jobs`: zadania w tle (Solid Queue), np. wysyłka wiadomości i sprzątanie.              |
| `db`          | PostgreSQL 18 jako *accessory* Kamala. Port jest wystawiony wyłącznie na `127.0.0.1` serwera.                       |
| `kamal-proxy` | Dodawany przez Kamala: kieruje ruch do `web`, sprawdza zdrowie aplikacji (`/up`) i umożliwia wdrożenia bez przerwy. |

Aplikacja używa **czterech baz** w jednym serwerze PostgreSQL: `primary` (dane), `cache`, `queue` i `cable`. Tworzy je i uzupełnia automatycznie `bin/rails db:prepare`, które kontener `web` wykonuje przy każdym starcie.

Dwa wolumeny trzeba zabezpieczyć kopią zapasową: katalog z plikami (`storage`) i katalog danych PostgreSQL ([maintenance.md](maintenance.md#kopie-zapasowe)).

Szczegółowy opis składników: [architecture.md](architecture.md).

## Wymagania

**Serwer (docelowy):**

- Linux na architekturze **amd64** (obraz jest budowany dla `amd64`, patrz `builder.arch` w `config/deploy.yml`),
- Docker (Kamal potrafi go doinstalować, jeśli użytkownik SSH ma uprawnienia root),
- konto użytkownika, na które logujesz się po SSH kluczem, z prawem uruchamiania `docker` (grupa `docker`),
- port 80 dostępny dla kamal-proxy (i 443, jeśli używasz Let's Encrypt),
- co najmniej 1 GB RAM i kilka GB dysku na obrazy i dane. Maszyna na której aplikacja działa dla ok. 60 użytkowników ma 1 GB RAM, 1 vCPU oraz 10 GB dysku.

**Twój komputer (z którego wdrażasz):**

- Ruby i zależności projektu (patrz [development.md](development.md)). Kamal jest gemem projektu i uruchamiasz go jako `bin/kamal`,
- Docker z możliwością budowania obrazów,
- dostęp po SSH do serwera,
- konto w rejestrze obrazów Docker (np. Docker Hub) i token do niego,
- skonfigurowane [credentiale i sekrety](configuration.md): `config/credentials/production.key` oraz pliki z `config/deploy_secrets/`,
- własny `config/deploy.yml` ([niżej](#pola-do-zmiany)): nie ma go w repozytorium.

**Inne:**

- **domena** wskazująca na serwer (albo na load balancer przed nim),
- **klucze USOS** z instalacji USOS Twojej uczelni ([configuration.md](configuration.md#klucze-usos-usos)),
- serwer SMTP (patrz [Poczta](configuration.md#poczta-smtp-tbd): obecnie nieskonfigurowana).

## Przygotowanie serwera

**Kroki** (na serwerze, jako administrator):

```sh
# 1. Użytkownik do wdrożeń z kluczem SSH i dostępem do Dockera
sudo adduser --disabled-password --gecos "" <uzytkownik-ssh>
sudo usermod -aG docker <uzytkownik-ssh>
sudo -u <uzytkownik-ssh> mkdir -p /home/<uzytkownik-ssh>/.ssh
# dodaj swój klucz publiczny do /home/<uzytkownik-ssh>/.ssh/authorized_keys

# 2. Katalogi na dane (ścieżki muszą zgadzać się z config/deploy.yml)
sudo mkdir -p /opt/<aplikacja>/storage /opt/postgres

# 3. Aplikacja w kontenerze działa jako użytkownik o UID 1000: musi móc pisać do storage
sudo chown 1000:1000 /opt/<aplikacja>/storage
```

**Weryfikacja** (z Twojego komputera):

```sh
ssh <uzytkownik-ssh>@<host-serwera> 'docker ps && ls -ld /opt/<aplikacja>/storage /opt/postgres'
```

Polecenie powinno wypisać (pustą) listę kontenerów i oba katalogi.

**Gdy nie działa:**

| Objaw                                                        | Przyczyna                                                                                |
| :----------------------------------------------------------- | :--------------------------------------------------------------------------------------- |
| `permission denied` przy `docker ps`                         | Użytkownik nie jest w grupie `docker` (wyloguj się i zaloguj ponownie po `usermod`).     |
| `Permission denied (publickey)`                              | Klucz nie jest w `authorized_keys` albo ścieżka w `ssh.keys` w `deploy.yml` jest błędna. |
| Aplikacja nie zapisuje plików (błędy przy wgrywaniu obrazów) | Katalog `storage` nie należy do UID 1000.                                                |

## Pola do zmiany

`config/deploy.yml` opisuje konkretną instancję (serwery, konto SSH, rejestr), więc **nie ma go w repozytorium** (jest w `.gitignore`). Zacznij od szablonu, w którym wartości instancji są placeholderami w nawiasach ostrych (`<...>`):

```sh
cp config/deploy.yml.example config/deploy.yml
```

Nie commituj tego pliku. **Zachowaj jego kopię** razem z sekretami ([configuration.md](configuration.md#kopie-sekretów)): bez niego nie wdrożysz aplikacji z innego komputera.

| Pole                                     | Co wpisać                                                                                    |
| :--------------------------------------- | :------------------------------------------------------------------------------------------- |
| `service`                                | Nazwa aplikacji (małe litery, `_` lub `-`). **Wpływa na nazwę kontenera bazy**, patrz niżej. |
| `image`                                  | `<login-do-rejestru>/<nazwa-obrazu>`                                                         |
| `ssh.user`                               | `<uzytkownik-ssh>`                                                                           |
| `ssh.keys`                               | Ścieżka do klucza prywatnego, np. `~/.ssh/id_<aplikacja>`                                    |
| `proxy.host`                             | `<twoja-domena>`                                                                             |
| `proxy.ssl`                              | `true` albo `false`, patrz [HTTPS](#https-dwa-warianty)                                      |
| `servers.web.hosts`, `servers.job.hosts` | `<host-serwera>`                                                                             |
| `registry.username`                      | `<login-do-rejestru>`. Dla rejestru innego niż Docker Hub dodaj też `registry.server`.       |
| `accessories.db.host`                    | `<host-serwera>`                                                                             |
| `volumes`                                | `/opt/<aplikacja>/storage:/rails/storage`                                                    |

Pola, które możesz zostawić: `proxy.forward_headers`, `proxy.buffering` (limit przesyłanych plików to 30 MB), `env`, `aliases`, `asset_path`, `builder.arch`, `accessories.db.image` (`postgres:18.4-alpine`) i `accessories.db.directories`.

> **Nazwa kontenera bazy.** Kamal nazywa kontener accessory `<service>-db`, a aplikacja domyślnie łączy się z hostem `gamification_hub-db` (`config/database.yml`). Jeśli zmieniasz `service`, ustaw w `deploy.yml` w `env.clear` zmienną `DB_HOST: <nowy-service>-db` (w szablonie jest zakomentowana). W przeciwnym razie aplikacja nie połączy się z bazą.

Poza `deploy.yml` instancję opisują credentiale: domena (`app.host`), zaufane proxy (`app.trusted_proxies`) i uczelnia USOS (`usos`). Patrz [Klucze credentiali](configuration.md#klucze-credentiali) i [Ustawienia instancji](configuration.md#ustawienia-instancji-app). **Uzupełnij je przed pierwszym wdrożeniem.**

## HTTPS: dwa warianty

Aplikacja w produkcji wymusza HTTPS (`force_ssl`), więc ruch musi dochodzić do niej przez zaszyfrowane połączenie.

### Wariant A: kamal-proxy z Let's Encrypt (`ssl: true`)

Najprostszy, gdy serwer jest dostępny z internetu.

**Wymagania:**

- rekord DNS domeny wskazuje na serwer,
- porty 80 i 443 serwera są dostępne z internetu (potrzebne do wydania certyfikatu),
- jeden serwer w sekcji `servers.web` (ograniczenie Let's Encrypt w Kamalu).

**Kroki:** w `config/deploy.yml`:

```yaml
proxy:
  ssl: true
  host: <twoja-domena>
```

Certyfikat jest wydawany i odnawiany automatycznie.

**Weryfikacja:** `curl -I https://<twoja-domena>/up` zwraca `HTTP/2 200` i prawidłowy certyfikat.

**Gdy nie działa:** błąd wydania certyfikatu w `bin/kamal proxy logs` oznacza zwykle, że domena nie wskazuje na serwer albo port 80 nie jest dostępny z internetu.

### Wariant B: HTTPS na zewnętrznym load balancerze (`ssl: false`)

Dla serwera schowanego za load balancerem lub reverse proxy, które kończy HTTPS.

**Wymagania:**

- load balancer przekazuje ruch HTTP do `kamal-proxy` na serwerze (port 80),
- przekazuje nagłówki `X-Forwarded-Proto: https` i `X-Forwarded-For`,
- jeśli ma publiczny adres IP, jest on w credentialach w `app.trusted_proxies` (patrz [Ustawienia instancji](configuration.md#ustawienia-instancji-app)),
- `app.host` jest ustawiony na domenę instancji.

**Kroki:** w `config/deploy.yml`:

```yaml
proxy:
  ssl: false
  host: <twoja-domena>
  forward_headers: true
```

`forward_headers: true` sprawia, że kamal-proxy zachowuje nagłówki `X-Forwarded-*` od load balancera. Aplikacja ma ustawione `assume_ssl` i wyłącza przekierowanie na HTTPS dla ścieżki `/up`, żeby kontrole zdrowia po HTTP działały.

**Weryfikacja:** `curl -I https://<twoja-domena>/up` zwraca `200`, a po zalogowaniu aplikacja nie przekierowuje w pętli.

**Gdy nie działa:**

| Objaw                                                       | Przyczyna                                                  |
| :---------------------------------------------------------- | :--------------------------------------------------------- |
| Pętla przekierowań (`ERR_TOO_MANY_REDIRECTS`)               | Load balancer nie ustawia `X-Forwarded-Proto: https`.      |
| W logach adres IP load balancera zamiast klienta            | Adres LB nie jest w `app.trusted_proxies` w credentialach. |
| Linki w wiadomościach i zaproszeniach prowadzą na zły adres | Brak lub błędna domena w `app.host` w credentialach.       |

## Pierwsze wdrożenie

**Wymagania:** spełnione wszystkie punkty z sekcji [Wymagania](#wymagania), serwer jest [przygotowany](#przygotowanie-serwera), `deploy.yml` [przygotowany](#pola-do-zmiany) (lokalny plik, nie commitujesz go), sekrety [utworzone](configuration.md#sekrety-wdrożeniowe), a zmiany w kodzie i credentialach **zacommitowane**. Kamal buduje obraz z repozytorium Git, więc `production.yml.enc` musi być zacommitowany, a niezacommitowane zmiany nie trafią do obrazu.

**Kroki:**

```sh
bin/kamal setup
```

Polecenie po kolei:

1. łączy się z serwerem po SSH i w razie potrzeby instaluje Docker,
2. loguje się do rejestru i buduje oraz wysyła obraz aplikacji,
3. uruchamia accessory `db` (PostgreSQL) i `kamal-proxy`,
4. uruchamia kontenery `web` (który przy starcie tworzy bazy i migruje schemat) oraz `job`.

Pierwsze budowanie trwa kilkanaście minut.

**Weryfikacja:**

```sh
bin/kamal details                          # kontenery: web, job, db, proxy: wszystkie "Up"
curl -I https://<twoja-domena>/up          # HTTP 200
bin/kamal logs                             # logi aplikacji
```

Następnie otwórz stronę główną i sprawdź, czy wyświetla się ekran logowania.

**Gdy nie działa:**

| Objaw                                   | Co robić                                                                                                                                                   |
| :-------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Błąd logowania do rejestru              | Sprawdź `registry.username` i zawartość `config/deploy_secrets/kamal_registry_password` (bez znaku nowej linii, token z prawem zapisu).                    |
| `exec format error` w kontenerze        | Obraz zbudowano dla złej architektury. Serwer musi być `amd64` (`builder.arch`).                                                                           |
| Kontener `web` restartuje się w pętli   | `bin/kamal logs`. Najczęściej błąd credentiali (zły `production.key`) albo brak połączenia z bazą (zła nazwa hosta w `database.yml`).                      |
| `PG::ConnectionBad`                     | Kontener `db` nie działa (`bin/kamal accessory details db`) albo hasło w `gamification_hub_database_password` różni się od tego, którym zainicjowano bazę. |
| Kontrola zdrowia `/up` nie przechodzi   | Aplikacja nie wstała: zobacz logi. Wdrożenie jest wtedy przerywane, a poprzednia wersja (jeśli była) działa dalej.                                         |
| `Permission denied` przy zapisie plików | Uprawnienia do katalogu `storage` (patrz [Przygotowanie serwera](#przygotowanie-serwera)).                                                                 |

Po pierwszym wdrożeniu utwórz pierwszego administratora: patrz [maintenance.md](maintenance.md#pierwsi-administratorzy).

## Kolejne wdrożenia

**Wymagania:** zmiany są zacommitowane i wypchnięte, a Ty jesteś na commicie, który chcesz wdrożyć. CI na GitHubie jest zielone (`.github/workflows/ci.yml`).

**Kroki:**

```sh
bin/deploy <wersja>      # np. bin/deploy 1.4.0
```

Skrypt `bin/deploy`:

1. tworzy w Gicie tag `<wersja>` na bieżącym commicie i wypycha go do `origin`,
2. uruchamia `bin/kamal deploy --version=<wersja>`.

Wersja musi być unikalna: istniejący tag spowoduje błąd. Ten sam efekt bez tagowania: `bin/kamal deploy`.

Kamal wdraża **bez przerwy w działaniu**: uruchamia nowy kontener, czeka, aż `/up` zwróci 200, przełącza ruch i dopiero potem zatrzymuje stary. Migracje wykonuje `bin/rails db:prepare` przy starcie nowego kontenera `web`.

**Weryfikacja:**

```sh
bin/kamal app version        # aktualnie uruchomiona wersja
bin/kamal logs               # brak błędów po starcie
```

**Gdy nie działa:** wdrożenie, w którym nowy kontener nie przejdzie kontroli `/up`, kończy się błędem, a stara wersja pozostaje aktywna. Przyczynę znajdziesz w `bin/kamal logs`. Jeśli wdrożenie zostało przerwane w trakcie i Kamal zgłasza zablokowanie, zwolnij blokadę: `bin/kamal lock release`.

## Wycofanie wersji (rollback)

**Wymagania:** poprzednia wersja jest nadal dostępna na serwerze (Kamal trzyma kilka ostatnich).

**Kroki:**

```sh
bin/kamal app containers     # lista dostępnych wersji
bin/kamal rollback <wersja>
```

**Weryfikacja:** `bin/kamal app version` pokazuje wybraną wersję, a `/up` zwraca 200.

> Rollback zmienia tylko wersję kodu. **Nie cofa migracji bazy danych.** Jeśli wycofywana wersja nie działa ze schematem po nowszej migracji, wdroż poprawioną wersję zamiast wycofywać.

## Aliasy Kamala

W `config/deploy.yml` zdefiniowano skróty:

| Polecenie           | Co robi                                                       |
| :------------------ | :------------------------------------------------------------ |
| `bin/kamal console` | Konsola Rails w działającym kontenerze                        |
| `bin/kamal shell`   | Powłoka `bash` w kontenerze aplikacji                         |
| `bin/kamal logs`    | Logi aplikacji na żywo (`-f`)                                 |
| `bin/kamal dbc`     | Konsola `psql` do bazy (`rails dbconsole --include-password`) |

Użyteczne polecenia wbudowane w Kamala:

| Polecenie                        | Co robi                                |
| :------------------------------- | :------------------------------------- |
| `bin/kamal details`              | Stan wszystkich kontenerów             |
| `bin/kamal app logs --roles=job` | Logi kontenera zadań w tle             |
| `bin/kamal accessory details db` | Stan bazy danych                       |
| `bin/kamal accessory logs db`    | Logi bazy danych                       |
| `bin/kamal proxy logs`           | Logi kamal-proxy                       |
| `bin/kamal app boot` / `stop`    | Uruchomienie lub zatrzymanie aplikacji |
