# AGE event-VM opcodes (all 75)

Generated from `export/levels/opcodes.json` (written by `tools/export_age_levels.py`). VM `1631:0BBA`; the handler
addresses are read from the jump table `cs:2B44` in `exe/EMPIRE.bin`. Operands: `b` u8, `c` s8, `w` s16 LE,
`L` s32 big-endian. Status: **known** (handler read, effect clear), **partial** (effect read, some purpose or
unit not traced), **error** (the "Fichier PGM error" stub `2A8B`; never occurs in the data). "uses" counts all
14 level files. Per-level disassembly listings: `export/levels/M<p>_<nn>_script.txt`.

| op | mnemonic | operands | bytes | handler | status | uses | semantics |
|---|---|---|---|---|---|---|---|
| 0x00 | END |  | 0 | 1631:2A9F | known | 1119 | end of script |
| 0x01 | X_01 | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x02 | MSG | b | 1 | 1631:0BE4 | known | 447 | show level string b on the message line (0 = clear), 0FA4:081B |
| 0x03 | SOUND | bbw | 4 | 1631:0C24 | known | 58 | play sound b (b>0x7F -> 0x100-b music-driver FX; <100 level list, >=100 ALL.DAT list; 0 = stop), count, rate; plays only if the SOUND_SRC object is visible/drawn; lower priority digit does not interrupt (031F:0004). GE: 5 operand bytes, source inline |
| 0x04 | ZONE_OFF | b | 1 | 1631:0CE8 | known | 99 | zone id += 100 (0 = current zone) |
| 0x05 | ZONE_ON | b | 1 | 1631:0D5B | known | 53 | zone id -= 100 |
| 0x06 | ZONE_FIRE | b | 1 | 1631:0DD2 | known | 0 | raise zone_contact on every zone with that id (unused in the data) |
| 0x07 | ACTION | wb | 3 | 1631:0ECA | known | 63 | raise action(obj, code) |
| 0x08 | WAIT | w | 2 | 1631:0E1D | known | 0 | busy wait w ms (21A9:0FB9); 0 = flush input (unused in the data) |
| 0x09 | STAT_ADD | bb | 2 | 1631:0E55 | known | 14 | player stat word [0x204+2i] += v, HUD redraw (0A2D:0008) |
| 0x0A | STAT_SUB | bb | 2 | 1631:0E70 | known | 32 | player stat -= v |
| 0x0B | STAT_SET | bb | 2 | 1631:0E8B | known | 48 | player stat = v |
| 0x0C | CALL | b | 1 | 1631:0EB2 | known | 182 | run the first label trigger with key = label |
| 0x0D | X_0D | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x0E | HIT | wb | 3 | 1631:0F1F | known | 0 | raise hit(obj, kind) (unused in the data) |
| 0x0F | X_0F | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x10 | X_10 | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x11 | FX | bb | 2 | 1631:0F74 | known | 359 | object FX bit/val on self (1631:0936); 4 LRU FX slots |
| 0x12 | FX_OBJ | wbb | 4 | 1631:0F8F | known | 216 | object FX bit/val on obj |
| 0x13 | X_REDRAW |  | 0 | 1631:2A8B | error | 0 | GE REDRAW removed; error stub, skip length 0 |
| 0x14 | EXTERN | www | 6 | 1631:104C | known | 111 | sub-function w (1..12, see extern table); 4/5 change level and stop the script |
| 0x15 | X_15 | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x16 | ITEM_PUT | b | 1 | 1631:10D0 | known | 20 | global item -> inventory; an NPC holding it loses it; its object is hidden here |
| 0x17 | ITEM_TAKE | b | 1 | 1631:11A7 | known | 26 | item out of the inventory/hand slots (action 0x55 first), object shown at the player |
| 0x18 | MOVE_SELF | LLL | 12 | 1631:12E5 | known | 0 | position of self (s32 BE coordinates; unused in the data) |
| 0x19 | MOVE | wLLL | 14 | 1631:12C8 | known | 30 | position of obj; obj 1 (player) also moves the camera (07B9:0DD6) |
| 0x1A | X_1A | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x1B | X_1B | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x1C | ACTOR_START | w | 2 | 1631:1600 | known | 1 | start the behaviour actor of obj (1DEE:1A21 cmd 3) |
| 0x1D | ACTOR_STOP | w | 2 | 1631:160A | known | 17 | stop the actor (cmd 2), +0x56 = -1 |
| 0x1E | ACTOR_GOTO | wb | 3 | 1631:1724 | known | 212 | jump the behaviour script of obj to label b |
| 0x1F | SOLID_ON | w | 2 | 1631:188B | known | 10 | object becomes solid ([0x18F2+i] = 1, rasterised into the grid 0600:0283) |
| 0x20 | SOLID_OFF | w | 2 | 1631:1890 | known | 62 | object not solid |
| 0x21 | ACTOR_FWD | w | 2 | 1631:1923 | known | 24 | actor +0x62 = +1 (play forward) |
| 0x22 | ACTOR_REV | w | 2 | 1631:1928 | known | 0 | actor +0x62 = -1 (play backward) |
| 0x23 | SET_VAR | wb | 3 | 1631:19F4 | known | 343 | object var +0xA = (old & 0x80) / v |
| 0x24 | IF_VAR | wb | 3 | 1631:2990 | known | 354 | skip next instruction unless var == v; x<0 object var (low 7 bits), x>0 global var [0x24EB+x] (GE: x>0 = object id) |
| 0x25 | SKIP | b | 1 | 1631:2A05 | known | 205 | skip n instructions (operand-length table cs:2AAE) |
| 0x26 | IF_YESNO | b | 1 | 1631:2861 | known | 14 | wait for Y/J/O/S (yes) or N (no), Enter = yes, Esc = no; skip next unless answer == want |
| 0x27 | MOVE_NEAR_PLAYER | wwww | 8 | 1631:1CC8 | known | 0 | object index (>=0, else "CLOSE : numero positif") placed at the player position + (dx,dy,dz) (1CC8); unused in the data |
| 0x28 | X_28 | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x29 | X_29 | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x2A | X_2A | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x2B | SET_FLAG80 | wb | 3 | 1631:1BF8 | known | 15 | object +0xA bit 7 = on (1BF8); bit 7 is kept by SET_VAR |
| 0x2C | NPC_GIVE | bb | 2 | 1631:1E0B | known | 2 | npc.held_item (+0x23) = item; the item leaves the inventory without a drop (1E0B) |
| 0x2D | MOVE_TO_OBJ | ww | 4 | 1631:1AD6 | known | 36 | object index (>=0, else "MOVE_OBJ : numero positif") gets the position of src (0 = self) (1AD6) |
| 0x2E | PALETTE | ccccb | 5 | 1631:1ED1 | partial | 455 | idx 0..15: set palette entry to (r,g,b) and remember it at [0x24BA] (night dims entries 4..14 from it); idx<0: add (r,g,b) to base colour -idx-1; 20: restore the saved palette; 21/22: sky/ground flash colour for DAC 0xE0-0xEF/0xF0-0xFF (0xFF = off), saved in saves (1ED1). Exact use of the 5th operand byte not traced |
| 0x2F | X_2F | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x30 | STASH | bb | 2 | 1631:20CB | known | 35 | confiscate inventory items first..last into the stash [0x2890] (max 50) (20CB) |
| 0x31 | UNSTASH |  | 0 | 1631:2811 | known | 2 | give the stashed items back (2811) |
| 0x32 | X_32 | bb | 2 | 1631:2A8B | error | 0 | error stub, skip length 2 |
| 0x33 | ANIM_START | bbb | 3 | 1631:21B5 | known | 141 | 2D overlay animation seq (ANI layer) start; flags 1 loop, 2 then start seq link, 4 draw while stopped, 8 CALL label link at the end (21B5, sequencer 0357:06D4) |
| 0x34 | ANIM_SET | bbb | 3 | 1631:21B5 | known | 13 | set flags/link of a running seq without restarting (21B5) |
| 0x35 | ANIM_STOP | b | 1 | 1631:2250 | known | 55 | stop seq (2250) |
| 0x36 | ANIM_RESUME | b | 1 | 1631:226F | known | 3 | resume seq (226F) |
| 0x37 | HOTSPOT | bb | 2 | 1631:22B4 | known | 9 | enable (1) / disable 2D hotspot rectangle i: sign of its x2 (22B4) |
| 0x38 | SOUND_SRC | w | 2 | 1631:2334 | known | 0 | source object of the next SOUND ([0x18D8]); unused in the data |
| 0x39 | SOUND_LOAD | b | 1 | 1631:2355 | known | 9 | preload sample (031F:00D7) |
| 0x3A | SOUND_FREE | b | 1 | 1631:2369 | known | 1 | free sample (031F:01CF) |
| 0x3B | PICTURE | bbb | 3 | 1631:275E | known | 60 | load the picture named by level string str (0 = default DS:24AA) and copy its rows 0..h-1 to rows y..y+h-1 of the world sprite-sheet surface world+0x5E (2524:088F); used to swap creature/NPC sprite bands (1H*/1B* at y 68/69 and 134/135) and whole sheets (1MOND1/1MOND2 at y 0); with CUT y -= 0x44 (275E) |
| 0x3C | VIEW_MODE | b | 1 | 1631:237F | partial | 117 | [0x2832] = 0/1/2, switches the 3D view off/on (0BE3:05CD / 057C); saved. The difference between 1 and 2 is not traced |
| 0x3D | X_3D | b | 1 | 1631:2A8B | error | 0 | error stub, skip length 1 |
| 0x3E | SET_ENTRY | b | 1 | 1631:23CD | known | 28 | re-entry code [0x25DA]: action fired on WORLD (-999) when a cached level is re-entered, before 89/88 (23CD) |
| 0x3F | SAY | ww | 4 | 1631:23DC | known | 93 | queue DIALOG<L>.DAG record id; plays while the player stays within radius (/dx/+/dz/) of the queueing position; queue of 10 (23DC, 0FA4:1021) |
| 0x40 | SAY_CLEAR |  | 0 | 1631:2650 | known | 19 | empty the dialogue queue (2650) |
| 0x41 | SET_GVAR | bb | 2 | 1631:1AB7 | known | 113 | global var n (1..100, [0x24EB+n]) = v (1AB7) |
| 0x42 | CALL_VAR | wb | 3 | 1631:25D2 | known | 27 | CALL label (var(x) + base): a switch on a variable (25D2) |
| 0x43 | INC_VAR | w | 2 | 1631:2483 | known | 34 | x<0 object var ++, x>0 global var ++ (2483) |
| 0x44 | SET_CLICK_ACTION | w | 2 | 1631:25D2 | known | 5 | [0x254A] = var(x) + 50 (same handler as 0x42, 1631:2619): the action code sent by 2D object clicks (default 99, 0357:06BC) |
| 0x45 | SET_GLOBAL_TIMERS | b | 1 | 1631:2475 | known | 8 | [0x280C] = v: enables the key-0 AT (near_repeat) triggers; saved (2475) |
| 0x46 | AFTER | bb | 2 | 1631:265E | known | 34 | one-shot CALL label after n frames (list of 10, "Trop de AFTER") (265E) |
| 0x47 | NOP |  | 0 | 1631:2A9F | known | 1 | no operation (shares the END-of-instruction exit 2A9F but continues) |
| 0x48 | ACTOR_ATTACH | ww | 4 | 1631:24FD | partial | 20 | actors of obj: +0x5E = v (0 -> -1); 1 sets [0x1B1] = player carried by the actor (lifts, vehicles); leaving state 1 calls 07B9:269B (24FD) |
| 0x49 | X_49 | - | X | 1631:2A8B | error | 0 | error stub "Fichier PGM error. %d" (2A8B); the number is an event code in the trigger table, never an instruction |
| 0x4A | AFTER2 | bb | 2 | 1631:26CC | partial | 23 | one-shot CALL label after t units of the clock [0x268E] (list of 10, "Trop de AFTER2"); the unit of [0x268E] is not traced (26CC) |

## EXTERN (op 0x14) sub-functions

Jump table `cs:3D15` (12 words, read from EMPIRE.bin). **Corrected 2026-10-03**: subs 7..12 were
shifted by one in the first version of format_level_dat.md.

| sub | name | status | semantics |
|---|---|---|---|
| 1 | npc_fire_period | known | NPC[a] +0x1B (fire period) = b (399E) |
| 2 | npc_sway | known | NPC[a] +0x16 (sway/move parameter) = b (39B6) |
| 3 | end_game | known | [0x245C] = -2: leave the game loop (3A28); unused in the data |
| 4 | goto_level_cached | known | go to level (a, b) after caching the current level in SAVED.GAM; ignored while dead; stops the script (3A31) |
| 5 | goto_level | known | go to level (a, b) without caching; stops the script (3A54) |
| 6 | set_gvar_plus1 | known | global var[a+1] = b (3A77) |
| 7 | npc_mode | known | NPC[a].mode (+0x22, 0 hostile / 1 friendly moving / 2 friendly static) = b now (3A10) |
| 8 | npc_mode_after_dialogue | known | NPC[a].mode = b once the dialogue queue is empty; immediate if the mode is 0; one pending change ([0x25BC]/[0x24EA]), a previous one is applied first (39CE, applied at 0FA4:11D3) |
| 9 | set_clock | known | time of day [0x96F] = a (0..359, 3A84) |
| 10 | freeze_player | known | [0x863] = a: 1 = player keys/HUD (07B9:13CA) and movement (07B9:04CB) are skipped (cut-scenes; also set on death 14D0:0498), 0 = control back (3A8D) |
| 11 | reload_sprite_sheet | partial | free the world sprite sheet surface [0x25C6] and its RXY [0x40E6], load the sheet named by level string a (0 = default DS:24AA) (3B8B); unused in the data |
| 12 | hide_dead | known | hide every dead NPC and dead creature (hp = 0) (3A96) |

## Events (trigger event byte)

| code | name | trace | dispatcher |
|---|---|---|---|
| 0x01 | zone_contact | Z | 1631:30AB |
| 0x0D | label | - | 1631:2CFC |
| 0x0F | hit | D | 1631:3702 |
| 0x10 | action | A | 1631:2DFF |
| 0x15 | item | O | 1631:3678 |
| 0x1A | zone_enter | ZI | 1631:2BDA |
| 0x1B | zone_leave | ZO | 1631:2C6B |
| 0x28 | near_once | EV | 1631:32B2 |
| 0x29 | near_repeat | AT | 1631:32B2 |
| 0x2A | near_once_done | - | 1631:34EA |
| 0x2F | seq_event_ES | ES | 1631:389C |
| 0x49 | seq_event_EP | EP | 1631:390C |

## Coverage summary

- 75 opcodes: 56 known, 4 partial, 15 error stubs (0 unknown).
- New opcodes 0x27..0x4A: 0x27 MOVE_NEAR_PLAYER (known), 0x28 X_28 (error), 0x29 X_29 (error), 0x2A X_2A (error), 0x2B SET_FLAG80 (known), 0x2C NPC_GIVE (known), 0x2D MOVE_TO_OBJ (known), 0x2E PALETTE (partial), 0x2F X_2F (error), 0x30 STASH (known), 0x31 UNSTASH (known), 0x32 X_32 (error), 0x33 ANIM_START (known), 0x34 ANIM_SET (known), 0x35 ANIM_STOP (known), 0x36 ANIM_RESUME (known), 0x37 HOTSPOT (known), 0x38 SOUND_SRC (known), 0x39 SOUND_LOAD (known), 0x3A SOUND_FREE (known), 0x3B PICTURE (known), 0x3C VIEW_MODE (partial), 0x3D X_3D (error), 0x3E SET_ENTRY (known), 0x3F SAY (known), 0x40 SAY_CLEAR (known), 0x41 SET_GVAR (known), 0x42 CALL_VAR (known), 0x43 INC_VAR (known), 0x44 SET_CLICK_ACTION (known), 0x45 SET_GLOBAL_TIMERS (known), 0x46 AFTER (known), 0x47 NOP (known), 0x48 ACTOR_ATTACH (partial), 0x49 X_49 (error), 0x4A AFTER2 (partial).
- Partial: 0x2E PALETTE; 0x3C VIEW_MODE; 0x48 ACTOR_ATTACH; 0x4A AFTER2. EXTERN 11 is partial (unused in the data).
