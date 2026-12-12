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

## Jak to wygląda na prawdziwych zajęciach?

Weźmy typowe zajęcia ze studentami, zakończone oceną. Prowadzący tworzy grupę, w której **ranga odpowiada ocenie**: rangi 3, 3,5, 4, 4,5 i 5 mają progi w zebranej walucie, a ranga na koniec semestru to ocena końcowa. Student po każdych zajęciach widzi, ile już zebrał i ile brakuje mu do następnej oceny, a nie dopiero po egzaminie.

- **Arkusze ocen** powstają z szablonów („Ćwiczenia 1–12", „Kolokwium 1–2"), więc cała punktacja z semestru jest w jednym miejscu.
- **Sklep** zamienia zebraną walutę w realne ułatwienia: dodatkowy czas na kolokwium, punkty do egzaminu, poprawę zadania.
- **Życia** odpowiadają nieusprawiedliwionym nieobecnościom. Student bez żyć traci dostęp do sklepu.
- **Odznaki** nagradzają to, czego nie widać w punktach (systematyczność, pomoc innym) i odblokowują najcenniejsze przedmioty.

Pełny przykład z tabelą rang, sklepem i przebiegiem semestru: **[docs/use-case.md](docs/use-case.md)**.

## Kim jesteś?

| Jeśli…                                                                | Przeczytaj                                                                                       |
| :-------------------------------------------------------------------- | :----------------------------------------------------------------------------------------------- |
| chcesz zobaczyć **praktyczny przykład** użycia na zajęciach           | [docs/use-case.md](docs/use-case.md)                                                             |
| chcesz uruchomić aplikację **lokalnie** (rozwój, testy, wypróbowanie) | [docs/development.md](docs/development.md)                                                       |
| chcesz **wdrożyć** ją u siebie (np. na własnej uczelni)               | [docs/configuration.md](docs/configuration.md), a potem [docs/deployment.md](docs/deployment.md) |
| **utrzymujesz** działającą instancję                                  | [docs/maintenance.md](docs/maintenance.md)                                                       |
| chcesz zrozumieć, **jak aplikacja jest zbudowana**                    | [docs/architecture.md](docs/architecture.md)                                                     |
| administrujesz **instancją UAM**                                      | [docs/uam.md](docs/uam.md)                                                                       |

Dokumentacja techniczna jest po polsku.

## Pomysłodawca i autorzy

Autorami projektu są studenci z Uniwersytetu im. Adama Mickiewicza w Poznaniu:
- [Jeremi Olejniczak](https://github.com/cub8)
- [Dawid Ząbek](https://github.com/DawidZabek)
- [Ewa Piórek](https://github.com/ewez43)
- [Tomasz Brauza](https://github.com/brauzik123)

Pomysłodawcą projektu jest [dr inż. Marcin Szczepański](mailto:marcin.szczepanski@amu.edu.pl) z Uniwersytetu im. Adama Mickiewicza w Poznaniu. ORCID: [0000000261856115](https://orcid.org/0000-0002-6185-6115). Podstawowy szablon grupy powstał na bazie jego arkusza grywalizacyjnego.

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

### What does it look like in a real course?

Take a typical university course that ends with a grade. The teacher creates a group where **the rank is the grade**: ranks for 3, 3.5, 4, 4.5 and 5 have currency thresholds, and the rank a student holds at the end of the semester is their final grade. After every class students see how much they have earned and how far they are from the next grade, instead of finding out after the exam.

- **Grade sheets** are built from templates ("Exercises 1–12", "Midterm 1–2"), so all of the semester's points live in one place.
- The **shop** turns earned currency into real perks: extra time on a quiz, exam points, a chance to redo a task.
- **Lives** stand for unexcused absences. A student with no lives loses access to the shop.
- **Badges** reward what points do not capture (consistency, helping others) and unlock the most valuable items.

The full example with the rank table, shop and semester flow (in Polish): **[docs/use-case.md](docs/use-case.md)**.

### Who are you?

| If you want to…                                | Read                                                                                          |
| :--------------------------------------------- | :-------------------------------------------------------------------------------------------- |
| see a **practical example** of use in a course | [docs/use-case.md](docs/use-case.md)                                                          |
| run the app **locally**                        | [docs/development.md](docs/development.md)                                                    |
| **deploy** it at your institution              | [docs/configuration.md](docs/configuration.md), then [docs/deployment.md](docs/deployment.md) |
| **operate** a running instance                 | [docs/maintenance.md](docs/maintenance.md)                                                    |
| understand **how it is built**                 | [docs/architecture.md](docs/architecture.md)                                                  |
| administer the **UAM instance**                | [docs/uam.md](docs/uam.md)                                                                    |

The technical documentation is written in Polish.

### Concept and authors

The authors of the project are students of Adam Mickiewicz University in Poznań:

- [Jeremi Olejniczak](https://github.com/cub8)
- [Dawid Ząbek](https://github.com/DawidZabek)
- [Ewa Piórek](https://github.com/ewez43)
- [Tomasz Brauza](https://github.com/brauzik123)

The concept of the project comes from [dr inż. Marcin Szczepański](mailto:marcin.szczepanski@amu.edu.pl) of Adam Mickiewicz University in Poznań. ORCID: [0000-0002-6185-6115](https://orcid.org/0000-0002-6185-6115). The basic group template was built on his gamification grade sheet.

### License

Released under the [PolyForm Noncommercial License 1.0.0](LICENSE.txt). Universities and other non-commercial organizations may use, deploy and modify it. Commercial use requires permission from the authors. This is not an open-source license.
