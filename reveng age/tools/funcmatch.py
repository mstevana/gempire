"""Match functions between two rd16 listings (e.g. GE EMPIRE.rd.asm vs AGE EMPIRE.rd.asm).

A function = run of instructions after a blank line in an rd16 listing.  Each instruction is
normalised to "mnemonic + operand shape" (registers kept, immediates/addresses/displacements -> #),
so relocated code compares equal.  Matching: 1) identical normalised body (unique on both sides),
2) fuzzy: difflib ratio on the mnemonic sequence >= 0.80 among candidates of similar length,
3) call-graph propagation is not attempted (kept simple).
usage: python funcmatch.py A.rd.asm B.rd.asm out.tsv
Output: one row per function of A: addrA, nInsA, best addrB, nInsB, ratio, kind (exact/fuzzy/none)
plus a per-segment summary on stdout.
"""
import sys, re, difflib, collections, hashlib
rx = re.compile(r'^([0-9A-F]{4}):([0-9A-F]{4})  \S+\s+(\S+) ?(.*?)(  ; .*)?$')
def norm(mn, ops):
    ops = re.sub(r'0x[0-9a-f]+|\b\d+\b', '#', ops)
    return mn + ' ' + ops
def load(p):
    funcs = collections.OrderedDict(); cur = None; blank = True
    for l in open(p, encoding='utf-8', errors='replace'):
        l = l.rstrip('\n')
        if not l.strip(): blank = True; continue
        m = rx.match(l)
        if not m: continue
        a = m.group(1) + ':' + m.group(2)
        if blank or cur is None:
            cur = a; funcs[cur] = []
        blank = False
        funcs[cur].append((m.group(3), norm(m.group(3), m.group(4))))
    return funcs
A = load(sys.argv[1]); B = load(sys.argv[2])
def key(f): return hashlib.md5('\n'.join(n for _, n in f).encode()).hexdigest()
hb = collections.defaultdict(list)
for a, f in B.items(): hb[key(f)].append(a)
res = {}; usedB = set()
for a, f in A.items():
    k = key(f)
    if len(f) >= 4 and k in hb:
        b = [x for x in hb[k] if x not in usedB]
        if b: res[a] = (b[0], 1.0, 'exact'); usedB.add(b[0])
# fuzzy
Bl = [(b, [m for m, _ in f], len(f)) for b, f in B.items()]
for a, f in A.items():
    if a in res or len(f) < 6: continue
    sa = [m for m, _ in f]; best = (None, 0)
    for b, sb, n in Bl:
        if b in usedB or not (0.7 * len(f) <= n <= 1.3 * len(f) + 3): continue
        sm = difflib.SequenceMatcher(None, sa, sb, autojunk=False)
        if sm.real_quick_ratio() < best[1] or sm.quick_ratio() < max(best[1], 0.8): continue
        r = sm.ratio()
        if r > best[1]: best = (b, r)
    if best[1] >= 0.80: res[a] = (best[0], best[1], 'fuzzy'); usedB.add(best[0])
out = open(sys.argv[3], 'w')
seg = collections.defaultdict(lambda: [0, 0, 0, 0, 0, collections.Counter()])
for a, f in A.items():
    b, r, k = res.get(a, ('', 0, 'none'))
    out.write('%s\t%d\t%s\t%d\t%.2f\t%s\n' % (a, len(f), b, len(B[b]) if b else 0, r, k))
    s = seg[a[:4]]; s[0] += 1; s[3] += len(f)
    if k == 'exact': s[1] += 1; s[4] += len(f)
    if k == 'fuzzy': s[2] += 1; s[4] += len(f)
    if b: s[5][b[:4]] += 1
tot = [0, 0, 0, 0, 0]
print('segA  funcs exact fuzzy  ins  matchedIns%  mainSegB')
for s, v in sorted(seg.items()):
    for i in range(5): tot[i] += v[i]
    print('%s  %4d  %4d  %4d  %6d  %5.1f  %s' % (s, v[0], v[1], v[2], v[3], 100.0 * v[4] / max(1, v[3]), ' '.join('%s:%d' % x for x in v[5].most_common(2))))
print('TOTAL funcs=%d exact=%d fuzzy=%d ins=%d matched=%.1f%%' % (tot[0], tot[1], tot[2], tot[3], 100.0 * tot[4] / tot[3]))
