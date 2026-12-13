"""Static audit of the AGE levels' zone triggers against the player's zone test (0600:0C33).

For every 3D level with zones it lists each zone record (id, rectangle), whether the player can reach it (the
rectangle overlaps the walkable road grid: the bounding boxes of the .3DW ground polygons grown by level params
+0x2E, 8-unit cells, when params +0x2C is set; otherwise everything is open), its state after the fresh entry
action (A(WORLD, 99) followed linearly to END: the ZONE_OFF / ZONE_ON on the way; CALLs not followed), which
scripts switch it on / off, and the triggers keyed on its id:
  * ZI / ZO (zone enter / leave, 1631:2BDA / 2C6B): raised for the player only;
  * Z (zone contact, 1631:30AB): w4 = -1 the player's body (index 1 in every level), 0 any mover, < -1 one object
    (a mover: thrown item / projectile through 0600:10C5, never the player).
Zones 300 + n are turret zones (object n fires while the player is inside), no trigger.

Run: python zone_audit.py [--md]   (reads ../export/levels/*.json and ../export/worlds/*.json)
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
LEVELS = os.path.join(HERE, "..", "export", "levels")
WORLDS = os.path.join(HERE, "..", "export", "worlds")
EV = {1: "Z", 26: "ZI", 27: "ZO"}


def load(p):
    with open(p, encoding="utf8") as f:
        return json.load(f)


def walk_entry(dis, start):
    """ZONE_OFF / ZONE_ON ids met from pc `start` to the first END, in offset order (no branches followed)."""
    ops = []
    for ins in dis:
        if ins["pc"] < start:
            continue
        m = ins["mnemonic"]
        if m in ("ZONE_OFF", "ZONE_ON"):
            ops.append((m, ins["args"][0]))
        if m == "END":
            break
    return ops


def trigger_zone_ops(level):
    """id -> {"on": [trigger indices], "off": [...]} over every trigger's script (to its END)."""
    dis = level["disassembly"]
    out = {}
    for t in level["triggers"]:
        for m, a in walk_entry(dis, t["script_offset"]):
            out.setdefault(a, {"ZONE_ON": set(), "ZONE_OFF": set()})[m].add(t["index"])
    return out


def walkable_boxes(level, world):
    p = level["params"]
    if len(p) <= 23 or p[22] == 0:
        return None
    m = p[23]
    boxes = []
    for pl in world.get("polylines", []):
        pts = pl["points"]
        if len(pts) < 3:
            continue
        xs = [q[0] for q in pts]
        zs = [q[1] for q in pts]
        boxes.append((min(xs) - m, min(zs) - m, max(xs) + m, max(zs) + m, pl["tag"]))
    return boxes


def overlaps(z, boxes):
    if boxes is None:
        return "open"
    tags = set()
    for b in boxes:
        if z["x1"] <= b[2] and z["x2"] >= b[0] and z["z1"] <= b[3] and z["z2"] >= b[1]:
            tags.add(b[4])
    return ",".join("t%d" % t for t in sorted(tags)) if tags else "NO"


def audit(name, md):
    if not os.path.exists(os.path.join(LEVELS, name + ".json")):
        return
    level = load(os.path.join(LEVELS, name + ".json"))
    world = load(os.path.join(WORLDS, level.get("world_json", name + ".json")))
    zones = world.get("zones", [])
    if not zones:
        return
    boxes = walkable_boxes(level, world)
    entry = next((t for t in level["triggers"] if t["event_code"] == 16 and t["key"] == -999 and t["param"] == 99), None)
    state = {}
    for i, z in enumerate(zones):
        state[i] = z["id"]
    if entry:
        for m, a in walk_entry(level["disassembly"], entry["script_offset"]):
            for i in state:
                if m == "ZONE_OFF" and state[i] == a:
                    state[i] = a + 100
                elif m == "ZONE_ON" and state[i] == a + 100:
                    state[i] = a
    switches = trigger_zone_ops(level)
    trig = {}
    for t in level["triggers"]:
        if t["event_code"] in EV:
            trig.setdefault(t["key"], []).append(t)
    print(("\n### %s (%d zone records)\n" % (name, len(zones))) if md else "\n== %s" % name)
    if md:
        print("| rec | id | x | z | reach | after entry | switched on / off by | triggers |")
        print("|---|---|---|---|---|---|---|---|")
    for i, z in enumerate(zones):
        zid = z["id"] if z["id"] < 200 or z["id"] >= 300 else z["id"] - 100
        reach = overlaps(z, boxes)
        if z["id"] >= 300:
            st = "turret obj#%d" % (z["id"] - 300)
        else:
            st = "on" if 100 <= state[i] < 200 else ("off" if 200 <= state[i] < 300 else "id %d (not tested)" % state[i])
        sw = switches.get(zid, {})
        sws = "on: %s; off: %s" % (",".join("T%d" % k for k in sorted(sw.get("ZONE_ON", []))) or "-",
                                   ",".join("T%d" % k for k in sorted(sw.get("ZONE_OFF", []))) or "-") if sw else "-"
        ts = []
        for t in trig.get(zid, []):
            ev = EV[t["event_code"]]
            if ev == "Z":
                f = t["w4"]
                if f == -1:
                    who = "player"
                elif f == 0:
                    who = "any"
                elif f < 0:
                    who = "obj#%d only" % -f
                else:   # an id: 88 = any Being (31..99), 999 = any creature (2..30), 800 = mines
                    who = {88: "Beings", 999: "creatures", 800: "ids 800..809"}.get(f, "id %d" % f)
                ts.append("T%d %s(%s)" % (t["index"], ev, who))
            else:
                ts.append("T%d %s" % (t["index"], ev))
        row = [str(i), str(z["id"]), "%d..%d" % (z["x1"], z["x2"]), "%d..%d" % (z["z1"], z["z2"]), reach, st, sws,
               ", ".join(ts) or "-"]
        print(("| " + " | ".join(row) + " |") if md else "  " + "  ".join(row))
    known = {z["id"] if z["id"] < 200 or z["id"] >= 300 else z["id"] - 100 for z in zones}
    orphans = sorted(k for k in trig if k not in known)
    if orphans:
        print(("\nTriggers on ids without a zone record: %s\n" if md else "  orphans: %s") % orphans)


def main():
    md = "--md" in sys.argv
    for name in ["M1_00", "M1_01", "M2_00", "M4_00", "M4_01", "M3_00", "M2_09"]:
        audit(name, md)


if __name__ == "__main__":
    main()
