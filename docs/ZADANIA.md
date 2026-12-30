# Czy zadania da się wykonać (2026-12-29)

Sprawdzone na danych gry użytkownika (Morrowind, Tribunal, Bloodmoon) w działającym porcie. Dziennik ma 758 wpisanych zadań, 530
z nich ma wpis kończący.

## Wynik

* **521 z 530 zadań da się doprowadzić do końca.** Pozostałych 9 nie kończy się też w oryginale: `FG_Sanit`, `HR_OrethiSisters`,
  `HT_KillNeloth`, `IL_TaxesBaladas`, `IL_TraitorCoven`, `MG_Telvanni`, `MT_WritNeloth` i `TG_MissionReport` to pozostałości, których
  żadna rozmowa ani skrypt nie rozpoczyna, a `HR_Archmaster` kończy się na indeksie 70 (wpisu 100 nic nie ustawia).
* **Rozmowy:** 3505 z 3561 odpowiedzi zapisujących dziennik działa. Z pozostałych 56 aż 52 zasłania wcześniejsza pasująca odpowiedź
  (głównie powtórzenia w danych gry), dwie mają warunki niemożliwe do spełnienia w danych, a dwóch sterownik nie umie ustawić.
  Kolejność odpowiedzi we wszystkich 2884 dialogach jest taka sama jak w OpenMW 0.52.
* **Skrypty:** 564 wpisy dziennika w skryptach, które coś uruchamia. 509 sprawdzonych pojedynczo, część reszty scenariuszami; 27
  różnych wpisów zostało nie sprawdzonych (niżej). 30 skryptów z dziennikiem nie uruchamia nic w danych gry.
* **Finały:** serce Lorkhana (Sunder i Keening w ręku, film końcowy, Azura), Almalexia w Zegarowym Mieście.

## Jak

1. `tools/quest_plan.py BAZA plan.json` – z danych: kto, gdzie i po jakich pytaniach mówi odpowiedź z dziennikiem; ścieżka
   warunków do każdego `Journal` w skryptach.
2. `godot/tools/quest_steps.gd` – w grze, w komórce rozmówcy: powitanie, temat, pytania; warunki spoza rozmowy (inne zadania,
   przedmioty, ranga, postawa) ustawia sterownik, odpowiedź wybiera zwykły filtr.
3. `godot/tools/quest_scripts.gd` – zabicie, aktywacja, podejście, towarzyszenie, sen itd., potem skrypt sam ma zapisać dziennik.
4. `tools/quest_scenes.py`, `godot/tools/quest_scenes.gd` – 18 scenariuszy wymagających kilku kroków po kolei.
5. `tools/quest_reach.py` – czy z działających kroków da się dojść od zera do wpisu kończącego, także przez zależności od innych
   zadań, przedmiotów i zabitych.

Każdy krok jest tu sprawdzany osobno, z ustawionym stanem, więc nie wykryje błędu, który psuje dalszy ciąg zadania. Takie błędy
pokazało dopiero ciągłe przejście (niżej).

## Ciągłe przejście głównych wątków

Jedna postać i jeden ciąg zapisów od nowej gry do końca wszystkich trzech wątków:

| Wątek | Kroków | Koniec |
|---|---|---|
| Morrowind: statek, informatorzy Caiusa, corprus, próby Nerevarine, cztery plemiona, trzy rody, Vivec, Dagoth Ur | 221 | `C3_DestroyDagoth` 50 |
| Tribunal: Mroczne Bractwo, zadania świątyni, napad fabrykantów, pokaz siły, Karrod, Prawdziwy Płomień, Zegarowe Miasto | 179 | `TR_SothaSil` 110, `TR_Champion` 110 |
| Bloodmoon: Fort Frostmoth, sześć kamieni, próby Skaalów, atak wilkołaków, trzy obrzędy, zamek Karstaaga, Dzikie Łowy | 289 | `BM_WildHunt` 100 |

Każdy odcinek działa w nowym procesie, połączonym z poprzednim zapisem i wczytaniem. Dziennik zmieniają wyłącznie rozmowy i skrypty gry,
przedmioty zadań pochodzą z ich miejsc w świecie, z ciał, pojemników i od postaci.

`tools/main_quest.py BAZA plan.json [morrowind|tribunal|bloodmoon]`, potem `godot/tools/stage9_playthrough.gd` (statek i Seyda Neen,
`--goal-end=13`) i `godot/tools/quest_playthrough.gd` (każdy proces do kroku `save`). Rozmowa jak u gracza: aktywacja postaci, powitanie,
tylko tematy znane i dostępne, odpowiedzi tylko z zadanych pytań, perswazja zwykłym mechanizmem.

Ułatwienia sterownika: teleport między miejscami (towarzysze przechodzą tak jak przez drzwi), tryb boga, od wizyty u Sharn gra-Muzgob
postać na 10. poziomie z atrybutami i umiejętnościami 100, 6000 sztuk złota przed wykupieniem narzeczonej, trzy zamki otwarte poleceniem
(skrzynka Orvasa Drena, biurko Nunciusa, skrzynia z totemem), niedźwiedź uleczony poleceniem zamiast czarem. Nie sprawdza to więc balansu,
dróg, lochów ani czasu gry.

Każde zadanie ma tu przejść jedną drogą. Gildie, rody, wampiry, zadania poboczne, Raven Rock i droga wilkołaka: następna sekcja.

Błędy, które to pokazało (naprawione):

* **`PositionCell` na postaci z niewczytanej komórki nic nie robiło.** Mehra Milo zostawała w bibliotece zamiast trafić do
  Ministerstwa Prawdy, a Bolvyn Venim nie pojawiłby się na arenie, więc bez drogi zastępczej nie dało się zostać hortatorem Redoran.
  W danych gry są 72 takie polecenia z nazwaną postacią.
* Pakiety AI, `StartCombat` i `StopCombat` na postaci z niewczytanej komórki były pomijane; teraz są zapisywane i działają po
  wczytaniu komórki, jak w OpenMW. To samo dotyczy `Lock`, `Unlock` i `GetLocked`.
* **`OnPCEquip` nie wracało na 0 po zdjęciu rzeczy.** Keening raz wzięty do ręki ranił gracza także po odłożeniu do ekwipunku (aż do
  śmierci). Dotyczyło każdej rzeczy ze skryptem, także zdjętej przez zużycie, czar lub skrypt; stare zapisy naprawiają się same.
* `Disable` w skrypcie rzeczy leżącej w ekwipunku (ogłoszenie o Nerevarine) co klatkę zgłaszało błąd skryptu.

## Pozostałe zadania ciągiem (2026-12-30)

`godot/tools/quest_solver.gd` sam planuje drogę z danych (`tools/quest_auto.py`) i wykonuje ją w grze: rozmowy, rzeczy, walka, sen,
towarzysze. Dziennika nie ustawia nigdy sam. Zadania szły w osobnych przebiegach od zapisów z głównych wątków, bo rody,
klany wampirów, strony konfliktu w Raven Rock i niektóre zakończenia się wykluczają. Nie jest to więc jedna postać ze wszystkim.

| Grupa | Doprowadzone ciągiem do końca | Reszta |
|---|---|---|
| Gildia Złodziei | 30 z 31 | `TG_MissionReport` |
| Gildia Wojowników (obie strony: Percius i Sjoring) | 31 z 32 | `FG_Sanit` |
| Gildia Magów | 32 z 33 | `MG_Telvanni` |
| Hlaalu, Redoran, Telvanni | 31 z 31, 37 z 38, 29 z 30 | `HR_OrethiSisters`, `HT_KillNeloth` |
| Morag Tong | 22 z 23 | `MT_WritNeloth` |
| Legion Cesarski | 19 z 22 | `IL_Blueprints`, `IL_TaxesBaladas`, `IL_TraitorCoven` |
| Świątynia, Kult Cesarski | 30 z 30, 25 z 25 | |
| Wampiry (Aundae, Berne, Quarra, wyleczenie) | 11 z 13 | `VA_VampAmulet`, `VA_VampCurse` |
| Wilkołak i zadania poboczne Bloodmoona | 41 z 41 | |
| Raven Rock, strona Falca i strona Carniusa | 23 z 23 | |
| Zadania poboczne Tribunala | 18 z 18 | |
| Zadania poboczne Morrowinda (`MS`, `MV`, miasta, daedry, `EB`) | 93 z 94 | `MS_Umbra` |
| Pozostałe wątki i informatorzy | 27 z 27 | |

Razem z 530 zadań z wpisem kończącym: 499 doprowadzonych do końca, 12 niemożliwych w danych gry, 19 znaczników porażki.

Droga wilkołaka: `godot/tools/quest_werewolf.gd` (ugryzienie, sny i przemiany co noc, 12 łowców Skaalów, 10 tropicieli i Duch
Niedźwiedzia, Dulk i trolle w zamku Karstaaga, porwanie na Dzikie Łowy: `BM_WildHunt` 25). Dalszy ciąg Łowów sprawdzono tylko
w głównym wątku, jako człowiek. Raven Rock i kilka innych zadań potrzebuje opisu krok po kroku (`--steps`), bo planer nie
wie, że np. za Uryn Maren trzeba iść z daleka.

**Nie kończy się także w oryginale** (nic w danych nie ustawia wpisu końcowego albo dane blokują drogę): `FG_Sanit`,
`HR_OrethiSisters`, `HT_KillNeloth`, `IL_TaxesBaladas`, `IL_TraitorCoven`, `MG_Telvanni`, `MT_WritNeloth`, `TG_MissionReport`; `IL_Blueprints`
(wyłączone w danych); `HR_Archmaster` staje na 70, `VA_VampCurse` na 90 (dalej tylko walka), `MS_Umbra` na 40 przy walce (wpis 50 to odmowa);
`VA_VampAmulet` (temat „raw materials” wymaga indeksu poniżej 10, a poprzednia odpowiedź go ustawia; znany błąd gry). Wpisy
`*_not` (19) to znaczniki porażki, nie zadania.

**Kolejność ma znaczenie, jak w oryginale:** `HH_TwinLamps3` zamyka dwa wcześniejsze zadania, stopień mistrza kończy zlecenia Morag Tong,
arcymag zamyka `MS_Apologies`, a Kurapli mówi o zemście tylko przed próbami Nerevarine.

Ułatwienia, oprócz tych z głównych wątków: złoto (100 000 i dopłaty), grzywny spłacane poleceniem `PayFineThief`, `StopCombat` po
przestępstwie przy świadkach, `Unlock` pojemników, zarażenie wampiryzmem i likantropią przez `AddSpell` (atak wampira nie zawsze zaraża),
czary dodane zamiast kupionych (Rilm's Gift, Soul Trap, lewitacja, kula ognia), `PCClearExpelled` po wydaleniu, `SetHealth 0` po
1000 ciosach albo pod Soul Trapem, wczytanie zapisu po ślepym zaułku. Teleport w miejsce drogi oznacza, że nie sprawdzono dojścia.

Błędy, które to pokazało (naprawione):

* **`PCSkipEquip` nie działało.** Scroll of the Wolf Ender użyty z ekwipunku tylko się otwierał i nie leczył likantropii; tak samo list
  wiedźm, zapieczętowane listy skarbowe i księga z Sovngarde.
* **Komórka zewnętrzna bez nazwy nazywała się identyfikatorem regionu** („Hirstaang Forest Region”), a nie jego nazwą („Solstheim,
  Hirstaang Forest”). `GetPCCell "Solstheim"` i rozmowy ograniczone do Solstheim nie działały w terenie, a `PositionCell` do takiej komórki
  nic nie robił (Carnius w `CO_9`).
* **Skrypt z warunkowym `OnActivate` blokował aktywację.** Przejmuje ją teraz dopiero po wykonaniu `OnActivate` (83 z 261 skryptów);
  np. z Dovorem Orenem nie dało się rozmawiać.
* Postać, której skrypt obniżył atrybuty, traciła przytomność na stałe (Mastrius).
* Pełne kamienie dusz, rzeczy założone i użyte liczyły się osobno w `GetItemCount` i w rozmowach.
* Skrypt nie widział końca pakietu AI, gdy następny zaczynał się w tej samej klatce.
* Indeks referencji nie znał obiektów wymienianych tylko w rozmowach (281). Następna konwersja wyeksportuje świat od nowa (wersja 35).

## Poprawione przy okazji

* Skrypt z błędem składni, którego OpenMW nie uruchamia (niezamknięty tekst, kropka bez nazwy zmiennej), w porcie działał
  częściowo. W danych gry są dwa takie: jeden skrypt i jedna odpowiedź (`forged land deed`). Lista błędów jest teraz taka sama jak przy `openmw --script-all --script-all-dialogue`.
* `set nieznana to …` to ostrzeżenie, nie błąd (jak w OpenMW).

## Nie sprawdzone wpisy skryptów (nie blokują zakończenia zadań)

`bittercup` 30, `bonescript` 40, `da_forkscript` 55, `drerel_indaren` 70, `fonus_rathryon` 120, `hunter2script` 105, `jeannedoorscript` 50,
`nunciusstashscript` 80, `paur_maston` 95, `ragashscript` 70, `reeh_jahscript` 103, `sanvynscript` 65, `scrollsales` 40, `swimmerscript` 60,
`teris` 90 i 110, `viatrix_petilia` 130. To głównie poboczne zakończenia: śmierć eskortowanej postaci albo obrażenia w walce.
Skrypty czytające `OnDeath` razem z `GetCurrentAiPackage` nie zapiszą dziennika także w OpenMW (po śmierci pakiet AI to −1).
