# Instancja UAM

> **To jest opis jednej konkretnej konfiguracji** (instancja działająca na Wydziale Matematyki i Informatyki UAM), **a nie wzorzec do naśladowania**. Jeśli stawiasz własną instancję, użyj [deployment.md](deployment.md) i [configuration.md](configuration.md). Ten dokument jest dla osób, które utrzymują instancję UAM.

Dokument zbiera wszystko, co jest specyficzne dla tej instancji: nazwy hostów, domeny, konta i ustalenia organizacyjne. Pozostała dokumentacja używa zamiast nich placeholderów.

Ogólne procedury (logi, restart, rotacja sekretów) są w [maintenance.md](maintenance.md).

## Podsumowanie

| Element                                | Wartość                                                          |
| :------------------------------------- | :--------------------------------------------------------------- |
| Adres aplikacji                        | `https://gamificationhub.projektstudencki.pl`                    |
| Serwer (maszyna wirtualna WMI)         | `gamificationhub.vm.wmi.amu.edu.pl`                              |
| Użytkownik SSH                         | `gamification-hub`                                               |
| Klucz SSH (na komputerze wdrażającego) | `~/.ssh/id_gamification_hub`                                     |
| Rejestr obrazów                        | Docker Hub, konto `cub8`, obraz `cub8/gamification_hub`          |
| HTTPS                                  | kończy się na load balancerze wydziału (`proxy.ssl: false`)      |
| USOS                                   | instalacja UAM (`https://usosapps.amu.edu.pl`)                   |
| Dane na serwerze                       | `/opt/gamification-hub/storage` (pliki) i `/opt/postgres` (baza) |
| Kopie zapasowe                         | **brak** (patrz [maintenance.md](maintenance.md#kopie-zapasowe)) |

## Serwer

Aplikacja działa na jednej maszynie wirtualnej utrzymywanej na WMI (host `gamificationhub.vm.wmi.amu.edu.pl`). Na niej działają wszystkie kontenery: `web`, `job` i baza PostgreSQL ([architektura wdrożenia](deployment.md#co-zostanie-uruchomione)).

Maszyna zawiera system Ubuntu 24.04. Posiada 1 vCPU, 1 GB RAM oraz 10 GB pamięci dyskowej.

### Dostęp

Serwer jest dostępny po SSH **z sieci uczelni lub przez VPN**. Bez tego połączenie (a więc i `bin/kamal`) nie zadziała.

Konfiguracja VPN wraz z instrukcją jest dostępna na stronie laboratoriów WMI: <https://laboratoria.wmi.amu.edu.pl/uslugi/vpn/>.

Połączenie SSH i polecenia Kamala korzystają z danych z lokalnego pliku `config/deploy.yml` (nie ma go w repozytorium, szablon to `config/deploy.yml.example`):

| Pole                                      | Wartość                             |
| :---------------------------------------- | :---------------------------------- |
| `ssh.user`                                | `gamification-hub`                  |
| `ssh.keys`                                | `~/.ssh/id_gamification_hub`        |
| `servers.web.hosts` / `servers.job.hosts` | `gamificationhub.vm.wmi.amu.edu.pl` |
| `accessories.db.host`                     | `gamificationhub.vm.wmi.amu.edu.pl` |

## Domena, load balancer i HTTPS

```mermaid
flowchart TD
    U[Użytkownik] -->|HTTPS| D["gamificationhub.projektstudencki.pl"]
    D --> LB["Load balancer wydziału<br/>(terminuje HTTPS)"]
    LB -->|HTTP| VM["gamificationhub.vm.wmi.amu.edu.pl<br/>kamal-proxy → web"]
```

- Użytkownicy wchodzą na domenę `gamificationhub.projektstudencki.pl`. Ruch jest przekierowany na maszynę `gamificationhub.vm.wmi.amu.edu.pl`.
- **HTTPS kończy się na load balancerze wydziału**, a do maszyny ruch dochodzi po HTTP. Dlatego w `config/deploy.yml` jest `proxy.ssl: false` ([wariant B](deployment.md#wariant-b-https-na-zewnętrznym-load-balancerze-ssl-false)), a `proxy.forward_headers: true` zachowuje nagłówki `X-Forwarded-*` od load balancera.
- **Dlaczego bez Let's Encrypt:** certyfikat Let's Encrypt (`ssl: true`) był wyłączony po ograniczeniu dostępu do domeny z zewnątrz. Weryfikacja domeny wymaga dostępu z internetu na port 80, którego serwer po tej zmianie nie ma.
- Ograniczenie wielkości przesyłanych plików ustawiono w kamal-proxy na 30 MB (`proxy.buffering`).

W credentialach produkcyjnych (sekcja `app`, [opis pól](configuration.md#ustawienia-instancji-app)) tej instancji są dwie wartości:

| Pole                  | Wartość                                                            |
| :-------------------- | :----------------------------------------------------------------- |
| `app.host`            | `gamificationhub.projektstudencki.pl`                              |
| `app.trusted_proxies` | adres IP `150.254.78.20` (zakładamy, że to load balancer wydziału) |

## Rejestr obrazów

Obrazy są publikowane w Docker Hub na koncie `cub8` jako `cub8/gamification_hub` (`registry.username` i `image` w `config/deploy.yml`). Hasło lub token do konta jest w pliku `config/deploy_secrets/kamal_registry_password` ([configuration.md](configuration.md#sekrety-wdrożeniowe)).

## Klucze, sekrety i kto je ma

Wdrożeń i dostępu do serwera nie dzieli się między wiele osób:

- klucz SSH do serwera oraz sekrety wdrożeniowe (`config/credentials/production.key`, pliki z `config/deploy_secrets/`) ma **jedna osoba**,
- **kopia** tych sekretów jest w menedżerze haseł Bitwarden.

Plik `config/credentials/production.yml.enc` zacommitowany w repozytorium należy do tej instancji i odszyfruje go tylko `production.key`.

Plik `config/deploy.yml` tej instancji **nie jest w repozytorium** (jest w `.gitignore`), więc jego kopię trzeba przechowywać razem z sekretami.

## USOS

Logowanie przez USOS działa przez instalację USOS UAM:

| Pole w credentialach (`usos`)     | Wartość                                                                                                                                                                  |
| :-------------------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `base_url`                        | `https://usosapps.amu.edu.pl`                                                                                                                                            |
| `university_name`                 | `Uniwersytet im. Adama Mickiewicza`                                                                                                                                      |
| `consumer_key`, `consumer_secret` | wygenerowane samodzielnie na <https://usosapps.amu.edu.pl/developers/> ([configuration.md](configuration.md#proces-uzyskania-kluczy)); wartości są tylko w credentialach |

Z nazwą `usos.university_name` utworzona jest organizacja USOS ([configuration.md](configuration.md#organizacja-usos)). Nie zmieniaj jej po pierwszych logowaniach.

Adres callback to `https://gamificationhub.projektstudencki.pl/auth/usos/callback`: aplikacja buduje go z `app.host`. Na UAM nie rejestruje się go przy generowaniu kluczy.

## Poczta

Poczta w produkcji nie jest skonfigurowana. Szczegóły: [configuration.md](configuration.md#poczta-smtp-tbd).

## Kopie zapasowe

Brak. Do czasu wdrożenia procedury dane na serwerze (baza i `storage`) nie mają kopii. Patrz [maintenance.md](maintenance.md#kopie-zapasowe).

## Kontakty

Głównym developerem z dostępami produkcyjnymi jest [Olejniczak Jeremi Jan](mailto:jerole@st.amu.edu.pl).

Pozostałymi deweloperami projektu są:
- [Dawid Ząbek](mailto:dawzab1@st.amu.edu.pl)
- [Ewa Piórek](mailto:matpio8@st.amu.edu.pl)
- [Tomasz Brauza](mailto:tombra1@st.amu.edu.pl)
