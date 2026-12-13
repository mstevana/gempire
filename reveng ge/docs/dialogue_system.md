# Galactic Empire — conversation system (DLG*.DAT)

Reconstructed from `EMPIRE.EXE` (planet 1). `EMP2.EXE` holds the same module (segment `175C`, same
11-command dispatcher at `175C:0A68`); `EMP3.EXE` (planet 4) also has it (segment `16EA`), but see §9.
All addresses below are `EMPIRE.EXE`, DS = `3D54`. Exporter: `tools/dialogue.py` → `assets/dialogue/DLG{n}{v}.json`.

**Confidence.** Unless marked *(guess)*, everything here was read directly from the code: file layout,
lookup, command semantics, mood arithmetic, the farewell table, and the face-animation letters.
The A/P names come from the debug string `"A:%02d P:%02d B:%02d T:%02d"` (`1585:012A`), and "aggression" and
"fear" are my interpretation. They fit the texts, the mask icons and the AI code.

---

## 1. Big picture

A conversation is a small state machine over **(scene, step)**. Its speakers alternate: an **even step is the
player's line** and an **odd step is the NPC's line**. Each line comes from the DLG text table, keyed by:

* `scene`: the current topic/scene (0..15, 90..99).
* `cell`: a 3×3 **emotion grid** cell 0..8, or 9 = any.
  * For player lines, this is the **mask button** the player clicked.
  * For NPC lines, this is the **NPC's current mood cell**.
* `npc_type`: the NPC's dialogue type (entity byte `+3`), or −1 = any.
* `step`: the position inside the scene.

The player never picks sentences. The player picks a **tone** with one of 5 drama masks (EMPSPK.CMP). When
the player hovers over a mask, the game previews the sentence that tone would produce. Every player line then
shifts the NPC's two mood values, **A (aggression)** and **P (fear)**, using a per-faction delta table. The NPC's
mood picks its reply and moves its 3D head (morphing between 4 expression heads). Control codes embedded in
the text do the rest: goto, give item, trade, threat test, yes/no question, end.

```
          P (fear, +0x29) →   low(0-3)   mid(4-6)   high(7-10)
A (aggr, +0x21)  low(0-3)       0 friendly  1 reserved  2 timid      masks: 0 = smiling
                 mid(4-6)       3 casual    4 neutral   5 wary              2 = worried
                 high(7-10)     6 cheeky    7 rude      8 hostile           4 = neutral
cell = band(P) + 3*band(A),  band(v) = (v*64/10)/22   (17E4:2824 + 17E4:06CC)                  6 = grinning
Clickable player masks: 0, 2, 4, 6, 8 (corners + centre)                                         8 = angry
```

The cell names are my own labels. Only the numbers are in the game.

---

## 2. DLG{planet}{version}.DAT file format

Loaded whole at `17E4:29B2` (`359B:000F` = load file). The pointer set-up is at `17E4:29FB..2A7D`. All values
are little-endian, and bytes are **signed**.

| Offset | Size | Content | Engine var |
|---|---|---|---|
| 0 | u16 | `N` = number of NPC groups (always 2) | `[2E64]` |
| 2 | N×u8 | number of NPC types in each group | `[2E5A]` |
| 2+N | N×10×s8 | NPC-type lists per group (unused slots padded) | `[2E56]` |
| 2+11N | N×40×s8 | mood-delta tables, see §4.3 | `[2E50]` |
| 2+51N | … | text records until `#` | `[2E4C]` |

Groups (identical in all versions):
* Group 0 = types `{1,3,4}` (soldiers, customs/police officers).
* Group 1 = types `{0,2,5..11}` on planet 1 and `{0,2,7..13}` on planet 2 (civilians/merchants).
* A type in neither list uses group 0 (`17E4:2B6F`).

**Record stream** (parser `17E4:0277`):
```
repeat:
   key:  s8 scene, s8 cell, s8 npc_type, s8 step          (4 bytes)
   mark: '!' -> another key for the same text follows
         ':' -> u8 len, then len bytes of text incl. the terminating NUL
         '#' -> end of table
```
Note: the `[toneChar]` in the older dumps `assets/text/EMPIRE_DLG*.DAT.txt` is **not** a tone. It is this
length byte printed as a character.

**Text syntax** (inside a record):
* `\` is a line break (2 lines max, split at `17E4:04E6`).
* `%s` is filled by `sprintf` when the record has a `*00/*02/*04/*05` code (§3).
* `&XnXn…` is the head animation, §6.
* `*NN[,SSN[,SSN]]` is a command, §3.
* `$SSN` is a goto: scene `SS`, step `N`.

The displayed text ends at the first `$`, `*` or `&`. The command is the first `*` or `$` in the record.

**Lookup** (`findText(scene, cell, step, required)` = `17E4:0277`). The game scans the records in file order and
returns the **first** key where all of these hold:
* `k.scene == scene`
* `k.cell == cell || k.cell == 9`
* `k.step == step`
* `k.npc_type == npc.type || k.npc_type == -1`

Type-specific records are placed before the generic (−1) ones, so they take priority.
* If nothing matches and `required` is set, the game shows a debug error: `"Texte absent : %d %d %d"`.
* If nothing matches and `required` is not set, the lookup returns NULL (the step just advances).

---

## 3. Command codes (`*NN`), dispatcher `17E4:0A21` (table `0F0D`, handlers `0F23`)

`SSN` means 2-digit scene + 1-digit step. The digits sit at fixed offsets after the `*`: the target is at +4..+6
and the second target at +8..+10.

| Code | Handler | Effect |
|---|---|---|
| `*00` | display `17E4:0147` | Trade offer text. The NPC picks a **random** item in the player's inventory (`[2E54]`, `33B7:1AB1` = random(n)). `%s,%s` = that item's name and the NPC's own item name. The step then continues. |
| `*01,SSN` | `0A48` | **Accept trade.** NPC item ↔ chosen player item: the player's item goes to the NPC (`item+0B=0`, `holder+=10`, `npc+2B=item`) and the NPC's old item goes to the player (`+0B=1`, `holder-=10`). Then goto. |
| `*02,SSN` | `0AEC` | Goto. The display also puts the NPC's item name in `%s`. |
| `*03,SSN,SSN` | `0B50` | Yes/No box (`17E4:094E`, "O/N" buttons). Yes goes to the 1st target, No to the 2nd. |
| `*04` | display | `%s` = player alias: `"Marcel Fastoche"` if version index `[1971]==0` (A), otherwise `"Ted Fost"` (`17E4:020D`). |
| `*05` | display | `%s` = NPC title (string table entry `npc+4`). Not used in the data. |
| `*06,SSN` | `0C41` | If the player owns **no** item (no item with `+0B≠0`), goto. Otherwise continue. |
| `*07,SSN,SSN` | `0BC7` | **Threat test.** If `P > 6`, go to the 1st target (the NPC fights back: scene 10, then the conversation ends). Otherwise go to the 2nd target (the NPC gives in: scene 11 → gives its item). |
| `*08,SSN` | `0AFC` | **NPC gives its item** if it has one (`npc+2B≠99`): the item's `holder-=10`, `+0B=1`, and the NPC's item becomes 99. Then goto. |
| `*09,SSN` | `0DEA` | If the NPC has no item (`npc+2B==99`), goto. Otherwise continue. |
| `*10,±AA,±PP` | `0C9A` | `A += ±AA`, `P += ±PP`, clamped to 0..10. **EXE bug:** the P value is read one character too far (sign from the `,`, digits from `±P`). So `+05` gives −50 and `-05` gives −30, and P effectively becomes 0. The JSON has both the intended value and `dP_original_exe`. |
| `*11` | `0D5D` | **Customs search.** Every weapon the player carries (`holder==1 && +0B`) is taken away (`+0B=0`). Then the NPC hands over its own item (badge / card), like `*08`. |
| `*98` | `0E2F` | Farewell. `sA`/`sP` are the signs of `A-A_start` and `P-P_start` (0 = down, 1 = same, 2 = up). The game jumps to scene `FAREWELL[3*sA+sP]`, step 1 (an NPC line). |
| `*99` | `0EEF` | End of conversation (`say()` returns 2). |
| other | – | Nothing happens; the step advances. |

`FAREWELL` = `{0:91, 1:97, 2:95, 3:98, 4:93, 5:94, 6:92, 7:96, 8:90}`. So when both values dropped you get
scene 91 ("ce fut un plaisir"), unchanged gives 93, and both up gives 90 ("drôle de type"…).

The `$SSN` goto is handled in `say()` (`17E4:085C`). If both the current step and the target step are odd
(NPC → NPC), the game waits between the two lines: it waits for the mouse buttons to be released, beeps
(PC speaker, 3000 Hz, `300E:0036`), waits for a click (`302C:0028`), beeps again and waits for the release.

---

## 4. NPC state and the mood model

### 4.1 Dialogue NPC record (MONDE*.DAT, 46 bytes, table `[2D78]`, count `[2D7C]`)

Only the fields the dialogue code touches are listed here. The rest belongs to the MONDE decoding.

| Offset | Meaning |
|---|---|
| +00 u16 | world object index (distance check `07A4:08EC`) |
| +03 u8 | **dialogue npc_type** (DLG key, group, head model) |
| +04 u8 | title string index (e.g. 33 "Soldat", 31 "Officier des douanes", 32 "Marchand", 37 "Citoyen éthérien") |
| +21 s8 | **A** (aggression) 0..10 |
| +28 u8 | talk counter: 0 → start in scene 0 (first meeting), otherwise scene 1 (`17E4:2C92`). The world script can reset it (`1585:1FB9`). |
| +29 s8 | **P** (fear) 0..10 |
| +2B u8 | item the NPC carries (index into item table `[2594]`), 99 = none |

Item record (14 bytes, `[2594]`):
* `+0 holder` (0 = object, 1 = weapon, ≥10 = held by an NPC, holder−10 = class)
* `+4 name string`
* `+8 subtype`
* `+A cost` (energy)
* `+B in player's inventory`

### 4.2 Pre-conditions (`07A4:08EC`, the "Dialogue" HUD button)
```
if no target NPC selected           -> string 43 "Interlocuteur non sélectionné"
if distance(player, npc) > limit    -> string 44 "Interlocuteur hors de portée"
if npc.A == 10 or npc.P == 10       -> string 21 "REFUS DE COMMUNICATION"
else Converse(npc)                  (17E4:2917)
```
All planet-4 NPCs (`MONDE4*`) have `A = 10`, so they always refuse (see §9).

### 4.3 Mood update after every player line (`17E4:284F` + clamp `1585:0001`)
```
action   = {0:0, 2:1, 4:2, 6:3, 8:4}[button]          // jump table 17E4:2905
quadrant = A<6 ? (P<6 ? 0 : 2) : (P<6 ? 3 : 1)
d        = moodTable[group][action][quadrant]         // 2 bytes: dA, dP
A += d.dA ; P += d.dP ; clamp both to 0..10
```
Planet 1 and 2, version B (dA,dP):

Group 0 (soldiers/officers):

| button | A<6,P<6 | A≥6,P≥6 | A<6,P≥6 | A≥6,P<6 |
|---|---|---|---|---|
| 0 friendly | −1,0 | +3,+1 | +3,+3 | −1,0 |
| 2 timid | +2,−1 | +1,−1 | −1,−1 | +2,0 |
| 4 neutral | +2,+2 | 0,−1 | +2,0 | +1,+3 |
| 6 cheeky | +2,+1 | +2,+1 | +2,+1 | +1,−1 |
| 8 hostile | +3,+2 | +3,+4 | +2,−2 | +2,+3 |

Group 1 (civilians):

| button | A<6,P<6 | A≥6,P≥6 | A<6,P≥6 | A≥6,P<6 |
|---|---|---|---|---|
| 0 | −1,−1 | +1,+1 | +1,0 | 0,+1 |
| 2 | −1,+1 | +1,−2 | −1,−1 | +2,+2 |
| 4 | +1,+1 | −1,−1 | 0,−1 | −1,0 |
| 6 | 0,+1 | +2,−1 | +2,+1 | −2,−1 |
| 8 | +3,+3 | −2,−2 | −1,+1 | +1,−1 |

In short: soldiers get annoyed by almost anything, and only a polite tone to a calm soldier lowers A.
Civilians can be calmed. The A/C/D data files have slightly different group-1 numbers.

### 4.4 Other mood inputs (outside the DLG code, for cross-reference)
* **Psycho device** (`17E4:2A80`). If the active object `[181]` (with `[189]` set) is in the inventory, has
  `holder==0`, `subtype==3`, and `cost < energy [D9A]`:
  * `A = P = 0`,
  * `energy -= cost`,
  * the script event `(item, 3)` fires (`0E4F:1A38`).

  In the data the only such object is the **"Psycho"** on planet 2 (item 48, cost 1). The type-13 merchant
  carries it and says "Essayez en activant ce psycho!" (DLG2 scene 15).
* After the conversation: `if A == 0: A = 1` (`17E4:3610`).
* World AI (segment `1585`):
  * A rises while the player loiters close by (`1585:05B7`, `0941`).
  * A==10 or P==10 switches the NPC's AI state `+2A` (`1585:0482`).
  * Being attacked doubles A and P (`1585:22E0`).
  * Scripts can add to A/P (`0E4F:1D57`), decrement A, or reset `+28` (`1585:1FB9..1FCA`).
  * NPCs with `+20` set shoot at a rate of about `1/(11−A)` (`0A2F:15A3`).

  *(These are the MONDE/AI agent's area. The semantics here are only approximate.)*

---

## 5. The conversation algorithm (pseudocode)

```python
def Converse(npc):                               # 17E4:2917
    A0, P0 = npc.A, npc.P                        # [2D94],[2D96] for *98
    dlg = load("DLG%d%c.DAT" % (planet, ver))    # already named at 1E5D:0D9C
    load_font_and_HEAD_cmp()
    psycho_check(npc)                            # §4.4
    group = first g with npc.type in dlg.groups[g] else 0
    load_head(npc.type)                          # 17E4:1AEC: FIGURx1..4.3D, OEI.3D, BOUCHE.3D
    scene, step = (1 if npc.talk_count else 0), 0     # 17E4:092D / 0378
    npc.talk_count += 1
    ended = False
    while True:                                  # frame loop 17E4:2E03
        face_target = (npc.P*64//10, npc.A*64//10)   # 17E4:2824, head morph + jitter
        if step % 2 == 1 and not ended:              # NPC's turn: automatic
            prev = (scene, step)
            r = say(npc_cell(npc))
            if r == END:
                show(findText(99, 9, 8)); ended = True   # "FIN DE COMMUNICATION"
            elif (scene, step) == prev:
                step += 1
        hover = mask_under_mouse()                   # 5 hit rects, 17E4:31A1..3256
        if player_turn and hover != None:
            preview(findText(scene, hover, step, required=True))   # 17E4:038F(1)
        if right_click: break                        # [4028]==2 leaves at once
        if left_click and step % 2 == 0 and not npc_talking and hover in (0,2,4,6,8):
            prev = (scene, step)
            r = say(hover)                           # player's line
            if r == END: break
            if (scene, step) == prev: step += 1
            apply_mood_delta(group, hover)           # §4.3, AFTER the line
        if ended and clicked: break
    cleanup(); if npc.A == 0: npc.A = 1

def say(cell):                                   # 17E4:06BC
    play_voice(cell)       # 0:HAHA 3500Hz, 6:HAHA 5000, 2:BLABLA 4500, 4:BLABLA 7000, 8:BLABLA 5500
    rec = findText(scene, cell, step, required=False)
    if rec is None: return 1                     # caller advances step
    if '&' in rec: queue_face_anim(rec)          # 17E4:0007
    show(rec)                                    # 17E4:038F(0): line 1/2, sprintf for *00/02/04/05
    if rec has '$SSN': scene, step = SS, N; return 0
    if rec has '*NN': return 2 if execute(NN) else 0     # 17E4:0A21 (*99 -> 2)
    return 0
```

Timing: an NPC line sets a display/mouth timer `[85C]=12` frames (the mouth `[2E16]` oscillates while it runs).
Clicks are ignored during an NPC line.

**Randomness:**
1. The item the NPC asks for in a trade (`*00`).
2. Cosmetic effects: 1-in-5 head jitter of ±4 (`17E4:26EA`) and the blink interval of rand(50)+20 frames.

Everything else is deterministic, given the mood values.

---

## 6. Face animation (`&` codes) and the talking head

* **`&` string** (parsed `17E4:0007`, played `17E4:19DA`). It is a list of `letter,digit` pairs, stored in
  the "mood buffer" `[2D9E]` (max 100 bytes, error "Buffer Mood plein").
  * `A`/`a` = ±3° about the head model's axis 1 (vertical: shake), `B`/`b` about axis 0 (the head faces +X:
    the forward axis, a tilt / roll), `C`/`c` about axis 2 (lateral: a nod / pitch), applied with `2D0F:0007`
    (axis, degrees): head matrix = matrix · R in 1.14 fixed point (`2F39:00C1`), cos/sin from DS:12A6 / DS:1576
    (16384 · cos / sin, truncated). (Corrected 2026-10-02: B and C were listed as nod and tilt; checked by
    rendering. The JSON export's `axis` labels still follow the old reading.)
  * The parser appends to the buffer (it is not cleared per line); a pair whose letter is not one of `ABCabc` is
    skipped; the count is the digit's code − '0' as a byte (`0` would run 256 steps). Lines of both speakers
    queue their codes: the player's lines move the NPC's head too (`17E4:083D` in `say`).
  * The digit is the number of 3° steps, one or two per frame (`2 − [1934]`). The steps run in `17E4:19DA`
    after the head is drawn; `[1934]` is the machine speed class (`33B7:1A6A`: 1 = fast). On a slow machine
    (0) the head is only redrawn when `[2E0C]` is set (talk start), with two ease / animation steps per frame.
  * Example: `A4a8A4` = shake "no". Most sequences sum to 0.
  * The parser also runs the copy-protection check (game_rules.md §12): it compares the INT1/INT3 vector bytes at `0000:0004/000C`
    (`17E4:00AF`).
* **Head** (`17E4:1AEC`). `FIGUR{s}.STL`, where `s` = type→`{1:D, 2:C, 3:B, 4:J, 5:K, 6:L, 7:M, 8:"",
  9:L, 10:M, 11:K, 12:L, 13:M}`.
  * Meshes `…1.3D`..`…4.3D` are **morph targets**, bilinearly blended by `(x=P·6.4, y=A·6.4)` in 0..64
    (`17E4:0F39`): 1 = calm, 2 = fearful, 3 = aggressive, 4 = aggressive+fearful.
  * Plus `OEI.3D` (eye, blink `[2E20]`) and `BOUCHE.3D` (mouth open `[2E16]` while speaking).
  * The displayed face eases 1 unit per frame toward the target, so the face visibly changes as the mood
    changes.
* **Colours and drawing.** The talk start (17E4:292B..2951) applies the conversation palette EMPIRE DS:08A8
  (`[0x3E54]` = {vga 08A8, masks 0864, egaMap 0888}, 36C9:0144; the same on every planet; 11..15 skin ramp,
  7 white, 8 black) before EMPSPK.CMP is drawn. A face colour byte (+0x0B) indexes it directly.
  * Each frame (17E4:261F..27E1) the head buffer `[0x2E10]` is filled with colour 8 (black), the shoulders
    sprite HEAD.RXY 5..8 (by the NPC record's +3 type: 1 → 5, 2 → 8, 3 / 4 → 7, else 6) is put with its bottom
    on row 78, then the head is drawn by its own renderer 1B4D:000F / 0139: vertices projected (focal 0xBE)
    around buffer (35, 48), then the polygons of the model's four sorted groups filled with their colour byte
    (2EB6:01B5). Flat, unlit, no back-face cull, no 0x80 half-bright back faces (unlike the world renderer).
  * The drawn mesh is `[0x2E34]` = the 4th target (FIGUR4.3D faces and colours) with the blended vertices
    copied in (17E4:114C), then the mouth / eye vertices blended toward BOUCHE.3D / OEI.3D.
  * The 70×79 buffer is copied to the screen at (232, 70), EMPSPK's right-hand window (17E4:27E7..280E).
  * Details (2026-10-02, remake `games/ge/scripts/dialogue/classic_head.gd`): target = (P·64/10, A·64/10) at `2E03`
    (start and after each player click only; the first frame uses (32, 32)); 1 frame in 5 (`rand(5) == 4`) each
    axis gets rand(8) − 4 (−4..+3), clamped 0..64; the shown face steps 1 toward it. Blend
    `v = (((t1·(64−x) + t2·x) >> 6)·(64−y) + ((t3·(64−x) + t4·x) >> 6)·y) >> 6` (16-bit). The mouth / eye
    blocks pair head group 3 / 2 polygons (faces 60..71 / 50..59, ref vertices 100 / 81) with BOUCHE.3D / OEI.3D
    polygons vertex by vertex; di = [2E16] (mouth, 64 = closed) and 64 − [2E20] (eye, [2E20] 64 = shut):
    `di·head >> 6 + (64−di)·feature >> 6` unless equal. Polygons of 5 vertices keep their 5th index at +6.
  * Blink (`17E4:2576`): [2E20] += [85D] (±16) unless the wait [861] runs; at 64 the step flips and waits 2
    frames, at 0 it flips and waits rand(50) + 20. Mouth: while [863], [2E16] += [85F] (±16), flipping at 0 / 64;
    once [85C] is 0 it stops back at 64; [863] is set the frame [85C] becomes non-zero. [85C] = 12 is set when
    an NPC line is shown (`038F`) and counts down once per loop pass (`33EF`).
  * Renderer: head object at the origin, identity, then rotated 180° about axis 0 and −90° about axis 1
    (`1C9E..1CD2`); camera at (0, 55, −960) (`2CB1:0342`). Vertex = M·v + (0, −55, 960), screen =
    trunc(x·190/z) + 35, trunc(y·190/z) + 48. The four groups are drawn in order 0..3, polygons in file order
    (no sorting). Fill `2DAF:0C11`: vertices clamped to the buffer, per-row min/max tables filled by a
    Bresenham walk (error starts at major/2, end point plotted last); a horizontal edge sets the row's minimum
    to its left end whenever that minimum is not 0 (`2DAF:0E9C` compares 0, not the end); rows from the lowest
    to the highest vertex are filled min..max inclusive.
  * Frame pacing: none. The loop `2E03..3513` waits for nothing (the keyboard is flushed, the mouse polled);
    it runs as fast as the head renders.

### 6.1 The conversation screen (EMPSPK)

* Talk start: EMPSPK.CMP full screen, HEAD.CMP / HEAD.RXY loaded, the player's portrait (HEAD.RXY 0) at
  (16, 61); pointer confined to (126, 66)-(192, 134) (`0A2F:1D31`).
* Window outlines (`2F26..3195`): while [85C] runs, right window (231..302, 69..149) colour 9 and left
  (15..88, 52..132) colour 2; otherwise right 2, left 10. While [85C] runs the pointer counts as (160, 40).
* Player portrait (`236D`): the 3×3 grid box under the pointer (`32A8..33E9`, boxes 18×20 at x 127 / 151 / 175,
  y 67 / 91 / 115) picks HEAD.RXY pieces: 0 → 1 + 3, 1 → 0 + 1, 2 → 1 + 4, 3 → 0 + 3, 4 → 0, 5 → 0 + 4,
  6 → 2 + 3, 7 → 0 + 2, 8 → 2 + 4 (0 = whole portrait at (16, 61), 1 = eyes at (32, 81), 2 = eyes and brows at
  (32, 77), 3 / 4 = mouths at (40, 93)); redrawn only when the box changes.
* Mask hit boxes (`31A1..3256`, inclusive, centre first): 4 (147, 87)-(172, 112), 0 (127, 67)-(159, 100),
  2 (151, 67)-(192, 100), 6 (127, 101)-(159, 134), 8 (151, 101)-(192, 134).
* Text (`038F`): EMPIREB.LET; the line split at `\`, each half centred at x = 160 − 4·length. Player: bar
  (8, 8)-(311, 23) cleared to 8, y 7 / 15, colour 10, skipped if (scene, mask, step) is unchanged. NPC: bar
  (8, 175)-(311, 191), y 175 / 183, colour 9. End: "FIN DE COMMUNICATION" at (80, 11), colour 10.
* After a click the pointer is put at (160, 40) (`2E07`) until it moves. Yes / no (`094E`): pointer in
  (115, 158)-(202, 168), OK (118, 158)-(145, 167), NO (171, 158)-(200, 167), beeps 3000 / 5000 Hz; [85C] is not
  counted down meanwhile. End: once [85C] is 0, beeps 5000 / 1000, rect (231, 69)-(303, 149) blanked, wait for a
  click. Exit beeps 3000, 5000, 1000, 7000, 6000 Hz (50 ms each, `300E:0036`).
* Font (checked 2026-10-02): `"EMPIREB.LET"` (DS:094C) loaded by `33B7:13C3` -> `359B:000F`, which tries a loose
  file first, then the one open STK archive (`377D:039E` opens one at a time, `[1A58]`). Archives: FIXE.STK at
  start-up only if MORE.STK is missing (its EMPIREB.LET for the insert-disk prompt, `1E5D:0330..0385`), MORE.STK
  for models / EMPFACC (`1E5D:0398..058C`), EMPIRE.STK for the whole game (`1E5D:05D1`), MORE.STK again at the
  ending (`1B7D:2635`). So the talk uses EMPIRE.STK's copy (= MORE.STK's); FIXE.STK's differs only in glyph
  0xE0 (blank there, ß-like here; 0xE1 = ß in both).
* Pointer: software-drawn. The mouse driver is used for position / buttons only (INT 33h 3, 4, 7, 8, 0Fh 7/7;
  never function 1). `31C0:001D` installs (sprite `[4036]`, hot spot `[190C]/[190E]`, size `[402E]/[4030]`,
  background buffers `[401A]`, `[401E]`), `01A9` moves it (`0A2F:1A7A` reads the driver, adds the limits'
  minimum, clamps to the maximum and resets the driver when over), `0591` = move + copy to `[402A]/[402C]`,
  `05F1` hide, `0642` show. Drawing: sprite with colour 0 transparent (363D:030F mode 1, 2638:0AE3), cut to the
  limits `[4040],[4042]`-`[4032],[4034]` inclusive (the bottom test compares with the hot x, cuts by the hot y).
  Sprites (1E5D:06C7..072F): 13 8×8 buffers from EMPFACC.RXY pieces DS:0B00 = 16,17,18,19,20,21,22,12,13,14,
  15,23,11 (`[31D4 + 4i]`), hot spot (4, 4) (1E5D:0A4D); `[31CC]` = piece 34 in a 15×9 buffer, hot (8, 5);
  `[315A]` = piece 35, 16×16, hot (8, 8); `[2EA0]` a blank 16×16. Cockpit animation `0A2F:083D` (from `0BDD`):
  every > 100 RTC ms (unless a hand is armed, `[189]`/`[18A]`) 0>1>..>7>0 and 8>9>10>11>0; a button down sets 8;
  pointer rows 31..120 with a weapon armed (subtype ≠ 8) -> `[31CC]`, with a tool -> `[315A]`; else back to 0.
  The conversation loop calls only `31C0:0591`: no animation, the talk-start frame stays. `0A2F:1D7A` (the
  parks) sets the logical position and the driver's (which clamps into its range), so the park (160, 40) is
  read back as (160, 66) on the next pass.
* Transitions. Palette fade `30AF:03C6(palette or NULL = black, delay, mode)`: with 256 colours (`[1932]`, mode
  13h) and `[1954]` = 0 it steps the 16 DAC entries 0..15 (copy `[4220/4230/4240]`, target `[3FE6/3FF6/4006]`):
  each 6-bit channel ±1 (`30AF:0148`), set by `3A27:0008`, until all match; between steps a retrace wait
  (`35DC:0218`) and `33B7:1249(10)` (10 RTC ms, 1024 Hz) -> one step per 70 Hz frame. Other DAC entries (sky /
  ground ramps) are untouched. EGA / CGA set the palette at once. Talk start: fade to black (`2B94`), EMPSPK
  etc. drawn, pointer shown; fast machine (`[1934]` ≠ 0) with memory: screen copied to a 320×200 buffer
  (`2CF4`), screen cleared (`363D:0757`), `17E4:1DBE`: fade in the conversation palette (63 steps), then for
  b = −20..198 step 2, one retrace each: rows b−1..b from the copy, dest rows b+1..b+19 from rows b+38, 36, 34,
  32, 30..21, 20, 18, 16, 14, 12 (a rolling band). Slow machine: fade in only. End (`3516`): head window
  blanked, pointer hidden, beeps; fast: `17E4:201E`: DAC entry 0 −1 per channel every 2 retraces to black, the
  screen copied, for b = 320 down to −18 step 2: band rows b−19..b−1 from rows b+38.. (same pattern), rows b,
  b+1 filled with 0; slow: fade to black. Then `30AF:06D4` (DAC 0..15 black), the planet palette (`12CE:2784`),
  EMPFD.CMP redrawn, fade in (`3687`).

---

## 7. Scene map (DLG1 = planet 1; DLG2 differences noted)

Even step = player, odd step = NPC. Cell groups used by the writers: `{0}`, `{1,2,5}`, `{4}`, `{3,6}`, `{7,8}`.

| Scene | Content |
|---|---|
| 0 | First meeting.<br>0.0: greeting.<br>0.1: NPC reply.<br>• type 3 officer asks for papers.<br>• type 4 customs: "anything to declare? `*11`" (confiscates weapons, gives the **Badge**).<br>0.2: introduce yourself `*04`.<br>0.3:<br>• soldier (1): "go to customs `*99`".<br>• officer (3): cells 0-7 **gives the laser-link card `*08,004`**; cell 8 → 0.6/0.7 end.<br>• generic: welcome, or end if cell 7/8.<br>0.4: **topic menu** (player): 0 → `$021` INFO, 2 → `$031` WAR, 4 → `$041` EMPIRE, 6 → `$051` BUSINESS, 8 → `$061` OBEY-ME. |
| 1 | Re-meeting. Officials: "Circulez! `*99`". Others: chat, then `$004` back to the menu or end. |
| 2 | INFO. 2.2 player approach: some approaches jump to war/empire/business/obey. 2.5 = **clue** (below). |
| 3 / 4 | WAR / EMPIRE: lore (Voltar, Scarlets, Greens + non-humans), then `$090`. DLG2 adds 3.6/4.6 "Je sais tout cela `$025`" (→ clue). |
| 5 | BUSINESS: see the trade flow below. |
| 6 | "OBEY ME": the NPC leaves (`*99`). |
| 7 | Gift/trade completed (`*08,071`, then `$090`). |
| 8 | Player threat (8.0). Cells 7/8 → `*07` threat test. Otherwise 8.1 the NPC calms down, `$090`. |
| 9 | Player thanks → `*98` farewell by mood trend. |
| 10 | NPC hostile exit `*99`. |
| 11 | NPC submits → `$070` (gives item). |
| 12 | The player has nothing to trade and begs: 12.1 the NPC gives (`$070`) or gets angry (`$080`). |
| 13 | The NPC has nothing → end. |
| 14 *(DLG2)* | Faction answer (`*03` yes/no "Êtes-vous avec les Verts?"). Type 1 = Scarlet soldiers (yes → "Je devrais vous tuer" `*10,+05,+05`); type 4 = Green soldiers (yes → friendly `*10,-05,-05`). |
| 15 *(DLG2)* | Type-13 merchant: Malkout lore → "activate this psycho". Reached from clue 2.5 (`$150`). |
| 90-98 | Farewells (NPC, step 1, all `*99`). |
| 99 | "FIN DE COMMUNICATION". |

**Business/trade flow** (scene 5):
1. 5.1 NPC.
2. 5.2 player `*09,131` (the NPC has nothing → 13).
3. 5.3 NPC:
   * cell 0: "cadeau" `*08,070` (**free gift**);
   * otherwise `*06,120` (the player has nothing → 12).
4. 5.4 player.
5. 5.5 NPC:
   * cell 0: gift `$070`;
   * cells 1-6: **offer** `*00` ("give me <random item of yours>, I offer <mine>");
   * cells 7/8: threat `$080`.
6. 5.6 player: cells 0,1,2,4,5 **accept** `*01,071`; cells 3,6,7,8 refuse `$081`.

**Clues (2.5).** A type-specific record wins; otherwise the clue is chosen by the NPC's mood cell.
* Planet 1:
  * type 5 (NW merchant), cell 0 → **gives the exit badge**;
  * types 6-11 → one fixed hint each, whatever the mood (NW merchant has the badge; blue building card; north building takes weapons;
    red soldiers; south animal enclosure; barter in houses).
* Planet 2: the type-specific records use cell 0 only, so the NPC must be in the friendly cell; in any
  other cell it gives a generic clue.
  * type 7 → exit badge;
  * types 8-12 → trap/territory hints (activate the generator to switch off the green laser; the wall marks
    Green territory; the southern house is gas-trapped; destroy turrets with grenades; watch the red plates);
  * type 13 → Malkout lead (scene 15).

---

## 8. JSON export (`assets/dialogue/DLG{n}{v}.json`)

Top-level keys:

* **`model`**: the constants of §1/§4/§5:
  * bands, cell names, lookup rule, turn rule, start scene;
  * farewell table, threat threshold, voice sounds.
* **`npc_groups[]`**: `{npc_types, mood_deltas_after_player_line[button][quadrant] = {dA,dP}}`.
* **`npc_types{}`**: the group and head model files for each type.
* **`commands{}`**: NN → op name.
* **`scenes{scene}{step}`**: `{speaker, cell_source, variants:[{npc_type|null, cell|"any", record}]}`.
  The variants are in **priority order**; take the first match.
* **`records[]`**: `{id, offset, keys[], speaker, text, lines[], raw, face_anim_raw, face_anim[{op, axis,
  steps, deg_per_step}], command{op, nn, code, target{scene,step}, target2, dA, dP, dP_original_exe,
  substitution[]}}`.
* **`world_crossref`** (from `MONDE{n}B/E.DAT`):
  * `npcs[]`: object, npc_type, title, A, P, talk_count, item name, refuses_to_talk;
  * `items[]`;
  * the three refusal/range strings.

  A/C/D DLG files are matched with `MONDE{n}B` (the A/C/D MONDE files use a 45-byte NPC record, which the EXEs
  cannot read).

Godot re-implementation needs: `findText` with the priority rule, the parity turn rule, `say()`, the 14 opcodes,
the mood delta and clamp, the cell formula, and the NPC fields `type/A/P/talk_count/item`.

---

## 9. Quirks and open questions

* **Planet 4.** `EMP3.EXE` builds the file name `DLG4?.DAT` (`1C5A:0B43`), and no such file exists. All 5
  planet-4 NPCs (types 16/17) have `A=10`, so the engine refuses before it ever reads the file. The ending
  dialogue with the Malkout is the scripted `FINAL?.PGM` text, not this system.
* **`*10` off-by-one bug**, see §3.
* **DLG1A/C/D** (older data) contain stray `%s` in lines with no substitution code ("Je vous en prie %s,"),
  which would print garbage. DLG1B has these fixed.
* **Player alias.** "Marcel Fastoche" appears only when `[1971]==0`. `[1971]` is the version/language index
  that GO.EXE passes in; for B–E the alias is "Ted Fost". *(Which French release maps to index 0 is unconfirmed.)*
* **Open:**
  * The meaning of NPC bytes `+22..+27` and `+2A`. The debug overlay shows `+23` as "B" and `+2A` as "T";
    `+2A` is an AI state/timer.
  * How `+20` is set.
  * The exact AI reaction after a hostile ending. Dialogue only changes A/P; the world AI reacts to A==10/P==10.
  * Whether the 9-cell hover highlight (`17E4:32A8`, drawn by `17E4:236D` from `HEAD.CMP`) had a planned use
    for the in-between cells 1/3/5/7. Only 0/2/4/6/8 are clickable, so player lines keyed 1/3/5/7 are never
    shown.
