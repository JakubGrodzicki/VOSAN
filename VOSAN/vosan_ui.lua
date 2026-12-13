-- vosan_ui.lua
-- Okno ReaImGui, od gory: pasek pliku z postepem, panel "Teraz nagrywasz" na
-- cala szerokosc, poziomy pasek ustawien sesji, pasek roboczy (szukaj /
-- postac / render) i tabela kwestii (wirtualizowana ListClipperem, wiec
-- dziala plynnie nawet przy tysiacach wierszy). Zaprojektowane tak, zeby
-- podczas wlasciwego nagrywania realizator nie musial nic klikac poza wyborem
-- kolejnej kwestii - patrz panel "Teraz nagrywasz" i auto-przejscie po
-- nagraniu.
--
-- Tabela ma DYNAMICZNA liczbe kolumn: pierwsza to waski pasek statusu, druga
-- zawsze nazwa skryptu, ostatnia zawsze tresc kwestii, a miedzy nimi dowolna
-- liczba kolumn "wizualnych" (state.extra_labels/row.extras) - patrz
-- vosan_state.lua.
--
-- === Dlaczego nie ma tu BeginChild ========================================
-- Panele (kwestia, ustawienia) wygladaja na osobne "pudelka", ale NIE sa
-- zrobione przez ImGui_BeginChild. To API zmienilo miedzy ReaImGui 0.8 i 0.9
-- zarowno typ argumentu 'border' (bool -> bitowe ChildFlags), jak i regule
-- parowania z EndChild (warunkowe -> bezwarunkowe). Pomylka w ktorymkolwiek z
-- tych dwoch punktow zostawia kontekst ImGui w trwale uszkodzonym stanie -
-- dokladnie tak, jak opisano nizej przy ImGui_End. Uklad dwukolumnowy stoi
-- wiec na BeginTable (sprawdzone juz w tym pliku), a ramki paneli rysuje
-- DrawList PO narysowaniu tresci: obrys i pasek akcentu leza na krawedziach,
-- wiec nie zaslaniaja tekstu i nie wymagaja znajomosci wysokosci z gory.

local script_dir = (debug.getinfo(1, 'S').source:match([[^@?(.*[\/])[^\/]-$]])) or "./"
package.path = script_dir .. "?.lua;" .. package.path

local vosan_state = require("vosan_state")
local csv = require("vosan_csv")
local xlsx = require("vosan_xlsx")
local regions = require("vosan_regions")
local scroll = require("vosan_scroll")
local take = require("vosan_take")
local prompter = require("vosan_prompter")
local i18n = require("vosan_i18n")
local T = i18n.T

local M = {}

-- === Kolory statusow (0xRRGGBBAA) =========================================
local COLOR_SELECTED = 0xFFB020FF
local COLOR_RECORDED = 0x50D070FF
local COLOR_WARNING  = 0xFF5050FF
local COLOR_DUPWARN  = 0xFFC050FF
local COLOR_DIM      = 0xAAAAAAFF -- podpowiedzi i komunikaty informacyjne
local COLOR_TARGET   = 0x4FA0E8FF -- kwestie aktualnie nagrywanej postaci (MC albo NPC)
-- Wiersze drugiej postaci sa tylko kontekstem rozmowy, wiec maja WLASNA,
-- ciemniejsza barwe zamiast COLOR_DIM: przy 0xAAAAAA konkurowaly wzrokowo z
-- kwestiami do nagrania. 0x6F7783 daje kontrast ok. 4:1 na tle okna, czyli
-- nadal da sie taka kwestie przeczytac, ale wzrok na niej nie zatrzymuje sie.
local COLOR_CONTEXT  = 0x6F7783FF

-- === Powierzchnie i tekst =================================================
local BG_WINDOW    = 0x0E1116FF
local BG_FRAME     = 0x151A21FF
local BG_TBL_HEAD  = 0x202730FF
local BG_ROW       = 0x10141AFF
local BG_ROW_ALT   = 0x141920FF
local BG_SELECTION = 0xFFB0201E -- pomaranczowy akcent na ok. 12% krycia
local BG_HOVER     = 0xFFFFFF12
local BORDER_SOFT  = 0x262C35FF
local TXT_MAIN     = 0xE6E9EEFF
local TXT_SECOND   = 0x8D97A4FF
local TXT_CUE      = 0xF4F7FAFF -- tresc kwestii w panelu "Teraz nagrywasz"
local TXT_REGION   = 0xFFD48AFF -- nazwa regionu (przygaszony pomaranczowy)
local BTN          = 0x26456BFF
local BTN_HOVER    = 0x33587FFF
local BTN_ACTIVE   = 0x1E3A5CFF
local BTN_PRIMARY  = 0x2F6FB0FF
local BTN_PRIM_HOV = 0x4287C9FF

local REGION_REFRESH_INTERVAL = 1.0 -- sekundy

-- === Czcionka dla tresci kwestii w panelu "Teraz nagrywasz" =================
-- CreateFont/PushFont zmienily sygnature miedzy ReaImGui <0.10 i >=0.10 (patrz
-- SetWindowFontScale - ktore w ogole nie istnieje w niektorych wersjach - to
-- byla wczesniejsza lekcja w tym projekcie). Probujemy obu wariantow API przy
-- starcie; jesli zaden nie zadziala, panel dziala dalej samym kolorem, bez
-- pogrubienia/powiekszenia - nigdy nie przerywa dzialania calego skryptu.
local CUE_FONT_SIZE = 26
local push_big_font = nil
-- Uchwyt czcionki v0.10 (rozmiar podawany przy PushFont). Okno suflera
-- (vosan_prompter) dobiera z nim rozmiar do okna. nil = starsze API.
local big_font_v10 = nil

function M.init_fonts(ctx)
  local font_v10 = nil
  local ok_v10 = pcall(function()
    font_v10 = reaper.ImGui_CreateFont('sans-serif', reaper.ImGui_FontFlags_Bold())
    reaper.ImGui_Attach(ctx, font_v10)
  end)
  if ok_v10 and font_v10 then
    push_big_font = function(c) reaper.ImGui_PushFont(c, font_v10, CUE_FONT_SIZE) end
    big_font_v10 = font_v10
    return
  end

  local font_legacy = nil
  local ok_legacy = pcall(function()
    font_legacy = reaper.ImGui_CreateFont('sans-serif', CUE_FONT_SIZE, reaper.ImGui_FontFlags_Bold())
    reaper.ImGui_Attach(ctx, font_legacy)
  end)
  if ok_legacy and font_legacy then
    push_big_font = function(c) reaper.ImGui_PushFont(c, font_legacy) end
    return
  end

  push_big_font = nil
end

-- === Drobne pomocniki tekstowe ============================================

--- Tekst zawijany (do komunikatow i tresci kwestii).
local function colored_text(ctx, color, text)
  reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), color)
  reaper.ImGui_TextWrapped(ctx, text)
  reaper.ImGui_PopStyleColor(ctx)
end

--- Tekst NIEzawijany - do elementow ukladanych w linii przez SameLine, gdzie
--- zawijanie rozjechaloby caly wiersz.
local function colored_label(ctx, color, text)
  reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), color)
  reaper.ImGui_Text(ctx, text)
  reaper.ImGui_PopStyleColor(ctx)
end

--- Wysokosc JEDNEJ linii czcionki panelu kwestii. Sluzy do zarezerwowania
--- stalego minimum wysokosci panelu - patrz draw_now_recording_panel.
local function cue_line_height(ctx)
  local pushed = false
  if push_big_font then
    pushed = pcall(push_big_font, ctx)
  end
  local ok, h = pcall(reaper.ImGui_GetTextLineHeight, ctx)
  if pushed then
    pcall(reaper.ImGui_PopFont, ctx)
  end
  if ok and h then return h end
  return nil
end

--- Rysuje tekst pogrubiona, wieksza czcionka, jesli udalo sie ja zaladowac
--- (patrz M.init_fonts); w przeciwnym razie zwykly kolorowy tekst.
local function draw_bold_big(ctx, color, text)
  local pushed = false
  if push_big_font then
    pushed = pcall(push_big_font, ctx)
  end
  reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), color)
  reaper.ImGui_TextWrapped(ctx, text)
  reaper.ImGui_PopStyleColor(ctx)
  if pushed then
    pcall(reaper.ImGui_PopFont, ctx)
  end
end

-- === Styl okna ============================================================
-- Kazde push jest liczone osobno i chronione pcall, bo nie wszystkie stale
-- Col_*/StyleVar_* istnieja w kazdej wersji ReaImGui. Zwracana liczba trafia
-- do PopStyleColor/PopStyleVar, wiec stos zawsze wraca do rownowagi - takze
-- wtedy, gdy czesc wpisow nie przeszla.

local function push_theme_colors(ctx)
  local n = 0
  local function col(fn, value)
    if type(fn) == "function" then
      local ok, id = pcall(fn)
      if ok and pcall(reaper.ImGui_PushStyleColor, ctx, id, value) then
        n = n + 1
      end
    end
  end

  col(reaper.ImGui_Col_WindowBg, BG_WINDOW)
  col(reaper.ImGui_Col_Text, TXT_MAIN)
  col(reaper.ImGui_Col_TextDisabled, COLOR_CONTEXT)
  col(reaper.ImGui_Col_Border, BORDER_SOFT)
  col(reaper.ImGui_Col_Separator, BORDER_SOFT)
  col(reaper.ImGui_Col_FrameBg, BG_FRAME)
  col(reaper.ImGui_Col_FrameBgHovered, 0x1B2129FF)
  col(reaper.ImGui_Col_FrameBgActive, 0x1F2731FF)
  col(reaper.ImGui_Col_Button, BTN)
  col(reaper.ImGui_Col_ButtonHovered, BTN_HOVER)
  col(reaper.ImGui_Col_ButtonActive, BTN_ACTIVE)
  col(reaper.ImGui_Col_Header, BG_SELECTION)
  col(reaper.ImGui_Col_HeaderHovered, BG_HOVER)
  col(reaper.ImGui_Col_HeaderActive, BG_SELECTION)
  col(reaper.ImGui_Col_TableHeaderBg, BG_TBL_HEAD)
  col(reaper.ImGui_Col_TableRowBg, BG_ROW)
  col(reaper.ImGui_Col_TableRowBgAlt, BG_ROW_ALT)
  col(reaper.ImGui_Col_TableBorderLight, BORDER_SOFT)
  col(reaper.ImGui_Col_TableBorderStrong, BORDER_SOFT)
  col(reaper.ImGui_Col_CheckMark, 0xFFFFFFFF)
  col(reaper.ImGui_Col_PlotHistogram, COLOR_RECORDED) -- wypelnienie ProgressBar

  return n
end

local function push_theme_vars(ctx)
  local n = 0
  local function var(fn, a, b)
    if type(fn) == "function" then
      local ok_id, id = pcall(fn)
      if not ok_id then return end
      local ok
      if b then
        ok = pcall(reaper.ImGui_PushStyleVar, ctx, id, a, b)
      else
        ok = pcall(reaper.ImGui_PushStyleVar, ctx, id, a)
      end
      if ok then n = n + 1 end
    end
  end

  var(reaper.ImGui_StyleVar_WindowPadding, 12, 12)
  var(reaper.ImGui_StyleVar_ItemSpacing, 8, 8)
  var(reaper.ImGui_StyleVar_FramePadding, 8, 5)
  -- Poziomo 6, a nie 10: przy 10 sama kolumna kropki statusu nie zeszlaby
  -- ponizej 20 px swiatla na padding, a chcemy ja miec tak waska, jak sie da.
  -- Pionowe 7 zostaje - to ono daje wierszowi tabeli oddech.
  var(reaper.ImGui_StyleVar_CellPadding, 6, 7)
  var(reaper.ImGui_StyleVar_FrameRounding, 3)
  var(reaper.ImGui_StyleVar_ScrollbarRounding, 3)

  return n
end

-- === Ramki paneli rysowane po tresci ======================================

local function get_draw_list(ctx)
  local ok, dl = pcall(reaper.ImGui_GetWindowDrawList, ctx)
  if ok then return dl end
  return nil
end

--- Zapamietuje lewy gorny rog i szerokosc obszaru, w ktorym za chwile
--- narysujemy tresc panelu.
local function block_begin(ctx)
  local x, y = reaper.ImGui_GetCursorScreenPos(ctx)
  local w = reaper.ImGui_GetContentRegionAvail(ctx)
  return { x = x, y = y, w = w or 0 }
end

--- Domyka panel: obrys wokol tresci i opcjonalny pionowy pasek akcentu przy
--- lewej krawedzi. Wywolywane PO tresci, bo dopiero wtedy znamy jej wysokosc.
local function block_end(ctx, dl, b, accent_color)
  if not dl or not b then return end
  local _, y1 = reaper.ImGui_GetCursorScreenPos(ctx)
  if not y1 or y1 <= b.y then return end
  local x1 = b.x + b.w
  pcall(reaper.ImGui_DrawList_AddRect, dl, b.x, b.y, x1, y1, BORDER_SOFT, 4)
  if accent_color then
    pcall(reaper.ImGui_DrawList_AddRectFilled, dl, b.x, b.y, b.x + 4, y1, accent_color, 0)
  end
end

--- Kolorowa kropka statusu wyrownana do srodka wiersza tekstu. Kolor tekstu
--- przestaje byc jedynym nosnikiem statusu.
local function status_dot(ctx, dl, color)
  local x, y = reaper.ImGui_GetCursorScreenPos(ctx)
  local h = 16
  local ok_h, line_h = pcall(reaper.ImGui_GetTextLineHeight, ctx)
  if ok_h and line_h then h = line_h end
  -- `dl` to lista rysowania OKNA VOSAN, a nie tabeli (pobierana raz w
  -- draw_contents), wiec kolo trafia tam z pominieciem przycinania tabeli. Dla
  -- wiersza spoza widoku wyladowaloby obok tabeli, np. na pasku legendy. Same
  -- teksty i Selectable tego nie robia, bo ida zwykla sciezka ImGui, ktora
  -- odrzuca elementy poza obszarem - ten jeden rysunek trzeba sprawdzic recznie.
  --
  -- Wiersze spoza widoku trafiaja tu z dwoch powodow: ListClipper sklada wiersz
  -- 0 w kazdej klatce, zeby zmierzyc wysokosc wiersza, a draw_table doklada
  -- wybrana kwestie przez IncludeItemByIndex, zeby mialo sie do czego przewinac.
  local on_screen = true
  local ok_vis, vis = pcall(reaper.ImGui_IsRectVisible, ctx, 8, h)
  if ok_vis then on_screen = vis end

  if dl and color and on_screen then
    pcall(reaper.ImGui_DrawList_AddCircleFilled, dl, x + 4, y + h * 0.5, 4, color)
  end
  -- Kropka o srednicy 8 px zajmuje dokladnie tyle miejsca, ile rysuje - kazdy
  -- nadmiar tutaj to piksele odebrane kolumnie z nazwa postaci.
  reaper.ImGui_Dummy(ctx, 8, h)
end

--- Przesuwa kursor tak, zeby blok o szerokosci `block_w` zmiescil sie przy
--- PRAWEJ krawedzi tej samej linii. Zwraca true, gdy sie udalo.
---
--- Gdy miejsca brakuje, linia jest jawnie zamykana przez NewLine i funkcja
--- zwraca false. To NIE jest kosmetyka: samo SameLine bez narysowania czegos
--- po nim zostawia kursor w srodku linii, a kolejny element (u nas tabela)
--- dostaje wtedy z GetContentRegionAvail tylko resztke tej linii - i zamiast
--- calej szerokosci okna zajmuje waski pasek przy prawej krawedzi.
local function same_line_right(ctx, row_x, full_w, block_w)
  reaper.ImGui_SameLine(ctx)
  local target = row_x + full_w - block_w
  if target > reaper.ImGui_GetCursorPosX(ctx) then
    reaper.ImGui_SetCursorPosX(ctx, target)
    return true
  end
  pcall(reaper.ImGui_NewLine, ctx)
  return false
end

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

-- === Wczytywanie pliku ====================================================

function M.load_file(state, path)
  local ext = path:match("%.([%a%d]+)$")
  ext = ext and ext:lower() or ""

  local raw_rows, err
  if ext == "csv" then
    raw_rows, err = csv.parse(path)
  elseif ext == "xlsx" then
    raw_rows, err = xlsx.parse(path)
  else
    err = T("load.bad_ext", ext)
  end

  if not raw_rows then
    state.load_error = err or T("load.failed")
    return
  end

  state.raw_rows = raw_rows
  state.loaded_file = path
  state.load_error = nil
  vosan_state.load_rows(state, raw_rows, state.skip_header)
  reaper.SetProjExtState(0, "VOSAN", "last_file", path)
end

--- Rozdziela sciezke na katalog i sama nazwe pliku. W pasku gornym nazwa jest
--- tym, czego realizator szuka wzrokiem; katalog schodzi na drugi plan.
local function split_path(path)
  local dir, name = path:match("^(.*)[\\/]([^\\/]+)$")
  if name then return dir, name end
  return nil, path
end

-- === Pasek gorny: plik + postep ===========================================

--- Katalog Pobrane uzytkownika - tam najczesciej ladowane sa pliki eksportowane
--- ze skryptu dubbingowego, wiec to sensowny start dla okna wyboru pliku.
local function downloads_dir()
  if reaper.GetOS():match("^Win") then
    return (os.getenv("USERPROFILE") or "") .. "\\Downloads\\"
  else
    return (os.getenv("HOME") or "") .. "/Downloads/"
  end
end

local function draw_file_controls(ctx, state)
  local row_x = reaper.ImGui_GetCursorPosX(ctx)
  local full_w = reaper.ImGui_GetContentRegionAvail(ctx) or 0

  if reaper.ImGui_Button(ctx, T("file.load_btn") .. "###load_file") then
    local ok, path = reaper.GetUserFileNameForRead(downloads_dir(), T("file.dialog_title"), "")
    if ok then
      M.load_file(state, path)
    end
  end

  reaper.ImGui_SameLine(ctx)
  if state.loaded_file then
    local dir, name = split_path(state.loaded_file)
    colored_label(ctx, TXT_MAIN, name)
    if dir then
      reaper.ImGui_SameLine(ctx)
      colored_label(ctx, COLOR_CONTEXT, dir)
    end
  else
    colored_label(ctx, COLOR_CONTEXT, T("file.none"))
  end

  -- Licznik pokazuje AKTUALNY ZAKRES (wybrana postac + MC/NPC), a nie caly
  -- plik - patrz vosan_state.refresh_target_counts.
  local total = state.target_total or 0
  if total > 0 then
    -- Postep przy prawej krawedzi; gdy sciezka pliku zajmie cala linie,
    -- same_line_right przenosi go do nowej zamiast wypychac poza okno.
    local file_total = #state.rows
    local narrowed = file_total > total
    same_line_right(ctx, row_x, full_w, narrowed and 480 or 360)

    local done = state.target_recorded or 0
    -- AlignTextToFramePadding opuszcza tekst o FramePadding.y, a ProgressBar
    -- rysuje sie od gornej krawedzi wiersza. Pasek o wysokosci ramki (tekst +
    -- 2*FramePadding.y) ma wiec tekst dokladnie posrodku.
    pcall(reaper.ImGui_AlignTextToFramePadding, ctx)
    local ok_h, bar_h = pcall(reaper.ImGui_GetFrameHeight, ctx)
    if not ok_h or not bar_h then bar_h = 20 end
    colored_label(ctx, TXT_SECOND, T("file.recorded"))
    reaper.ImGui_SameLine(ctx)
    local shown = pcall(reaper.ImGui_ProgressBar, ctx, done / total, 190, bar_h, "")
    if shown then
      reaper.ImGui_SameLine(ctx)
    end
    colored_label(ctx, done >= total and COLOR_RECORDED or TXT_MAIN, tostring(done))
    reaper.ImGui_SameLine(ctx, 0, 4)
    colored_label(ctx, TXT_SECOND, "/ " .. tostring(total))
    reaper.ImGui_SameLine(ctx, 0, 8)
    colored_label(ctx, done >= total and COLOR_RECORDED or TXT_MAIN,
      string.format("%d%%", math.floor(done * 100 / total)))

    -- Gdy zakres jest wezszy niz plik, mowimy to wprost - inaczej "8 / 8" przy
    -- 12 wierszach na liscie wyglada jak blad licznika.
    if narrowed then
      reaper.ImGui_SameLine(ctx, 0, 8)
      colored_label(ctx, COLOR_CONTEXT, T("file.of_total", file_total))
    end
  end

  if not state.loaded_file and state.last_file_suggestion then
    if reaper.ImGui_Button(ctx, T("file.load_last_btn") .. "###load_last_file") then
      M.load_file(state, state.last_file_suggestion)
    end
    reaper.ImGui_SameLine(ctx)
    colored_label(ctx, COLOR_DIM, state.last_file_suggestion)
  end
end

-- === Komunikaty ===========================================================
-- Kazdy komunikat dostaje pionowy pasek w swoim kolorze przy lewej krawedzi.
-- Sam kolorowy tekst gubil sie w scianie innych napisow.

local function draw_message(ctx, dl, color, text, dismiss_id, on_dismiss)
  local b = block_begin(ctx)
  reaper.ImGui_Dummy(ctx, 1, 2)
  reaper.ImGui_Indent(ctx, 12)
  colored_text(ctx, color, text)
  if dismiss_id then
    if reaper.ImGui_Button(ctx, dismiss_id) then
      on_dismiss()
    end
  end
  reaper.ImGui_Unindent(ctx, 12)
  reaper.ImGui_Dummy(ctx, 1, 2)
  block_end(ctx, dl, b, color)
end

local function draw_messages(ctx, state, dl)
  if state.load_error then
    draw_message(ctx, dl, COLOR_WARNING, T("msg.load_error", state.load_error))
  end

  if state.duplicates and #state.duplicates > 0 then
    draw_message(ctx, dl, COLOR_DUPWARN, T("msg.duplicates", #state.duplicates))
  end

  if state.last_warning then
    draw_message(ctx, dl, COLOR_WARNING, state.last_warning, T("msg.ok_got_it") .. "###dismiss_warning",
      function() state.last_warning = nil end)
  end

  if state.last_info then
    draw_message(ctx, dl, COLOR_TARGET, state.last_info, T("msg.ok") .. "###dismiss_info",
      function() state.last_info = nil end)
  end
end

-- === Panel "Teraz nagrywasz" ==============================================

local function set_prompter_open(state, open)
  state.prompter_open = open
  reaper.SetExtState("VOSAN", "prompter_open", open and "1" or "0", true)
end

--- Przycisk okna dla aktora w prawym dolnym rogu panelu, w linii skrotow.
--- Stoi NA KONCU tej linii, wiec gdy brakuje miejsca, same_line_right
--- przenosi go do nowej linii zamiast ucinac podpowiedz. Szerokosc jest stala
--- (dluzszy z dwoch napisow), zeby przycisk nie skakal po przelaczeniu.
--- Napisy sa czytane w kazdej klatce, bo jezyk mozna zmienic w trakcie pracy.
local function draw_prompter_button(ctx, state, row_x, full_w)
  local lbl_open, lbl_close = T("now.prompter_open"), T("now.prompter_close")
  local w = 190
  local ok_o, tw_o = pcall(reaper.ImGui_CalcTextSize, ctx, lbl_open)
  local ok_c, tw_c = pcall(reaper.ImGui_CalcTextSize, ctx, lbl_close)
  if ok_o and ok_c and tw_o and tw_c then
    w = math.max(tw_o, tw_c) + 16 -- 2 x FramePadding.x z push_theme_vars
  end
  same_line_right(ctx, row_x, full_w, w)
  local caption = (state.prompter_open and lbl_close or lbl_open)
    .. "###prompter_btn"
  if reaper.ImGui_Button(ctx, caption, w, 0) then
    set_prompter_open(state, not state.prompter_open)
  end
end

local function draw_now_recording_panel(ctx, state, dl)
  local row = state.selected and state.rows[state.selected]

  local b = block_begin(ctx)
  reaper.ImGui_Dummy(ctx, 1, 3)
  reaper.ImGui_Indent(ctx, 14)

  -- Tresc kwestii jest zawijana wewnatrz panelu, wiec musi konczyc sie przed
  -- obrysem, a nie na krawedzi kolumny.
  local wrap_ok = pcall(reaper.ImGui_PushTextWrapPos, ctx,
    reaper.ImGui_GetCursorPosX(ctx) + math.max(b.w - 30, 80))

  if row then
    colored_label(ctx, COLOR_SELECTED, T("now.title"))

    -- Kiedy wiersz jest wybrany, jego kolor w tabeli to pomaranczowy, wiec
    -- informacja "czy ta kwestia jest juz nagrana" znikala. Tutaj wraca.
    reaper.ImGui_SameLine(ctx, 0, 14)
    if row.recorded then
      colored_label(ctx, COLOR_RECORDED, T("now.already_recorded"))
    else
      colored_label(ctx, COLOR_TARGET, T("now.to_record"))
    end

    -- Panel zajmuje cala szerokosc okna, wiec wiekszosc kwestii miesci sie w
    -- jednej linii, a dluzsze w dwoch. Bez rezerwacji minimum panel kurczylby
    -- sie i rosl przy kazdym auto-przejsciu, a razem z nim skakalaby cala
    -- tabela ponizej - i to w trakcie nagrywania, kiedy aktor na nia patrzy.
    local _, y_before = reaper.ImGui_GetCursorScreenPos(ctx)
    draw_bold_big(ctx, TXT_CUE, row.text ~= "" and row.text or T("now.no_text"))
    local _, y_after = reaper.ImGui_GetCursorScreenPos(ctx)

    local line_h = cue_line_height(ctx)
    if line_h then
      local deficit = (2 * line_h) - (y_after - y_before)
      if deficit > 0 then
        reaper.ImGui_Dummy(ctx, 1, deficit)
      end
    end

    colored_label(ctx, TXT_SECOND, T("now.region"))
    reaper.ImGui_SameLine(ctx, 0, 6)
    colored_label(ctx, TXT_REGION,
      row.script_name_safe ~= "" and row.script_name_safe or T("now.no_name"))

    local first_extra = true
    for i, label in ipairs(state.extra_labels or {}) do
      if not state.hidden_columns[label] then
        local val = row.extras[i]
        if val and val ~= "" then
          if first_extra then
            first_extra = false
          else
            reaper.ImGui_SameLine(ctx, 0, 18)
          end
          colored_label(ctx, TXT_SECOND, label)
          reaper.ImGui_SameLine(ctx, 0, 6)
          colored_label(ctx, TXT_MAIN, val)
        end
      end
    end

    if state.mc_column_index and not vosan_state.row_matches_target(state, row) then
      colored_text(ctx, COLOR_DUPWARN,
        T("now.other_character"))
    end
  else
    colored_label(ctx, COLOR_SELECTED, T("now.title"))
    colored_text(ctx, COLOR_DIM, T("now.nothing_selected"))
  end

  -- Skroty dzialaja tylko z fokusem na tym oknie (patrz shortcuts_active) -
  -- aktor sam by ich nie zgadl, wiec przypominamy o nich tu, gdzie i tak
  -- patrzy w trakcie nagrywania.
  local hint = T("now.hint")
  -- Krotki komunikat po skrocie zastepuje te sama linie na ok. 1,5 s - dzieki
  -- temu nie powstaje nowy blok, ktory przesuwalby tresc kwestii w dol.
  local notice = state.undo_notice
  local row_x = reaper.ImGui_GetCursorPosX(ctx)
  -- Przycisk w tej linii jest wyzszy niz tekst - wyrownanie do ramki trzyma
  -- podpowiedz na srodku linii.
  pcall(reaper.ImGui_AlignTextToFramePadding, ctx)
  if notice and reaper.time_precise() < notice.until_t then
    colored_text(ctx, COLOR_TARGET, notice.text)
  else
    state.undo_notice = nil
    colored_text(ctx, COLOR_DIM, hint)
  end
  draw_prompter_button(ctx, state, row_x, b.w - 30)

  if wrap_ok then
    pcall(reaper.ImGui_PopTextWrapPos, ctx)
  end

  reaper.ImGui_Unindent(ctx, 14)
  reaper.ImGui_Dummy(ctx, 1, 3)
  block_end(ctx, dl, b, COLOR_SELECTED)
end

-- === Kolumna ustawien sesji ===============================================

--- Przelacznik "kogo nagrywamy" - ten sam boolean state.recording_mc co
--- dotychczasowy checkbox, tylko pokazany jako dwa przyleglee przyciski.
--- Prawa etykieta bierze sie z naglowka kolumny MC w pliku (w produkcyjnym
--- arkuszu to "MARVIN"), wiec nie zaklada niczego o nazwie bohatera.
local function draw_mc_switch(ctx, state)
  local mc_label = "MC"
  if state.extra_labels and state.mc_column_index then
    local l = state.extra_labels[state.mc_column_index]
    if l and l ~= "" then mc_label = l end
  end

  colored_label(ctx, TXT_SECOND, T("set.recording"))
  reaper.ImGui_SameLine(ctx)

  local function segment(caption, is_active, value)
    local pushed = 0
    if is_active then
      if pcall(reaper.ImGui_PushStyleColor, ctx, reaper.ImGui_Col_Button(), BTN_PRIMARY) then
        pushed = pushed + 1
      end
      if pcall(reaper.ImGui_PushStyleColor, ctx, reaper.ImGui_Col_ButtonHovered(), BTN_PRIM_HOV) then
        pushed = pushed + 1
      end
      if pcall(reaper.ImGui_PushStyleColor, ctx, reaper.ImGui_Col_ButtonActive(), BTN_PRIMARY) then
        pushed = pushed + 1
      end
    end
    if reaper.ImGui_Button(ctx, caption) then
      state.recording_mc = value
      -- Zmiana zakresu nie rusza regionow, wiec liczniki trzeba przeliczyc tu.
      vosan_state.refresh_target_counts(state)
    end
    if pushed > 0 then
      reaper.ImGui_PopStyleColor(ctx, pushed)
    end
  end

  segment("NPC##rec_npc", not state.recording_mc, false)
  reaper.ImGui_SameLine(ctx, 0, 0)
  segment(mc_label .. "##rec_mc", state.recording_mc, true)
end

-- Etykiety dwoch checkboxow grupy "po nagraniu" sa potrzebne DWA razy: raz do
-- zmierzenia, czy zmieszcza sie obok siebie, raz do narysowania. Rozjechanie
-- sie tych dwoch napisow dawaloby zla decyzje o ukladzie, wiec oba miejsca
-- czytaja ten sam klucz tlumaczenia. Do rysowania dochodzi staly ID "###...",
-- zeby zmiana jezyka nie zmieniala ID kontrolki.
local LBL_AUTO_ADVANCE  = "set.auto_advance"
local LBL_SKIP_RECORDED = "set.skip_recorded"
local LBL_SKIP_HEADER   = "set.skip_header"

-- Przelacznik jezyka: staly rozmiar combo (najdluzsza nazwa jezyka + strzalka).
local LANG_COMBO_W = 100

-- Odstepy doliczane do zmierzonego tekstu. To przyblizenia stylu ImGui
-- (ItemInnerSpacing, FramePadding), a nie odczyty - decyzja ponizej dotyczy
-- tylko tego, czy dwa checkboxy stana obok siebie, wiec blad kilku pikseli
-- niczego nie psuje. Sa celowo zawyzone: lepiej zostawic uklad pionowy o
-- jeden piksel za wczesnie niz uciac napis.
local LABEL_GAP   = 6   -- kwadrat checkboxa / napis
local BUTTON_PAD  = 18  -- lewy + prawy padding przycisku
local ITEM_GAP    = 8   -- odstep miedzy sasiadujacymi widgetami
local PAIR_GAP    = 20  -- odstep miedzy sparowanymi checkboxami
local COLUMN_GAP  = 16  -- padding komorki tabeli po obu stronach

local function text_width(ctx, label)
  local ok, w = pcall(reaper.ImGui_CalcTextSize, ctx, label)
  if not ok or not w then return nil end
  return w
end

--- Szerokosc, jaka checkbox zajmie w linii: kwadrat ramki + odstep + napis.
--- Zwraca nil, gdy ta wersja ReaImGui nie potrafi zmierzyc tekstu - wtedy
--- uklad schodzi do wariantu bezpiecznego (jeden checkbox na linie).
local function checkbox_width(ctx, label)
  local w = text_width(ctx, label)
  if not w then return nil end
  local ok_h, frame_h = pcall(reaper.ImGui_GetFrameHeight, ctx)
  return ((ok_h and frame_h) or 20) + LABEL_GAP + w
end

--- Szerokosc, ktorej potrzebuja grupy 2 i 3 paska ustawien (kogo nagrywamy,
--- widocznosc kolumn). Grupa 1 dostaje reszte - i dopiero to rozstrzyga, czy
--- jej dwa pierwsze checkboxy zmieszcza sie w jednej linii. Zwraca nil, gdy
--- czegokolwiek nie da sie zmierzyc.
local function settings_side_groups_width(ctx, state)
  local group2 = checkbox_width(ctx, T(LBL_SKIP_HEADER))
  if not group2 then return nil end

  local w_lang = text_width(ctx, T("set.language"))
  if not w_lang then return nil end
  if w_lang + ITEM_GAP + LANG_COMBO_W > group2 then group2 = w_lang + ITEM_GAP + LANG_COMBO_W end

  if state.mc_column_index then
    local mc_label = state.extra_labels and state.extra_labels[state.mc_column_index]
    if not mc_label or mc_label == "" then mc_label = "MC" end
    local w_caption = text_width(ctx, T("set.recording"))
    local w_npc = text_width(ctx, "NPC")
    local w_mc = text_width(ctx, mc_label)
    if not (w_caption and w_npc and w_mc) then return nil end
    -- Oba przyciski przelacznika stykaja sie ze soba (SameLine z odstepem 0).
    local switch = w_caption + ITEM_GAP + (w_npc + BUTTON_PAD) + (w_mc + BUTTON_PAD)
    if switch > group2 then group2 = switch end
  end

  local group3 = 0
  local labels = state.extra_labels or {}
  if #labels > 0 then
    local w_caption = text_width(ctx, T("set.show_columns"))
    if not w_caption then return nil end
    group3 = w_caption
    for _, label in ipairs(labels) do
      local w = checkbox_width(ctx, label)
      if not w then return nil end
      group3 = group3 + ITEM_GAP + w
    end
  end

  return group2 + group3 + 2 * COLUMN_GAP
end

--- Ustawienia sesji: pasek na CALA szerokosc okna, pod panelem kwestii, do
--- zwiniecia naglowkiem. To sekcja "ustaw raz i zapomnij", wiec podczas
--- samego nagrywania realizator moze ja schowac - ImGui pamieta stan
--- zwiniecia miedzy uruchomieniami skryptu.
--- Trzy grupy obok siebie stoja na BeginTable, bo kazda ma inna liczbe
--- wierszy, a tabela sama je wyrowna.
---
--- Wysokosc calej sekcji wyznacza grupa NAJWYZSZA, czyli pierwsza. Przy trzech
--- checkboxach jeden pod drugim pasek zajmowal trzy linie, mimo ze dwie
--- pozostale grupy mialy dwie i jedna. Przy dostatecznie szerokim oknie dwa
--- pierwsze checkboxy ida w jedna linie (drugi modyfikuje pierwszy, wiec
--- stoja obok siebie takze logicznie) i cala sekcja schodzi do dwoch linii.
--- Przy waskim oknie zostaje uklad jeden pod drugim - lepiej trzy linie niz
--- ucinanie napisow.
--- Przelacznik jezyka interfejsu (grupa 2 ustawien). Zmiana dziala od
--- nastepnej klatki i jest zapisana na stale (vosan_i18n.set_lang).
local function draw_language_switch(ctx)
  -- Napis stoi na poczatku linii, przed combo. Bez wyrownania do ramki tekst
  -- siada wyzej niz srodek combo.
  pcall(reaper.ImGui_AlignTextToFramePadding, ctx)
  colored_label(ctx, TXT_SECOND, T("set.language"))
  reaper.ImGui_SameLine(ctx)
  local current = i18n.get_lang()
  local preview = current
  for _, lang in ipairs(i18n.LANGUAGES) do
    if lang.code == current then preview = lang.name end
  end
  reaper.ImGui_SetNextItemWidth(ctx, LANG_COMBO_W)
  if reaper.ImGui_BeginCombo(ctx, "##vosan_language", preview) then
    for _, lang in ipairs(i18n.LANGUAGES) do
      local is_selected = (lang.code == current)
      if reaper.ImGui_Selectable(ctx, lang.name .. "##lang_" .. lang.code, is_selected) then
        i18n.set_lang(lang.code)
      end
      if is_selected then
        reaper.ImGui_SetItemDefaultFocus(ctx)
      end
    end
    reaper.ImGui_EndCombo(ctx)
  end
end

local function draw_settings_panel(ctx, state)
  -- Col_Header jest globalnie przestawiony na pomaranczowy akcent zaznaczenia
  -- wiersza w tabeli. Naglowek sekcji ma byc neutralny, wiec na czas jego
  -- narysowania podmieniamy te trzy kolory lokalnie.
  local n_col = 0
  local function hcol(fn, value)
    if type(fn) == "function" then
      local ok, id = pcall(fn)
      if ok and pcall(reaper.ImGui_PushStyleColor, ctx, id, value) then
        n_col = n_col + 1
      end
    end
  end
  hcol(reaper.ImGui_Col_Header, BG_TBL_HEAD)
  hcol(reaper.ImGui_Col_HeaderHovered, 0x2A323CFF)
  hcol(reaper.ImGui_Col_HeaderActive, BG_TBL_HEAD)

  local header_flags = 0
  local ok_flag, default_open = pcall(reaper.ImGui_TreeNodeFlags_DefaultOpen)
  if ok_flag and default_open then header_flags = default_open end

  local ok_header, open = pcall(reaper.ImGui_CollapsingHeader, ctx,
    T("set.header") .. "###vosan_settings", nil, header_flags)

  if n_col > 0 then
    reaper.ImGui_PopStyleColor(ctx, n_col)
  end

  -- Gdyby ta wersja ReaImGui nie miala CollapsingHeader, pokazujemy ustawienia
  -- na stale - lepiej to, niz schowac je bez mozliwosci rozwiniecia.
  if not ok_header then open = true end
  if not open then return end

  -- Ciasniejszy odstep pionowy TYLKO w tej sekcji: to gestwina checkboxow,
  -- ktora przy globalnych 8 px rozlazi sie na wysokosc.
  local n_var = 0
  local ok_sp, spacing_id = pcall(reaper.ImGui_StyleVar_ItemSpacing)
  if ok_sp and pcall(reaper.ImGui_PushStyleVar, ctx, spacing_id, 8, 5) then
    n_var = 1
  end

  reaper.ImGui_Indent(ctx, 8)

  -- Para zajmuje kolumne pierwsza z trzech, wiec nie moze siegnac po cala
  -- szerokosc paska - reszta jest potrzebna dwom pozostalym grupom. Mierzymy
  -- wiec, ile te grupy faktycznie zajma przy TYM pliku (nazwy kolumn i imie
  -- bohatera pochodza z arkusza, wiec staly budzet procentowy bylby zgadywaniem),
  -- i dopiero reszte szerokosci porownujemy z para.
  local full_w = reaper.ImGui_GetContentRegionAvail(ctx) or 0
  local w_advance = checkbox_width(ctx, T(LBL_AUTO_ADVANCE))
  local w_skip = checkbox_width(ctx, T(LBL_SKIP_RECORDED))
  local w_sides = settings_side_groups_width(ctx, state)
  local pair_after_record = (w_advance ~= nil) and (w_skip ~= nil) and (w_sides ~= nil)
    and (w_advance + PAIR_GAP + w_skip <= full_w - w_sides)

  if reaper.ImGui_BeginTable(ctx, "vosan_settings", 3,
    reaper.ImGui_TableFlags_SizingStretchProp()) then

    reaper.ImGui_TableNextRow(ctx)

    -- --- Grupa 1: co sie dzieje po nagraniu ---------------------------------
    reaper.ImGui_TableNextColumn(ctx)

    local ch1, v1 = reaper.ImGui_Checkbox(ctx, T(LBL_AUTO_ADVANCE) .. "###auto_advance", state.auto_advance)
    if ch1 then state.auto_advance = v1 end

    -- Dogrywka przerwanej sesji: bez tego auto-przejscie zatrzymuje sie na
    -- kazdej kwestii nagranej poprzednim razem i aktor musi je przeklikiwac.
    -- Wiersze nagrane zostaja widoczne - powtorke robi sie recznym kliknieciem.
    if pair_after_record then reaper.ImGui_SameLine(ctx, 0, PAIR_GAP) end
    local ch6, v6 = reaper.ImGui_Checkbox(ctx, T(LBL_SKIP_RECORDED) .. "###skip_recorded", state.skip_recorded)
    if ch6 then state.skip_recorded = v6 end

    local ch4, v4 = reaper.ImGui_Checkbox(ctx, T("set.move_cursor") .. "###move_cursor", state.auto_move_cursor)
    if ch4 then state.auto_move_cursor = v4 end

    if state.auto_move_cursor then
      -- W tej samej linii co checkbox, ktorego dotyczy - osobny wiersz pod
      -- spodem kosztowal cala wysokosc sekcji, bo to najwyzsza z trzech grup.
      reaper.ImGui_SameLine(ctx, 0, 14)
      colored_label(ctx, TXT_SECOND, T("set.gap"))
      reaper.ImGui_SameLine(ctx)
      reaper.ImGui_SetNextItemWidth(ctx, 68)
      -- InputDouble/DragDouble sa w ReaImGui niepewne co do wersji (patrz
      -- historia problemow z fontami w tym pliku) - InputText jest juz
      -- sprawdzone w tym projekcie, wiec bezpieczniej sparsowac liczbe recznie.
      -- Do widgetu wraca DOKLADNIE to, co zwrocil poprzednio. Podawanie tu
      -- string.format("%.2f", ...) nadpisywalo pole w trakcie pisania: wpisanie
      -- "0,755" bylo zaokraglane do "0.76" jeszcze przed koncem edycji.
      local ch5, v5 = reaper.ImGui_InputText(ctx, "##post_record_gap", state.post_record_gap_text)
      if ch5 then
        state.post_record_gap_text = v5
        local n = tonumber((v5:gsub(",", ".")))
        if n and n >= 0 then
          state.post_record_gap = n
        end
      end
      reaper.ImGui_SameLine(ctx)
      colored_label(ctx, TXT_SECOND, T("set.seconds"))
    end

    -- --- Grupa 2: kogo nagrywamy --------------------------------------------
    reaper.ImGui_TableNextColumn(ctx)

    if state.mc_column_index then
      draw_mc_switch(ctx, state)
    end

    local ch2, v2 = reaper.ImGui_Checkbox(ctx, T(LBL_SKIP_HEADER) .. "###skip_header", state.skip_header)
    if ch2 then
      state.skip_header = v2
      if state.raw_rows then
        vosan_state.load_rows(state, state.raw_rows, state.skip_header)
      end
    end

    draw_language_switch(ctx)

    -- --- Grupa 3: widocznosc kolumn -----------------------------------------
    -- Checkboxy widocznosci dla kolumn "srodkowych" (nazwa skryptu i tresc
    -- kwestii sa zawsze widoczne - to kolumny strukturalne, nie informacyjne).
    -- Wybor jest per-etykieta i przetrwa przeladowanie pliku w tej samej sesji.
    reaper.ImGui_TableNextColumn(ctx)

    local labels = state.extra_labels or {}
    if #labels > 0 then
      colored_label(ctx, TXT_SECOND, T("set.show_columns"))
      for i, label in ipairs(labels) do
        reaper.ImGui_SameLine(ctx)
        local visible = not state.hidden_columns[label]
        local changed, new_val = reaper.ImGui_Checkbox(ctx, label .. "##colvis" .. i, visible)
        if changed then
          if new_val then
            state.hidden_columns[label] = nil
          else
            state.hidden_columns[label] = true
          end
        end
      end
    end

    reaper.ImGui_EndTable(ctx)
  end

  reaper.ImGui_Unindent(ctx, 8)
  if n_var > 0 then
    pcall(reaper.ImGui_PopStyleVar, ctx, n_var)
  end
end

-- === Render wsadowy kwestii jednej postaci =================================
-- REAPER daje dwa sposoby na "wyrenderuj tylko te regiony":
--   1) Bounds "Selected regions" na zaznaczonych regionach - Source zostaje
--      "Master mix", czyli okno renderu wyglada dokladnie tak, jak po recznym
--      ustawieniu z README. Zaznaczanie regionow ZE SKRYPTU wymaga jednak
--      REAPERa 7.62+ (wczesniej nie ma pola B_UISEL w API).
--   2) Region Render Matrix - dziala w kazdej wersji, ale przestawia Source na
--      "Region render matrix" i zostawia w projekcie trwaly slad (wpisy macierzy).
-- Probujemy (1); gdy API nie ma albo zaznaczanie zawiedzie, schodzimy do (2).
--
-- UWAGA: ponizsze liczby to kody/bity z GetSetProjectInfo, NIE numery pozycji w
-- rozwijanej liscie okna renderu. RENDER_SETTINGS odpowiada polu "Source", a
-- RENDER_BOUNDSFLAG polu "Bounds" - to dwa rozne klucze i pomylenie ich
-- przestawia zupelnie inny parametr renderu.
local RENDER_SOURCE_MASTER_MIX    = 0 -- RENDER_SETTINGS: &(1|2)==0
local RENDER_SOURCE_REGION_MATRIX = 8 -- RENDER_SETTINGS: &8 = use render matrix
local RENDER_BOUNDS_ALL_REGIONS      = 3
local RENDER_BOUNDS_SELECTED_REGIONS = 5
local RENDER_SRATE = 48000 -- Hz
local RENDER_CHANNELS = 1  -- mono

--- Zbior nazw regionow ({[nazwa]=true}) juz nagranych kwestii wybranej postaci
--- oraz ich liczba.
local function collect_character_regions(state)
  local names, count = {}, 0
  for _, r in ipairs(state.rows) do
    if r.recorded and r.script_name_safe ~= ""
      and r.extras[state.character_col_index] == state.current_character
      and not names[r.script_name_safe] then
      names[r.script_name_safe] = true
      count = count + 1
    end
  end
  return names, count
end

--- Ustawia parametry renderu projektu pod kwestie wybranej postaci i otwiera
--- okno renderu. Aktorowi zostaje wtedy tylko klikniecie "Render N files...".
local function prepare_character_render(state)
  local names, count = collect_character_regions(state)

  -- Bez tego zabezpieczenia render moglby objac CALY projekt: przy pustym
  -- zaznaczeniu regionow REAPER renderuje wszystkie regiony, a pusta macierz
  -- zostawia render przy pozostalych ustawieniach projektu.
  if count == 0 then
    state.last_info = nil
    state.last_warning = T("render.nothing", state.current_character)
    return
  end

  local used_selection = false
  if regions.has_region_selection_api() then
    local ok, selected = pcall(regions.select_regions_by_name, names)
    used_selection = ok and type(selected) == "number" and selected > 0
  end

  if used_selection then
    reaper.GetSetProjectInfo(0, "RENDER_SETTINGS", RENDER_SOURCE_MASTER_MIX, true)
    reaper.GetSetProjectInfo(0, "RENDER_BOUNDSFLAG", RENDER_BOUNDS_SELECTED_REGIONS, true)
  else
    regions.prepare_render_matrix(names)
    reaper.GetSetProjectInfo(0, "RENDER_SETTINGS", RENDER_SOURCE_REGION_MATRIX, true)
    reaper.GetSetProjectInfo(0, "RENDER_BOUNDSFLAG", RENDER_BOUNDS_ALL_REGIONS, true)
  end

  -- Folder bez rozszerzenia pliku z kolumny "plik zrodlowy" - patrz
  -- vosan_state.character_base_name.
  local folder = vosan_state.character_base_name(state.current_character)
  -- Nazwa folderu zalezy od jezyka interfejsu (pl: Nagrania, en: Recordings).
  local rec_dir = T("render.folder")
  local path
  if reaper.GetOS():match("^Win") then
    path = os.getenv("USERPROFILE") .. "\\Desktop\\" .. rec_dir .. "\\" .. folder
  else
    path = os.getenv("HOME") .. "/Desktop/" .. rec_dir .. "/" .. folder
  end
  reaper.GetSetProjectInfo_String(0, "RENDER_FILE", path, true)
  reaper.GetSetProjectInfo_String(0, "RENDER_PATTERN", "$region", true)

  -- Parametry, ktore aktor musialby inaczej ustawic recznie w oknie renderu.
  -- Samego FORMATU (WAV / bit depth) VOSAN nie dotyka - to zakodowany blob
  -- konfiguracji, wiec zostaje taki, jak w domyslnych ustawieniach projektu.
  reaper.GetSetProjectInfo(0, "RENDER_SRATE", RENDER_SRATE, true)
  reaper.GetSetProjectInfo(0, "RENDER_CHANNELS", RENDER_CHANNELS, true)
  reaper.GetSetProjectInfo(0, "RENDER_ADDTOPROJ", 0, true) -- nie wciagaj gotowych plikow z powrotem do projektu

  state.last_warning = nil
  state.last_info = T("render.prepared",
    count, state.current_character, path,
    used_selection and T("render.mode_selection") or T("render.mode_matrix"))

  reaper.Main_OnCommand(40015, 0) -- File: Render project...
end

-- === Pasek roboczy: szukaj / postac / render / legenda ====================

local function legend_item(ctx, dl, color, label)
  status_dot(ctx, dl, color)
  reaper.ImGui_SameLine(ctx, 0, 5)
  colored_label(ctx, TXT_SECOND, label)
  reaper.ImGui_SameLine(ctx, 0, 16)
end

local function draw_filter_controls(ctx, state, dl)
  local row_x = reaper.ImGui_GetCursorPosX(ctx)
  local full_w = reaper.ImGui_GetContentRegionAvail(ctx) or 0

  local has_character = state.character_col_index
    and state.available_characters and #state.available_characters > 0
  local has_render = has_character and state.current_character ~= vosan_state.ALL_CHARACTERS

  -- Pola nie moga dorosnac do legendy po prawej stronie - inaczej combo
  -- "Postac" konczy sie dopiero przy krawedzi okna i legenda spada do nowej
  -- linii. Budzet to szerokosc okna minus pas zarezerwowany na legende.
  -- Szerokosci napisow sa mierzone, bo zaleza od jezyka. Gdy pomiar sie nie
  -- uda (stara wersja ReaImGui), zostaja dawne stale dla polskich napisow.
  local w_search = text_width(ctx, T("filter.search"))
  local w_char = has_character and text_width(ctx, T("filter.character")) or 0
  local w_render = text_width(ctx, T("render.btn"))
  -- napisy "Szukaj:" + "Postac:" + odstepy miedzy elementami
  local LABELS_W = (w_search and w_char) and (w_search + w_char + 3 * ITEM_GAP + 14) or 130
  -- przycisk renderu + padding przycisku + odstep
  local RENDER_W = w_render and (w_render + BUTTON_PAD + ITEM_GAP) or 290
  local LEGEND_BLOCK = 400
  local usable = math.max(full_w - LEGEND_BLOCK - 20, 240)
  local budget = usable - LABELS_W - (has_render and RENDER_W or 0)
  local search_w = clamp(budget * 0.45, 110, 320)
  local combo_w  = clamp(budget * 0.55, 130, 360)

  colored_label(ctx, TXT_SECOND, T("filter.search"))
  reaper.ImGui_SameLine(ctx)
  reaper.ImGui_SetNextItemWidth(ctx, search_w)
  local changed, new_val = reaper.ImGui_InputText(ctx, "##vosan_search", state.filter_text or "")
  if changed then
    state.filter_text = new_val
    vosan_state.refresh_filter(state)
  end

  if has_character then
    reaper.ImGui_SameLine(ctx, 0, 14)
    colored_label(ctx, TXT_SECOND, T("filter.character"))
    reaper.ImGui_SameLine(ctx)
    reaper.ImGui_SetNextItemWidth(ctx, combo_w)
    if reaper.ImGui_BeginCombo(ctx, "##vosan_character",
        vosan_state.character_label(state.current_character)) then
      for ci, char_name in ipairs(state.available_characters) do
        local is_selected = (state.current_character == char_name)
        if reaper.ImGui_Selectable(ctx,
            vosan_state.character_label(char_name) .. "###char" .. ci, is_selected) then
          state.current_character = char_name
          -- Zawezenie listy do pliku zrodlowego tej postaci - patrz
          -- vosan_state.refresh_filter. Kwestie drugiej strony rozmowy z tego
          -- samego pliku zostaja widoczne jako kontekst.
          vosan_state.refresh_filter(state)
          vosan_state.ensure_selection_visible(state)
          vosan_state.refresh_target_counts(state)
        end
        if is_selected then
          reaper.ImGui_SetItemDefaultFocus(ctx)
        end
      end
      reaper.ImGui_EndCombo(ctx)
    end

    if has_render then
      reaper.ImGui_SameLine(ctx)
      local pushed = 0
      if pcall(reaper.ImGui_PushStyleColor, ctx, reaper.ImGui_Col_Button(), BTN_PRIMARY) then
        pushed = pushed + 1
      end
      if pcall(reaper.ImGui_PushStyleColor, ctx, reaper.ImGui_Col_ButtonHovered(), BTN_PRIM_HOV) then
        pushed = pushed + 1
      end
      local render_clicked = reaper.ImGui_Button(ctx, T("render.btn") .. "###render_character")
      if pushed > 0 then
        reaper.ImGui_PopStyleColor(ctx, pushed)
      end
      if render_clicked then
        prepare_character_render(state)
      end
    end
  end

  -- Legenda wyrownana do prawej. Kolory statusow same z siebie nic nie mowia,
  -- dopoki realizator ich nie pozna - jedna linijka to zalatwia.
  if #state.rows > 0 then
    -- Legenda idzie przy prawej krawedzi. Gdy sie nie miesci, same_line_right
    -- zamyka linie i legenda laduje w nastepnej - zawsze cos rysujemy, wiec
    -- tabela ponizej dostaje pelna szerokosc okna.
    same_line_right(ctx, row_x, full_w, LEGEND_BLOCK)
    legend_item(ctx, dl, COLOR_SELECTED, T("legend.selected"))
    legend_item(ctx, dl, COLOR_RECORDED, T("legend.recorded"))
    legend_item(ctx, dl, COLOR_TARGET, T("legend.to_record"))
    status_dot(ctx, dl, COLOR_CONTEXT)
    reaper.ImGui_SameLine(ctx, 0, 5)
    colored_label(ctx, TXT_SECOND, T("legend.context"))
  end
end

-- === Tabela kwestii =======================================================

local function draw_table(ctx, state, dl)
  if #state.rows == 0 then
    colored_text(ctx, COLOR_DIM, T("table.empty"))
    return
  end

  local extra_labels = state.extra_labels or {}
  -- indeksy kolumn srodkowych, ktore NIE sa ukryte (patrz draw_settings_panel)
  local visible_extras = {}
  for i, label in ipairs(extra_labels) do
    if not state.hidden_columns[label] then
      visible_extras[#visible_extras + 1] = i
    end
  end
  local n_cols = 4 + #visible_extras -- numer + status + nazwa skryptu + kolumny srodkowe + tresc

  local avail_w, avail_h = reaper.ImGui_GetContentRegionAvail(ctx)
  local table_flags = reaper.ImGui_TableFlags_Resizable()
    | reaper.ImGui_TableFlags_ScrollY()
    | reaper.ImGui_TableFlags_RowBg()
    | reaper.ImGui_TableFlags_BordersInnerV()
    | reaper.ImGui_TableFlags_SizingStretchProp()

  -- Czy kolumna z nazwa postaci jest w ogole widoczna - od tego zalezy, czy
  -- nazwa skryptu dzieli sie z nia szerokoscia, czy bierze cala.
  local char_visible = false
  for _, i in ipairs(visible_extras) do
    if i == state.character_col_index then char_visible = true end
  end

  -- UWAGA: ID tabeli MUSI sie zmienic przy KAZDEJ zmianie ukladu kolumn - i to
  -- dotyczy tak samo szerokosci w pikselach, jak i wag rozciagania ponizej.
  -- ImGui zapisuje jedno i drugie pod ID tabeli i przywraca PO INDEKSIE, wiec
  -- wartosci z kodu sa wtedy po prostu ignorowane. Tak wlasnie przepadl
  -- pierwszy uklad: po dolozeniu kolumny statusu na poczatek stare szerokosci
  -- przesunely sie o jedno pole i kropka odziedziczyla 220 px po "Nazwie
  -- skryptu". Kolejna zmiana wag = kolejny numer w ID.
  if reaper.ImGui_BeginTable(ctx, "vosan_table_v4", n_cols, table_flags, avail_w, avail_h) then
    local fixed = reaper.ImGui_TableColumnFlags_WidthFixed()

    -- Kolumny rozciagliwe dziela sie wolna szerokoscia proporcjonalnie do wagi.
    -- Dzieki wagom (zamiast pikseli) podzial trzyma sie przy kazdej szerokosci
    -- okna.
    --
    -- Nazwa skryptu i nazwa postaci po rowno: przy 20/80 postac dostawala
    -- ok. 477 px na wartosc dlugosci 26 znakow, a nazwa skryptu - dluzsza,
    -- bo 36-znakowa - dusila sie na 119 px.
    local W_NAME, W_CHAR, W_TEXT = 0.5, 0.5, 1.5

    -- Liczba porzadkowa wiersza (pozycja w arkuszu), 36 px miesci 4 cyfry.
    reaper.ImGui_TableSetupColumn(ctx, "#", fixed, 36)
    -- 20 px = kropka (8) + poziomy CellPadding z obu stron (2 x 6).
    reaper.ImGui_TableSetupColumn(ctx, "##status", fixed, 20)
    reaper.ImGui_TableSetupColumn(ctx, T("table.col_name"), 0, char_visible and W_NAME or (W_NAME + W_CHAR))
    for _, i in ipairs(visible_extras) do
      if i == state.character_col_index then
        reaper.ImGui_TableSetupColumn(ctx, extra_labels[i], 0, W_CHAR)
      elseif i == state.mc_column_index then
        -- Kolumna MC trzyma "Tak"/"Nie", wiec staly, waski slupek wystarcza.
        reaper.ImGui_TableSetupColumn(ctx, extra_labels[i], fixed, 80)
      else
        reaper.ImGui_TableSetupColumn(ctx, extra_labels[i], fixed, 190)
      end
    end
    reaper.ImGui_TableSetupColumn(ctx, T("table.col_text"), 0, W_TEXT)
    reaper.ImGui_TableSetupScrollFreeze(ctx, 0, 1)
    reaper.ImGui_TableHeadersRow(ctx)

    if not reaper.ImGui_ValidatePtr(state._clipper, 'ImGui_ListClipper*') then
      state._clipper = reaper.ImGui_CreateListClipper(ctx)
    end
    local clipper = state._clipper
    local filtered = state.filtered
    local span_flag = reaper.ImGui_SelectableFlags_SpanAllColumns()

    -- === Auto-przewijanie do wybranej kwestii ==============================
    -- Po auto-przejsciu (select_next) wybor potrafi wyladowac daleko poza
    -- widokiem - przy wlaczonym skip_recorded nawet o kilkanascie wierszy - a
    -- pasek przewijania zostaje na miejscu i aktor traci swoja kwestie z oczu.
    --
    -- Celu NIE liczymy sami. Dwa wczesniejsze podejscia (commity 4b504ff i
    -- befc03b) liczyly go z wysokosci wiersza mierzonej w tej petli i konczyly
    -- skokiem na sam dol tabeli - dlaczego dokladnie, opisuje naglowek
    -- vosan_scroll.lua. Tutaj tylko wymuszamy zlozenie wybranego wiersza, a
    -- pozycje wyznacza ImGui_SetScrollHereY z gotowego prostokata tego wiersza
    -- (patrz nizej).
    local scroll_to, scroll_id = scroll.pending_item(state)

    reaper.ImGui_ListClipper_Begin(clipper, #filtered)
    if scroll_to then
      -- Wiersz poza widokiem normalnie w ogole nie trafia do klatki, wiec nie
      -- byloby na czym oprzec przewijania. IncludeItemByIndex MUSI byc wolane
      -- po ListClipper_Begin i PRZED pierwszym Step - taka jest kolejnosc w
      -- dokumentacji ReaImGui (funkcja jest od v0.9; pcall zostawia starsze
      -- wersje bez przewijania zamiast z bledem).
      pcall(reaper.ImGui_ListClipper_IncludeItemByIndex, clipper, scroll_to)
    end
    while reaper.ImGui_ListClipper_Step(clipper) do
      local display_start, display_end = reaper.ImGui_ListClipper_GetDisplayRange(clipper)
      for row_i = display_start, display_end - 1 do
        local idx = filtered[row_i + 1]
        local row = state.rows[idx]
        if row then
          reaper.ImGui_TableNextRow(ctx)

          -- Priorytet kolorow: wybrana (pomaranczowy) > nagrana (zielony) >
          -- kwestia aktualnie nagrywanej postaci (niebieski) > kwestia
          -- drugiej postaci w arkuszu, tylko kontekst (ciemnoszary).
          local color = nil
          if idx == state.selected then
            color = COLOR_SELECTED
          elseif row.recorded then
            color = COLOR_RECORDED
          elseif state.mc_column_index then
            color = vosan_state.row_matches_target(state, row) and COLOR_TARGET or COLOR_CONTEXT
          end

          -- Kropka statusu pokazuje "nagrana" niezaleznie od tego, czy wiersz
          -- jest akurat wybrany - kolor tekstu tej informacji nie unosil.
          local dot_color = color
          if row.recorded then
            dot_color = COLOR_RECORDED
          end

          reaper.ImGui_TableNextColumn(ctx)
          if color then reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), color) end
          reaper.ImGui_Text(ctx, tostring(row.n))
          if color then reaper.ImGui_PopStyleColor(ctx) end

          reaper.ImGui_TableNextColumn(ctx)
          status_dot(ctx, dl, dot_color)

          reaper.ImGui_TableNextColumn(ctx)
          if color then reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), color) end
          -- etykieta jest skladana raz, przy wczytaniu pliku (vosan_state)
          -- Wiersz bez nazwy skryptu nie ma gotowej etykiety (patrz load_rows):
          -- napis zalezy od jezyka.
          local label = row.ui_label or (T("table.no_name") .. "##vosanrow" .. row.n)
          local clicked = reaper.ImGui_Selectable(ctx, label, idx == state.selected, span_flag)
          if color then reaper.ImGui_PopStyleColor(ctx) end

          -- SetScrollHereY liczy cel z OSTATNIO zlozonej linii, wiec musi stac
          -- tutaj - przy wierszu, o ktory chodzi - a nie po petli.
          if scroll_to and row_i == scroll_to then
            pcall(reaper.ImGui_SetScrollHereY, ctx, scroll.CENTER_RATIO)
            scroll.mark_done(state, scroll_id)
          end

          if clicked then
            state.selected = idx
          end

          for _, i in ipairs(visible_extras) do
            reaper.ImGui_TableNextColumn(ctx)
            local val = row.extras[i] or ""
            if i == state.mc_column_index and val ~= "" then
              -- Krotka wartosc w waskiej kolumnie czyta sie lepiej wysrodkowana.
              local cell_w = reaper.ImGui_GetContentRegionAvail(ctx)
              local ok_w, text_w = pcall(reaper.ImGui_CalcTextSize, ctx, val)
              if ok_w and text_w and cell_w and text_w < cell_w then
                reaper.ImGui_SetCursorPosX(ctx,
                  reaper.ImGui_GetCursorPosX(ctx) + (cell_w - text_w) * 0.5)
              end
            end
            colored_label(ctx, TXT_SECOND, val)
          end

          reaper.ImGui_TableNextColumn(ctx)
          if color then reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), color) end
          reaper.ImGui_Text(ctx, row.text)
          if color then reaper.ImGui_PopStyleColor(ctx) end
        end
      end
    end

    -- Siatka bezpieczenstwa na wypadek, gdyby wybrany wiersz mimo wszystko nie
    -- trafil do tej klatki (starsza wersja ReaImGui bez IncludeItemByIndex,
    -- wiec pcall wyzej nic nie zrobil). Bez tego pending_item przeszukiwaloby
    -- cala przefiltrowana liste w kazdej klatce, w kolko. Tabela zachowuje sie
    -- wtedy jak przed zmiana - po prostu nie przewija - zamiast obciazac petle.
    if scroll_to then
      scroll.mark_done(state, scroll_id)
    end

    reaper.ImGui_EndTable(ctx)
  end
end

local function refresh_regions_if_needed(state)
  local now = reaper.time_precise()
  if state.regions_dirty or (now - (state._last_region_refresh or 0)) > REGION_REFRESH_INTERVAL then
    local names_set = regions.get_region_names_set()
    vosan_state.refresh_recorded_status(state, names_set)
    state._last_region_refresh = now
    state.regions_dirty = false
  end
end

-- === Skroty klawiszowe (Ctrl+R / Spacja / Ctrl+Z / Ctrl+W / Ctrl+C / Ctrl+S) =======
-- Aktor nagrywa z rekami zajetymi sluchawkami/mikrofonem - przelaczanie
-- fokusu do okna Reapera tylko po to, zeby nacisnac R albo spacje, jest
-- realnym tarciem przy KAZDYM ujeciu. Te skroty dzialaja z fokusem na oknie
-- VOSAN i wolaja transport Reapera bezposrednio (CSurf_On*), bo okno ReaImGui
-- ma wlasny fokus klawiatury i nie przekazuje go domyslnie do globalnych
-- skrotow Reapera.
--
-- FocusedFlags_RootAndChildWindows jest konieczne, nie kosmetyczne: tabela
-- kwestii ma TableFlags_ScrollY (patrz draw_table), wiec ma WLASNE
-- wewnetrzne okno-dziecko do przewijania. Zwykle IsWindowFocused (bez flag)
-- patrzy tylko na okno w ktorym akurat jestesmy w stosie ID - po kliknieciu
-- wiersza w tabeli zwrocilby false, mimo ze cale okno VOSAN nadal ma fokus
-- systemowy.
local function shortcuts_active(ctx)
  return reaper.ImGui_IsWindowFocused(ctx, reaper.ImGui_FocusedFlags_RootAndChildWindows())
    and not reaper.ImGui_IsAnyItemActive(ctx)
end

--- Ctrl+R startuje nagrywanie, Spacja je zatrzymuje - zawsze dokladnie jedno
--- z dwoch, bez toggle'a. Guard po aktualnym stanie transportu (bit &4 z
--- GetPlayState - ten sam, ktorego uzywa vosan_recorder) dziala poprawnie
--- niezaleznie od tego, czy CSurf_OnRecord/OnStop przelaczaja stan czy go
--- ustawiaja wprost - wolamy je tylko wtedy, gdy wiadomo jaki bedzie efekt.
local function handle_transport_shortcuts(ctx)
  if not shortcuts_active(ctx) then return end
  local mods = reaper.ImGui_GetKeyMods(ctx)

  if mods == reaper.ImGui_Mod_Ctrl()
    and reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_R(), false)
    and (reaper.GetPlayState() & 4) == 0 then
    reaper.CSurf_OnRecord()
  end

  if mods == reaper.ImGui_Mod_None()
    and reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_Space(), false)
    and (reaper.GetPlayState() & 4) == 4 then
    reaper.CSurf_OnStop()
  end
end

--- Ctrl+Z cofa kwestie: usuwa SAM region (item zostaje na timeline'ie) i
--- ustawia wybor na cofnietej kwestii. Cel wyznacza
--- vosan_state.find_undo_target - wybrana kwestia, jesli ma region, a w innym
--- przypadku najblizsza wczesniejsza z regionem. Nie ma pamieci "ostatniego
--- ujecia", wiec skrot dziala dowolna liczbe razy z rzedu.
---
--- Ctrl+W jest odwrotnoscia: region wokol jednego zaznaczonego itemu dostaje
--- nazwe wybranej kwestii, dalej jak po nagraniu (auto-przejscie, kursor).
--- Cala logika jest w vosan_take - tu tylko klawisz i komunikat.
local UNDO_NOTICE_SECONDS = 1.5
-- Odmowa (Ctrl+W albo Ctrl+Z) mowi aktorowi, co ma poprawic - potrzebuje
-- czasu na przeczytanie.
local REFUSAL_NOTICE_SECONDS = 3.0

local function ctrl_key_pressed(ctx, key)
  return shortcuts_active(ctx)
    and reaper.ImGui_GetKeyMods(ctx) == reaper.ImGui_Mod_Ctrl()
    and reaper.ImGui_IsKeyPressed(ctx, key, false)
end

local function show_notice(state, ok, text)
  state.undo_notice = { text = text,
    until_t = reaper.time_precise() + (ok and UNDO_NOTICE_SECONDS or REFUSAL_NOTICE_SECONDS) }
end

local function handle_undo_shortcut(ctx, state)
  if not ctrl_key_pressed(ctx, reaper.ImGui_Key_Z()) then return end
  show_notice(state, take.undo_line(state))
end

local function handle_assign_shortcut(ctx, state)
  if not ctrl_key_pressed(ctx, reaper.ImGui_Key_W()) then return end
  show_notice(state, take.assign_selected_item(state))
end

--- Ctrl+C kopiuje do schowka tresc aktualnie wybranej kwestii (ta z duzej
--- czcionki w panelu "TERAZ NAGRYWASZ"). Kopiujemy surowe row.text, nie
--- zastepczy napis "(brak tresci)". Podczas edycji pola tekstowego
--- shortcuts_active zwraca false, wiec Ctrl+C w szukajce dziala systemowo.
local function handle_copy_shortcut(ctx, state)
  if not shortcuts_active(ctx) then return end
  if reaper.ImGui_GetKeyMods(ctx) ~= reaper.ImGui_Mod_Ctrl()
    or not reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_C(), false) then
    return
  end

  local row = state.selected and state.rows[state.selected]
  local text
  if row and row.text ~= "" then
    text = T("key.copied")
    pcall(reaper.ImGui_SetClipboardText, ctx, row.text)
  else
    text = T("key.nothing_to_copy")
  end
  state.undo_notice = { text = text,
    until_t = reaper.time_precise() + UNDO_NOTICE_SECONDS }
end

--- Ctrl+S zapisuje biezacy projekt REAPERa (jak File: Save project).
--- Projekt bez nazwy: REAPER sam otwiera okno "Save As".
--- Podczas nagrywania odmawiamy - zapis w trakcie nagrania nie jest celem.
local function handle_save_shortcut(ctx, state)
  if not ctrl_key_pressed(ctx, reaper.ImGui_Key_S()) then return end
  if (reaper.GetPlayState() & 4) == 4 then
    show_notice(state, false, T("key.save_while_rec"))
    return
  end
  reaper.Main_SaveProject(0, false)
  show_notice(state, true, T("key.saved"))
end

function M.draw_contents(ctx, state)
  handle_transport_shortcuts(ctx)
  handle_undo_shortcut(ctx, state)
  handle_assign_shortcut(ctx, state)
  handle_copy_shortcut(ctx, state)
  handle_save_shortcut(ctx, state)

  local dl = get_draw_list(ctx)

  draw_file_controls(ctx, state)
  draw_messages(ctx, state, dl)
  draw_now_recording_panel(ctx, state, dl)
  draw_settings_panel(ctx, state)
  draw_filter_controls(ctx, state, dl)
  draw_table(ctx, state, dl)
end

--- Rysuje jedna klatke okna. Zwraca `open` (false gdy realizator zamknal okno).
--- ImGui_End wolamy WYLACZNIE gdy ImGui_Begin zwrocil visible=true (zasada
--- ReaImGui; inaczej niz w czystym Dear ImGui). Gdy okno jest zwiniete
--- (strzalka w lewym gornym rogu) Begin zwraca false, a wywolanie End dawalo
--- "Calling End() too many times" i niszczylo kontekst. Zwiniecie zapisuje sie
--- w imgui.ini, wiec bez resetu skrypt wstawalby zwiniety przy kazdym starcie
--- - dlatego pierwsza klatka sesji rozwija okno (SetNextWindowCollapsed).
--- Jesli draw_contents rzuci blad po udanym Begin, End nadal musi pasowac do
--- Begin, wiec Begin/draw_contents sa w pcall, a End wolane jest osobno.
---
--- PushStyleVar musi zajsc PRZED Begin (inaczej WindowPadding nie zadziala na
--- to okno), a odpowiadajace mu Pop - po End, bezwarunkowo. Liczby pushy sa
--- liczone, bo czesc stalych Col_*/StyleVar_* moze nie istniec w danej wersji
--- ReaImGui.
-- Kolory okna dla aktora. Tlo okna bierze z push_theme_colors (BG_WINDOW).
local PROMPTER_COLORS = {
  cue = TXT_CUE,
  speaker = TXT_REGION,
  counter = TXT_SECOND,
  main = TXT_MAIN,
  done = COLOR_RECORDED,
  rec = COLOR_WARNING,
}

--- Okno dla aktora - osobny pcall, zeby jego blad nie zatrzymywal okna
--- glownego. Blad trafia do konsoli REAPERa.
local function prompter_frame(ctx, state)
  if not state.prompter_open then return end
  local ok, err = pcall(prompter.frame, ctx, state, {
    font = big_font_v10,
    push_big_font = push_big_font,
    colors = PROMPTER_COLORS,
  })
  if not ok then
    reaper.ShowConsoleMsg(T("boot.console.prompter", tostring(err)))
  end
end

function M.frame(ctx, state)
  -- Odswiezenie statusu regionow stoi PRZED Begin: licznik w oknie dla aktora
  -- ma byc swiezy takze wtedy, gdy okno glowne jest niewidoczne.
  refresh_regions_if_needed(state)

  local n_vars = push_theme_vars(ctx)
  local n_cols = push_theme_colors(ctx)

  local began = false
  local open = true

  local ok, err = pcall(function()
    reaper.ImGui_SetNextWindowSize(ctx, 1240, 820, reaper.ImGui_Cond_FirstUseEver())
    pcall(reaper.ImGui_SetNextWindowCollapsed, ctx, false, reaper.ImGui_Cond_Once())
    local visible
    visible, open = reaper.ImGui_Begin(ctx, 'VOSAN - Voice Over Script Auto Namer', true,
      reaper.ImGui_WindowFlags_NoCollapse())
    if visible then
      began = true
      M.draw_contents(ctx, state)
    end
  end)

  if began then
    pcall(reaper.ImGui_End, ctx)
  end

  -- Po End okna glownego, ale w tych samych pushach stylu.
  prompter_frame(ctx, state)

  if n_cols > 0 then
    pcall(reaper.ImGui_PopStyleColor, ctx, n_cols)
  end
  if n_vars > 0 then
    pcall(reaper.ImGui_PopStyleVar, ctx, n_vars)
  end

  if not ok then
    error(err, 0)
  end

  return open
end

return M
