# Przykład użycia na zajęciach

Ten dokument pokazuje na jednym ogólnym przykładzie zajęć kończących się oceną, **jaki problem dydaktyczny rozwiązuje który element aplikacji**. Przykład nie dotyczy konkretnego przedmiotu, więc prowadzący może go przenieść na własne zajęcia. Liczby (progi, ceny, limity) są ilustracyjne i każdy prowadzący dobiera własne.

Słownik pojęć (grupa, arkusz ocen, ranga, odznaka, przedmiot) znajdziesz w [architecture.md](architecture.md).

## Założenie: ranga to ocena

Najprostsze i najbardziej czytelne dla studentów rozwiązanie: **ranga w grupie odpowiada ocenie końcowej**. Prowadzący tworzy rangi odpowiadające ocenom, a student na koniec semestru ma tę ocenę, jaką rangę zdobył.

| Ranga   | Odpowiada ocenie | Próg (zebrana waluta, przykład) |
| :------ | :--------------- | ------------------------------: |
| 3       | 3,0              |                              50 |
| 3,5     | 3,5              |                              60 |
| 4       | 4,0              |                              70 |
| 4,5     | 4,5              |                              80 |
| 5       | 5,0              |                              90 |

Ocenę 2,0 można rozwiązać na dwa sposoby, zależnie od preferencji: jako **brak rangi** (student, który nie osiągnął pierwszego progu) albo jako **osobną rangę z progiem 0**, dzięki której każdy student od początku ma jakąś widoczną rangę.

Ranga liczy się z waluty zebranej **łącznie**, a nie z aktualnego salda. Wydawanie waluty w sklepie nie obniża więc rangi, a tym samym oceny.

Zasadę „ranga na koniec semestru to ocena" warto zapisać w opisie grupy i w zasadach oceniania przedmiotu, żeby studenci znali ją od pierwszych zajęć.

> **Ważne:** aplikacja pokazuje rangę, ale nie wystawia oceny w USOS ani nie stosuje za prowadzącego nagród ze sklepu (np. dodatkowego czasu czy punktów do egzaminu). Te rzeczy prowadzący uwzględnia sam.

## Jak elementy systemu odpowiadają na problemy zajęć

| Problem na zajęciach | Element systemu | Przykład |
| :-- | :-- | :-- |
| Punkty z semestru są rozrzucone po kartkach i arkuszach | **Arkusze ocen** tworzone z **szablonów** | Szablony „Ćwiczenia" i „Kolokwium", z których powstają arkusze „Ćwiczenia 1–12" i „Kolokwium 1–2". Kategorie to np. obecność, zadanie przy tablicy, rozwiązana lista |
| Ocena końcowa jest odległa i mało motywuje w trakcie semestru | **Waluta i rangi** | Student po każdych zajęciach widzi, ile zebrał i ile brakuje do następnej rangi (czyli oceny) |
| Brak poczucia, jak wypada się na tle grupy | **Ranking grupy** | Ranking pokazuje pozycję studenta, zgodnie z trybem wybranym przez prowadzącego |
| Dodatkowe ułatwienia (więcej czasu, poprawa) trzeba negocjować z każdym osobno | **Sklep grupy** | Przedmioty za walutę: „+10 minut na kolokwium", „+2 punkty do egzaminu", „poprawa jednego zadania z kolokwium" |
| Nieobecności nie mają jasnych, wspólnych konsekwencji | **Życia** | Każdy student zaczyna z 3 życiami (wartość domyślna ustawiana w grupie), a nieusprawiedliwiona nieobecność odbiera jedno. Student bez żyć nie kupuje w sklepie, chyba że przedmiot ma to wprost dopuszczone |
| Wszystkim przysługuje to samo, niezależnie od zaangażowania | **Zniżki i odblokowania** | Wyższa ranga obniża ceny w sklepie. Wybrane przedmioty są dostępne dopiero po zdobyciu ustalonej rangi lub odznaki |

## Przykład: odznaki

Odznaki przyznaje nauczyciel ręcznie, więc dobrze nadają się do tego, czego nie da się policzyć w punktach. Proste przykłady:

- **„Systematyczny"**: obecność na prawie wszystkich zajęciach. Odznaka odblokowuje w sklepie przedmiot „poprawa jednego zadania z kolokwium", niedostępny bez niej.
- **„Mentor"**: student, który wyjaśnił zadanie innym. Odznaka daje zniżkę na „+10 minut na kolokwium".

Dzięki temu odznaki dają korzyść, której nie zapewnia sama waluta: **dostęp do najcenniejszych udogodnień zależy od sposobu pracy, a nie tylko od liczby zebranych punktów**.

## Przebieg semestru

1. **Przed semestrem.** Prowadzący tworzy grupę, nadaje jej walutę, rangi (oceny), odznaki i przedmioty w sklepie. Konfigurację można zaimportować z pliku CSV.
2. **Początek zajęć.** Studenci dołączają do grupy przez kod lub kod QR. Zasady grywalizacji prowadzący opisuje w opisie grupy.
3. **W trakcie semestru.** Po każdych zajęciach prowadzący uzupełnia arkusz z szablonu i przyznaje walutę, a w razie nieusprawiedliwionej nieobecności odejmuje życie. Studenci na bieżąco widzą swoją rangę i ranking.
4. **Wydawanie waluty.** Studenci kupują w sklepie dodatkowy czas, punkty lub poprawy, a prowadzący honoruje zakupy na zajęciach i kolokwiach.
5. **Koniec semestru.** Ranga każdego studenta odpowiada jego ocenie końcowej.

## Na co zwrócić uwagę przy projektowaniu własnej grupy

- **Skalibruj progi rang do sumy punktów w semestrze.** Aplikacja pokazuje maksymalną nagrodę arkusza, więc można policzyć, ile waluty da się zebrać, i dobrać progi oraz ceny tak, by ocena 5 była osiągalna, ale wymagała systematycznej pracy.
- **Nagrody ze sklepu działają obok rangi, a nie zamiast niej.** Wydana waluta nie obniża rangi, więc student, który kupi np. dodatkowe punkty do egzaminu, zachowuje rangę (ocenę) i dostaje bonus ponad nią. Ceny takich przedmiotów warto ustawić tak, by bonus był niewielki wobec całej punktacji, a przedmioty najcenniejsze zarezerwować dla osób z odpowiednią odznaką.
