# VOSAN — Voice Over Script Auto Namer

[English version](README.en.md)

VOSAN to skrypt dla programu REAPER. Skrypt automatycznie nazywa nagrania dubbingowe. VOSAN tworzy nazwane regiony na osi czasu podczas nagrywania.

Proces pracy:
1. Wybierz kwestię z listy w oknie VOSAN.
2. Rozpocznij nagrywanie za pomocą standardowego transportu w REAPERze.
3. Zakończ nagrywanie.
4. VOSAN automatycznie wykryje koniec nagrania.
5. VOSAN utworzy region wokół nagranego obiektu.
6. VOSAN nada regionowi nazwę wybranej kwestii.

Po zakończonej sesji wyeksportuj pliki audio. Przycisk „Wyrenderuj nagrania tej postaci” przygotuje render wsadowy jednym kliknięciem.

## Format pliku wejściowego

VOSAN obsługuje pliki w formacie CSV oraz XLSX.

> **Kluczowa zasada:**
> - **Pierwsza kolumna to ZAWSZE nazwa skryptu.**
> - **Ostatnia kolumna to ZAWSZE tekst kwestii.**
> Zasada ta obowiązuje niezależnie od liczby kolumn oraz obecności nagłówka w pliku.

Struktura kolumn w pliku:

1. **Pierwsza kolumna (wymagana):** Zawiera nazwę skryptu. VOSAN używa tej wartości jako nazwy tworzonego regionu.
2. **Ostatnia kolumna (wymagana):** Zawiera tekst kwestii dubbingowej.
3. **Kolumny środkowe (opcjonalne):** Mogą zawierać dowolne dane pomocnicze (np. nazwę pliku źródłowego lub oznaczenie postaci). VOSAN wyświetla je w tabeli oraz w panelu „Teraz nagrywasz”.

Plik może zawierać dwie kolumny (nazwa i tekst) lub więcej.

Przykład pliku z czterema kolumnami:

| Nazwa skryptu       | Plik źródłowy   | MC  | Tekst                          |
|---------------------|-----------------|-----|--------------------------------|
| DIA_Straznik_01_01  | Straznik.json   | Nie | Stój! Kto tam idzie?           |
| DIA_Bohater_03_01   | Bohater.json    | Tak | Coś tu nie gra, muszę uważać.  |

Kolumnę postaci VOSAN rozpoznaje po nagłówku (wielkość liter nie ma znaczenia): `plik źródłowy`, `plik zrodlowy`, `postać`, `postac`, `character`, `source file`, `speaker`, `postava`. Jeśli żaden nagłówek nie pasuje, kolumną postaci jest druga kolumna. Kolumna `MC` oznacza głównego bohatera wartościami `Tak`, `Yes`, `True`, `1` lub `Ano` (wielkość liter i spacje nie mają znaczenia). Każda inna wartość oznacza NPC.

Pierwszy wiersz pliku może zawierać nagłówki kolumn. Jeśli plik posiada nagłówek, zaznacz opcję „Pierwszy wiersz to nagłówek” w oknie VOSAN. Nazwy kolumn pojawią się jako etykiety w tabeli oraz w panelu „Teraz nagrywasz”.

## Instalacja

Wykonaj poniższe kroki na każdym komputerze, na którym uruchamiasz VOSAN.

> **Wymagana wersja programu REAPER:** funkcja „Wyrenderuj nagrania tej postaci” wymaga REAPERa **7.62 lub nowszego**. Ta wersja pozwala skryptowi zaznaczyć regiony. VOSAN otwiera wtedy okno renderowania z wartościami `Source: Master mix` oraz `Bounds: Selected regions`.
>
> Starszy REAPER nie ma tej funkcji. VOSAN używa wtedy zamiennika o nazwie Region Render Matrix. Wynik renderowania jest ten sam. Okno renderowania pokazuje wtedy wartość `Source: Region render matrix`. Pozostałe funkcje skryptu nie zależą od wersji programu.

### Krok 1: Zainstaluj wtyczkę ReaPack (Wymagane)
Aplikacja wymaga wtyczki ReaPack do instalacji i obsługi biblioteki ReaImGui.
1. Pobierz odpowiednią wersję wtyczki ReaPack ze strony [reapack.com](https://reapack.com).
2. Otwórz program REAPER.
3. Otwórz folder zasobów przez menu `Options` → `Show REAPER resource path in explorer/finder`.
4. Skopiuj pobrany plik wtyczki (np. `reaper_reapack-x86_64.dll`) do folderu `UserPlugins`.
5. Zrestartuj program REAPER.

### Krok 2: Zainstaluj bibliotekę ReaImGui przez ReaPack
1. W programie REAPER otwórz menu `Extensions` → `ReaPack` → `Browse packages`.
2. Wpisz `ReaImGui` w polu wyszukiwania.
3. Kliknij prawym przyciskiem myszy pakiet `ReaImGui: ReaScript binding for Dear ImGui` i wybierz `Install`.
4. Kliknij przycisk `Apply` w prawym dolnym rogu okna.
5. Zrestartuj program REAPER po zakończeniu instalacji.

### Krok 3: Zainstaluj skrypt VOSAN
1. Otwórz folder zasobów REAPERa (`Options` → `Show REAPER resource path in explorer/finder`).
2. Skopiuj cały folder `VOSAN` do podfolderu `Scripts`.

### Krok 4: Dodaj skrypt VOSAN do listy akcji
1. W programie REAPER otwórz menu `Actions` → `Show action list...` (lub naciśnij klawisz `?`).
2. Kliknij `New action` → `Load ReaScript...`.
3. Przejdź do folderu `Scripts/VOSAN` i wybierz plik `VOSAN.lua`.
4. (Opcjonalnie) Przypisz skrót klawiszowy do dodanej akcji `Script: VOSAN.lua`.

### Krok 5: Skonfiguruj opcje nagrywania (Krok obowiązkowy)
1. Otwórz okno preferencji: `Options` → `Preferences...` (skrót `Ctrl+P` lub `Cmd+,`).
2. Przejdź do zakładki `Audio` → `Recording`.
3. Odznacz opcję `Prompt to save/delete/rename new files: on stop`.
4. Kliknij `Apply`, a następnie `OK`.

> **Uwaga:** Ten krok jest obowiązkowy. Jeśli ta opcja jest włączona, REAPER wyświetli okno po każdym nagraniu. Okno blokuje skrypt VOSAN i uniemożliwia automatyczne tworzenie regionu.

### Krok 6: Tryb HiDPI (tylko gdy okno VOSAN się nie otwiera)
VOSAN działa w trybie HiDPI `Multimonitor aware (recommended)` oraz w trybie `Multimonitor aware v2 (experimental)`. Zwykle nie musisz nic zmieniać.

Wykonaj ten krok, gdy okno VOSAN się nie otwiera albo REAPER pokazuje błąd `Unsupported HiDPI mode`. Komunikat błędu wymienia tylko tryb v2. Tryb `Multimonitor aware (recommended)` też działa.

**A. Sprawdź tryb HiDPI w programie REAPER**

1. Otwórz okno preferencji: `Options` → `Preferences...` (skrót `Ctrl+P` lub `Cmd+,`).
2. Przejdź do zakładki `General`.
3. Kliknij przycisk `Advanced UI/system tweaks...`.
4. Ustaw pole `HiDPI mode` na `Multimonitor aware (recommended)`.
5. Kliknij `OK` w oknie ustawień zaawansowanych.
6. Kliknij `Apply`, a następnie `OK` w oknie preferencji.
7. Zrestartuj program REAPER.

**B. Sprawdź ustawienie zgodności w systemie Windows**

Nadpisanie skalowania DPI dla pliku `reaper.exe` może blokować okno VOSAN.

1. Zamknij program REAPER.
2. Kliknij prawym przyciskiem myszy plik `reaper.exe` i wybierz `Właściwości`. Domyślny folder programu to `C:\Program Files\REAPER (x64)`.
3. Przejdź do zakładki `Zgodność`.
4. Kliknij przycisk `Zmień ustawienia wysokiej rozdzielczości DPI`.
5. Odznacz opcję `Zastąp zachowanie skalowania przy wysokiej rozdzielczości DPI`.
6. Kliknij `OK` w obu oknach.
7. Uruchom program REAPER.

**C. Ostateczność: tryb v2**

> **Uwaga:** W trybie `Multimonitor aware v2 (experimental)` okna wtyczek audio mogą się źle skalować.

Jeśli części A i B nie pomogły, powtórz część A i ustaw pole `HiDPI mode` na `Multimonitor aware v2 (experimental)`.

### Aktualizacja skryptu do nowszej wersji

REAPER uruchamia kopię skryptu z folderu zasobów. Zmiana plików w innym folderze nie ma wpływu na działanie skryptu.

1. Skopiuj nowe pliki `.lua` do podfolderu `Scripts/VOSAN` w folderze zasobów REAPERa.
2. Zamknij okno VOSAN.
3. Uruchom akcję `Script: VOSAN.lua` ponownie.

> **Uwaga:** krok 3 jest obowiązkowy. REAPER trzyma wczytany skrypt w pamięci. Nowe pliki zaczynają działać dopiero po ponownym uruchomieniu akcji.

VOSAN nie wymaga innych zewnętrznych bibliotek. Parser CSV, parser XLSX oraz obsługa nagrywania działają w natywnym API REAPERa.

## Użycie

### Język interfejsu

VOSAN ma interfejs polski i angielski. Domyślny język to polski. Aby zmienić język:

1. Rozwiń sekcję „USTAWIENIA SESJI”.
2. Znajdź pole „Jezyk / Language:”.
3. Wybierz język z listy.

Zmiana działa od razu. VOSAN zapamiętuje wybór dla wszystkich projektów. Język ustala też nazwę folderu renderu (`Nagrania` / `Recordings`) i przedrostek regionu bez kwestii (`NIEPRZYPISANE_` / `UNASSIGNED_`).

### Podstawowa obsługa nagrywania

1. Uruchom akcję `Script: VOSAN.lua` z listy akcji. Otworzy się okno skryptu VOSAN.
2. Kliknij przycisk „Wczytaj plik (CSV / XLSX)...”. Wybierz plik ze skryptem dubbingowym.
3. Kliknij wiersz z kwestią do nagrania. Wiersz podświetli się na pomarańczowo.
4. Sprawdź treść w panelu „Teraz nagrywasz” na górze okna.
5. Rozpocznij nagrywanie w programie REAPER (przycisk Record lub klawisz R).
6. Zakończ nagrywanie w programie REAPER (przycisk Stop lub Spacja).
7. Skrypt VOSAN automatycznie wykryje koniec nagrania, utworzy region i nada mu nazwę wybranej kwestii.

Skrót `Ctrl+C` w oknie VOSAN kopiuje do schowka treść kwestii z panelu „Teraz nagrywasz”. Skrót działa, gdy okno VOSAN ma fokus i żadne pole tekstowe nie jest edytowane.

Skrót `Ctrl+S` w oknie VOSAN zapisuje projekt REAPERa. Skrót działa, gdy okno VOSAN ma fokus i żadne pole tekstowe nie jest edytowane. Podczas nagrywania VOSAN nie zapisuje projektu i pokazuje komunikat.

### Okno dla aktora (kabina)

Okno dla aktora pokazuje tylko kwestię do nagrania, dużą czcionką. Użyj go, gdy aktor czyta kwestie w kabinie na osobnym monitorze.

1. W panelu „Teraz nagrywasz” kliknij przycisk „Okno dla aktora” (prawy dolny róg panelu, obok skrótów klawiszowych). Otworzy się drugie okno.
2. Przeciągnij to okno na monitor w kabinie i ustaw jego rozmiar.
3. Kliknij okno VOSAN. Skróty klawiszowe działają tylko wtedy, gdy okno VOSAN ma fokus.

Okno dla aktora pokazuje:

- treść wybranej kwestii. Rozmiar czcionki dopasowuje się do rozmiaru okna.
- nazwę postaci (lewy górny róg).
- postęp nagrywania (prawy górny róg): zielony pasek, liczbę nagranych kwestii i procent.
- cienką czerwoną ramkę i napis „REC” na środku górnego paska, gdy REAPER nagrywa.

Treść zmienia się razem z wyborem w VOSAN: po kliknięciu wiersza, po auto-przejściu, po `Ctrl+Z` i `Ctrl+W`. Panel „Teraz nagrywasz” w oknie VOSAN zostaje bez zmian.

Aby zamknąć okno dla aktora, kliknij „Zamknij okno aktora” albo krzyżyk okna. VOSAN pamięta, czy okno było otwarte. Przy następnym uruchomieniu otworzy je w tym samym miejscu.

### Cofanie kwestii i przypisanie itemu

Oba skróty działają, gdy okno VOSAN ma fokus i żadne pole tekstowe nie jest edytowane.

**`Ctrl+Z` — cofnij kwestię.** VOSAN usuwa region kwestii i ustawia na niej wybór. Nagrany item zostaje na osi czasu. Skrót możesz nacisnąć wiele razy z rzędu.

- Jeśli wybrana kwestia ma region, VOSAN usuwa ten region. Wybór zostaje na miejscu.
- W innym przypadku VOSAN szuka w górę listy najbliższej kwestii z regionem. Kwestie bez regionu i kwestie drugiej postaci są pomijane.
- Komunikat w panelu „Teraz nagrywasz” podaje nazwę usuniętego regionu.

**`Ctrl+W` — przypisz zaznaczony item.** Użyj tego skrótu, gdy cofnąłeś o jedną kwestię za dużo.

1. Kliknij w tabeli kwestię, do której należy nagranie.
2. Zaznacz jeden item na osi czasu REAPERa.
3. Kliknij panel „Teraz nagrywasz” albo pasek tytułu okna VOSAN. Nie klikaj wiersza tabeli, bo zmienisz wybraną kwestię.
4. Naciśnij `Ctrl+W`.

VOSAN tworzy region wokół itemu i nadaje mu nazwę wybranej kwestii. Dalej działa tak samo jak po nagraniu: przechodzi do następnej kwestii i przesuwa kursor o „Odstęp po nagraniu”. Jeśli zaznaczysz zero itemów albo więcej niż jeden, VOSAN nie zrobi nic i pokaże komunikat.

> **Uwaga:**
> - Przy włączonej opcji „Pomijaj kwestie już nagrane” `Ctrl+Z` może cofnąć kwestię z wcześniejszej sesji. Przykład: kwestie 2 i 3 są już nagrane, nagrywasz kwestię 1, wybór przechodzi na kwestię 4. `Ctrl+Z` cofnie wtedy kwestię 3. Sprawdź nazwę w komunikacie.
> - Drugie `Ctrl+W` bez zmiany zaznaczenia przypisze ten sam item do następnej kwestii. Cofnij to skrótem `Ctrl+Z`.
> - Kwestie o tej samej nazwie skryptu mają wspólny region. `Ctrl+Z` cofa je razem.

### Funkcje automatyzacji

- **Auto-przejście:** Jeśli opcja „Auto-przejście do następnej kwestii po nagraniu” jest zaznaczona (ustawienie domyślne), VOSAN automatycznie zaznaczy kolejną kwestię z listy.
- **Pomijanie nagranych:** Jeśli opcja „Pomijaj kwestie już nagrane” jest zaznaczona (ustawienie domyślne), auto-przejście omija kwestie, które mają już region — dogrywka przerwanej sesji nie zatrzymuje się na tym, co jest zrobione. Wiersze nagrane zostają widoczne na liście: powtórkę robisz ręcznym kliknięciem. Ta sama zasada obowiązuje przy zmianie postaci — wybór ląduje na pierwszej kwestii jeszcze nienagranej.
- **Automatyczne przesuwanie kursora:** Jeśli opcja „Przesuń kursor na koniec nagrania automatycznie” jest zaznaczona (ustawienie domyślne), VOSAN przesunie kursor edycji za nagrany obiekt. Pole „Odstęp po nagraniu (s)” określa odległość kursora od końca nagrania (domyślnie 0.5 s).

### Powtórka nagrania (Retake)

Aby nagrać kwestię ponownie:
1. Zaznacz tę samą kwestię na liście.
2. Nagraj nowe ujęcie.
3. VOSAN usunie poprzedni region o tej samej nazwie i utworzy nowy region w miejscu nowego nagrania.

W projekcie zawsze pozostaje tylko jedna, najnowsza wersja danej kwestii.

Oznaczenia kolorów w tabeli:
- **Pomarańczowy:** Aktualnie wybrana kwestia.
- **Zielony:** Kwestia z nagranym regionem.
- **Niebieski:** Kwestia wybranej postaci oczekująca na nagranie.
- **Szary:** Kwestia drugiej postaci (kontekst rozmowy).

### Kwestie głównego bohatera (MC) i filtrowanie postaci

Skrypt VOSAN automatycznie wykrywa tryb wielu postaci, jeśli plik zawiera kolumnę określającą postać (np. `plik źródłowy`, `plik zrodlowy`, `postac`, `character`).

- Możesz zawęzić listę i widok do konkretnej postaci. Wybierz postać z rozwijanej listy **Postać (Plik źródłowy)**.
- VOSAN podświetli kwestie tej postaci na niebiesko. Kwestie innych postaci pozostaną szare. Służą one jako kontekst.

Dodatkowo, jeśli plik zawiera kolumnę `MC` (wartości `Tak` lub `Nie`, patrz „Format pliku wejściowego”), skrypt zapyta Cię „Czy nagrywamy głównego bohatera (MC)?”.
- Opcje te nie wykluczają się. Możesz filtrować po nazwie pliku źródłowego (postaci) i dodatkowo zdecydować, czy jesteś MC, czy NPC.

### Ukrywanie kolumn

Możesz dostosować widok tabeli w oknie VOSAN:
1. Rozwiń sekcję „Pokaż kolumny”.
2. Odznacz checkbox obok nazwy kolumny środkowej, aby ją ukryć.

Kolumny z nazwą skryptu oraz tekstem kwestii są widoczne zawsze.

### Brak wybranej kwestii

Jeśli nagrywanie zakończy się bez wybranej kwestii w tabeli:
1. VOSAN utworzy region z nazwą tymczasową `NIEPRZYPISANE_<data>_<godzina>`.
2. Okno skryptu wyświetli czerwony komunikat ostrzegawczy.
3. Zmień nazwę utworzonego regionu ręcznie w programie REAPER.

## Eksport plików audio i renderowanie

VOSAN przygotowuje render wsadowy kwestii wybranej postaci. Skrypt ustawia te parametry samodzielnie:

- ścieżka zapisu: Pulpit, folder `Nagrania/Nazwa_Postaci`,
- wzorzec nazwy pliku: `$region`,
- zakres renderowania: tylko nagrane kwestie wybranej postaci,
- częstotliwość próbkowania: `48000` Hz,
- liczba kanałów: `Mono`,
- dodawanie gotowych plików do projektu: wyłączone.

VOSAN nie zmienia formatu pliku. VOSAN nie zmienia opcji `Normalize/Limit`. Te ustawienia należą do Ciebie. Ustaw je raz ręcznie.

### Ustaw format pliku jako domyślny (Krok jednorazowy)

1. Otwórz menu `File` → `Render...`.
2. Ustaw opcję `Resample mode` na `r8brain free`.
3. Odznacz opcję `Normalize/Limit`.
4. W sekcji `Output format` ustaw opcję `Format` na `WAV`.
5. Ustaw opcję `WAV bit depth` na `24 bit PCM`.
6. Kliknij przycisk `Save changes and close` (Zapisz zmiany i zamknij okno renderowania).
7. Otwórz menu `File` → `Project settings...`.
8. Kliknij przycisk `Save as default project settings`.
9. Kliknij przycisk `OK`.

### Szybki eksport z VOSAN (Zalecane)

Użyj tej metody, gdy Twój plik skryptu ma kolumnę postaci (np. `plik źródłowy`).

1. Wybierz postać z rozwijanej listy `Postać (Plik źródłowy)` w oknie VOSAN.
2. Nagraj kwestie tej postaci.
3. Kliknij przycisk `Wyrenderuj nagrania tej postaci`.
4. Sprawdź pole `Source` w oknie `Render to File`. Pole ma wartość `Master mix`.
5. Sprawdź pole `Bounds`. Pole ma wartość `Selected regions`.
6. Kliknij przycisk `Render N files...`.

VOSAN otwiera okno renderowania automatycznie. Skrypt pokazuje też podsumowanie w swoim oknie. Podsumowanie podaje liczbę kwestii, folder docelowy oraz użyty tryb.

Pliki otrzymują nazwy z pierwszej kolumny arkusza.

W REAPERze starszym niż 7.62 pole `Source` ma wartość `Region render matrix`. To jest prawidłowe. Wynik renderowania jest ten sam.

> **Uwaga:** VOSAN nie otwiera okna renderowania, gdy wybrana postać nie ma nagranej kwestii. Skrypt pokazuje ostrzeżenie. To zabezpieczenie jest celowe. REAPER przy pustym wyborze renderuje wszystkie regiony projektu.

### Ręczny eksport (Dla plików bez postaci)

Użyj tej metody, gdy Twój arkusz nie ma kolumny postaci.

1. Otwórz menu `File` → `Render...`.
2. Ustaw pole `Source` na `Master mix`.
3. Ustaw pole `Bounds` na `All project regions`.
4. Wpisz `$region` w polu `File name`.
5. Kliknij przycisk `Render N files...`.

## Ograniczenia skryptu

- **Tryb nagrywania:** VOSAN obsługuje standardowy tryb nagrywania (nowy obiekt na ścieżce). Skrypt nie obsługuje trybu nakładania ujęć (tzw. tryb *tape* / wiele ujęć w jednym obiekcie).
- **Wydajność XLSX:** Import dużych plików XLSX może trwać kilkanaście sekund z powodu dekompresji w języku Lua. Dla plików zawierających wiele tysięcy wierszy użyj formatu CSV.
- **Filtrowanie tekstu:** Wyszukiwarka ignoruje wielkość liter tylko dla znaków z alfabetu łacińskiego (ASCII). Wyszukiwanie polskich znaków diakrytycznych rozróżnia wielkość liter.
- **Długość regionu:** VOSAN tworzy region o długości dokładnie równej nagranemu obiektowi audio. Skrypt nie dodaje automatycznie marginesu ciszy przed obiektem ani po obiekcie.
