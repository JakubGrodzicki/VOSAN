# VOSAN — Voice Over Script Auto Namer

[Polska wersja](README.md)

VOSAN is a script for REAPER. The script names voice-over recordings automatically. VOSAN creates named regions on the timeline during recording.

Work procedure:
1. Select a line from the list in the VOSAN window.
2. Start recording with the standard REAPER transport.
3. Stop recording.
4. VOSAN detects the end of the recording automatically.
5. VOSAN creates a region around the recorded item.
6. VOSAN names the region after the selected line.

After the session ends, export the audio files. The button "Render this character's takes" prepares a batch render with one click.

## Input file format

VOSAN supports CSV and XLSX files.

> **Key rule:**
> - **The first column is ALWAYS the script name.**
> - **The last column is ALWAYS the line text.**
> This rule applies regardless of the number of columns or the presence of a header in the file.

Column structure in the file:

1. **First column (required):** Contains the script name. VOSAN uses this value as the name of the created region.
2. **Last column (required):** Contains the dubbing line text.
3. **Middle columns (optional):** Can contain any auxiliary data (for example the source file name or the character marker). VOSAN shows them in the table and in the "NOW RECORDING" panel.

The file can contain two columns (name and text) or more.

Example file with four columns:

| Script name       | Source file | MC  | Text                                      |
|-------------------|-------------|-----|-------------------------------------------|
| DIA_Guard_01_01   | Guard.json  | No  | Stop! Who goes there?                     |
| DIA_Hero_03_01    | Hero.json   | Yes | Something is wrong here, I must be careful. |

The first row of the file can contain column headers. If the file has a header, select the option "First row is a header" in the VOSAN window. The column names then appear as labels in the table and in the "NOW RECORDING" panel.

VOSAN recognizes the character column by its header. The header name is not case-sensitive. These header names are recognized:
- `plik źródłowy`
- `plik zrodlowy`
- `postać`
- `postac`
- `character`
- `source file`
- `speaker`
- `postava`

If no header matches, VOSAN uses the second column as the character column.

The MC column is the column with the header `MC`. If there is no such header, VOSAN uses the third column.

These values mark the main character (MC). The comparison is not case-sensitive and ignores spaces:
- `Tak`
- `Yes`
- `True`
- `1`
- `Ano`

All other values mean NPC (non-player character).

## Installation

Do these steps on each computer on which you run VOSAN.

> **Required REAPER version:** The function "Render this character's takes" requires REAPER **7.62 or newer**. This version lets the script select regions. VOSAN then opens the render window with the values `Source: Master mix` and `Bounds: Selected regions`.
>
> Older REAPER versions do not have this function. VOSAN then uses a substitute called Region Render Matrix. The render result is the same. The render window then shows the value `Source: Region render matrix`. The other functions of the script do not depend on the REAPER version.

### Step 1: Install the ReaPack extension (Required)

The application requires the ReaPack extension to install and use the ReaImGui library.
1. Download the correct version of the ReaPack extension from [reapack.com](https://reapack.com).
2. Open REAPER.
3. Open the resource folder with `Options` → `Show REAPER resource path in explorer/finder`.
4. Copy the downloaded extension file (for example `reaper_reapack-x86_64.dll`) to the `UserPlugins` folder.
5. Restart REAPER.

### Step 2: Install the ReaImGui library with ReaPack

1. In REAPER, open the menu `Extensions` → `ReaPack` → `Browse packages`.
2. Type `ReaImGui` in the search field.
3. Right-click the package `ReaImGui: ReaScript binding for Dear ImGui` and select `Install`.
4. Click the `Apply` button in the lower-right corner of the window.
5. Restart REAPER after the installation is complete.

### Step 3: Install the VOSAN script

1. Open the REAPER resource folder (`Options` → `Show REAPER resource path in explorer/finder`).
2. Copy the whole `VOSAN` folder to the `Scripts` subfolder.

### Step 4: Add the VOSAN script to the action list

1. In REAPER, open the menu `Actions` → `Show action list...` (or press the `?` key).
2. Click `New action` → `Load ReaScript...`.
3. Go to the folder `Scripts/VOSAN` and select the file `VOSAN.lua`.
4. (Optional) Assign a keyboard shortcut to the added action `Script: VOSAN.lua`.

### Step 5: Set the recording options (Required step)

1. Open the preferences window: `Options` → `Preferences...` (shortcut `Ctrl+P` or `Cmd+,`).
2. Go to the tab `Audio` → `Recording`.
3. Clear the option `Prompt to save/delete/rename new files: on stop`.
4. Click `Apply`, and then `OK`.

> **Note:** This step is required. If this option is on, REAPER shows a window after each recording. The window blocks the VOSAN script and prevents the automatic creation of the region.

### Step 6: HiDPI mode (only when the VOSAN window does not open)

VOSAN works in the HiDPI mode `Multimonitor aware (recommended)` and in the HiDPI mode `Multimonitor aware v2 (experimental)`. You do not usually need to change anything.

Do this step when the VOSAN window does not open, or when REAPER shows the error `Unsupported HiDPI mode`. The error message names only the v2 mode. The mode `Multimonitor aware (recommended)` also works.

**A. Check the HiDPI mode in REAPER**

1. Open the preferences window: `Options` → `Preferences...` (shortcut `Ctrl+P` or `Cmd+,`).
2. Go to the tab `General`.
3. Click the button `Advanced UI/system tweaks...`.
4. Set the field `HiDPI mode` to `Multimonitor aware (recommended)`.
5. Click `OK` in the advanced settings window.
6. Click `Apply`, and then `OK` in the preferences window.
7. Restart REAPER.

**B. Check the Windows compatibility setting**

An override of the DPI scaling for the file `reaper.exe` can block the VOSAN window.

1. Close REAPER.
2. Right-click the file `reaper.exe` and select `Properties`. The default program folder is `C:\Program Files\REAPER (x64)`.
3. Go to the `Compatibility` tab.
4. Click the button `Change high DPI settings`.
5. Clear the option `Override high DPI scaling behavior`.
6. Click `OK` in both windows.
7. Start REAPER.

**C. Last resort: v2 mode**

> **Note:** In the `Multimonitor aware v2 (experimental)` mode, the windows of audio plug-ins can scale incorrectly.

If parts A and B did not help, repeat part A and set the field `HiDPI mode` to `Multimonitor aware v2 (experimental)`.

### Update the script to a newer version

REAPER runs a copy of the script from the resource folder. Changes to files in another folder do not affect the script.

1. Copy the new `.lua` files to the `Scripts/VOSAN` subfolder in the REAPER resource folder.
2. Close the VOSAN window.
3. Run the action `Script: VOSAN.lua` again.

> **Note:** Step 3 is required. REAPER keeps the loaded script in memory. The new files take effect only after you run the action again.

VOSAN does not require other external libraries. The CSV parser, the XLSX parser, and the recording support use the native REAPER API.

## Usage

### Interface language

VOSAN has a Polish and an English interface. The default language is Polish. To change the language:

1. Expand the **SESSION SETTINGS** section (Polish: USTAWIENIA SESJI).
2. Find the field **Jezyk / Language:**.
3. Select **English**.

The change takes effect at once. VOSAN saves the setting for all projects. The language also sets the name of the render folder and of unassigned regions.

### Basic recording procedure

1. Run the action `Script: VOSAN.lua` from the action list. The VOSAN script window opens.
2. Click the button "Load file (CSV / XLSX)...". Select the file with the dubbing script.
3. Click the row with the line to record. The row turns orange.
4. Check the text in the "NOW RECORDING" panel at the top of the window.
5. Start recording in REAPER (Record button or the `R` key).
6. Stop recording in REAPER (Stop button or the Space key).
7. The VOSAN script detects the end of the recording automatically. It creates a region and names it after the selected line.

The shortcut `Ctrl+C` in the VOSAN window copies the line text from the "NOW RECORDING" panel to the clipboard. The shortcut works when the VOSAN window has focus and no text field is being edited.

The shortcut `Ctrl+S` in the VOSAN window saves the REAPER project. The shortcut works when the VOSAN window has focus and no text field is being edited. During recording, VOSAN does not save the project and shows a message.

### Actor window (booth)

The actor window shows only the line to record, in a large font. Use it when the actor reads the lines in the booth on a separate monitor.

1. In the "NOW RECORDING" panel, click the button "Actor window" (lower-right corner of the panel, next to the keyboard shortcuts). A second window opens.
2. Drag this window to the booth monitor and set its size.
3. Click the VOSAN window. The keyboard shortcuts work only when the VOSAN window has focus.

The actor window shows:

- The text of the selected line. The font size adjusts to the window size.
- The character name (upper-left corner).
- The recording progress (upper-right corner): a green bar, the number of recorded lines, and the percentage.
- A thin red frame and the text "REC" in the center of the upper bar, when REAPER records.

The text changes with the selection in VOSAN: after you click a row, after an auto-advance, after `Ctrl+Z`, and after `Ctrl+W`. The "NOW RECORDING" panel in the VOSAN window does not change.

To close the actor window, click "Close actor window" or the close button of the window. VOSAN remembers whether the window was open. At the next start, it opens the window in the same position.

### Undo a line and assign an item

Both shortcuts work when the VOSAN window has focus and no text field is being edited.

**`Ctrl+Z` — undo a line.** VOSAN deletes the region of the line and selects this line. The recorded item stays on the timeline. You can press the shortcut several times in a row.

- If the selected line has a region, VOSAN deletes this region. The selection stays in place.
- Otherwise, VOSAN searches up the list for the nearest line with a region. Lines without a region and lines of the other character are skipped.
- The message in the "NOW RECORDING" panel shows the name of the deleted region.

**`Ctrl+W` — assign the selected item.** Use this shortcut when you undid one line too many.

1. Click the line in the table to which the recording belongs.
2. Select one item on the REAPER timeline.
3. Click the "NOW RECORDING" panel or the title bar of the VOSAN window. Do not click a row of the table, because that changes the selected line.
4. Press `Ctrl+W`.

VOSAN creates a region around the item and names it after the selected line. The next steps work the same as after a recording: VOSAN goes to the next line and moves the cursor by the "Gap" value after recording. If you select zero items or more than one item, VOSAN does nothing and shows a message.

> **Note:**
> - When the option "Skip lines already recorded" is on, `Ctrl+Z` can undo a line from an earlier session. Example: lines 2 and 3 are already recorded, you record line 1, and the selection moves to line 4. `Ctrl+Z` then undoes line 3. Check the name in the message.
> - A second `Ctrl+W` without a change of the selection assigns the same item to the next line. Undo this with the `Ctrl+Z` shortcut.
> - Lines with the same script name share one region. `Ctrl+Z` undoes them together.

### Automation functions

- **Auto-advance:** If the option "Go to next line automatically" is selected (default setting), VOSAN selects the next line in the list automatically.
- **Skipping recorded lines:** If the option "Skip lines already recorded" is selected (default setting), auto-advance skips the lines that already have a region. A make-up session after an interrupted session does not stop at lines that are already done. Recorded rows stay visible in the list. To record a line again, click it manually. The same rule applies when you change the character: the selection goes to the first line that is not yet recorded.
- **Automatic cursor movement:** If the option "Move cursor after recording" is selected (default setting), VOSAN moves the edit cursor behind the recorded item. The field "Gap" sets the distance of the cursor from the end of the recording (default 0.5 seconds).

### Retake

To record a line again:
1. Select the same line in the list.
2. Record the new take.
3. VOSAN deletes the previous region with the same name and creates a new region at the place of the new recording.

The project always keeps only one version of each line, the newest one.

Colour marks in the table:
- **Orange (selected):** The line that is currently selected.
- **Green (recorded):** A line with a recorded region.
- **Blue (to record):** A line of the selected character that waits for recording.
- **Grey (context):** A line of the other character (dialogue context).

### Main character (MC) lines and character filtering

VOSAN detects the multi-character mode automatically if the file contains a column that identifies the character (for example `plik źródłowy`, `plik zrodlowy`, `postac`, `character`).

- You can limit the list and the view to one character. Select the character in the drop-down list **Character:**.
- VOSAN highlights the lines of this character in blue. The lines of the other characters stay grey. They work as context.

Also, if the file contains a column `MC` (values `Yes` or `No`), VOSAN shows the **Recording:** switch with the **NPC** and **MC** buttons. Use this switch to set whether you record the main character (MC) or an NPC.
- These options do not exclude each other. You can filter by the source file name (character) and also decide whether you record as MC or as NPC.

### Hiding columns

You can change the view of the table in the VOSAN window:
1. Expand the section **Show columns:**.
2. Clear the checkbox next to the name of a middle column to hide it.

The columns **Script name** and **Line text** are always visible.

### No line selected

If the recording ends and no line is selected in the table:
1. VOSAN creates a region with the temporary name `NIEPRZYPISANE_<date>_<time>` (in the English interface: `UNASSIGNED_<date>_<time>`). With the Polish interface, the prefix is `NIEPRZYPISANE_` and the render folder is `Nagrania` (in the English interface: `Recordings`).
2. The script window shows a red warning message.
3. Rename the created region manually in REAPER.

## Audio export and rendering

VOSAN prepares a batch render of the lines of the selected character. The script sets these parameters itself:

- save path: Desktop, folder `Recordings/Character_Name`,
- file name pattern: `$region`,
- render range: only the recorded lines of the selected character,
- sample rate: `48000` Hz,
- number of channels: `Mono`,
- adding the finished files to the project: off.

VOSAN does not change the file format. VOSAN does not change the option `Normalize/Limit`. These settings are yours. Set them once manually.

### Set the file format as the default (One-time step)

1. Open the menu `File` → `Render...`.
2. Set the option `Resample mode` to `r8brain free`.
3. Clear the option `Normalize/Limit`.
4. In the section `Output format`, set the option `Format` to `WAV`.
5. Set the option `WAV bit depth` to `24 bit PCM`.
6. Click the button `Save changes and close`.
7. Open the menu `File` → `Project settings...`.
8. Click the button `Save as default project settings`.
9. Click the button `OK`.

### Quick export from VOSAN (Recommended)

Use this method when your script file has a character column (for example `plik źródłowy`).

1. Select the character in the drop-down list **Character:** in the VOSAN window.
2. Record the lines of this character.
3. Click the button `Render this character's takes`.
4. Check the field `Source` in the `Render to File` window. The field has the value `Master mix`.
5. Check the field `Bounds`. The field has the value `Selected regions`.
6. Click the button `Render N files...`.

VOSAN opens the render window automatically. The script also shows a summary in its own window. The summary shows the number of lines, the target folder, and the mode that was used.

The files get the names from the first column of the sheet.

In REAPER older than 7.62, the field `Source` has the value `Region render matrix`. This is correct. The render result is the same.

> **Note:** VOSAN does not open the render window when the selected character has no recorded line. The script shows a warning. This protection is intentional. When the selection is empty, REAPER renders all regions of the project.

### Manual export (For files without a character)

Use this method when your sheet has no character column.

1. Open the menu `File` → `Render...`.
2. Set the field `Source` to `Master mix`.
3. Set the field `Bounds` to `All project regions`.
4. Type `$region` in the field `File name`.
5. Click the button `Render N files...`.

## Script limitations

- **Recording mode:** VOSAN supports the standard recording mode (a new item on a track). The script does not support the overlapping take mode (the so-called *tape* mode / several takes in one item).
- **XLSX performance:** The import of large XLSX files can take more than ten seconds because of decompression in Lua. For files with many thousands of rows, use the CSV format.
- **Text filtering:** The search ignores letter case only for basic Latin (ASCII) letters. Non-ASCII letters (for example Czech or Polish letters with diacritics) are case-sensitive in the search.
- **Region length:** VOSAN creates a region with exactly the length of the recorded audio item. The script does not add a silence margin before or after the item.
