-- vosan_i18n.lua
-- Teksty interfejsu w dwoch jezykach (pl, en). Czysty Lua: modul nie wola
-- ReaImGui i dziala takze przed sprawdzeniem, czy ReaImGui jest zainstalowane
-- (VOSAN.lua) oraz w testach bez REAPERa.
--
-- Uzycie: local T = require("vosan_i18n").T ; T("klucz", arg1, ...)
-- Argumenty ida przez string.format, wiec szablon uzywa %s / %d.
-- Brak klucza w biezacym jezyku -> tekst polski; brak i tam -> sam klucz.
-- Program nigdy nie przerywa pracy z powodu brakujacego tlumaczenia.
--
-- Jezyk jest zapisany w ExtState (VOSAN/lang), wspolnym dla wszystkich
-- projektow. Domyslny jezyk to polski.

local M = {}

local EXT_SECTION = "VOSAN"
local EXT_KEY = "lang"
local DEFAULT_LANG = "pl"

-- Kolejnosc = kolejnosc w przelaczniku jezyka.
M.LANGUAGES = {
  { code = "pl", name = "Polski" },
  { code = "en", name = "English" },
}

local STRINGS = {}

STRINGS.pl = {
  -- VOSAN.lua: okna bledow
  ["boot.no_imgui.title"] = "VOSAN - brakujaca wtyczka",
  ["boot.no_imgui.body"] =
    "Ten skrypt wymaga wtyczki ReaImGui.\n\n" ..
    "Zainstaluj ja przez: Extensions > ReaPack > Browse packages,\n" ..
    "wpisz \"ReaImGui\", zainstaluj pakiet \"ReaImGui: ReaScript binding for Dear ImGui\",\n" ..
    "a nastepnie zrestartuj REAPER i uruchom skrypt ponownie.\n\n" ..
    "Jesli w menu Extensions nie ma ReaPack, zainstaluj go najpierw z reapack.com.",
  ["boot.console.recorder"] = "VOSAN blad (recorder): %s\n",
  ["boot.rec_stopped.title"] = "VOSAN - watcher nagrywania zatrzymany",
  ["boot.rec_stopped.body"] =
    "VOSAN zatrzymal watcher nagrywania po %d" ..
    " kolejnych bledach.\n\nOstatni blad:\n%s",
  ["boot.console.ui"] = "VOSAN blad (ui): %s\n",
  ["boot.ui_stopped.title"] = "VOSAN - okno zatrzymane",
  ["boot.ui_stopped.body"] =
    "VOSAN nie moze narysowac okna i zostal zatrzymany, zeby nie pokazywac\n" ..
    "tego samego bledu w kolko.\n\n" ..
    "Ostatni blad:\n%s\n\n" ..
    "Najczestsza przyczyna: niezgodnosc silnika graficznego ReaImGui z\n" ..
    "ustawieniami HiDPI. Sprobuj po kolei:\n" ..
    "  - Preferences > General > Advanced UI/system tweaks >\n" ..
    "    ustaw tryb HiDPI na \"Multimonitor aware (recommended)\",\n" ..
    "  - wylacz nadpisanie skalowania DPI we wlasciwosciach pliku\n" ..
    "    reaper.exe w systemie Windows (zakladka Zgodnosc),\n" ..
    "  - jesli to nie pomoze: tryb HiDPI \"Multimonitor aware v2\",\n" ..
    "  - albo Preferences > Plug-ins > ReaImGui > wybierz inny renderer.\n" ..
    "Po zmianie ustawien zrestartuj REAPER i uruchom VOSAN ponownie.",
  ["boot.console.prompter"] = "VOSAN blad (okno dla aktora): %s\n",

  -- Wczytywanie plikow (vosan_ui, vosan_csv, vosan_xlsx)
  ["load.bad_ext"] = "Nieobslugiwane rozszerzenie pliku: .%s (obslugiwane: .csv, .xlsx)",
  ["load.failed"] = "Nie udalo sie wczytac pliku.",
  ["load.cannot_open"] = "Nie mozna otworzyc pliku: %s",
  ["load.empty"] = "Plik jest pusty.",
  ["load.csv_parse"] = "Blad parsowania CSV: %s",
  ["load.zip_too_small"] = "Plik jest za maly, zeby byl poprawnym archiwum ZIP.",
  ["load.zip_no_eocd"] = "Nie znaleziono struktury End Of Central Directory - plik nie wyglada na poprawny .xlsx.",
  ["load.zip_bad_offset"] = "Uszkodzony wpis ZIP (bledny offset lokalnego naglowka).",
  ["load.zip_inflate"] = "Blad dekompresji wpisu ZIP: %s",
  ["load.zip_method"] = "Nieobslugiwana metoda kompresji w pliku xlsx: %s",
  ["load.xlsx_read"] = "Blad odczytu pliku xlsx: %s",
  ["load.xlsx_no_rows"] = "Nie znaleziono zadnych wierszy w zadnym arkuszu pliku xlsx.",
  ["deflate.bad_huffman"] = "nieprawidlowy kod Huffmana - strumien DEFLATE jest uszkodzony",
  ["deflate.bad_code_length"] = "nieprawidlowy symbol dlugosci kodu w bloku DEFLATE",
  ["deflate.bad_length"] = "nieprawidlowy symbol dlugosci: %s",
  ["deflate.bad_distance"] = "nieprawidlowy symbol odleglosci: %s",
  ["deflate.bad_backref"] = "nieprawidlowa odleglosc wsteczna w strumieniu DEFLATE",
  ["deflate.bad_btype"] = "nieobslugiwany typ bloku DEFLATE (btype=3)",

  -- Pasek gorny
  ["file.load_btn"] = "Wczytaj plik (CSV / XLSX)...",
  ["file.dialog_title"] = "Wybierz plik ze skryptem dubbingowym",
  ["file.none"] = "Nie wczytano pliku",
  ["file.recorded"] = "Nagrano",
  ["file.of_total"] = "(z %d w pliku)",
  ["file.load_last_btn"] = "Wczytaj ostatnio uzywany plik z tego projektu",

  -- Komunikaty
  ["msg.load_error"] = "Blad wczytywania: %s",
  ["msg.duplicates"] = "Uwaga: %d powtarzajacych sie nazw skryptow w pliku (retake zastapi region, wiec kolejne wystapienia nadpisza poprzednie).",
  ["msg.ok_got_it"] = "OK, rozumiem",
  ["msg.ok"] = "OK",

  -- Panel "Teraz nagrywasz"
  ["now.title"] = "TERAZ NAGRYWASZ",
  ["now.already_recorded"] = "[ JUZ NAGRANA - ponowne nagranie zastapi region ]",
  ["now.to_record"] = "[ DO NAGRANIA ]",
  ["now.no_text"] = "(brak tresci)",
  ["now.region"] = "Region:",
  ["now.no_name"] = "(BRAK NAZWY!)",
  ["now.other_character"] = "Uwaga: ta kwestia nalezy do drugiej postaci w arkuszu (kontekst rozmowy), nie do aktualnie nagrywanej.",
  ["now.nothing_selected"] = "Brak wybranej kwestii - kliknij wiersz w tabeli ponizej.",
  ["now.hint"] =
    "Ctrl+R: nagraj  |  Spacja: stop  |  Ctrl+C: kopiuj kwestie  |  " ..
    "Ctrl+Z: cofnij kwestie (usun region)  |  Ctrl+W: przypisz zaznaczony item  |  " ..
    "Ctrl+S: zapisz projekt",
  ["now.prompter_open"] = "Okno dla aktora",
  ["now.prompter_close"] = "Zamknij okno aktora",

  -- Ustawienia sesji
  ["set.header"] = "USTAWIENIA SESJI",
  ["set.auto_advance"] = "Auto-przejscie do nastepnej kwestii",
  ["set.skip_recorded"] = "Pomijaj kwestie juz nagrane",
  ["set.skip_header"] = "Pierwszy wiersz to naglowek",
  ["set.move_cursor"] = "Przesun kursor po nagraniu",
  ["set.gap"] = "Odstep",
  ["set.seconds"] = "sekundy",
  ["set.recording"] = "Nagrywam:",
  ["set.show_columns"] = "Pokaz kolumny:",
  -- Etykieta przelacznika jezyka jest dwujezyczna celowo: osoba, ktora nie
  -- zna biezacego jezyka, musi ja znalezc.
  ["set.language"] = "Jezyk / Language:",

  -- Render
  ["render.btn"] = "Wyrenderuj nagrania tej postaci",
  ["render.nothing"] = "Postac '%s' nie ma jeszcze nagranych kwestii - nie ma czego renderowac.",
  ["render.prepared"] = "Przygotowano render %d kwestii postaci '%s' do folderu:\n%s\n%s",
  ["render.mode_selection"] = "W oknie renderu: Source = Master mix, Bounds = Selected regions.",
  ["render.mode_matrix"] =
    "Ta wersja REAPERa nie pozwala zaznaczyc regionow ze skryptu " ..
    "(potrzebna 7.62 lub nowsza) - VOSAN uzyl Region Render Matrix. " ..
    "W oknie renderu: Source = Region render matrix.",
  -- Nazwa folderu na Pulpicie. Zmienia sie z jezykiem interfejsu.
  ["render.folder"] = "Nagrania",

  -- Pasek roboczy i tabela
  ["filter.search"] = "Szukaj:",
  ["filter.character"] = "Postac:",
  ["filter.all_characters"] = "Wszystkie",
  ["legend.selected"] = "wybrana",
  ["legend.recorded"] = "nagrana",
  ["legend.to_record"] = "do nagrania",
  ["legend.context"] = "kontekst",
  ["table.empty"] = "Wczytaj plik CSV lub XLSX, zeby zobaczyc liste kwestii.",
  ["table.col_name"] = "Nazwa skryptu",
  ["table.col_text"] = "Tresc kwestii",
  ["table.no_name"] = "(brak nazwy)",
  ["table.column_n"] = "Kolumna %d",

  -- Skroty klawiszowe
  ["key.copied"] = "Skopiowano kwestie do schowka.",
  ["key.nothing_to_copy"] = "Brak tresci do skopiowania.",
  ["key.save_while_rec"] = "Zatrzymaj nagrywanie przed zapisem projektu.",
  ["key.saved"] = "Zapisano projekt.",

  -- vosan_take: nagranie, Ctrl+W, Ctrl+Z
  -- Przedrostek nazwy regionu bez przypisanej kwestii. Trafia do nazw plikow.
  ["take.unassigned_prefix"] = "NIEPRZYPISANE_",
  ["take.no_script_name"] = "Wybrana kwestia nie ma nazwy skryptu - region nazwano '%s'. Popraw nazwe regionu recznie w REAPERze.",
  ["take.no_line_selected"] = "Nie wybrano zadnej kwestii przed nagraniem - region nazwano '%s'. Zaznacz wlasciwy wiersz i popraw nazwe regionu recznie.",
  ["take.assign_while_rec"] = "Nie mozna przypisac itemu w trakcie nagrywania.",
  ["take.assign_no_line"] = "Brak wybranej kwestii - kliknij wiersz w tabeli.",
  ["take.assign_no_name"] = "Wybrana kwestia nie ma nazwy skryptu.",
  ["take.assign_select_one"] = "Zaznacz jeden item na timeline'ie.",
  ["take.assign_too_many"] = "Zaznaczono %d itemy - zaznacz dokladnie jeden.",
  ["take.assigned"] = "Przypisano item do kwestii: %s",
  ["take.undo_while_rec"] = "Nie mozna cofnac kwestii w trakcie nagrywania.",
  ["take.undo_nothing"] = "Brak nagranej kwestii do cofniecia.",
  ["take.undone"] = "Cofnieto kwestie (usunieto region): %s",

  -- vosan_regions: wpisy w historii cofania REAPERa
  ["undo.region"] = "VOSAN: region '%s'",
  ["undo.delete_region"] = "VOSAN: usun region '%s'",

  -- Okno dla aktora
  ["prompter.title"] = "VOSAN - Okno dla aktora",
}

STRINGS.en = {
  ["boot.no_imgui.title"] = "VOSAN - missing extension",
  ["boot.no_imgui.body"] =
    "This script needs the ReaImGui extension.\n\n" ..
    "To install it: Extensions > ReaPack > Browse packages,\n" ..
    "type \"ReaImGui\", install the package \"ReaImGui: ReaScript binding for Dear ImGui\",\n" ..
    "then restart REAPER and start the script again.\n\n" ..
    "If the Extensions menu has no ReaPack, install ReaPack first from reapack.com.",
  ["boot.console.recorder"] = "VOSAN error (recorder): %s\n",
  ["boot.rec_stopped.title"] = "VOSAN - recording watcher stopped",
  ["boot.rec_stopped.body"] =
    "VOSAN stopped the recording watcher after %d" ..
    " errors in sequence.\n\nLast error:\n%s",
  ["boot.console.ui"] = "VOSAN error (ui): %s\n",
  ["boot.ui_stopped.title"] = "VOSAN - window stopped",
  ["boot.ui_stopped.body"] =
    "VOSAN cannot draw its window. VOSAN stopped so that it does not show\n" ..
    "the same error again and again.\n\n" ..
    "Last error:\n%s\n\n" ..
    "Usual cause: the ReaImGui graphics engine does not agree with the\n" ..
    "HiDPI settings. Try these steps in sequence:\n" ..
    "  - Preferences > General > Advanced UI/system tweaks >\n" ..
    "    set HiDPI mode to \"Multimonitor aware (recommended)\",\n" ..
    "  - turn off the DPI scaling override in the Windows properties\n" ..
    "    of reaper.exe (Compatibility tab),\n" ..
    "  - if this does not help: HiDPI mode \"Multimonitor aware v2\",\n" ..
    "  - or Preferences > Plug-ins > ReaImGui > select a different renderer.\n" ..
    "After you change the settings, restart REAPER and start VOSAN again.",
  ["boot.console.prompter"] = "VOSAN error (actor window): %s\n",

  ["load.bad_ext"] = "File extension .%s is not supported (supported: .csv, .xlsx)",
  ["load.failed"] = "VOSAN cannot load the file.",
  ["load.cannot_open"] = "VOSAN cannot open the file: %s",
  ["load.empty"] = "The file is empty.",
  ["load.csv_parse"] = "CSV parse error: %s",
  ["load.zip_too_small"] = "The file is too small to be a valid ZIP archive.",
  ["load.zip_no_eocd"] = "No End Of Central Directory record - the file is not a valid .xlsx.",
  ["load.zip_bad_offset"] = "Damaged ZIP entry (incorrect local header offset).",
  ["load.zip_inflate"] = "ZIP entry decompression error: %s",
  ["load.zip_method"] = "The xlsx file uses a compression method that is not supported: %s",
  ["load.xlsx_read"] = "xlsx read error: %s",
  ["load.xlsx_no_rows"] = "No rows found in the sheets of the xlsx file.",
  ["deflate.bad_huffman"] = "incorrect Huffman code - the DEFLATE stream is damaged",
  ["deflate.bad_code_length"] = "incorrect code length symbol in a DEFLATE block",
  ["deflate.bad_length"] = "incorrect length symbol: %s",
  ["deflate.bad_distance"] = "incorrect distance symbol: %s",
  ["deflate.bad_backref"] = "incorrect back-reference distance in the DEFLATE stream",
  ["deflate.bad_btype"] = "DEFLATE block type is not supported (btype=3)",

  ["file.load_btn"] = "Load file (CSV / XLSX)...",
  ["file.dialog_title"] = "Select the dubbing script file",
  ["file.none"] = "No file loaded",
  ["file.recorded"] = "Recorded",
  ["file.of_total"] = "(of %d in file)",
  ["file.load_last_btn"] = "Load the last file used in this project",

  ["msg.load_error"] = "Load error: %s",
  ["msg.duplicates"] = "Caution: %d script names occur more than once in the file (a retake replaces the region, so each next occurrence overwrites the previous one).",
  ["msg.ok_got_it"] = "OK, got it",
  ["msg.ok"] = "OK",

  ["now.title"] = "NOW RECORDING",
  ["now.already_recorded"] = "[ ALREADY RECORDED - a new take replaces the region ]",
  ["now.to_record"] = "[ TO RECORD ]",
  ["now.no_text"] = "(no text)",
  ["now.region"] = "Region:",
  ["now.no_name"] = "(NO NAME!)",
  ["now.other_character"] = "Caution: this line belongs to the other character in the sheet (dialogue context), not to the character you record now.",
  ["now.nothing_selected"] = "No line selected - click a row in the table below.",
  ["now.hint"] =
    "Ctrl+R: record  |  Space: stop  |  Ctrl+C: copy line  |  " ..
    "Ctrl+Z: undo line (delete region)  |  Ctrl+W: assign selected item  |  " ..
    "Ctrl+S: save project",
  ["now.prompter_open"] = "Actor window",
  ["now.prompter_close"] = "Close actor window",

  ["set.header"] = "SESSION SETTINGS",
  ["set.auto_advance"] = "Go to next line automatically",
  ["set.skip_recorded"] = "Skip lines already recorded",
  ["set.skip_header"] = "First row is a header",
  ["set.move_cursor"] = "Move cursor after recording",
  ["set.gap"] = "Gap",
  ["set.seconds"] = "seconds",
  ["set.recording"] = "Recording:",
  ["set.show_columns"] = "Show columns:",
  ["set.language"] = "Jezyk / Language:",

  ["render.btn"] = "Render this character's takes",
  ["render.nothing"] = "Character '%s' has no recorded lines yet - there is nothing to render.",
  ["render.prepared"] = "Render is ready: %d lines of character '%s' to folder:\n%s\n%s",
  ["render.mode_selection"] = "In the render window: Source = Master mix, Bounds = Selected regions.",
  ["render.mode_matrix"] =
    "This REAPER version cannot select regions from a script " ..
    "(7.62 or newer is necessary) - VOSAN used the Region Render Matrix. " ..
    "In the render window: Source = Region render matrix.",
  ["render.folder"] = "Recordings",

  ["filter.search"] = "Search:",
  ["filter.character"] = "Character:",
  ["filter.all_characters"] = "All",
  ["legend.selected"] = "selected",
  ["legend.recorded"] = "recorded",
  ["legend.to_record"] = "to record",
  ["legend.context"] = "context",
  ["table.empty"] = "Load a CSV or XLSX file to see the list of lines.",
  ["table.col_name"] = "Script name",
  ["table.col_text"] = "Line text",
  ["table.no_name"] = "(no name)",
  ["table.column_n"] = "Column %d",

  ["key.copied"] = "Line copied to the clipboard.",
  ["key.nothing_to_copy"] = "No text to copy.",
  ["key.save_while_rec"] = "Stop the recording before you save the project.",
  ["key.saved"] = "Project saved.",

  ["take.unassigned_prefix"] = "UNASSIGNED_",
  ["take.no_script_name"] = "The selected line has no script name - the region name is '%s'. Correct the region name manually in REAPER.",
  ["take.no_line_selected"] = "No line was selected before the recording - the region name is '%s'. Select the correct row and correct the region name manually.",
  ["take.assign_while_rec"] = "You cannot assign an item during recording.",
  ["take.assign_no_line"] = "No line selected - click a row in the table.",
  ["take.assign_no_name"] = "The selected line has no script name.",
  ["take.assign_select_one"] = "Select one item on the timeline.",
  ["take.assign_too_many"] = "%d items are selected - select exactly one.",
  ["take.assigned"] = "Item assigned to line: %s",
  ["take.undo_while_rec"] = "You cannot undo a line during recording.",
  ["take.undo_nothing"] = "No recorded line to undo.",
  ["take.undone"] = "Line undone (region deleted): %s",

  ["undo.region"] = "VOSAN: region '%s'",
  ["undo.delete_region"] = "VOSAN: delete region '%s'",

  ["prompter.title"] = "VOSAN - Actor window",
}

M._STRINGS = STRINGS -- dla testow (parzystosc kluczy i znacznikow %)

local current = DEFAULT_LANG

local function is_supported(code)
  return code ~= nil and STRINGS[code] ~= nil
end

--- Czyta zapisany jezyk z ExtState. Bez REAPERa (testy) zostaje domyslny.
function M.init()
  if type(reaper) == "table" and type(reaper.GetExtState) == "function" then
    local saved = reaper.GetExtState(EXT_SECTION, EXT_KEY)
    if is_supported(saved) then current = saved end
  end
end

function M.get_lang()
  return current
end

--- Ustawia jezyk i zapisuje go na stale. Nieznany kod jest ignorowany.
function M.set_lang(code)
  if not is_supported(code) then return end
  current = code
  if type(reaper) == "table" and type(reaper.SetExtState) == "function" then
    reaper.SetExtState(EXT_SECTION, EXT_KEY, code, true)
  end
end

--- Tekst dla klucza w biezacym jezyku, sformatowany argumentami.
function M.T(key, ...)
  local s = STRINGS[current][key] or STRINGS[DEFAULT_LANG][key] or key
  if select("#", ...) > 0 then
    local ok, out = pcall(string.format, s, ...)
    if ok then return out end
  end
  return s
end

M.init()

return M
