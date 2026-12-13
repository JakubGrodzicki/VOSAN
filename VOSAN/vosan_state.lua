-- vosan_state.lua
-- Model danych sesji. Format pliku jest DYNAMICZNY co do liczby kolumn:
--   - pierwsza kolumna jest ZAWSZE nazwa skryptu (nazwa regionu),
--   - ostatnia kolumna jest ZAWSZE tresc kwestii,
--   - wszystko pomiedzy to dowolna liczba kolumn "wizualnych" dla aktora
--     (np. plik zrodlowy, flaga glownej postaci) - VOSAN nie nadaje im
--     zadnego stalego znaczenia, tylko wyswietla je pod etykietami z wiersza
--     naglowka (albo generycznymi "Kolumna N", jesli naglowka nie ma).
-- Status "nagrane" jest wyliczany na zywo z listy regionow projektu (patrz
-- refresh_recorded_status) - nie jest tu trzymany jako osobny stan.

local scroll = require("vosan_scroll")
local T = require("vosan_i18n").T

local M = {}

-- Wartosc "wszystkie postacie" w state.current_character. To wewnetrzny
-- znacznik, nie napis: napis zalezy od jezyka (patrz character_label), a
-- postac w arkuszu moze nazywac sie "Wszystkie" albo "All". Bajt \1 nie
-- wystepuje w tresci komorek.
M.ALL_CHARACTERS = "\1all"

--- Napis dla wartosci z listy postaci (znacznik ALL_CHARACTERS -> tekst
--- w biezacym jezyku, kazda inna wartosc bez zmian).
function M.character_label(name)
  if name == M.ALL_CHARACTERS then return T("filter.all_characters") end
  return name
end

local INVALID_FS_CHARS = '[\\/:%*%?"<>|]'

function M.sanitize_name(name)
  name = name or ""
  name = name:gsub(INVALID_FS_CHARS, "_")
  name = name:gsub("^%s+", ""):gsub("%s+$", "")
  return name
end

--- Nazwa postaci bez rozszerzenia pliku. Wartosci kolumny "plik zrodlowy" to
--- nazwy plikow (np. "Adam.d.json", "Adam.json"), wiec obcinamy wszystko od
--- PIERWSZEJ kropki. Gdy po obcieciu nic nie zostaje (nazwa zaczyna sie od
--- kropki), zwracamy oryginal. Uzywane przy folderze renderu i w oknie suflera
--- - filtry i regiony dalej uzywaja pelnej wartosci z arkusza.
function M.character_base_name(character)
  local base = tostring(character or ""):match("^([^.]*)")
  if base == nil or base == "" then return character end
  return base
end

local function trim(s)
  return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

-- Nazwa kolumny (w naglowku), ktora wlacza rozroznianie glownego bohatera
-- (MC) od pozostalych postaci w arkuszu. Dopasowanie bez wzgledu na
-- wielkosc liter. Jesli plik nie ma takiej kolumny, cala funkcja
-- MC/NPC jest wylaczona i VOSAN dziala jak dotychczas (bez rozroznienia).
local MC_COLUMN_LABEL = "mc"
-- Wartosci kolumny MC (male litery), ktore oznaczaja glownego bohatera.
-- Kazda inna wartosc oznacza NPC. Reguly odczytu arkusza nie zaleza od
-- jezyka interfejsu.
local MC_TRUE_VALUES = { ["tak"] = true, ["yes"] = true, ["true"] = true, ["1"] = true, ["ano"] = true }

-- Naglowki (male litery), ktore wskazuja kolumne postaci.
local CHARACTER_COLUMN_LABELS = {
  ["plik źródłowy"] = true, ["plik zrodlowy"] = true, ["postac"] = true, ["postać"] = true,
  ["character"] = true, ["source file"] = true, ["speaker"] = true, ["postava"] = true,
}

function M.new()
  return {
    rows = {},
    extra_labels = {},       -- etykiety kolumn "srodkowych" (miedzy nazwa skryptu a trescia)
    hidden_columns = {},      -- {[etykieta]=true} - kolumny srodkowe ukryte na zyczenie realizatora
                               -- (celowo NIE resetowane przy wczytaniu pliku - wybor ma przetrwac przeladowanie)
    mc_column_index = nil,    -- indeks w row.extras kolumny "MC", albo nil gdy plik jej nie ma
    recording_mc = false,     -- false = nagrywamy NPC (MC="Nie"), true = nagrywamy MC (MC="Tak")
    character_col_index = nil, -- indeks w row.extras kolumny "plik zrodlowy"
    available_characters = {}, -- lista unikalnych postaci z kolumny character_col_index (ALL_CHARACTERS zawsze na poczatku)
    current_character = M.ALL_CHARACTERS, -- nazwa wybranej postaci lub M.ALL_CHARACTERS
    raw_rows = nil,           -- ostatnio sparsowana surowa siatka (do przeladowania przy zmianie skip_header)
    filter_text = "",
    filtered = {},
    selected = nil,
    loaded_file = nil,
    load_error = nil,
    last_file_suggestion = nil,
    skip_header = true,
    auto_advance = true,
    skip_recorded = true,    -- auto-przejscie omija kwestie, ktore maja juz region
    auto_move_cursor = true, -- po nagraniu przesun kursor edycji na koniec itemu + post_record_gap
    post_record_gap = 0.5,   -- sekundy odstepu doklejane po koncu nagrania przy przesuwaniu kursora
    post_record_gap_text = "0.50", -- bufor pola tekstowego dla powyzszej wartosci (patrz vosan_ui)
    duplicates = {},
    last_warning = nil,
    undo_notice = nil,      -- {text, until_t}: krotki komunikat po skrocie (Ctrl+Z/C/W), znika sam (patrz vosan_ui.lua)
    last_info = nil,       -- komunikat informacyjny (np. podsumowanie przygotowanego renderu)
    recorded_count = 0,      -- nagrane kwestie w CALYM pliku
    target_total = 0,        -- kwestie w aktualnym zakresie nagrywania (patrz refresh_target_counts)
    target_recorded = 0,     -- z tego juz nagrane
    regions_dirty = true,
    _last_region_refresh = 0,
    recorder_pending = false, -- true, gdy watcher czeka na item po Stop (ustawia VOSAN.lua; blokuje Ctrl+W)
    _scroll_anchor = nil,     -- ostatni wybor doprowadzony do widoku tabeli (patrz vosan_scroll)
    prompter_open = false,    -- okno suflera dla aktora (vosan_prompter); stan zapisany w ExtState
  }
end

--- Wyznacza etykiety kolumn srodkowych. Jesli skip_header=true, bierze je z
--- wiersza naglowka (kolumny 2..N-1); w przeciwnym razie (albo gdy naglowek
--- ma za malo kolumn) generuje "Kolumna 2", "Kolumna 3" itd. na podstawie
--- najszerszego wiersza danych.
local function determine_extra_labels(raw_rows, skip_header, data_start_i)
  local labels = {}

  if skip_header and #raw_rows > 0 then
    local header = raw_rows[1]
    for i = 2, #header - 1 do
      local label = trim(header[i])
      labels[#labels + 1] = (label ~= "") and label or T("table.column_n", i)
    end
  end

  if #labels == 0 then
    local max_cols = 0
    for i = data_start_i, #raw_rows do
      if #raw_rows[i] > max_cols then max_cols = #raw_rows[i] end
    end
    for i = 2, max_cols - 1 do
      labels[#labels + 1] = T("table.column_n", i)
    end
  end

  return labels
end

--- Mapuje surowa siatke wierszy (tablice tablic stringow, np. z vosan_csv/vosan_xlsx)
--- na wiersze modelu {n, script_name, script_name_safe, extras, text}.
function M.load_rows(state, raw_rows, skip_header)
  local rows = {}

  -- Ktore wiersze surowej siatki sa naglowkami. Plik xlsx z wieloma arkuszami
  -- wnosi jeden naglowek na KAZDY arkusz (vosan_xlsx zwraca ich indeksy w polu
  -- sheet_starts); CSV i starsze siatki maja tylko wiersz pierwszy.
  local header_rows = {}
  if skip_header and #raw_rows > 0 then
    local sheet_starts = raw_rows.sheet_starts
    if sheet_starts and #sheet_starts > 0 then
      for _, idx in ipairs(sheet_starts) do header_rows[idx] = true end
    else
      header_rows[1] = true
    end
  end

  local start_i = 1
  while header_rows[start_i] do start_i = start_i + 1 end
  local extra_labels = determine_extra_labels(raw_rows, skip_header, start_i)

  -- Bufor sklejania tekstu do wyszukiwania, reuzywany miedzy wierszami, zeby
  -- nie alokowac osobnej tablicy na kazdy wiersz pliku.
  local blob_buf = {}

  for i = 1, #raw_rows do
    local r = raw_rows[i]
    local n = #r
    local script_name = trim(r[1])
    local text = (n >= 2) and trim(r[n]) or ""

    local extras = {}
    local has_extra_content = false
    for k = 2, n - 1 do
      local value = trim(r[k])
      extras[#extras + 1] = value
      if value ~= "" then has_extra_content = true end
    end

    -- Wiersz bez nazwy, bez tresci i bez zawartosci kolumn srodkowych nie jest
    -- kwestia. W arkuszu z obramowana tabela takich wierszy sa setki: komorki
    -- istnieja, bo maja formatowanie, ale nie zawieraja nic. Sprawdzanie samej
    -- LICZBY kolumn srodkowych przepuszczalo je do listy aktora.
    if not header_rows[i] and (script_name ~= "" or text ~= "" or has_extra_content) then
      local row_n = #rows + 1

      -- search_blob: wszystkie pola wiersza sklejone i zamienione na male litery
      -- RAZ, przy wczytaniu pliku. refresh_filter robil to wczesniej osobno dla
      -- kazdego pola przy KAZDYM nacisnieciu klawisza w wyszukiwarce. Separator
      -- "\1" nie wystepuje w tekscie z arkusza, wiec dopasowanie nie moze
      -- przeskoczyc granicy dwoch kolumn - tak samo jak przy szukaniu po polach.
      blob_buf[1] = script_name
      blob_buf[2] = text
      local bn = 2
      for k = 1, #extras do
        bn = bn + 1
        blob_buf[bn] = extras[k]
      end

      rows[row_n] = {
        n = row_n,
        script_name = script_name,
        script_name_safe = M.sanitize_name(script_name),
        extras = extras,
        text = text,
        recorded = false,
        search_blob = table.concat(blob_buf, "\1", 1, bn):lower(),
        -- etykieta Selectable dla tabeli; jest stala przez cale zycie wiersza,
        -- wiec nie ma powodu skladac jej na nowo w kazdej klatce (vosan_ui)
        -- Wiersz bez nazwy dostaje etykiete w vosan_ui (napis zalezy od
        -- jezyka, ktory mozna zmienic w trakcie pracy) - tu zostaje nil.
        ui_label = (script_name ~= "") and (script_name .. "##vosanrow" .. row_n) or nil,
      }
    end
  end

  state.rows = rows
  state.extra_labels = extra_labels
  state.recording_mc = false

  state.mc_column_index = nil
  state.character_col_index = nil
  state.available_characters = {M.ALL_CHARACTERS}
  state.current_character = M.ALL_CHARACTERS
  
  for i, label in ipairs(extra_labels) do
    local l_lower = label:lower()
    if l_lower == MC_COLUMN_LABEL then
      state.mc_column_index = i
    elseif CHARACTER_COLUMN_LABELS[l_lower] then
      state.character_col_index = i
    end
  end

  -- Fallback: jesli nie znaleziono kolumn po nazwach, uzywamy domyslnych indeksow
  -- Zgodnie z formatem VOSAN: Kolumna 1 to nazwa skryptu.
  -- Kolumna 2 (pierwsza kolumna dodatkowa, indeks 1 w extras) = Postac
  -- Kolumna 3 (druga kolumna dodatkowa, indeks 2 w extras) = MC
  if not state.character_col_index and #extra_labels >= 1 then
    state.character_col_index = 1
  end
  
  if not state.mc_column_index and #extra_labels >= 2 then
    state.mc_column_index = 2
  end

  if state.character_col_index then
    local char_set = {}
    for _, r in ipairs(rows) do
      local char_name = r.extras[state.character_col_index]
      if char_name and char_name ~= "" then
        char_set[char_name] = true
      end
    end
    for c in pairs(char_set) do
      table.insert(state.available_characters, c)
    end
    table.sort(state.available_characters, function(a, b)
      if a == M.ALL_CHARACTERS then return true end
      if b == M.ALL_CHARACTERS then return false end
      return a < b
    end)
  end

  -- Prekalkulacja flagi MC. row_matches_target jest wolane dla KAZDEGO wiersza
  -- przy kazdym przeliczeniu licznikow (czyli co sekunde, przy odswiezeniu
  -- regionow); lowercase w tamtej petli to przy 60 tys. kwestii 60 tys.
  -- alokacji stringow na sekunde. Tutaj robimy to raz.
  if state.mc_column_index then
    for _, row in ipairs(rows) do
      row.is_mc = MC_TRUE_VALUES[trim(row.extras[state.mc_column_index]):lower()] == true
    end
  end

  state.selected = (#rows > 0) and 1 or nil
  state.duplicates = M.find_duplicates(rows)
  state.regions_dirty = true
  M.refresh_filter(state)
  M.refresh_target_counts(state)
  return rows
end

--- Zwraca true, jesli dany wiersz nalezy do aktualnie nagrywanej postaci
--- (MC albo NPC, wg state.recording_mc). Jesli plik nie ma kolumny "MC",
--- kazdy wiersz "pasuje" - funkcja MC/NPC jest wtedy nieaktywna.
function M.row_matches_target(state, row)
  -- Najpierw filtr postaci (plik zrodlowy)
  if state.character_col_index and state.current_character ~= M.ALL_CHARACTERS then
    local char_val = row.extras[state.character_col_index] or ""
    if char_val ~= state.current_character then
      return false
    end
  end

  -- Potem logika MC. row.is_mc jest wyliczone raz, przy wczytaniu pliku
  -- (patrz load_rows) - ta funkcja siedzi w petli po wszystkich wierszach.
  if not state.mc_column_index then return true end
  return state.recording_mc == (row.is_mc == true)
end

function M.find_duplicates(rows)
  local seen = {}
  local dup_names = {}
  for _, row in ipairs(rows) do
    if row.script_name ~= "" then
      if seen[row.script_name] then
        dup_names[row.script_name] = true
      end
      seen[row.script_name] = true
    end
  end
  local list = {}
  for name in pairs(dup_names) do list[#list + 1] = name end
  table.sort(list)
  return list
end

--- Szuka w prekalkulowanym row.search_blob (patrz load_rows) zamiast zamieniac
--- kazde pole na male litery przy kazdym wywolaniu.
---
--- Wybor postaci ZAWEZA liste, ale tylko po pliku zrodlowym - obie strony
--- rozmowy z tego pliku (i MC, i NPC) zostaja widoczne, bo kwestie drugiej
--- strony sa kontekstem dla nagrywanej. Przelacznik MC/NPC celowo NIE ukrywa
--- wierszy, tylko zmienia ich status (kolor, auto-przejscie, liczniki) - to
--- rozroznienie jest calym sednem: bez niego arkusz na 60 tys. kwestii trzeba
--- bylo przewijac w poszukiwaniu 69 kwestii jednej postaci.
function M.refresh_filter(state)
  -- Pozycje wierszy sie zmieniaja, wiec wybor trzeba doprowadzic do widoku na
  -- nowo. To jedyne miejsce, gdzie trzeba o tym pamietac: przez refresh_filter
  -- przechodzi i szukajka, i wybor postaci, i wczytanie pliku (load_rows).
  scroll.invalidate(state)

  local q = (state.filter_text or ""):lower()
  local rows = state.rows
  local filtered = {}

  local char_i = state.character_col_index
  local char_want = state.current_character
  local by_char = char_i ~= nil and char_want ~= nil and char_want ~= M.ALL_CHARACTERS

  -- Brak jakiegokolwiek zawezenia - przepisujemy indeksy bez sprawdzania.
  if not by_char and q == "" then
    for i = 1, #rows do filtered[i] = i end
    state.filtered = filtered
    return
  end

  local n = 0
  for i = 1, #rows do
    local row = rows[i]
    local keep = true
    if by_char and (row.extras[char_i] or "") ~= char_want then
      keep = false
    end
    if keep and q ~= "" and not row.search_blob:find(q, 1, true) then
      keep = false
    end
    if keep then
      n = n + 1
      filtered[n] = i
    end
  end

  state.filtered = filtered
end

--- Pilnuje, zeby wybrana kwestia byla na widocznej liscie. Po zawezeniu do
--- jednej postaci wybor prawie zawsze wypada poza filtr, a wtedy panel "Teraz
--- nagrywasz" pokazywalby kwestie, ktorej w tabeli nie widac. Przenosimy wybor
--- na pierwsza kwestie pasujaca do nagrywanego zakresu (MC albo NPC), a gdy
--- takiej nie ma - na pierwsza widoczna w ogole. Przy wlaczonym
--- state.skip_recorded pierwszenstwo ma pierwsza kwestia JESZCZE NIENAGRANA,
--- czyli ta, od ktorej realizator faktycznie zaczyna prace nad ta postacia.
function M.ensure_selection_visible(state)
  local sel = state.selected
  if sel then
    for _, idx in ipairs(state.filtered) do
      if idx == sel then return end
    end
  end

  local passes = state.skip_recorded and 2 or 1
  for pass = 1, passes do
    local skipping = state.skip_recorded and pass == 1
    for _, idx in ipairs(state.filtered) do
      local row = state.rows[idx]
      if row and M.row_matches_target(state, row)
        and not (skipping and row.recorded) then
        state.selected = idx
        return
      end
    end
  end

  state.selected = state.filtered[1]
end

function M.select_row(state, idx)
  state.selected = idx
end

--- Przesuwa wybor na KOLEJNY PASUJACY wiersz w obrebie AKTUALNIE WIDOCZNEGO
--- (odfiltrowanego) zbioru - pomija wiersze innej postaci (patrz
--- row_matches_target), zeby auto-przejscie po nagraniu nie zatrzymywalo
--- sie na kwestiach kontekstowych drugiej postaci w arkuszu. Uzywane po
--- auto-przejsciu po nagraniu.
---
--- Przy wlaczonym state.skip_recorded pierwsze podejscie omija takze kwestie
--- juz nagrane - dogrywka przerwanej sesji nie zatrzymuje sie wtedy na kazdym
--- wierszu zrobionym poprzednim razem. Jesli dalej na liscie nie ma juz nic
--- nienagranego, drugie podejscie szuka bez tego warunku: lepiej stanac na
--- kwestii nagranej (gotowej do powtorki) niz zostawic wybor w miejscu bez
--- zadnego sygnalu dla aktora.
function M.select_next(state)
  if not state.selected then return end
  local start_pos = nil
  for pos, idx in ipairs(state.filtered) do
    if idx == state.selected then
      start_pos = pos
      break
    end
  end
  if not start_pos then return end

  local passes = state.skip_recorded and 2 or 1
  for pass = 1, passes do
    local skipping = state.skip_recorded and pass == 1
    for pos = start_pos + 1, #state.filtered do
      local idx = state.filtered[pos]
      local row = state.rows[idx]
      if row and M.row_matches_target(state, row)
        and not (skipping and row.recorded) then
        state.selected = idx
        return
      end
    end
  end
end

--- Wskazuje kwestie, ktorej region ma usunac Ctrl+Z (patrz
--- vosan_take.undo_line). Zwraca indeks w state.rows albo nil. Niczego nie
--- zmienia. Wymaga aktualnych flag row.recorded.
---   1) Wybrana kwestia ma region -> ona sama (np. wylaczone auto-przejscie
---      albo koniec listy; bez tego nie daloby sie cofnac wlasnie nagranej).
---   2) W innym przypadku -> najblizsza WCZESNIEJSZA kwestia z regionem, w
---      obrebie widocznej listy i nagrywanego zakresu (row_matches_target).
---      Kwestie bez regionu sa pomijane, wiec kolejne wywolania cofaja o
---      kolejne nagrane kwestie.
--- Brak wyboru albo wybor spoza widocznej listy -> nil: nie ma punktu, od
--- ktorego mozna liczyc "wczesniej".
function M.find_undo_target(state)
  local sel = state.selected
  if not sel then return nil end
  local start_pos = nil
  for pos, idx in ipairs(state.filtered) do
    if idx == sel then
      start_pos = pos
      break
    end
  end
  if not start_pos then return nil end

  if state.rows[sel] and state.rows[sel].recorded then return sel end

  for pos = start_pos - 1, 1, -1 do
    local idx = state.filtered[pos]
    local row = state.rows[idx]
    if row and row.recorded and M.row_matches_target(state, row) then
      return idx
    end
  end
  return nil
end

--- Liczniki dla AKTUALNEGO ZAKRESU nagrywania, a nie dla calego pliku.
--- Przy nagrywaniu NPC kwestie MC nie sa "do zrobienia", wiec nie powinny
--- podbijac mianownika - inaczej sesja konczy sie na 11/12 mimo nagrania
--- wszystkiego, co bylo do nagrania. Zakres wyznacza row_matches_target, wiec
--- obejmuje jednoczesnie wybor postaci i przelacznik MC/NPC.
---
--- Wolane przy kazdym odswiezeniu regionow ORAZ recznie z UI po zmianie
--- zakresu (przelacznik MC/NPC, wybor postaci) - sama zmiana zakresu nie
--- rusza regionow, wiec nie zlapalaby sie na regions_dirty.
function M.refresh_target_counts(state)
  local total, done = 0, 0
  for _, row in ipairs(state.rows) do
    if M.row_matches_target(state, row) then
      total = total + 1
      if row.recorded then done = done + 1 end
    end
  end
  state.target_total = total
  state.target_recorded = done
end

--- Odswieza flage "recorded" kazdego wiersza na podstawie zbioru nazw
--- istniejacych regionow projektu (region_names_set: {[nazwa]=true}).
function M.refresh_recorded_status(state, region_names_set)
  local count = 0
  for _, row in ipairs(state.rows) do
    local rec = row.script_name_safe ~= "" and region_names_set[row.script_name_safe] or false
    row.recorded = rec
    if rec then count = count + 1 end
  end
  state.recorded_count = count
  M.refresh_target_counts(state)
end

return M
