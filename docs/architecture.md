# Architektura

Krótki opis tego, z czego składa się Gamification Hub i jak jest zbudowany. Dokument jest przeznaczony dla osób, które utrzymują instancję lub rozpoczynają pracę nad kodem. Zakłada znajomość Linuxa i Dockera, ale niekoniecznie Railsów.

## Czym jest aplikacja

Gamification Hub to aplikacja webowa do grywalizacji zajęć. Nauczyciele tworzą **grupy fabularne** (kohorty studentów z własną fabułą i walutą), przyznają studentom walutę, rangi i odznaki, a studenci wydają walutę w sklepie grupy na nagrody ustalone przez prowadzących.

## Słownik: kod a interfejs

Interfejs jest po polsku (z możliwością przełączenia na angielski), a kod, komentarze i commity po angielsku. Nazwy modeli i etykiety w interfejsie różnią się celowo:

| W kodzie                | W interfejsie               |
| :---------------------- | :-------------------------- |
| `StoryGroup`            | Grupa                       |
| `ActivityGroup`         | Arkusz ocen                 |
| `ActivityGroupTemplate` | Szablon arkusza             |
| `Rank`                  | Ranga                       |
| `Badge`                 | Odznaka                     |
| `Item`                  | Przedmiot (w sklepie grupy) |

## Składniki

| Warstwa                   | Technologia                                                                                  |
| :------------------------ | :------------------------------------------------------------------------------------------- |
| Framework                 | Ruby on Rails 8.1 (Ruby 3.4)                                                                 |
| Serwer                    | Puma za Thrusterem (kompresja i cache zasobów)                                               |
| Interfejs                 | Widoki HAML, ViewComponent, Turbo i Stimulus (bez osobnego SPA)                              |
| Style i skrypty           | Tailwind CSS 4 (`cssbundling-rails`), esbuild z TypeScriptem (`jsbundling-rails`), Propshaft |
| Baza danych               | PostgreSQL 18                                                                                |
| Zadania w tle             | Solid Queue (osobny kontener `job`)                                                          |
| Cache                     | Solid Cache (w bazie danych)                                                                 |
| WebSockety (Action Cable) | Solid Cable (w bazie danych)                                                                 |
| Pliki użytkowników        | Active Storage, dysk lokalny (wolumen `storage`)                                             |
| Uprawnienia               | Pundit                                                                                       |
| Logowanie                 | OmniAuth (USOS, OAuth 1.0a) oraz własny link logowania przez e-mail                          |
| Ochrona przed nadużyciami | Rack::Attack (limity prób logowania)                                                         |
| Wdrożenie                 | Docker + Kamal ([deployment.md](deployment.md))                                              |

Wszystkie elementy działają w jednym obrazie Docker. Aplikacja nie potrzebuje Redisa ani zewnętrznego magazynu plików.

## Bazy danych

Jeden serwer PostgreSQL obsługuje cztery bazy:

| Baza      | Przeznaczenie                      | Odtwarzalna?                       |
| :-------- | :--------------------------------- | :--------------------------------- |
| `primary` | Dane aplikacji                     | **nie**: wymaga kopii zapasowej    |
| `cache`   | Cache aplikacji (Solid Cache)      | tak                                |
| `queue`   | Kolejka zadań w tle (Solid Queue)  | częściowo (zawiera zadania w toku) |
| `cable`   | Komunikaty WebSocket (Solid Cable) | tak                                |

Dane osobowe użytkowników (e-mail, imię i nazwisko, numer albumu) są szyfrowane w bazie na poziomie aplikacji (Active Record Encryption). Klucze są w credentialach ([configuration.md](configuration.md#credentiale-rails)).

## Użytkownicy i role

| Rola               | Opis                                                                                                                    |
| :----------------- | :---------------------------------------------------------------------------------------------------------------------- |
| student            | Dołącza do grup, zbiera walutę, kupuje w sklepie.                                                                       |
| teacher            | Tworzy własne grupy, prowadzi arkusze ocen, przyznaje nagrody. Może też być nauczycielem wspomagającym w cudzej grupie. |
| organization_admin | Zarządza użytkownikami swojej organizacji (uczelni).                                                                    |
| global_admin       | Zarządza organizacjami.                                                                                                 |

Każdy użytkownik należy do **organizacji** (uczelni), która może mieć limit liczby członków. Wyjątkiem jest [organizacja USOS](configuration.md#organizacja-usos) bez limitu.

Skąd biorą się konta:

- **Logowanie przez USOS**: konto powstaje przy pierwszym logowaniu, z rolą *student*, a dane (imię, nazwisko, e-mail, numer albumu) pochodzą z USOS.
- **Link logowania przez e-mail** (magic link): dla istniejących kont. Link jest jednorazowy i ważny 5 minut, a liczbę prób ogranicza Rack::Attack.
- **Zaproszenia**: nauczycieli zaprasza się do grupy przez e-mail, a studenci dołączają do grup przez kod lub kod QR.
- **Administratorzy**: patrz [maintenance.md](maintenance.md#pierwsi-administratorzy).

## Model domenowy

```mermaid
flowchart TD
    O[Organizacja] --> U[Użytkownik]
    U -->|właściciel| G[Grupa<br/>StoryGroup]
    G --> R[Rangi]
    G --> B[Odznaki]
    G --> I[Przedmioty<br/>sklep grupy]
    G --> T[Szablony arkuszy]
    G --> A[Arkusze ocen]
    T -.->|tworzą| A
    A -->|nagrody| CT[Transakcje waluty]
    CT --> S[Student w grupie]
    S -->|kupuje| I
```

- **Grupa** ma właściciela (nauczyciela), nauczycieli wspomagających i studentów. Ma własną walutę (nazwę i ikonę) oraz domyślną liczbę „żyć" studentów.
- **Arkusze ocen** powstają z **szablonów** i zawierają kategorie z nagrodami w walucie. Każde przyznanie zapisuje migawkę: nagrodę bazową, mnożnik i wypłacone punkty, więc późniejsza edycja nagrody kolumny nie zmienia tego, co już przyznano ([mnożniki](sheet-multipliers.md)).
- **Ranga** zależy od zebranej waluty i daje zniżkę w sklepie. **Odznaki** przyznają nauczyciele. Mogą dawać zniżki i odblokowywać przedmioty.
- **Sklep**: przedmiot ma cenę oraz warunki odblokowania (ranga, odznaki). Zakup, historia waluty (rejestr transakcji) i ranking grupy są wyliczane z zapisanych transakcji.
- Konfigurację grupy (rangi, odznaki, przedmioty, szablony) można importować i eksportować w CSV.
- **Powiadomienia** w aplikacji informują o zdarzeniach w grupie.

## Struktura kodu

| Katalog                          | Zawartość                                                                                              |
| :------------------------------- | :----------------------------------------------------------------------------------------------------- |
| `app/models`                     | Wyłącznie modele ActiveRecord.                                                                         |
| `app/services`                   | Obiekty, które **wykonują operacje** na danych (np. zakup, przyznanie nagrody, import CSV, logowanie). |
| `app/values`                     | Obiekty tylko do odczytu, opisujące dane (np. oferta w sklepie, wpis rejestru).                        |
| `app/policies`                   | Zasady dostępu (Pundit).                                                                               |
| `app/components`                 | Komponenty widoku (ViewComponent).                                                                     |
| `app/views`                      | Widoki HAML.                                                                                           |
| `app/javascript`                 | TypeScript i kontrolery Stimulus (`controllers/`, rejestrowane w `controllers/index.ts`).              |
| `app/assets/stylesheets`         | Wejście Tailwinda (`application.css`) i style ekranów (`components/`).                                 |
| `config/instance_settings.rb`    | Jedyne miejsce, które czyta ustawienia instancji (uczelnia USOS, domena, zaufane proxy) z credentiali ([configuration.md](configuration.md#ustawienia-instancji-app)). Leży w `config/`, bo korzystają z niego initializery, które działają przed autoładowaniem `app/`. |
| `config/locales`                 | Tłumaczenia (`pl` i `en`). Dla każdego widoku osobny plik.                                             |
| `db/seeds`, `db/production_seed` | Dane testowe (tylko development) i jednorazowy skrypt produkcyjny.                                     |
| `test`, `e2e`                    | Testy Minitest oraz testy Playwright.                                                                  |

## Języki interfejsu

Dostępne są `pl` (domyślny) i `en`. Język wybierany jest z ciasteczka, a gdy go brak, z ustawień przeglądarki. Test `test/integration/translations_test.rb` otwiera każdy ekran w obu językach i sprawdza, czy nie brakuje tłumaczeń.
