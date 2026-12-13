-- vosan_take.lua
-- Przypisywanie i cofanie kwestii. Wspolna logika dla trzech wejsc:
--   - koniec nagrywania (VOSAN.lua:on_recording_finished -> commit),
--   - Ctrl+W: przypisanie zaznaczonego itemu do wybranej kwestii,
--   - Ctrl+Z: cofniecie kwestii (usuniecie jej regionu).
-- Stan "nagrane" to wylacznie obecnosc regionu o nazwie skryptu - modul nie
-- trzyma historii ujec, wiec cofanie dziala dowolna liczbe razy i takze po
-- ponownym uruchomieniu skryptu.
-- Bez ReaImGui: UI tylko wola te funkcje i pokazuje zwrocony komunikat.

local vosan_state = require("vosan_state")
local regions = require("vosan_regions")
local T = require("vosan_i18n").T

local M = {}

--- Zapisuje zakres [start_pos, end_pos] jako ujecie aktualnie wybranej
--- kwestii: tworzy/zastepuje region, robi auto-przejscie i przesuwa kursor
--- edycji. Zwraca nazwe utworzonego regionu.
function M.commit(state, start_pos, end_pos)
  local recorded_row = state.selected and state.rows[state.selected]
  local name

  if recorded_row and recorded_row.script_name_safe ~= "" then
    name = recorded_row.script_name_safe
  elseif recorded_row then
    name = T("take.unassigned_prefix") .. os.date("%Y%m%d_%H%M%S")
    state.last_warning = T("take.no_script_name", name)
  else
    name = T("take.unassigned_prefix") .. os.date("%Y%m%d_%H%M%S")
    state.last_warning = T("take.no_line_selected", name)
  end

  regions.create_or_replace_region(name, start_pos, end_pos)
  state.regions_dirty = true

  if recorded_row and recorded_row.script_name_safe ~= "" and state.auto_advance then
    vosan_state.select_next(state)
  end

  -- Przesuwa kursor edycji na koniec wlasnie nagranej kwestii (+ zapasu), zeby
  -- realizator mogl od razu nacisnac Record na kolejne ujecie bez recznego
  -- przestawiania kursora na timeline'ie.
  if state.auto_move_cursor then
    reaper.SetEditCurPos(end_pos + (state.post_record_gap or 0), true, false)
  end

  return name
end

--- Ctrl+W: tworzy region wokol JEDNEGO zaznaczonego itemu i nadaje mu nazwe
--- wybranej kwestii - dalej tak samo jak po nagraniu (commit). Sluzy do
--- przywrocenia kwestii cofnietej "o jedna za duzo".
--- Zwraca ok (boolean) i komunikat dla aktora.
function M.assign_selected_item(state)
  -- W trakcie nagrywania i tuz po Stop (watcher jeszcze nie przypisal nowego
  -- itemu) reczne przypisanie zrobiloby drugie auto-przejscie obok tego z
  -- watchera.
  if (reaper.GetPlayState() & 4) == 4 or state.recorder_pending then
    return false, T("take.assign_while_rec")
  end

  local row = state.selected and state.rows[state.selected]
  if not row then
    return false, T("take.assign_no_line")
  end
  if row.script_name_safe == "" then
    return false, T("take.assign_no_name")
  end

  local count = reaper.CountSelectedMediaItems(0)
  if count == 0 then
    return false, T("take.assign_select_one")
  elseif count > 1 then
    return false, T("take.assign_too_many", count)
  end

  local item = reaper.GetSelectedMediaItem(0, 0)
  if not item then
    return false, T("take.assign_select_one")
  end
  local pos = reaper.GetMediaItemInfo_Value(item, "D_POSITION")
  local len = reaper.GetMediaItemInfo_Value(item, "D_LENGTH")

  local name = M.commit(state, pos, pos + len)
  return true, T("take.assigned", name)
end

--- Ctrl+Z: usuwa region kwestii wskazanej przez vosan_state.find_undo_target
--- i ustawia na niej wybor. Item zostaje na timeline'ie.
--- Zwraca ok (boolean) i komunikat dla aktora.
function M.undo_line(state)
  -- Cofniecie zmienia wybrana kwestie. W trakcie nagrywania i tuz po Stop
  -- watcher nazwalby wtedy nowy region nazwa wlasnie cofnietej kwestii.
  if (reaper.GetPlayState() & 4) == 4 or state.recorder_pending then
    return false, T("take.undo_while_rec")
  end

  -- row.recorded jest odswiezane okresowo (vosan_ui), a Ctrl+Z moze przyjsc
  -- zaraz po nagraniu albo po recznej zmianie regionow - cel trzeba wyznaczyc
  -- na aktualnych danych.
  vosan_state.refresh_recorded_status(state, regions.get_region_names_set())

  local target = vosan_state.find_undo_target(state)
  if not target then
    return false, T("take.undo_nothing")
  end

  local name = state.rows[target].script_name_safe
  regions.delete_regions_by_name(name)
  state.selected = target

  vosan_state.refresh_recorded_status(state, regions.get_region_names_set())
  state.regions_dirty = true
  return true, T("take.undone", name)
end

return M
