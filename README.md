# Gamification Hub

**PL** | [EN](#english)

Aplikacja webowa do grywalizacji zajęć akademickich, przygotowana z myślą o polskich uczelniach korzystających z systemu USOS.

## O projekcie

Nauczyciel tworzy **grupę fabularną** (kohortę studentów z własną opowieścią i walutą), a studenci zbierają w niej walutę, awansują w rangach i zdobywają odznaki za aktywność na zajęciach. Zebraną walutę wydają w **sklepie grupy** na nagrody, które ustala prowadzący (np. dodatkowe punkty, więcej czasu na wejściówce, możliwość poprawy).

Najważniejsze możliwości:

- grupy fabularne z własną walutą, rangami, odznakami i sklepem,
- arkusze ocen tworzone z szablonów, w których nauczyciel przyznaje nagrody za aktywność,
- logowanie przez **USOS** (OAuth) oraz link logowania wysyłany na e-mail,
- dołączanie do grup przez kod lub kod QR, zaproszenia dla nauczycieli wspomagających,
- ranking grupy i powiadomienia,
- import i eksport konfiguracji grupy w CSV,
- role: student, nauczyciel, administrator organizacji, administrator globalny,
- interfejs po polsku i po angielsku.

Aplikacja jest napisana w Ruby on Rails (Hotwire, Tailwind) z bazą PostgreSQL i jest wdrażana w kontenerach Docker przez Kamal.

## Kim jesteś?

| Jeśli… | Przeczytaj |
| :-- | :-- |
| chcesz uruchomić aplikację **lokalnie** (rozwój, testy, wypróbowanie) | [docs/development.md](docs/development.md) |
| chcesz **wdrożyć** ją u siebie (np. na własnej uczelni) | [docs/configuration.md](docs/configuration.md), a potem [docs/deployment.md](docs/deployment.md) |
| **utrzymujesz** działającą instancję | [docs/maintenance.md](docs/maintenance.md) |
| chcesz zrozumieć, **jak aplikacja jest zbudowana** | [docs/architecture.md](docs/architecture.md) |
| administrujesz **instancją UAM** | [docs/uam.md](docs/uam.md) |

Dokumentacja techniczna jest po polsku.

## Licencja

Projekt jest udostępniony na licencji [PolyForm Noncommercial 1.0.0](LICENSE.txt). Uczelnie i inne organizacje niekomercyjne mogą z niego korzystać, wdrażać go i modyfikować. Użycie komercyjne wymaga zgody autorów. Nie jest to licencja open source.

---

## English

**Gamification Hub** is a web application for gamifying university courses, built for Polish universities that use the **USOS** student information system.

A teacher creates a **story group** (a class cohort with its own story and in-app currency). Students earn currency, climb ranks and collect badges for their activity in class, then spend the currency in the group's **shop** on rewards set by the teacher (for example extra points, more time on a quiz or a chance to retake it).

Highlights:

- story groups with their own currency, ranks, badges and shop,
- grade sheets built from templates, used by teachers to award currency,
- sign-in with **USOS** (OAuth) or a magic link sent by e-mail,
- joining groups by code or QR code, invitations for assistant teachers,
- group rankings and notifications,
- CSV import and export of a group's configuration,
- roles: student, teacher, organization admin, global admin,
- Polish and English user interface.

The app is written in Ruby on Rails (Hotwire, Tailwind) on PostgreSQL and is deployed as Docker containers with Kamal.

### Who are you?

| If you want to… | Read |
| :-- | :-- |
| run the app **locally** | [docs/development.md](docs/development.md) |
| **deploy** it at your institution | [docs/configuration.md](docs/configuration.md), then [docs/deployment.md](docs/deployment.md) |
| **operate** a running instance | [docs/maintenance.md](docs/maintenance.md) |
| understand **how it is built** | [docs/architecture.md](docs/architecture.md) |
| administer the **UAM instance** | [docs/uam.md](docs/uam.md) |

The technical documentation is written in Polish.

### License

Released under the [PolyForm Noncommercial License 1.0.0](LICENSE.txt). Universities and other non-commercial organizations may use, deploy and modify it. Commercial use requires permission from the authors. This is not an open-source license.
