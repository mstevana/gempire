# Galactic Empire remake: quality-of-life ideas

Survey of modern QoL improvements over the 1990 original, checked against the remake code (2026-09-30). Nothing
here is decided or scheduled; the rules, balance, puzzles and story stay as in the original unless an idea says
**changes the original** (always optional and off by default). Ideas already done or deliberately decided (see
`remake/README.md` "Remake choices") are left out. File refs are under `remake/`.

Legend: **Changes original** no / optional (adds information or an assist, off by default) / yes.
**Effort** S (hours) / M (a day or two) / L (several days). **Priority** high / medium / low.

## Top 10 shortlist

| # | Idea | Changes | Effort | Prio |
|---|---|---|---|---|
| 1 | Autosave at every arrival + "Load last autosave" on the death menu (A1) | no | S | high |
| 2 | Confirm overwrite / New game / Quit / quick-load (A2) | no | S | high |
| 3 | Pause when the window loses focus (B1) | no | S | high |
| 4 | Display settings: window mode, vsync, FPS cap, UI scale (B2, H2) | no | M | high |
| 5 | Meter numbers, temperature comfort band, early oxygen/temperature warnings (C1, C2) | no | S | high |
| 6 | Message history + dialogue transcript (C4, E1) | no | S | high |
| 7 | Objective reminder and clue journal from the story state (D1, D2) | no / optional | M | high |
| 8 | Inventory panel: stacks, units, cost per shot, caps, click-to-equip, card codes (F1, F2, F3) | no | M | high |
| 9 | Interaction prompt with verb, key and reach (C3) | no | S | high |
| 10 | Gamepad navigation in menus, options and dialogue; tone hotkeys (H1, E2) | no | M | high |

The biggest single addition after these is the automap (G1, L).

---

## A. Saving and death

**A1. Autosave at arrival, checkpoint on death**
- Now: saves are manual only (`pause_menu.gd` 8 slots + F5 quick slot). Death has no respawn (by design); the
  death menu offers New game / Load, so a player who never saved restarts from the intro.
- Proposal: write a rotating autosave (2-3 slots, separate from the 8 and the quick slot) once the arrival heal
  ends on each planet (`main._arrive`, after `stats.arrival_start` finishes) and just before a teleport prompt
  resolves. On the death menu add "Load last autosave (Planet n, hh:mm)" as the first button. Options toggle.
  Loading is already allowed at any time, so the rules are unchanged; a same-planet load restores in place
  (no arrival), as now.
- Changes: no (toggle, default on). Effort S. Priority high.

**A2. Confirmations**
- Now: Save writes a slot at once even if it is full; New game and Quit act immediately (`pause_menu.gd`
  button list); F9 loads the quick slot instantly (`main._unhandled_input`), losing unsaved progress.
- Proposal: a small yes/no dialog for overwriting a used slot, New game, Quit, and loading while in play
  (quick-load: second F9 within 2 s, or a confirm). Skip the confirm while dead.
- Changes: no. Effort S. Priority high.

**A3. Richer save slots**
- Now: a slot reads "3 Planet 2 2026-09-29 14:05" (`PauseMenu.slot_label`, `SaveGame.meta`).
- Proposal: planet name (arrival compound / Tiph-Ether / Ether surface, 1st or 2nd visit from
  `planet4_visits`), a small screenshot thumbnail saved beside the JSON, play time, an optional user name,
  and the current objective (D1). Scroll list if more slots are ever added.
- Changes: no. Effort M. Priority medium.

## B. Session, pause and settings

**B1. Pause on focus loss**
- Now: nothing handles `NOTIFICATION_APPLICATION_FOCUS_OUT`; alt-tabbing leaves the world running, so oxygen
  drains (one step per ~12 s) and NPCs keep shooting.
- Proposal: open the Esc menu (or a plain "Paused" overlay) on focus loss; option to disable.
- Changes: no. Effort S. Priority high.

**B2. Display settings**
- Now: `project.godot` sets only a 1600x900 window; there is no fullscreen/borderless toggle, resolution,
  vsync or FPS cap in Options (`options_menu.gd`), and no Alt+Enter.
- Proposal: window mode (windowed / borderless / exclusive fullscreen), monitor, vsync, FPS cap, Alt+Enter;
  saved in `settings.cfg [display]`.
- Changes: no. Effort S. Priority high.

**B3. Graphics quality presets**
- Now: 8192 shadow atlas, full-resolution high SSAO, MSAA 4x and soft shadows High are hard-coded
  (`project.godot [rendering]`, README "Shadows"); there is no way to trade quality for speed on a weaker PC.
- Proposal: Low / Medium / High / Ultra for shadows, SSAO, MSAA/TAA, plus a 3D render scale (FSR). This is only
  rendering; it never touches the original's low-detail mode (`A(-999, 98)`, object placement), which stays off
  as decided. Also an optional FPS counter.
- Changes: no. Effort M. Priority medium.

**B4. Separate volumes**
- Now: Options has music volume and music on/off only (`music.gd`); sound effects, speaker effects and dialogue
  voices play at a fixed level with no audio bus.
- Proposal: Master / Music / Effects / Voices buses and sliders.
- Changes: no. Effort S. Priority medium.

## C. HUD feedback

**C1. Meter numbers and the comfort band**
- Now: the modern HUD draws five plain bars with no values (`hud.gd` `BARS`); the temperature bar gives no hint
  that only 5..15 is safe (outside it costs 1 life every 3 ticks); charge shows no scale.
- Proposal: value / max next to each bar (original units), a marked 5..15 band on the temperature bar, tick marks
  for "shots left" on the charge bar for the selected weapon (charge / cost). Same figures as small text in the
  classic and remade cockpits (optional there, off by default, to keep the original look).
- Changes: no. Effort S. Priority high.

**C2. Early survival warnings**
- Now: warnings come only when oxygen is already 0 and the temperature is already out of range
  (`survival_stats.gd tick`), i.e. once life is already draining.
- Proposal: HUD-only pre-warnings that do not use the message line or the DRING beep (so the faithful message
  behaviour stays untouched): oxygen bar pulses at 4 or less with "about N s left" (175 ticks per step), the
  temperature bar pulses within 1 of a band edge, life pulses below 20. Option to disable.
- Changes: no. Effort S. Priority high.

**C3. Interaction prompt**
- Now: the hover label shows only a name for NPCs and items within twice the reach (`main.target_label`); doors,
  teleporters, terminals and card readers get nothing, and it does not say whether E will work from here.
- Proposal: "[E] Talk / Take / Use" with the bound key (`Controls.key_label`), "[F] use <tool>" when a tool is
  selected, and a greyed "out of reach" when between reach and twice the reach. For NPCs that refuse to talk
  (A or P = 10) the prompt can say so only as an optional assist (see C6).
- Changes: no. Effort S. Priority high.

**C4. Message history**
- Now: the one message line lasts 2.1 s and is gone (`Hud.show_message`); story-relevant lines ("go to
  customs", zone warnings) are easy to miss, especially under the damage flash.
- Proposal: keep the last ~50 messages with time and planet; a log key (e.g. L) opens a scrollable panel; yes/no
  prompts and their answers included. The on-screen line keeps the original timing.
- Changes: no. Effort S. Priority high.

**C5. Clearer hit and status feedback**
- Now: a red flash plus direction arcs (`damage_indicator.gd`); the effect of a hit (gas oxygen -3, fire temp +2,
  freeze temp -2) and the stun/web/sleep timers are not shown except as screen dots and a frozen pod.
- Proposal: a small readout by the arc ("gas: oxygen -3", "stunned 6 s") and a countdown ring while the stun
  timer runs. Also show the armed state of the tool/weapon hand in the hands line (only armour shows "on" now,
  `ui.json hands`), and the units left while an oxygen sphere or recharge ticks.
- Changes: no. Effort S. Priority medium.

**C6. NPC attitude on hover (assist)**
- Now: nothing tells a hostile soldier from a calm one until it shoots or refuses to talk.
- Proposal: optional icon under the hover label from the NPC's A/P (calm / wary / hostile / "won't talk").
- Changes: optional (reveals hidden state). Effort S. Priority medium.

**C7. Radar legend**
- Now: the radar panel prints the detector name and zoom only (`radar.gd` line 67). What each detector shows
  (buildings, humans, animals, weapons, mines, equipment, projectiles), blinking vs dots vs footprints, and the
  Traceur dot are not explained anywhere in game.
- Proposal: a one-line legend under the panel ("shows: humans") and a full legend page in the Keys screen or a
  hold-to-show overlay; draw a north tick on the heading-up radar.
- Changes: no. Effort S. Priority medium.

## D. Objectives, hints and onboarding

**D1. Objective reminder**
- Now: the goal of each planet is only in the intro crawl, the INTER briefing (shown once, `main._arrive`) and NPC
  lines. After a break the player has no reminder of what to look for.
- Proposal: a "Current objective" line in the Esc menu (and optionally a 5 s banner after arrival), derived from
  state the remake already has: planet, `GameState.planet4_visits`, owning the press badge (customs done), the
  exit badge (kind 10), the Psycho (kind 3). Texts written fresh in the remake's words (no game text copied),
  kept vague ("find a way to leave the compound") by default.
- Changes: no (information the briefings already give). Effort M. Priority high.

**D2. Clue journal**
- Now: an NPC's clue (the scene-2 hints, the planet 2 Malkout lead) is shown once and overwritten by the next
  line (`dialogue_ui._on_line`).
- Proposal: record every clue line, trade offer and faction question the player has seen, grouped by planet and
  NPC title; re-read INTER briefings and the intro crawl from the same page ("Story so far").
- Changes: no. Effort M. Priority high.

**D3. Optional tiered hints**
- Now: some steps are very obscure: the planet 1 exit badge comes from one merchant only in the friendly mood,
  the planet 4 guard only takes needle damage (README route), the Psycho must be armed and used on the right
  target.
- Proposal: a Hints page, off by default, with 2-3 levels per step (nudge, direction, solution), chosen by the
  same state as D1. Clearly marked as spoilers.
- Changes: optional (adds information). Effort M. Priority medium.

**D4. First-time tips**
- Now: several rules are invisible: walking into walls costs 1 life per tick, resting heals, oxygen lasts about
  4 minutes, charge never regenerates (only recharges, arrivals, the service station), F aimed at nothing arms the
  selected tool (`main._on_use`), armed tools act every tick.
- Proposal: one short tip the first time each situation happens (first bump, first low oxygen, first tool
  picked up, first dialogue refusal), stored per profile; a toggle and "reset tips" in Options.
- Changes: no. Effort S. Priority medium.

**D5. Glossary**
- Now: names (Scarlets, Greens, Teknos, SERSEC, Voltar, Malkout, FORMEC, Tiph-Ether) appear without context; the
  translators' glossary exists only as a file (`data/lang/en/glossary.md`). Animals are labelled only "Animal"
  (`main.target_label`) although the data has race names (`animal_races_g`).
- Proposal: a short in-game glossary page (own wording), and the race name in the hover label.
- Changes: no. Effort S. Priority low.

## E. Dialogue

**E1. Conversation transcript**
- Now: the dialogue screen shows only the last NPC line and the last player line.
- Proposal: a scrolling transcript in the right column (or a toggle), kept into the message log (C4) after the
  talk ends.
- Changes: no. Effort S. Priority high.

**E2. Tone hotkeys and pad focus**
- Now: the five masks are mouse buttons only; no `grab_focus` anywhere, so a pad cannot pick a tone.
- Proposal: keys 1-5 (and numpad corners 7/9/5/1/3 matching the grid), pad D-pad focus with A to choose; hover
  preview also on focus.
- Changes: no. Effort S. Priority high.

**E3. Mood readout**
- Now: raw "Aggression n Fear n" (`ui.json dialogue_mood`); the 3x3 mood cell that picks the NPC's reply is not
  shown, nor how a line moved it.
- Proposal: a small 3x3 grid with the current cell lit and an arrow for the last change. Optional assist: tint
  each tone button by the change it would cause (from the NPC group's delta table).
- Changes: grid no; tone tint optional (reveals the table). Effort M. Priority medium.

**E4. Per-NPC notes**
- Now: nothing remembers who was met, who carries what (revealed by the trade and gift lines) or who already
  traded; many NPCs share a title.
- Proposal: a notes entry per NPC (title, planet, where met, item seen, traded yes/no, last attitude), shown in the
  journal and optionally on hover.
- Changes: no. Effort M. Priority medium.

## F. Inventory and items

**F1. Inventory panel**
- Now: I toggles a plain text list "name (pocket)" (`hud.gd toggle_inventory`); hands change only by cycling
  forward with Tab / Q / H / V (`main._select_next`), one item at a time even for 8 identical grenades.
- Proposal: a panel grouped by pocket with stacked duplicates ("Grenade x8"), units for oxygen/recharge, charge
  cost per shot, armour shield value, pocket counts against the caps (10 tools / 10 weapons), and click / pad
  select to put an item in hand. Cycling skips duplicates; Shift+key cycles backwards.
- Changes: no. Effort M. Priority high.

**F2. Item descriptions**
- Now: no item has a description; what the needle launcher, web gun or each armour does is only in
  `reveng ge/docs/game_rules.md`.
- Proposal: one-line descriptions written for the remake (effect, what it costs, which damage an armour blocks),
  shown in F1 and on pickup.
- Changes: no. Effort S. Priority medium.

**F3. Tell access cards apart**
- Now: every card is named "Access card"; planet 2 has seven (key codes 11..17) and planet 1 four, all identical
  in the inventory.
- Proposal: show the key code or a colour ("Access card 13"), and after a door accepts one, remember which reader
  it was ("used at ...").
- Changes: no. Effort S. Priority medium.

## G. Map and navigation

**G1. Automap**
- Now: no map; the compass is a heading label (`hud.gd _process`); the radar shows only nearby things of one
  kind. The debug `--overhead` camera (`main._overhead_camera`) proves a top-down view of the world is easy.
- Proposal: a map screen (M or Tab-hold) drawn from the world geometry, revealed in cells the player has seen
  (saved), with the player arrow, discovered teleporters, doors, service stations and danger cordons. Optional
  "full map" assist.
- Changes: optional (the original had no map). Effort L. Priority medium-high.

**G2. Waypoints and compass markers**
- Now: nothing to mark a place (the customs building, the merchant, where a steak dropped).
- Proposal: place up to a few markers on the map (G1) or at the crosshair; show them on a compass strip and the
  radar edge with distance. Traceur-tagged targets could appear there too.
- Changes: optional. Effort M. Priority medium.

## H. Accessibility and controls

**H1. Full gamepad support**
- Now: pad bindings exist for play (`controls.gd DEFAULTS`), but menus, options, the slot picker and dialogue
  never take focus, and Options can only rebind keys and mouse (`options_menu._input`); several actions
  (armour swap, quick save/load, outside view, help) have no pad button.
- Proposal: focus on open for every menu, pad rebinding, a radial or hold-combo for the unbound actions, and pad
  glyphs in prompts.
- Changes: no. Effort M. Priority high.

**H2. UI scale and text size**
- Now: all HUD and menu fonts are fixed pixel sizes (15-30 px) and the project has no stretch mode, so text is
  tiny at 4K and big panels overflow at 720p.
- Proposal: `canvas_items` stretch with a UI scale slider, plus a separate text-size option for the message line,
  dialogue and story screens.
- Changes: no. Effort M. Priority high.

**H3. Hold or toggle**
- Now: sprint and rest (R) are hold-only; pointer mode is a toggle.
- Proposal: per-action "hold / toggle" for sprint, rest and pointer mode. Rest still stops on damage.
- Changes: no. Effort S. Priority medium.

**H4. Colour-blind and contrast options**
- Now: meaning is carried by colour: EGA radar blips drawn XOR (`radar.gd`), red cordons and damage arcs, red/green
  bars.
- Proposal: alternative palettes (deuteranopia/protanopia/tritanopia), shape-coded blips (circle NPC, triangle
  animal, square item), a yellow-black cordon option, and a high-contrast HUD.
- Changes: no. Effort M. Priority medium.

**H5. Sound captions**
- Now: many cues are sound only: alarm whistles, the egg ticking, animal cries (mood tells), the suffocation tone,
  tool whistles, NPC shots out of sight.
- Proposal: optional captions near the message line ("[alarm]", "[egg ticking, left]") with a direction hint.
- Changes: no. Effort M. Priority medium.

**H6. Reduce flashing and motion**
- Now: bump view jolt, red damage flash, border flashes, dots/web overlays, arrival bands, blinking FX.
- Proposal: one "reduce flashing" option that softens flashes to a fade and removes the jolt (the gameplay
  events still happen).
- Changes: no. Effort S. Priority medium.

**H7. Crosshair options**
- Now: the crosshair is a small "+" label (`hud.gd`); shots are hit-scan on whatever is under it.
- Proposal: size, colour and a "target in reach" tint.
- Changes: no. Effort S. Priority low.

## I. Assists (all optional, off by default, changes the original)

**I-theft. Theft warning** (user request 2026-09-30)
- Now: some items are bait: picking them up runs a theft script that raises NPC aggression (planet 1: Radar →
  the customs soldier to 10; the two grenades by the eastern merchants → merchant +3 each and the guard robot +10;
  an access card → three soldiers), with no warning. Players learn it by being shot.
- Proposal: when the crosshair is on an item whose pickup (`O(item,1)`) runs an aggression-raising script, the
  interaction prompt shows "Taking this counts as theft" (or a red hand icon); optionally a yes/no confirm on the
  first theft. Derived from the trigger data, no hard-coded list.
- Changes: optional (reveals information the original doesn't give; off by default). Effort S. Priority medium.

**I1. Assist toggles**
- Now: the only assist is the original's debug menu (C+A+I, unlimited life, all objects), which is a cheat.
- Proposal: separate, clearly labelled options: no wall-bump damage, slower oxygen drain (x0.5), charge
  regenerates slowly, longer message time. Shown on the save slot and the ending when used.
- Changes: **yes** (optional). Effort S. Priority low.
