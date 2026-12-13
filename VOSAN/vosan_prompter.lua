-- vosan_prompter.lua
-- Okno "suflera" dla aktora w kabinie: tylko biezaca kwestia, mozliwie duza
-- czcionka, plus nazwa postaci, licznik postepu i wskaznik nagrywania.
--
-- To drugie okno w TYM SAMYM kontekscie ImGui co okno glowne (patrz
-- vosan_ui.M.frame). W ReaImGui kazde okno najwyzszego poziomu jest osobnym
-- oknem systemowym, wiec realizator przeciaga je na monitor w kabinie. Sufler
-- czyta ten sam `state` w kazdej klatce, wiec przeskakuje razem z wyborem w
-- tabeli bez zadnej dodatkowej synchronizacji.
--
-- Ten plik NIE wymaga vosan_ui (cykl require). Kolory i czcionke dostaje w
-- argumencie `opts`. Przy ladowaniu modulu nie ma odwolan do reaper.* - czesc
-- czysta (zawijanie, dopasowanie rozmiaru, nazwa postaci) jest testowana w
-- tests/test_prompter.lua bez REAPERa.
--
-- Zawijanie jest wlasne, a nie przez TextWrapped: linie rysujemy sami, wiec to,
-- co zmierzylismy, jest dokladnie tym, co trafia na ekran. Pomiar uzywa tylko
-- 2-argumentowego CalcTextSize, juz sprawdzonego w vosan_ui.

local vosan_state = require("vosan_state")

local M = {}
local T = require("vosan_i18n").T

M.MIN_SIZE = 24
M.MAX_SIZE = 160
M.INFO_SIZE = 22 -- czcionka paska z nazwa postaci i licznikiem
M.REC_BORDER = 4 -- grubosc ramki nagrywania w px
M.CUE_PAD = 36 -- margines wokol tresci kwestii (ramka i REC jej nie zaslaniaja)
M.BAR_W = 220 -- szerokosc paska postepu w pasku informacji
-- Krok rozmiaru czcionki. ReaImGui 0.10 rasteryzuje kazdy nowy rozmiar
-- podany w PushFont, wiec przy zmianie rozmiaru okna krok 4 px ogranicza
-- liczbe rozmiarow w atlasie czcionek.
M.SIZE_STEP = 4

-- === Czesc czysta ==========================================================

--- Dzieli `text` na linie nie szersze niz `max_w`. `measure_w(s)` zwraca
--- szerokosc napisu. Znak nowej linii w kwestii zawsze lamie linie. Slowo
--- dluzsze niz `max_w` zostaje samo w swojej linii (nie tniemy slow) - wtedy
--- linia jest za szeroka, co fit_font_size traktuje jako "nie miesci sie".
function M.wrap_lines(text, max_w, measure_w)
  local lines = {}
  text = tostring(text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
  for para in (text .. "\n"):gmatch("([^\n]*)\n") do
    local cur = nil
    for word in para:gmatch("%S+") do
      if cur == nil then
        cur = word
      else
        local candidate = cur .. " " .. word
        if measure_w(candidate) <= max_w then
          cur = candidate
        else
          lines[#lines + 1] = cur
          cur = word
        end
      end
    end
    lines[#lines + 1] = cur or ""
  end
  return lines
end

--- Czy tekst w danym rozmiarze miesci sie w prostokacie avail_w x avail_h.
--- Zwraca (miesci_sie, linie).
local function fits(text, avail_w, avail_h, measure_w, line_h)
  local lines = M.wrap_lines(text, avail_w, measure_w)
  if #lines * line_h > avail_h then return false, lines end
  for _, l in ipairs(lines) do
    if measure_w(l) > avail_w then return false, lines end
  end
  return true, lines
end

--- Najwiekszy rozmiar czcionki z przedzialu [min_size, max_size], przy ktorym
--- `text` zawiniety do avail_w miesci sie w avail_h. Gdy nie miesci sie nawet
--- najmniejszy, zwraca min_size (lepiej przewinac wzrokiem niz nic nie widziec).
---
--- `with_size(size, cb)` ustawia czcionke w rozmiarze `size`, wola
--- `cb(measure_w, line_h)` i zwraca jego wynik (w REAPERze: PushFont / PopFont
--- wokol pomiaru). `step` (domyslnie 1): sprawdzane sa tylko rozmiary
--- min_size + k*step. Zwraca (rozmiar, linie w tym rozmiarze).
function M.fit_font_size(text, avail_w, avail_h, with_size, min_size, max_size, step)
  step = step or 1
  local function try(size)
    return with_size(size, function(measure_w, line_h)
      return fits(text, avail_w, avail_h, measure_w, line_h)
    end)
  end

  local lo, hi = 0, (max_size - min_size) // step
  local best, best_lines = nil, nil
  while lo <= hi do
    local mid = (lo + hi) // 2
    local size = min_size + mid * step
    local ok, lines = try(size)
    if ok then
      best, best_lines = size, lines
      lo = mid + 1
    else
      hi = mid - 1
    end
  end

  if not best then
    local _, lines = try(min_size)
    return min_size, lines
  end
  return best, best_lines
end

--- Kto mowi te kwestie. Wiersz glownego bohatera (kolumna MC = "Tak") dostaje
--- etykiete kolumny MC (w produkcyjnym arkuszu to imie bohatera). Pozostale -
--- wartosc kolumny postaci bez rozszerzenia pliku. Zwraca "" gdy brak danych.
function M.speaker_name(state, row)
  if not row then return "" end
  if state.mc_column_index and row.is_mc then
    local label = state.extra_labels and state.extra_labels[state.mc_column_index]
    if label and label ~= "" then return label end
    return "MC"
  end
  local i = state.character_col_index
  local val = i and row.extras and row.extras[i]
  if not val or val == "" then return "" end
  return vosan_state.character_base_name(val) or ""
end

-- === Czesc rysujaca (tylko w REAPERze) =====================================

local fit_cache = { key = nil, size = nil, lines = nil }

local function flag(fn)
  if type(fn) ~= "function" then return 0 end
  local ok, v = pcall(fn)
  if ok and type(v) == "number" then return v end
  return 0
end

local function text_w(ctx, s)
  local ok, w = pcall(reaper.ImGui_CalcTextSize, ctx, s)
  if ok and w then return w end
  return 0
end

local function line_height(ctx)
  local ok, h = pcall(reaper.ImGui_GetTextLineHeight, ctx)
  if ok and h then return h end
  return 16
end

--- Rysuje `cb` z czcionka v0.10 w rozmiarze `size`. Bez czcionki - zwyklym
--- fontem. PopFont tylko wtedy, gdy PushFont sie udal.
local function with_font(ctx, font, size, cb)
  local pushed = false
  if font then
    pushed = pcall(reaper.ImGui_PushFont, ctx, font, size)
  end
  local a, b = cb()
  if pushed then pcall(reaper.ImGui_PopFont, ctx) end
  return a, b
end

local function colored(ctx, color, s)
  reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), color)
  reaper.ImGui_Text(ctx, s)
  reaper.ImGui_PopStyleColor(ctx)
end

--- Pasek informacji u gory okna: postac (lewo), REC przy nagrywaniu (srodek),
--- postep nagrywania (prawo): zielony pasek, "nagrane / wszystkie" i procent -
--- ten sam licznik co w pasku gornym okna glownego.
local function draw_info_bar(ctx, state, row, opts, full_w, recording)
  local c = opts.colors
  local x0, y0 = reaper.ImGui_GetCursorPos(ctx)
  with_font(ctx, opts.font, M.INFO_SIZE, function()
    local lh = line_height(ctx)
    local name = M.speaker_name(state, row)
    colored(ctx, c.speaker, name ~= "" and name or " ")

    if recording then
      -- Kropka + "REC" na srodku paska. Kropka przez DrawList, bo czcionka
      -- nie musi miec znaku kola.
      local label = "REC"
      local dot = lh * 0.6
      local block = dot + 8 + text_w(ctx, label)
      local x = x0 + (full_w - block) * 0.5
      reaper.ImGui_SetCursorPos(ctx, x, y0)
      local sx, sy = reaper.ImGui_GetCursorScreenPos(ctx)
      local ok, dl = pcall(reaper.ImGui_GetWindowDrawList, ctx)
      if ok and dl then
        pcall(reaper.ImGui_DrawList_AddCircleFilled, dl, sx + dot * 0.5, sy + lh * 0.5,
          dot * 0.5, c.rec)
      end
      reaper.ImGui_SetCursorPos(ctx, x + dot + 8, y0)
      colored(ctx, c.rec, label)
    end

    local total = state.target_total or 0
    if total > 0 then
      local done = state.target_recorded or 0
      local finished = done >= total
      local counter = string.format("%d / %d", done, total)
      local pct = string.format("%d%%", math.floor(done * 100 / total))
      local gap = 12
      local w_counter, w_pct = text_w(ctx, counter), text_w(ctx, pct)
      local block = M.BAR_W + gap + w_counter + gap + w_pct
      local x = math.max(x0 + full_w - block, x0)
      reaper.ImGui_SetCursorPos(ctx, x, y0)
      -- Kolor wypelnienia (PlotHistogram) ustawia push_theme_colors w vosan_ui.
      local shown = pcall(reaper.ImGui_ProgressBar, ctx, done / total, M.BAR_W, lh, "")
      local tx = x + (shown and (M.BAR_W + gap) or 0)
      reaper.ImGui_SetCursorPos(ctx, tx, y0)
      colored(ctx, finished and c.done or c.counter, counter)
      reaper.ImGui_SetCursorPos(ctx, tx + w_counter + gap, y0)
      colored(ctx, finished and c.done or c.main, pct)
    end

    -- Kursor pod paskiem, niezaleznie od tego, co narysowano jako ostatnie.
    reaper.ImGui_SetCursorPos(ctx, x0, y0 + lh)
    reaper.ImGui_Dummy(ctx, 1, 1)
  end)
end

local function draw_cue(ctx, state, row, opts)
  local avail_w, avail_h = reaper.ImGui_GetContentRegionAvail(ctx)
  if not avail_w or not avail_h then return end
  -- Margines z kazdej strony: tekst nie dochodzi do ramki nagrywania.
  local pad = M.CUE_PAD
  avail_w, avail_h = avail_w - 2 * pad, avail_h - 2 * pad
  if avail_w <= 0 or avail_h <= 0 then return end
  local text = row and row.text or ""
  if text == "" then return end

  local size, lines
  local key = table.concat({ tostring(state.selected), text,
    math.floor(avail_w), math.floor(avail_h) }, "\0")
  if fit_cache.key == key then
    size, lines = fit_cache.size, fit_cache.lines
  elseif opts.font then
    size, lines = M.fit_font_size(text, avail_w, avail_h, function(sz, cb)
      return with_font(ctx, opts.font, sz, function()
        return cb(function(s) return text_w(ctx, s) end, line_height(ctx))
      end)
    end, M.MIN_SIZE, M.MAX_SIZE, M.SIZE_STEP)
    fit_cache.key, fit_cache.size, fit_cache.lines = key, size, lines
  end

  -- Bez czcionki v0.10 nie ma rozmiaru dynamicznego - stala duza czcionka z
  -- vosan_ui (push_big_font) i to samo zawijanie, bez dopasowania.
  local function draw_lines()
    local lh = line_height(ctx)
    if not lines then
      lines = M.wrap_lines(text, avail_w, function(s) return text_w(ctx, s) end)
    end
    local x0, y0 = reaper.ImGui_GetCursorPos(ctx)
    x0, y0 = x0 + pad, y0 + pad
    local block_h = #lines * lh
    local y = y0 + math.max((avail_h - block_h) * 0.5, 0)
    for _, l in ipairs(lines) do
      local w = text_w(ctx, l)
      reaper.ImGui_SetCursorPos(ctx, x0 + math.max((avail_w - w) * 0.5, 0), y)
      colored(ctx, opts.colors.cue, l)
      y = y + lh
    end
  end

  if opts.font then
    with_font(ctx, opts.font, size, draw_lines)
  else
    local pushed = false
    if opts.push_big_font then pushed = pcall(opts.push_big_font, ctx) end
    draw_lines()
    if pushed then pcall(reaper.ImGui_PopFont, ctx) end
  end
end

--- Cienka czerwona ramka przy krawedziach okna w czasie nagrywania. Napis
--- REC jest w pasku informacji (draw_info_bar), wiec nie zaslania kwestii.
--- Rysowana PO tresci przez DrawList, wiec nie zmienia ukladu. Lista rysowania
--- okna jest przycinana do obszaru tresci (bez paska tytulu i czesci
--- paddingu), wiec na czas ramki ustawiamy przyciecie do calego okna.
local function draw_rec_border(ctx, opts)
  local ok, dl = pcall(reaper.ImGui_GetWindowDrawList, ctx)
  if not ok or not dl then return end
  local wx, wy = reaper.ImGui_GetWindowPos(ctx)
  local ww, wh = reaper.ImGui_GetWindowSize(ctx)
  local t = M.REC_BORDER
  local h = t * 0.5
  local clip = pcall(reaper.ImGui_DrawList_PushClipRect, dl, wx, wy, wx + ww, wy + wh, false)
  pcall(reaper.ImGui_DrawList_AddRect, dl, wx + h, wy + h, wx + ww - h, wy + wh - h,
    opts.colors.rec, 0, 0, t)
  if clip then pcall(reaper.ImGui_DrawList_PopClipRect, dl) end
end

--- Rysuje okno suflera. Zamkniecie krzyzykiem zapisuje stan w ExtState.
--- Flagi NoFocusOnAppearing i NoNav: okno otwierane przy starcie (stan
--- zapamietany) nie moze zabrac fokusu oknu glownemu - inaczej skroty
--- Ctrl+R / Spacja nie dzialaja, dopoki realizator nie kliknie VOSAN.
function M.frame(ctx, state, opts)
  local flags = flag(reaper.ImGui_WindowFlags_NoCollapse)
    | flag(reaper.ImGui_WindowFlags_NoFocusOnAppearing)
    | flag(reaper.ImGui_WindowFlags_NoNav)

  pcall(reaper.ImGui_SetNextWindowSize, ctx, 900, 400, reaper.ImGui_Cond_FirstUseEver())
  local visible, open = reaper.ImGui_Begin(ctx, T("prompter.title") .. "###vosan_prompter", true, flags)
  if visible then
    local ok, err = pcall(function()
      local row = state.selected and state.rows[state.selected]
      local full_w = reaper.ImGui_GetContentRegionAvail(ctx) or 0
      local recording = (reaper.GetPlayState() & 4) == 4
      draw_info_bar(ctx, state, row, opts, full_w, recording)
      draw_cue(ctx, state, row, opts)
      if recording then
        draw_rec_border(ctx, opts)
      end
    end)
    -- End musi pasowac do udanego Begin takze po bledzie w tresci.
    pcall(reaper.ImGui_End, ctx)
    if not ok then error(err, 0) end
  end

  if open == false then
    state.prompter_open = false
    reaper.SetExtState("VOSAN", "prompter_open", "0", true)
  end
end

return M
