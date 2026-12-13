# .3DW world file format (Galactic Empire, Coktel Vision 1990)

Files: `MONDE1B.3DW` (EMPIRE.EXE), `MONDE2B.3DW` (EMP2.EXE), `MONDE4B.3DW` (EMP3.EXE).
Converter: `tools/world3dw.py` → `assets/worlds/MONDE{n}.json`, `MONDE{n}_map.png`, `MONDE{n}.obj/.mtl`.
The parser consumes each of the three files exactly to the last byte.

All addresses are in `asm/EMPIRE.asm`. The loader is `2953:00F2 LoadWorld(char far *name, int extraSlots)`.
It is called from `1B7D:060C` with `extraSlots = 0x6C`, and the returned world object is stored at `DS:[0x31BE]`.
The loader first reads the whole file (`361E:0000`), then runs two passes: a sizing pass that works out the
allocation sizes, and a building pass. The read cursor is the far pointer at `DS:[0x3E14]`.
All values are little-endian. Records are packed, with no alignment.

## Layout

```
u16  version                  must be 10, else fatal error -50           (2953:0146)
u8   hasScripts               0 = no script section
[scripts]  repeated while cont == 0xFF:                                   (2953:0189..038A)
    s16 id; u16 nbytes; nbytes/15 × Instr; u8 cont
    Instr (15 bytes) = { u8 op; i32 a; i32 b; i32 c; s16 d }
    -> linked list at world+0x24, node = {s16 id; far Instr*; far next*}
s16 × 10 header  -> world+0x28,+0x2A,+0x2C,+0x2E,+0x30,+0x32,+0x34,+0x38,+0x36,+0x3A (note 0x38 comes before 0x36)
u16  nObjects             -> world+0x1C
s16  w3C                  -> world+0x3C
[model names] 13-byte zero-padded DOS names, until a 0 byte; the terminator takes 2 bytes   (2953:0557)
[objects] nObjects ×                                                         (2953:06E8..0C6D)
    u16 modelIndex        into the name table
    u8  editorByte        read and discarded
    u8  flags             bit0 = load a private copy of the model (not shared)
    u8  type              0..3, see below
    s16 id                -> world+0x14[i] (u16 array); script binding and object id
    i32 x, y, z           position (Y points down, same units as the .3D vertices)
    type 0: s16 m[3][3] (0x4000 = 1.0), then s16 angle[3] (pitch?, yaw, roll?, in degrees)
    type 2: s16 yaw (degrees)
    type 3: s16 yaw (degrees)
    type 1: nothing
u16 nBoxes; u8 pad[nBoxes]; nBoxes × 34 bytes -> world+0x08               (2953:0C74)
    i32 xmin,ymin,zmin,xmax,ymax,zmax; u8 disabled(0xFF); u8 ?; s16 ?,?; s16 attachObject(-1 = absolute); s16 id
u8  editorPath[64]            skipped (contains e.g. "D:\EMPIRE\MONDE\M2.LBM")       (2953:0E47)
u16 nZones; u8 pad[nZones]; nZones × 19 bytes -> world+0x0C                (2953:0E4F)
    i32 x1,z1,x2,z2; s16 id; u8 (skipped)
u16 n7; u8 pad[n7]; n7 × 27 bytes -> world+0x10  (i32×6, s16, u8)        (2953:0F73)   [0 in all shipped worlds]
u16 nPoly; nPoly × {u8 count; u8 tag}; then per poly count × {i32,i32}    (2953:10D0)   [0 in all shipped worlds]
```
Each of the four counted sections (boxes, zones, n7, poly) starts with `pad[n]`, one byte per record. The loader skips
these bytes (`add [0x3E14], count`). In the zone section they hold 0x04/0x0A/0x0B/0x0D/0x0E. They are probably
left-overs from the editor, and the converter keeps them as `prefix_byte`.

## Instances

For each object the loader calls `2CB1:0006(name, type, 0,0,0)`, which loads the model (from DATA.STL when it is
open) and allocates a *node* whose size depends on the type. The exception is a model that was already loaded,
where neither the earlier object nor this one has flags bit0 set. In that case a 12-byte shared instance
`{far model*; far node*; u16 flags|0x180; u8 0}` plus a node are allocated. Instance pointers go into the
far-pointer array at world+0x00. That array has `nObjects + extraSlots` entries, and the unused slots of
world+0x14 are filled with id 999.

| type | node size | node layout | meaning |
|---|---|---|---|
| 0 | 0x2D | `+0 type, +7/+B/+F i32 xyz, +13/+14 = 50,50, +15/+17/+19 angles, +1B s16 m[3][3]` | fully oriented object: NPCs, robots, items, doors |
| 1 | 0x13 | `+7/+B/+F xyz` | no rotation |
| 2 | 0x15 | `+7.. xyz, +13 yaw (deg)` | yaw only |
| 3 | 0x0A | `+1 u8 yaw/2 (0..179), +2 u16 x lo, +4 u16 z lo, +6 s16 y, +8 s8 x hi, +9 s8 z hi` (`2851:01E7`) | compact static scenery: walls, fences, houses. x/z are 24-bit |

Yaw is set through `2D0F:0007(axis=1, deg, node)`. For type 0, `2953:0004(node, a0, a1, a2)` rebuilds the
matrix only when a0 = a2 = 0 and a1 ∈ {0, 90, 180, 270}. Otherwise the matrix from the file is kept.
For 90° it builds `m02=+1, m20=-1, m11=+1`, which generalises to `[[c,0,s],[0,1,0],[-s,0,c]]`.

**Transform convention.** The converter uses `world = M·v + pos`. Evidence: script op 0x15 (`2A8E:0999`) and the
forward-speed update (`2A8E:1089`) move an object along `(m02, m12, m22)`, so `M·(0,0,1)` is forward.
The helper `2EF9:000D`, which bakes a matrix into vertices, applies `v·M`, but nothing references it.
**Not fully proven:** if the renderer uses `v·M`, every yaw has the opposite sign. Walls and houses are nearly
symmetric, so the map looks the same under both conventions.

Object 0 is always the player placeholder (`NULOS.3D`, parked outside the map). After loading, `1B7D:070E` gives
it the player model `[0x313A]`, sets its id to 0x7D91 and clears its **visible** bit (0x8000 in instance+8,
`1B7D:0758`), so the player's own body is not drawn while he is alive. The renderer draws an instance only when
0x8000 is set (`2877:02B5`).
Every world also has an off-map "store" (x ≈ -1600…-2100) that holds item, body-part and head models. These are
pickups and parts that get moved into place later (by the .DAT logic or by scripts).

## Header words

| world off | file M1/M2/M4 | use |
|---|---|---|
| +0x28 | 225/190/300 | view range. Copied to `[0x5F7]`/`[0x5FE]` and to `[0x1280]` (`12CE:12C2`). Added to each model's radius (model `+0x12` = .3D header word 5, a per-model value set by the designer, not a computed bounding radius) when culling (`2877:02DB`). HUD buttons change it in steps of 2 within 30..999 (`12CE:0F10`) |
| +0x2A..+0x34 | 600,5,4,4,1,4 | EMPIRE.EXE overwrites them with 500,5,4,4,1,4 (`1B7D:06DE`). Engine parameters, meaning unknown |
| +0x36 | 3/12/7 | EGA colour index used by the palette fade (`1B7D:159D`). Probably sky or ground |
| +0x38 | 1/1/1 | second EGA colour index for the fade (`1B7D:1700`) |
| +0x3A | 36/42/42 | view pitch: every projection centres at row 45 + (w * 45 >> 7) of the 90-row view (2243:12AD, 2701:01BE / 0997), so rows 57 / 59 at rest. Up / Down keys ±16 (07A4:0157), clamped -160..500 (07A4:030A); load value kept in `[0x313E]` (1B7D:12FD), eased back by 20 per tick on Space / mouse look (07A4:04E3) |
| +0x3C | 150/200/200 | projection focal in pixels (x and y alike, 2F39:03B1); set to 0x80 after the .DAT file loads (`1B7D:07A1`); End / PgDn ±10 within 10..400 (07A4:007D) |

## Zones (world+0x0C)

A zone is an axis-aligned XZ rectangle with an id: x1 ≤ x ≤ x2 and z1 ≤ z ≤ z2 (`03A5:378F`). The player
movement/collision routine `1F65:0B0A` gives the ids a meaning (`1F65:0E39..0E4A`, `0F26..0F38`): id **1** = solid
block, id **2** = walkable override (passes even over grid walls), **100..199** = event zones (`Z`/`ZI`/`ZO`),
**≥ 300** = laser turret linked to object `id − 300` (turret code `1F65:0F42..1175`, run inside that routine).
Zones are also used when choosing random spawn points: the code sums a weight from the .DAT table `[0x2580]` for each zone id that
contains the point. The .DAT interpreter (`0E4F:06AE`/`06F9`) disables a zone by adding 100 to its id.
MONDE1 has zone 99 twice, each covering the whole map.

## Boxes (world+0x08)

3D boxes with an id, tested by script ops 0x20–0x23 (`2A8E:0C49`). If `attachObject ≠ -1`, the box moves with
that object. `disabled == 0xFF` means the box is skipped. None of the shipped worlds has any boxes.

## Behaviour scripts (world+0x24)

Binding happens in `2A8E:1333`, which sets up the actor table: `[0x129E]` holds records of 0x6E bytes and
`[0x129C]` holds the count. Each object i gets an actor for every script whose `id == object.id`, and also for
every script whose `id == -i`. So positive ids address a class of objects and ids ≤ 0 address one object by its
index. Example: in MONDE1, script -40 drives object 40.

The interpreter is `2A8E:03A0`. It uses 35 opcodes, dispatched through the table at `cs:0x12A0` (handlers at
`cs:0x12E6`). **Each actor executes exactly one instruction per tick**: the re-run flag `[bp−0x4B]` is cleared at
`2A8E:03A0` and no handler sets it (`2A8E:0EED`). An actor whose wait counter (actor+0x5A) is non-zero executes
nothing that tick: the counter counts down, except −1 (stopped) and −2 (blocked on a morph, see op 24)
(`2A8E:0396`, `0EF8..0F09`). After the instruction, the per-tick motion is applied (`2A8E:0F1A..1230`): morph step,
op-10 oscillation, forward speed, acceleration → velocity, angular velocity → rotation, velocity → position.
The fields a, b, c, d come from the instruction.

| op | action |
|---|---|
| 01 | velocity = (a,b,c) (actor+0x0C); added to the position every tick |
| 02 | **acceleration** = (a,b,c) (actor+0x18); added to the velocity every tick (`2A8E:111A..1171`) |
| 03 | pos += (a,b,c) |
| 04 | wait d ticks |
| 05 | rotate by (a,b,c) degrees |
| 06 | set rotation (a,b,c) |
| 07 | goto the label whose d matches (fatal error if not found) |
| 08 | label d (not in the dispatch table: a no-op that still costs a tick) |
| 09 | stop self (actor+0x5A = −1). If actor+0x64 ≠ 0 (set by the .DAT ops 0x21/0x22), it also **sets the object's solidity** through `1F65:067C`: +1 → solid (mode 1), −1 → not solid (mode 0), then clears +0x64 (`2A8E:0668..06DA`) |
| 0A | start every actor whose object id == d |
| 0B | stop every actor whose object id == d |
| 0C | set pos (a,b,c) |
| 0D / 0E | **hide / show** self: clear / set instance flag 0x8000, which is the *visible* bit (`2A8E:07D1`, `07DD`). `tools/world3dw.py` names them `hide_self` / `show_self` (it had the two names swapped until 2026-10-03; no GE world script uses either op, so the exported MONDE JSON did not change) |
| 0F | forward speed = a |
| 10 | **oscillating velocity**: velocity = (a,b,c), and every d ticks the velocity is negated (actor+0x28/+0x2A, `2A8E:1024..1082`) |
| 11 | **angular velocity**: actor+0x2C..0x30 = a,b,c; each tick the object rotates by these degrees about X, Y, Z (`2A8E:1171..11C8`) |
| 13 / 14 | loop d times / end of loop |
| 15 | move forward by a along (m02,m12,m22) |
| 16 | restore the initial position, angles and matrix |
| 17 | event d (`2243:1C52(0,d)`, into the .DAT logic) |
| 18 | "if condition d is false, skip the next instruction", but `2243:1C52(1,d)` **always returns true** (`2243:1E94`), so it never skips |
| 19 / 1B / 1D | vertex morph between two models (`2EF9:0204`): step, auto-run with direction d (d = 0 stops it), set frame |
| 24 | auto-run the morph with direction d and **block the script** until the morph reaches its end (actor+0x5A = −2, released at `2A8E:0F87`/`0FED`) |
| 1A | skip the next instruction unless the morph direction changed since the last 1A |
| 1C | morph source = model of object id a, morph target = model of object id b |
| 1E / 1F | **show / hide** every object with id d (set / clear 0x8000, `2A8E:0BC9`, `0C09`) |
| 20 / 21 | the next instruction runs only when this object enters / leaves box d |
| 22 / 23 | the same test for the player (`[0x3E18]`) |
| FF | end of script, restart from instruction 0 |

## Load-time collision grid

After loading, `1F65:0AEB` rasterises every object with 99 < id < 800 into the collision grid with
`1F65:067C(world, index, mode 2)`. Mode 2 skips every model edge whose two end points lie on the same side of the
ground (`y1·y2 > 0`, `1F65:02D0..02F1`), so objects entirely above or below y = 0 are not solid at load time.
Modes 1 (solid on: .DAT `SOLID_ON`, script op 17 d = 2, op 09) and 0 (off) keep every edge.

## Model id cross-reference

Models are referenced **by name** (from a per-world name table), not by their position in DATA.STL. The s16
`id` of each object is its game-object id: world+0x14, the value that scripts and the .DAT logic use.
Observed values: 50 creature parts, 88 FORMEC01, 99/100 walls, 150–172 scenery, 200 SORTIE, 202 DISTRIBU,
270 TAB*, 296 MAIRH, 750–754 houses, 798 MUNITION, 799 OXYGENE, 807 TABLE, 850 BADGE, 863 CARTE,
950 GRENADE, and others.

## Open questions

- ~~Transform sign~~ **resolved: `M·v`.** Simulating every patrol script (rotate/forward/wait) under both conventions,
  the paths cross planet-1 walls 0 times with `M·v` and 10 times mirrored (planet 2: 12 vs 22, where walls include
  pushing walls and doorways).
- Meaning of header words +0x2A..+0x34. Which of +0x36/+0x38 is sky and which is ground.
- The object `editorByte`, and the box fields +0x19..+0x1C.
- The `pad[n]` bytes in front of each counted section.
