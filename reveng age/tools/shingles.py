"""Code-overlap estimate between two rd16 listings, independent of function boundaries.
Every window of K consecutive normalised instructions (mnemonic + operand shape, immediates and
addresses replaced by #) inside a segment is a shingle.  For each segment of A we report the share of
its instructions covered by at least one shingle that also occurs anywhere in B, and the B segment
that shares most shingles.
usage: python shingles.py A.rd.asm B.rd.asm [K=12]"""
import sys, re, collections
rx = re.compile(r'^([0-9A-F]{4}):([0-9A-F]{4})  \S+\s+(\S+) ?(.*?)(  ; .*)?$')
K = int(sys.argv[3]) if len(sys.argv) > 3 else 12
def load(p):
    segs = collections.OrderedDict()
    for l in open(p, encoding='utf-8', errors='replace'):
        m = rx.match(l.rstrip('\n'))
        if not m: continue
        ops = re.sub(r'0x[0-9a-f]+|\b\d+\b', '#', m.group(4))
        segs.setdefault(m.group(1), []).append(m.group(3) + ' ' + ops)
    return segs
A = load(sys.argv[1]); B = load(sys.argv[2])
idx = collections.defaultdict(set)
for s, ins in B.items():
    for i in range(len(ins) - K + 1): idx[hash(tuple(ins[i:i + K]))].add(s)
tot = cov_t = 0
for s, ins in A.items():
    cov = [0] * len(ins); where = collections.Counter()
    for i in range(len(ins) - K + 1):
        h = hash(tuple(ins[i:i + K]))
        if h in idx:
            for j in range(i, i + K): cov[j] = 1
            for t in idx[h]: where[t] += 1
    c = sum(cov); tot += len(ins); cov_t += c
    print('%s %6d ins  %5.1f%% shared  %s' % (s, len(ins), 100.0 * c / max(1, len(ins)), ' '.join('%s:%d' % x for x in where.most_common(3))))
print('TOTAL %d ins, %.1f%% covered by shared %d-instruction windows' % (tot, 100.0 * cov_t / tot, K))
