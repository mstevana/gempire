# gempire

A fan remake, in Godot 4.7, of Coktel Vision's DOS games **Galactic Empire** (1990) and
**A.G.E. – Advanced Galactic Empire** (1991), both playable from one app. It is a non-commercial preservation project.

To install, run and uninstall it, see **[INSTALL.md](INSTALL.md)**.

**Download:** the Windows build is on the [Releases page](https://github.com/mstevana/gempire/releases).

## Screenshots

The original look on the left (press **F2** in game to switch), the remake on the right, from the same spot.

![Galactic Empire: the cockpit on Ether](promo/1_ge_cockpit.jpg)
![Advanced Galactic Empire: the city](promo/2_age_city.jpg)
![Galactic Empire: Ether](promo/3_ge_ether_outskirts.jpg)
![Galactic Empire: a base door on Ether](promo/4_ge_ether_base.jpg)
![Advanced Galactic Empire: the fortress](promo/5_age_fortress.jpg)

## Copyright, abandonware and takedown

The original games were published by Coktel Vision (Tomahawk label). The company passed through Sierra On-Line,
Vivendi and Mindscape, and Mindscape closed in 2011. We researched who holds the rights to these two games today
and could not trace the current copyright holder: no publisher has re-released or sold them since, and no public
record says where their rights went.

We therefore treat the original software as **abandonware**. This repository is an attempt to preserve the games,
and what we have learned about how they work, for future generations. It is not sold and earns nothing.

**Takedown:** if you hold the copyright to these games or to any material in this repository and want it removed,
just ask: open an issue on this repository. We will take the material down promptly, with no discussion needed.

## License

The **[MIT License](LICENSE)** covers the original work of this project: the Godot remake in `remake/` (code,
shaders, scenes and the new art built by its code), the tools, and the reverse-engineering documentation.

It does **not** cover the original games or anything taken from them: the files in `original ge/` and
`original age/`, the music in `music/`, and the data, images, text and sounds extracted from the original games,
wherever they appear in this repository. Those remain the property of their respective rights holders (see above).

## What is here

| Folder | What it holds |
|---|---|
| `remake/` | The Godot project (open `remake/project.godot`). Developers: read `remake/README.md` first (structure, decisions, tools, tests). |
| `reveng ge/`, `reveng age/` | Reverse engineering of the two originals: docs, disassembly, extracted data and tools. |
| `original ge/`, `original age/` | The original game files, unmodified. |
| `music/` | The original music, extracted and converted. |
| `promo/` | Screenshots: the original look next to the remake. |
| `TODO.md` | Open work and items waiting to be checked in play. |

Tests (developers): `cd remake && bash run_tests.sh all`.
