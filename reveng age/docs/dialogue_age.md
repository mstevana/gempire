# Advanced Galactic Empire — "communication" system (DIALOG?.DAG)

All addresses are AGE `EMPIRE.EXE` (DS = `3685`) unless prefixed "GE" (Galactic Empire `EMPIRE.EXE`, DS = `3D54`,
see `reveng ge/docs/dialogue_system.md`). Exporter: `tools/dag.py` → `assets/dialogue/DIALOG{A..E}.json` (+ `.txt`).

**Verdict: replaced.** GE's interactive conversation engine (segment GE `17E4`: mood grid A/P, 5 drama masks,
per-faction mood deltas, `*NN` command codes, `&` head animations, 3D morphing talking heads FIGUR/OEI/BOUCHE,
EMPSPK screen, trade/threat/farewell logic) is gone. AGE has no conversation screen at all. Talking to someone is a
script event; the level script then queues **non-interactive monologues** from `DIALOG?.DAG`, which scroll line by
line in the HUD's message strip. Everything that GE did with command codes (gifts, trades, passes, laser upgrades)
is done by the level script around the `SAY` opcode. The GE dialogue segment matches only generic library code in AGE
(32 %, `asm/overlap_GE_in_AGE.txt`); the new code is the tiny segment `0306` plus the message queue in `0FA4`.

---

## 1. File format

One file per language. The letter is `DS:00C4 "BEADC"[lang]` (`0306:00E1..00F5`), `lang` = `[0AA9]` set by the
start-up switches (`241B:03D9..046C`):

| switch | `[0AA9]` | file | language |
|---|---|---|---|
| (none) / `LG_FR` | 0 | `DIALOGB.DAG` | French |
| `LG_DE` | 1 | `DIALOGE.DAG` | German |
| `LG_GB` | 2 | `DIALOGA.DAG` | English |
| `LG_SP` | 3 | `DIALOGD.DAG` | Spanish |
| `LG_IT` | 4 | `DIALOGC.DAG` | Italian |

The same letter selects the language text tables `ALL_%c.DAT` (`116C:0544`) and `M%d_%02d%c.DAT` (`116C:145F`).

```
u16  N                                    (= 80 in all five files)
N x  { u16 id; u16 len; u32 offset }      index, 8 bytes per record
...  text blocks
```

* Block = lines separated by `0x0D`, terminated by `0x00`; `len` counts the NUL. Each block is followed by a `#`
  (0x23) byte that the engine never reads. `len` is unused by the engine (it reads line by line).
* Record ids: 1–30, 100–106, 200–213, 400–403, 499–522, 900. The order is not sorted (500 precedes 499).
* Every line is wrapped in a pair of **speaker glyphs** — custom glyphs of the 6×8 font `EMPIRE8.LET`
  (EMPIRE.STK) in the CP437 box range:

  | open / close | glyph | used for |
  |---|---|---|
  | `0xAE` / `0xAF` | `«` `»` | a Being (NPC) talking; 281 lines (English) |
  | `0xC8` / `0xC7` | robot face (one glyph each; `0xC8` opens a row, `0xC7` closes it and stands for the "o"s of "C0ntr0l") | the vessel's biocomputer "Control" (tutorial, arrival, ending) |
  | `0xCB` / `0xCC` | robot face, open mouth | computer warnings |

  The computer's name is spelt with the robot glyph in place of both "o"s in all five languages (a logo, not a
  typo). `0xC9` is the font's degree sign (used in compass bearings such as "180°"; `0xF8` is outside the font, whose
  range is 0x20–0xE1). The same glyph convention is used by the language text tables (`ALL_x.DAT`: "YOU'RE DEAD",
  "INVENTORY FULL" etc. are wrapped in `0xCB..0xCC`).
* **[U] DOSBox 2026-10-04:** each mark byte draws ONE face (the remake had drawn two per mark), every text is in the
  font's colour 1 (red in every palette: EMPIRE8.LET is loaded once as font 0 with foreground 1, `10C3:05FF..0611`
  -> `281C:0002`), and the level texts' exporter shows `0xC7` as "Ã" (M5_00's MSG).
* `\` splits a line into two rows; only the 2D-scene message box honours it (`0FA4:0A41..0B49`). A line starting
  with `~` is dropped if other messages are queued (`0FA4:08F6`; used by ALL_x.DAT warnings, not by DAG texts).
* Many NPC monologues end with a sign-off line ("over and out").

## 2. Loader (segment `0306`, 400 bytes, new in AGE)

| addr | function |
|---|---|
| `0306:00E1` | `dag_open()`: `sprintf("DIALOG%c.DAG", "BEADC"[lang])`, open (handle `[00C9]`), read `N` into `[1836]`, allocate `N*8`, read the index into `[1858]`, position `[185C]` = `2+8N`. Called once per game session by the program main `10C3:089D`, closed by `0306:0174` after the main loop returns (`10C3:08AC`). |
| `0306:0005` | `dag_seek(id)`: linear search of the index; missing id → fatal "Texte DIALOG.DLG absent %d" (`21A9:0A44`). Sets the read position to the record offset. |
| `0306:0064` | `dag_read_line(buf)`: seek, read 100 bytes, cut at `0x0D` or `0x00`, advance the position by strlen+1; returns 1 if more lines follow (a `0x0D` was found), 0 on the last line. |

(The listing's string comments at `07B9:1A40`, `07B9:1AA2` and `0C52:2E48` for `0xCB`/`0xE6` are false
positives — those are screen coordinates.)

## 3. Engine

### 3.1 Starting a communication (`07B9:0096`, HUD button "Communication", key F6)

1. A contact must be selected: `[03A3]` = index into the Beings table (`[34D8]`, 38-byte records). It is set by
   clicking a Being (model id 31–60) in the 3D view with an empty selector (`07B9:20D2` → `07B9:0096`). None →
   text 1 "Contact not selected".
2. First press: range check (|dx| and |dz| each ≤ world param `+0x08` + half the model size). Out of range → the
   selection is silently cleared. In range:
   * Being byte `+0x22` = 0 → text 2 "<name>: Communication refused!";
   * otherwise text 54 "<name>: COMMUNICATION ACCEPTED!" and `[1B08]` = contact.
3. Second press (`[1B08] == [03A3]`): fires the script event **`A(-being_instance, 0x4D)`** (`07B9:010D`,
   `1631:2DFF`), `[1B08]` = −2.
4. While `[1B08] == −2`, each further press advances the queue immediately (`0FA4:1021`); when the queue is empty
   the contact is released.

Being byte `+0x22` is the attitude: 0 = hostile (refuses to talk **and** shoots, `2011:0887`), 1 = friendly and
moving, 2 = friendly and static (`2011:04D4`). Scripts set it with `EXTERN 7` (permanent) or `EXTERN 8` (temporary:
the old value is kept in `[24EA]`/`[25BC]` and restored when the message queue runs empty, `0FA4:11CE..11EA`).
GE's equivalents were the A/P = 10 refusal and the item exchange; there is no mood any more.

### 3.2 `SAY` — script opcode 0x3F (`1631:23DC`)

```
SAY  u16 dag_id, u16 radius
    if count == 10: count = 0                    // no overflow check: the queue restarts from slot 0
    queue[count] = {id, radius, player X ([2602]), player Z ([260A])}
    count++
    if count == 1: next_line()                   // 0FA4:1021
```

Queue arrays: ids `[27F6]`, radii `[27DC]`, enqueue X `[2834]`, Z `[285C]` (32-bit), count `[085E]`, "record
open" flag `[242A]`.

Verified by scanning the level scripts for `3F <id>` (exporter field `referenced_by`): ids 1–30 and 501–521 in
`M1_00`, 100–106 in `M1_01`, 200–212 in `M2_00`, 400–403 and 522 in `M4_00`, 499/500 in `M3_00`, 900 in `M2_01`.
Radii are 150–600 for street talk and 10000 for the arrival and the ending. Ids 20, 209 and 213 are never queued
by `SAY` (unused or reached another way).

### 3.3 Playback (`0FA4:1021` next_line, `0FA4:081B` show, `0FA4:09B5` draw/expire)

```
next_line():                                                    // 0FA4:1021
    if count == 0: clear the message strip; return
    if |X - queue[0].X| + |Z - queue[0].Z| > queue[0].radius:   // player walked away
        drop queue[0] (shift 9 slots); count--; repeat
    if not open: dag_seek(queue[0].id); open = 1
    more = dag_read_line(buf)
    if not more: drop queue[0]; count--                         // last line
    show(buf)
    if count == 0 and [25BC] != -1: restore temporary attitude (EXTERN 8)

show(text):                                                     // 0FA4:081B
    if text == "" : return;   if text[0]=='~' and count: return
    expire = now + 3000 ms  (+2000 if strlen > 48, +3000 in a 2D scene, -2000 on planet 3)
    draw: 3D mode -> one centred line in the strip (16,21)-(303,29), x = 160 - 3*len
          2D scene -> top box (0,0)-(319,15) cleared, two rows split at '\' drawn at y 0 and 8, centred on x 160
          (DOSBox 2026-10-04: the bar's MSG on rows 0..7 for ~6 s, the arrival's two-row lines; colour 1)
    each frame 0FA4:09B5: when now > expire: 3D -> clear the strip (0C70..0CAB); 2D -> the box is NOT cleared
          (0C62..0C69 only [0x242B] = 0); then next_line()   (traced 2026-10-04, AGE step 8)
    next_line on an empty queue = show(NULL) (0FA4:0859): clears the 2D box rows 0..15 or the 3D strip.
    So a record whose last line is empty (only DAG 900, the ending, in all five languages: 7 lines + "") leaves
    its previous line on the 2D box for good: show("") draws nothing and arms no expiry.
```

* So a monologue auto-advances every 3–5 s, can be hurried with the Communication key, and is cancelled when the
  player moves more than `radius` (Manhattan, X/Z) from where it was queued.
* Killing a Being clears the queue (`2011:15BE`: `[085E] = 0`).
* Other callers of `next_line`: the main loop when key code `0x0E08` (Backspace) is seen (`14D0:0F49`) and
  the HUD info routines.
* No portrait, no voice, no face animation: the only feedback is the text strip (plus the HUD "message counter"
  icon). The `1H*.CMP`/`1B*.CMP` files in WORLD.STK are not conversation portraits; they are listed by name in the
  level text tables (e.g. `M2_00x.DAT`) next to the Being/creature names and belong to the world rendering (2D/3D
  agents' area).

### 3.4 What GE features map to

| GE (segment `17E4`) | AGE |
|---|---|
| `Converse()` 17E4:2917, C key / HUD | two presses of Communication (07B9:0096) → event `A(being, 0x4D)` |
| A/P mood, 3×3 grid, masks, mood deltas | removed |
| refusal if A or P = 10 | Being byte `+0x22` = 0 |
| `*01/*08` give/trade item, `*11` customs | script actions around `SAY` (e.g. weapons deposit service ids 11–14, 27–28) |
| `*99` end / farewell table | the sign-off line ends the record |
| DLG text per planet with keys (scene, cell, type, step) | one global DAG per language, records by id |
| talking 3D head, EMPSPK screen, beeps | message strip only |
| "Marcel Fastoche"/"Ted Fost" alias | gone; the hero is addressed by rank ("Major") |

## 4. Exporter

`python tools/dag.py [A..E]` writes, per language, `assets/dialogue/DIALOG{L}.json`:
`{file, language, count, format, engine, records:[{index, id, offset, length, separator_ok, lines:[{speaker,
text, display_lines, raw}], referenced_by:[{level, file_offset, radius}]}]}` and a plain `DIALOG{L}.txt` dump.
`speaker` is `npc`, `computer`, `computer_alert` or null; robot glyphs inside a line are rendered `{robot}`/`{alert}`.
