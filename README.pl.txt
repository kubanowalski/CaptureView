CaptureView 5.0.1  •  Mac z Apple Silicon

Rozpakuj plik CaptureView-5.0.1-macOS-arm64.zip. Zamknij poprzednią aplikację.
Przy aktualizacji z 5.0 wystarczy wymienić aplikację. Jeśli masz wersję
sprzed 5.0, zachowaj ją do czasu importu profili.
Przeciągnij nowe CaptureView.app do Aplikacji i uruchom je.
Aplikacja ma lokalny podpis, bez notaryzacji Apple. Jeśli macOS zablokuje
pobrany plik, możesz zbudować program ze źródeł za pomocą build.command.

Ustawienia po aktualizacji z wersji sprzed 5.0
Wersja 5.0 ma nowy identyfikator. macOS może zapytać o dostęp do obrazu
i dźwięku. W menu CaptureView → Importuj ustawienia… wskaż starszą aplikację
CaptureView lub plik jej preferencji. Wybierz „Dodaj brakujące”, aby zostawić
obecne wybory, lub „Zastąp zgodne”, aby przywrócić wcześniejsze profile.
Po imporcie ponownie uruchom aplikację. Dotychczasowe logi pozostają na Macu.

Co nowego w 5.0.1
• Wydanie dla Apple Silicon ma ustawiony minimalny system macOS 14.
• Licencję MIT znajdziesz także w pakiecie aplikacji. W repozytorium są
  zrzuty ustawień, opis testowanego sprzętu i zasady prywatności.
• Obraz, dźwięk i generowanie klatek działają tak samo jak w 5.0.

Co nowego w 5.0
• Naciśnij ⌘0, aby ukrywać paski podczas gry w oknie. Poruszenie myszą
  przywraca je na chwilę. Kolejne ⌘0 pozostawia je na stałe.
• Szukaj w Opcjach po nazwie lub opisie. Wpisz np. „VSync” lub „ostrosc”.
  Po wyczyszczeniu pola wrócisz do poprzedniego miejsca.
• W wąskim oknie najedź na ikonę w pasku narzędzi, aby zobaczyć jej opis.
• Pomarańczowe słupki wykresu oznaczają długie odstępy. Próg wynosi około
  25 ms dla 60 FPS lub 50 ms dla 30 FPS. Ten sam próg obowiązuje w raportach.
• W oknie wyników możesz skopiować raport lub otworzyć folder logów.

Język
W menu CaptureView → Language / Język wybierz Polski, English albo język
systemu. Zamknij i otwórz aplikację, aby zastosować wybór. Przy ustawieniu
systemowym aplikacja używa pierwszego obsługiwanego języka macOS. Domyślnym
językiem w przypadku braku polskiego i angielskiego jest angielski.

Obsługa panelu
• Po zmianie trybu i użyciu przełączników panel pozostaje otwarty.
  Zamkniesz go przyciskiem Gotowe lub klikając obok.
• Preferuj NV12 zapisuje wybór bez przerywania podglądu. Zmiana
  zadziała przy odświeżeniu (⌘R), zmianie wejścia lub ponownym podłączeniu.
• Przeciągnij statystyki za dowolną część wykresu. Położenie zostaje
  zapisane. Dwuklik przywraca początkowe miejsce w lewym górnym rogu.
• VSync synchronizuje wymianę klatek z odświeżaniem ekranu. Pomaga uniknąć
  rozdarcia obrazu podczas obrotu kamery. Może zwiększyć opóźnienie.
  Szczegóły znajdziesz w zakładkach Płynność i Pomoc.

Test Direct i Direct + FX przy generowaniu klatek (⌘3)
1. Ustaw wejście 1080p z rzeczywistymi 30 FPS, NV12, VSync i ekran 60 Hz.
   Wybierz Direct lub Direct + FX. Przejdź do pełnego ekranu (⌘F).
2. Kiedy zobaczysz obraz, wybierz pierwszy test w zakładce Testy lub ⌘3.
   Test sam uruchamia generowanie. Przez około 70 s obracaj kamerę
   w podobnym tempie w tej samej scenie. Skrót ⌘3 przerywa pomiar.
3. Kolejność to Direct, Direct + FX, Direct + FX, Direct. Każda próba
   obejmuje 15 s pomiaru po stabilizacji. Oba tryby korzystają z algorytmu
   4.6 i tej samej wartości suwaka ostrości. Dla porównywalności ostrość
   adaptacyjna jest wstrzymana na czas tego testu.
4. Podsumowanie łączy obie próby każdego trybu. P50 i P95 dotyczą oryginałów.
   Długie odstępy na 1000 uwzględniają wszystkie wyświetlone klatki.
   Przy 60 FPS za długi liczymy odstęp od około 25 ms. Im mniej takich
   odstępów, tym równiejszy ruch. Osobne wyniki są dostępne przez ⌘L.

Od czego zacząć
W polu Wejście USB wybierasz rozdzielczość i liczbę klatek z karty.
720p oznacza 1280 × 720, a 1080p to 1920 × 1080. Do szybkiej gry zacznij
od ⌘1. Dla wyraźniejszych napisów wypróbuj 1080p i Direct lub Direct + FX.
Kliknij nazwę pod napisem Tryb obrazu, aby zobaczyć opisy wszystkich trybów.
Na dolnym pasku sprawdzisz liczbę klatek z karty i na ekranie oraz tryb,
który faktycznie wyświetla obraz. Strzałka między nazwami trybów oznacza,
że CaptureView używa drugiego z nich.

Gdzie są ustawienia
Kliknij Opcje i przełączaj zakładki u góry panelu. Przewiń w dół,
żeby zobaczyć kolejne ustawienia.
• Obraz — pięć trybów, szybkie ustawienie 720p60 i ostrość adaptacyjna.
• Płynność — VSync, generowanie, rytm 30 FPS, opóźnienie i wygaszanie.
• Karta — odświeżanie USB, format NV12, dostęp do obrazu i audio, zapis PNG.
• Testy — porównania, statystyki, wykrywanie powtórek i logi.
• Pomoc — ustawienia do gry, wyjaśnienia pojęć i skróty.

Tryby obrazu

Direct  ·  Do codziennej gry
Direct wyświetla obraz z karty w jednym kroku. Delikatnie wygładza piksele
przy powiększaniu i mało obciąża Maca. Zacznij tutaj, jeśli zależy Ci na
szybkiej reakcji na ruch pada.

Direct + FX  ·  Więcej detali na dużym ekranie
Łączy kolory z Direct z powiększaniem obrazu przez MetalFX. Wypróbuj na
pełnym ekranie, jeśli napisy są mało wyraźne. Gdy obraz nie wymaga
powiększenia, działa sam Direct.

MetalFX  ·  Powiększanie przez MetalFX
Mac przygotowuje kolory i ostrość obrazu, a technologia Apple powiększa go
do rozmiaru okna. Kolory mogą się różnić od Direct + FX. Ten tryb sam nie
dodaje klatek.

Lanczos  ·  Wyraźne krawędzie
Przy powiększaniu Lanczos wylicza kolor piksela na podstawie wielu
sąsiednich pikseli. Może poprawić czytelność małych napisów. Przy mocnym
wyostrzeniu wokół liter mogą pojawić się obwódki.

Szybkie  ·  Proste skalowanie
Mac dopasowuje obraz do okna za pomocą prostego filtra. Drobne szczegóły
mogą być bardziej miękkie. Wypróbuj, jeśli inne tryby obciążają komputer.

Porównanie wersji generowania 1080p30 (⌘P)
1. Wybierz 1920 × 1080 przy 30 FPS i Direct. Możesz też użyć trybu 60 → 30,
   jeśli taką częstotliwość rzeczywiście podaje karta. Włącz „Preferuj NV12”
   i synchronizację pionową. Użyj ekranu 60 Hz. Przejdź na pełny ekran (⌘F).
2. Gdy CaptureView rozpozna 30 FPS, naciśnij ⌘P lub wybierz w zakładce Testy
   „Generowanie klatek 4.5 i 4.6”. Nie musisz wcześniej włączać ⌘G.
3. Przez około 70 sekund poruszaj kamerą w grze podobnie w każdej próbie.
   Nie zmieniaj okna ani odsłuchu. Ponowne ⌘P anuluje pomiar.
4. Powtórz z Direct + FX przy tym samym rozmiarze okna. Jeśli FX nie działa,
   sprawdź, czy podgląd jest większy od obrazu źródłowego. Przy braku
   powiększenia CaptureView używa Direct i nie przypisuje wyniku do FX.

Jak czytać wynik ⌘P
Każdy z trzech pomiarów obejmuje 20 sekund po ustabilizowaniu obrazu.
Pierwszy pokazuje zwykły podgląd 30 FPS w trybie „30 równo”. Drugi odtwarza
sposób generowania z 4.5, trzeci korzysta z nowego mechanizmu 4.6. Wszystkie
trzy używają wybranego skalera. Próba 4.5 z Direct + FX używa
starego algorytmu w nowej aplikacji.
Po zakończeniu wracają wcześniejsze ustawienia. W razie nieudanej próby
generowanie może zostać wyłączone. Wynik niekompletny nie daje podstaw
do oceny przewagi którejkolwiek wersji.

FPS to suma wyświetlonych klatek oryginalnych i dodatkowych. Opóźnienie
P50 i P95 jest liczone dla oryginalnych klatek od odbioru z karty.
Dla odstępów między prezentacjami liczymy wszystkie wyświetlone klatki.
Przy generowaniu długi odstęp to ok. 25 ms lub więcej, przy 30 FPS ok. 50 ms.
Na końcu różnica FPS i P50 pokazuje zmianę w 4.6 względem 4.5. Wyższe FPS
i niższe P50 są korzystne. Sprawdź również liczbę długich odstępów i to,
czy napisy i celownik wyglądają naturalnie przy ruchu.

Generowanie podczas gry
⌘G włącza lub wyłącza interpolację w trybach Direct i Direct + FX.
Przy pierwszym użyciu CaptureView sprawdza działanie GPU na planszy testowej.
Algorytm z wersji 4.6 wyznacza terminy rysowania obu klatek na podstawie odbioru
sygnału USB. Dodano ochronę nieruchomych pikseli i granic ruchomych obiektów.
To opcja eksperymentalna. Między oryginałami powstaje klatka pośrednia.
Przy gwałtownym ruchu mogą wystąpić zniekształcenia. Oryginał czeka na
prezentację po klatce pośredniej, co może zwiększyć opóźnienie sterowania.
Przy źródle 60 FPS interpolacja jest niedostępna. Zmiana źródła, wybór
innego skalera poza Direct i Direct + FX lub spadek wydajności wyłączają ją.
Aplikacja uruchamia się z wyłączonym generowaniem. Do testów ⌘T, ⌘B i ⌘Y
wyłącz wcześniej generowanie. Test ⌘P sam przełącza warianty.

Logi
⌘L otwiera folder wyników. Pole testStep wskazuje numer próby, optionsVisible
oznacza widoczne opcje. Pole renderFailures jest sumą missingPresentation
(brak prawidłowego czasu prezentacji) i gpuCommandErrors (błąd wykonania
poleceń GPU).
 W CSV route=motion45 oznacza tryb porównawczy,
a motion46 nowy wariant. Pola presentedFPS i appP50ms dotyczą oryginałów.
generatedFrames to liczba dodatkowych prezentacji w okresie seconds.
totalFPS to suma obu rodzajów na sekundę. combinedP95ms, combinedP99ms
i combinedLongIntervals opisują rytm całego wyjścia. generationGpuP50ms
mierzy czas GPU dla klatek pośrednich. ⌘S zapisuje tylko oryginalną klatkę.

Zwykły podgląd
Naciśnij ⌘1, aby włączyć Direct w 720p60 z synchronizacją pionową.
Ten skrót wybiera NV12 i wyłącza analizę powtórek. Zachowuje głośność
i ustawienie ostrości. Dół okna pokazuje rzeczywisty tryb oraz stan VSync.

Testy skalowania i synchronizacji
Podczas ⌘T i ⌘B aplikacja utrzymuje tę samą metodę prezentacji w kolejnych
próbach. Dla źródła 30 FPS i włączonego ⌘J z VSync jest to „30 równo”.
Przy 60 FPS ⌘Y uruchamia test skalowania z VSync, tak jak ⌘T.
Przy 30 FPS ⌘Y porównuje tryby „30 równo” i „30 Auto” z tym samym skalerem
oraz VSync. Jeśli rytm się pogorszy, aplikacja przerwie próbę zamiast
doliczać wyniki zastępczego trybu do rozpoczętego pomiaru.

Ustawienia obrazu
CaptureView zapamiętuje osobno dla każdej rozdzielczości wybrany skaler,
ostrość i stan ⌘U. Opcjonalne wyostrzanie ⌘E działa w Direct przy źródle
1280 × 720 NV12. Osłabia efekt w jednolitych obszarach i przy mocnych
krawędziach. Suwak na zero wyłącza wyostrzanie. Konwersja barw jest ta sama.
Jeśli karta zgłasza tryb 60 FPS, ale przez dwa pomiary dostarcza około 30,
przy trybie zobaczysz „60 → 30 FPS”. To pomiar tempa dostarczania klatek.
Obraz gry może się zmieniać rzadziej. Aplikacja nie przełącza rozdzielczości
samoczynnie. Generowanie klatek włączasz osobno skrótem ⌘G.

Ekran podczas gry
Opcja „Nie wygaszaj ekranu podczas gry” jest domyślnie włączona.
Zmienisz ją w zakładce Płynność, także skrótem ⌘K. CaptureView
zapamiętuje wybór. Gdy widać podgląd i aplikacja wyświetla klatki z karty,
CaptureView wstrzymuje automatyczne wygaszanie ekranu. W logu CSV informuje
o tym wartość true w kolumnie displayAwake.
Ukrycie, całkowite zasłonięcie lub zminimalizowanie okna, zakończenie
aplikacji i utrata strumienia zwalniają tę blokadę. Jeśli po wyłączeniu
konsoli karta nadal wysyła planszę, zminimalizuj okno lub naciśnij ⌘K.
CaptureView nie zmienia ustawień systemowych. Nadal możesz zablokować Maca
skrótem ⌃⌘Q.

Połączenie i uprawnienia
Odśwież lub ⌘R ponownie wyszukuje USB Video, odbudowuje sesję i przywraca
ostatni dostępny tryb karty. Użyj tego po przepięciu karty albo gdy nie
ma obrazu. Odświeżanie przerywa bieżący benchmark. Aplikacja nasłuchuje
zdarzeń USB i wybudzania Maca. Po trzech pustych pomiarach w widocznym
oknie ponawia połączenie do dwóch razy. Czarny obraz lub plansza „brak
sygnału” generowana przez kartę to wciąż odbierane klatki.

W menu Karta wybierz Kamera albo Mikrofon. Kamera odpowiada
za obraz z USB Video, a mikrofon za wejście USB Digital Audio. Jeśli macOS
nie zapisał decyzji, pojawi się systemowe pytanie. Po zapisanej odmowie
możesz potwierdzić „Zapytaj ponownie”. CaptureView wywoła narzędzie macOS
tccutil tylko dla wybranej odmowy i własnego identyfikatora aplikacji.
System może zamknąć aplikację. Zgody udzielasz samodzielnie w oknie macOS.
Gdy ponowne pytanie jest niedostępne, użyj przycisku Otwórz ustawienia.
Aplikacja sprawdzi dostęp po powrocie. Odmowa mikrofonu nie blokuje obrazu.

Optymalizacja opóźnienia
W nowych profilach ⌘U jest wyłączone. Zapisane wybory pozostają. Aby zachować
synchronizację, nowe mechanizmy działają z VSync na ekranie 60 Hz.
• Przy 30 FPS opcja ⌘J włącza wyrównanie rytmu. Gdy ⌘U jest aktywne,
  CaptureView przygotowuje klatkę zaraz po odbiorze i planuje jej prezentację
  na podstawie poprzedniego wyświetlenia („30 Auto”). Po wyłączeniu ⌘U
  wraca tryb „30 równo” z 4.3.1. Wyłączenie ⌘J pomija oba mechanizmy 30 FPS.
• Przy 60 FPS działa standardowy podgląd. Opcja ⌘U jest nieaktywna.
• Jeśli aplikacja wykryje utrzymujące się duże straty lub zbyt długie
  odstępy, tymczasowo przywróci starszą metodę. Po 8 sekundach stabilnego
  podglądu spróbuje ponownie. Kolejne próby wymagają 20 i 45 sekund.
  Po trzech nieudanych próbach możesz wyłączyć i włączyć ⌘U. Po 30 sekundach
  stabilnej pracy optymalizacji licznik prób zeruje się. W logach CSV pola
  fallbackReason, retryCount, stableSecondsNeeded oraz phaseShifts pokazują
  przyczynę przełączenia, liczbę ponowień, brakujący czas oraz korekty rytmu.

Pierwsza próba
Przesuwaj kamerę w grze na boki obok wyraźnych pionowych krawędzi.
Jeśli widzisz przesunięcie górnej i dolnej części obrazu względem siebie
wzdłuż poziomej linii, to może być tearing. Jeśli cały obraz przesuwa się
skokowo, sprawdź odstępy między klatkami pod ⌘D. Log nie zawiera zdjęć
ekranu i nie może potwierdzić samego tearingu.

Direct zachowuje konwersję barw i wyostrzenie z wersji 4.1.
Direct + FX stosuje tę samą konwersję NV12 do RGB w rozmiarze źródła,
po czym skaluje teksturę przez MetalFX. Wyostrzenie i detale mogą wyglądać
inaczej. Aplikacja sprawdza orientację i kolory na planszy testowej.
Gdy MetalFX jest niedostępny, jeszcze się przygotowuje lub obraz nie wymaga
powiększenia, używany jest Direct. Przy niedostępnym Direct może włączyć
się Lanczos. Stan faktyczny widać na dolnym pasku.

Sterowanie
⌘2   Opisy i wybór trybu obrazu
⌘,   Opcje podglądu
⌘/   Przewodnik po CaptureView
⌘3   Direct i Direct + FX z generowaniem 30 → 60 w czterech próbach
⌘P   Porównanie generowania klatek w trzech próbach
⌘G   Generowanie klatek 30 → 60 FPS (Direct lub Direct + FX, NV12, VSync)
⌘Y   Test synchronizacji 30 FPS lub skalowania przy 60 FPS
⌘U   Optymalizacja opóźnienia przy 30 FPS
⌘E   Adaptacyjna ostrość Direct 720p
⌘S   Zapis kolejnej klatki do PNG w rozdzielczości wejścia, bez pasków
     i filtrów. Wskaż miejsce zapisu w oknie dialogowym.
⌘K   Utrzymywanie włączonego ekranu
⌘1   Direct • 720p60 z VSync
⌘F   Pełny ekran. Porusz myszą, by przywrócić paski.
⌘D   Statystyki i wykres odstępów między prezentacjami klatek
⌘T   Porównanie z włączonym VSync, około 50 sekund
⌘B   Porównanie wszystkich dostępnych skalerów przy wybranym VSync
⌘L   Folder logów i wyników
⌘I   Analiza podobieństwa sąsiednich klatek
⌘R   Ponowne wyszukanie i podłączenie karty
⌘J   Automatyczne wyrównanie rytmu 30 FPS na ekranie 60 Hz
⌘Q   Zakończenie

Tryb z dwoma buforami usunięto. Wszystkie próby używają trzech buforów.
VSync jest domyślnie włączony. Można go zmienić w zakładce Płynność.
Przy wyłączonej synchronizacji czas prezentacji zgłaszany przez Metal
może być krótszy, ale obraz może się rozrywać podczas ruchu.

Porównanie
W trakcie testu utrzymuj ten sam rozmiar okna i ustawienia audio.
Zmiana tych warunków rozpocznie test na nowo. Ukrycie okna wstrzymuje
pomiar. Ponowne ⌘3, ⌘P, ⌘Y, ⌘T lub ⌘B przerywa test. Dotychczasowe ustawienia wracają
po pomiarze. Wyniki trafiają do ~/Library/Logs/CaptureView w plikach
test-…-v501.txt oraz fps-…-v501.csv. Logi nie zawierają obrazu ani dźwięku.

P50 to mediana, P95 to wartość, której nie przekracza 95% próbek.
Czas aplikacji obejmuje drogę od odebrania klatki do prezentacji zgłoszonej
przez Metal. Nie obejmuje reakcji konsoli, transmisji do aplikacji ani
pełnego czasu reakcji ekranu. Odstęp P95 odnosi się do czasu między
kolejnymi prezentacjami. Przy 60 FPS typowy odstęp to około 16,7 ms.
Przy wyborze stabilnego wariantu liczą się m.in. utrata do 1% klatek
oraz odstęp P95 nieprzekraczający około 1,5 okresu najszybszego wejścia.
Wskazanie w aplikacji nie uwzględnia indywidualnych preferencji kolorów.

Kod Swift i testy znajdziesz w folderach Source oraz Tests.
build.command jest opcjonalny. Wymaga narzędzi Apple Command Line Tools.
W folderze projektu bash build.command --test uruchamia testy bez kamery.
