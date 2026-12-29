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

Każde zadanie ma tu przejść jedną drogą. Nie sprawdzono ciągiem: zadań gildii i rodów, zadań pobocznych, kolonii Raven Rock, drogi
wilkołaka w Bloodmoonie i drogi zastępczej przez Yagruma Bagarna.

Błędy, które to pokazało (naprawione):

* **`PositionCell` na postaci z niewczytanej komórki nic nie robiło.** Mehra Milo zostawała w bibliotece zamiast trafić do
  Ministerstwa Prawdy, a Bolvyn Venim nie pojawiłby się na arenie, więc bez drogi zastępczej nie dało się zostać hortatorem Redoran.
  W danych gry są 72 takie polecenia z nazwaną postacią.
* Pakiety AI, `StartCombat` i `StopCombat` na postaci z niewczytanej komórki były pomijane; teraz są zapisywane i działają po
  wczytaniu komórki, jak w OpenMW. To samo dotyczy `Lock`, `Unlock` i `GetLocked`.
* **`OnPCEquip` nie wracało na 0 po zdjęciu rzeczy.** Keening raz wzięty do ręki ranił gracza także po odłożeniu do ekwipunku (aż do
  śmierci). Dotyczyło każdej rzeczy ze skryptem, także zdjętej przez zużycie, czar lub skrypt; stare zapisy naprawiają się same.
* `Disable` w skrypcie rzeczy leżącej w ekwipunku (ogłoszenie o Nerevarine) co klatkę zgłaszało błąd skryptu.

## Poprawione przy okazji

* Skrypt z błędem składni, którego OpenMW nie uruchamia (niezamknięty tekst, kropka bez nazwy zmiennej), w porcie działał
  częściowo. W danych gry są dwa takie: jeden skrypt i jedna odpowiedź (`forged land deed`). Lista błędów jest teraz taka sama jak przy `openmw --script-all --script-all-dialogue`.
* `set nieznana to …` to ostrzeżenie, nie błąd (jak w OpenMW).

## Nie sprawdzone wpisy skryptów (nie blokują zakończenia zadań)

`anoscript` 60 i 70, `bittercup` 30, `bonescript` 40, `colonyassassin` 20–150, `colonyspriggan4` 30, `colonytimer` 10, `colonywolfkill` 60,
`da_forkscript` 55, `drerel_indaren` 70, `fonus_rathryon` 120, `hunter2script` 105, `jeannedoorscript` 50, `nunciusstashscript` 80,
`paur_maston` 95, `ragashscript` 70, `reeh_jahscript` 103, `sanvynscript` 65, `scrollsales` 40, `swimmerscript` 60, `teris` 90 i 110,
`valbrandrdraugr` 40, `viatrix_petilia` 130. To głównie poboczne zakończenia: śmierć eskortowanej postaci albo obrażenia w walce.
Skrypty czytające `OnDeath` razem z `GetCurrentAiPackage` nie zapiszą dziennika także w OpenMW (po śmierci pakiet AI to −1).
