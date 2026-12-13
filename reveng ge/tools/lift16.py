"""Crude symbolic lifter: rd16 listing -> pseudo-C (register/stack folding, call args, jump tables).
Output is an aid for reading, NOT a decompiler: registers are reset at every label, so some
expressions show up as raw register names.  Names for Turbo C runtime helpers are in N.
usage: python lift16.py asm/EMPIRE.rd.asm 1B7D:060C [more addrs...]
"""
import sys, re, collections
sys.stdout.reconfigure(encoding='utf-8')
N={'0000:362E':'LXMUL','0000:3669':'LDIV','0000:3670':'LUDIV','0000:3678':'LMOD','0000:3680':'LUMOD','0000:3717':'LSHL','0000:3738':'LSAR',
'0000:1525':'rand','0000:1514':'srand','0000:1A6E':'sprintf','0000:2633':'memcpy','0000:28EC':'strcpy?','0000:287D':'strcat?','0000:2915':'strlen?',
'0000:0B1A':'exit','0000:2767':'outportb','0000:1024':'gotoxy?','0000:11A5':'cprintf','0000:2043':'getdisk','0000:246F':'getdfree',
'33B7:1AD7':'farmalloc','33B7:1D18':'farfree','33B7:105C':'fopen','33B7:10C2':'fclose','33B7:10DD':'fread','33B7:1117':'fwrite','33B7:0FFD':'loadfile',
'31C0:05F1':'mouse_hide','31C0:0642':'mouse_show','12CE:2251':'msgbox?','3909:01E1':'play_sound?','33B7:1AB1':'random','33B7:0DE7':'?0DE7',}

def build(path):
    """index an rd16 listing into functions (blank line = function start)"""
    lines = open(path, encoding='utf-8').read().split('\n')
    funcs = collections.OrderedDict(); cur = None; prev_blank = False
    rx0 = re.compile(r'^([0-9A-F]{4}):([0-9A-F]{4})  (\S+)\s+(\S+) ?(.*?)(  ; (.*))?$')
    for i, l in enumerate(lines):
        if not l.strip():
            prev_blank = True; continue
        m = rx0.match(l)
        if not m:
            prev_blank = False; continue
        seg, off, b, mn, ops, _, note = m.groups()
        if prev_blank or cur is None or cur[:4] != seg:
            cur = seg + ':' + off; funcs[cur] = {'line': i + 1, 'far': [], 'near': []}
        prev_blank = False
        if mn == 'lcall' and note and note.startswith('-> '):
            funcs[cur]['far'].append(note[3:])
        elif mn == 'call' and ops.startswith('0x'):
            funcs[cur]['near'].append(seg + ':%04X' % int(ops, 16))
    callers = collections.defaultdict(set)
    for a, f in funcs.items():
        for c in f['far'] + f['near']:
            callers[c].add(a)
    return funcs, dict(callers), lines

funcs, callers, lines = build(sys.argv[1])
keys = list(funcs)
rx = re.compile(r'^([0-9A-F]{4}):([0-9A-F]{4})  (\S+)\s+(\S+) ?(.*?)(  ; (.*))?$')
SUB = {'al': 'ax', 'ah': 'ax', 'bl': 'bx', 'cl': 'cx', 'dl': 'dx', 'bh': 'bx', 'ch': 'cx', 'dh': 'dx'}


def hx(v):
    return str(v) if v < 10 else hex(v)


class St:
    def __init__(s):
        s.r = {}
        s.stack = []

    def get(s, reg):
        full = SUB.get(reg, reg)
        if full not in s.r:
            return reg
        v = s.r[full]
        if reg in ('al', 'bl', 'cl', 'dl'):
            return v
        if reg in ('ah', 'bh', 'ch', 'dh'):
            return 'hi(%s)' % v
        return v

    def set(s, reg, v):
        full = SUB.get(reg, reg)
        if len(v) > 200:
            v = '(...)'
        if reg in ('ah', 'bh', 'ch', 'dh'):
            s.r.pop(full, None)
            return
        s.r[full] = v


def mem(st, op):
    m = re.match(r'(?:(byte|word|dword)? ?ptr )?(\w+:)?\[(.*)\]', op)
    if not m:
        return None
    sz, sg, inner = m.groups()
    pre = {'byte': 'b', 'word': '', 'dword': 'd', None: ''}[sz]
    parts = [p for p in re.split(r'(?=[+-])', inner.replace(' ', '')) if p]
    base = []
    disp = 0
    for p in parts:
        sign = -1 if p.startswith('-') else 1
        q = p.lstrip('+-')
        if re.match(r'^(0x[0-9a-f]+|\d+)$', q):
            disp += sign * int(q, 0)
        else:
            base.append(q)
    if base == ['bp']:
        if disp < 0:
            return pre + 'L_%x' % (-disp)
        return pre + 'arg%d' % ((disp - 6) // 2)
    if not base:
        return pre + ('cs:' if sg == 'cs:' else '') + 'g_%x' % (disp & 0xffff)
    b = '+'.join(st.get(x) for x in base)
    d = ('+' + hx(disp)) if disp > 0 else ('-' + hx(-disp) if disp < 0 else '')
    if sg == 'es:':
        return pre + '{%s}[%s]' % (b, d.lstrip('+') or '0')
    return pre + 'ds:[%s%s]' % (b, d)


def val(st, op):
    op = op.strip()
    if 'ptr' in op:
        return mem(st, op)
    if re.match(r'^-?(0x[0-9a-f]+|\d+)$', op):
        v = int(op, 0)
        return hx(v & 0xffff) if v >= 0 else str(v)
    return st.get(op)


OPS = {'add': '+', 'sub': '-', 'and': '&', 'or': '|', 'xor': '^', 'shl': '<<', 'sar': '>>', 'shr': '>>>', 'adc': '+c', 'sbb': '-c'}
JCC = {'je': '==', 'jne': '!=', 'jl': '<', 'jle': '<=', 'jg': '>', 'jge': '>=', 'jb': '<u', 'jbe': '<=u', 'ja': '>u', 'jae': '>=u'}


def lift(k):
    f = funcs[k]
    i = keys.index(k)
    end = funcs[keys[i + 1]]['line'] - 1 if i + 1 < len(keys) else len(lines)
    ins = []
    for l in lines[f['line'] - 1:end]:
        m = rx.match(l)
        if m:
            ins.append(m.groups())
    targets = set()
    for seg, off, b, mn, ops, _, note in ins:
        if (mn.startswith('j') or mn.startswith('loop')) and ops.startswith('0x'):
            targets.add('%04X' % int(ops, 16))
        if note and note.startswith('jt:'):
            for t in note[4:].split():
                targets.add('%04X' % int(t, 16))
    out = []
    st = St()
    cmpv = None
    print('=== %s  callers: %s' % (k, ' '.join(sorted(callers.get(k, [])))))

    def emit(s, off):
        out.append('%s  %s' % (off, s))
    for idx, (seg, off, b, mn, ops, _, note) in enumerate(ins):
        if off in targets:
            out.append('L%s:' % off)
            st = St()
            cmpv = None
        a = [x.strip() for x in re.split(r',(?![^\[]*\])', ops)] if ops else []
        try:
            if mn == 'db':
                emit('/* data %s */' % b, off)
                continue
            if mn == 'push':
                if a[0] in ('bp', 'si', 'di') and idx < 5:
                    continue
                st.stack.append(val(st, a[0]) if a[0] not in ('cs', 'ds', 'ss') else a[0])
                continue
            if mn == 'pop':
                if st.stack:
                    st.stack.pop()
                if a[0] != 'cx':
                    st.r.pop(SUB.get(a[0], a[0]), None)
                continue
            if mn == 'mov':
                v = val(st, a[1])
                if 'ptr' in a[0]:
                    emit('%s = %s;' % (mem(st, a[0]), v), off)
                else:
                    st.set(a[0], v)
                continue
            if mn in ('les', 'lds'):
                st.set(a[0], '*' + val(st, a[1]))
                continue
            if mn == 'lea':
                st.set(a[0], '&' + mem(st, a[1]))
                continue
            if mn == 'xor' and a[0] == a[1]:
                st.set(a[0], '0')
                continue
            if mn in OPS:
                v = val(st, a[1]) if len(a) > 1 else '1'
                if 'ptr' in a[0]:
                    emit('%s %s= %s;' % (mem(st, a[0]), OPS[mn], v), off)
                    cmpv = (mem(st, a[0]), '0', 'res')
                else:
                    st.set(a[0], '(%s %s %s)' % (st.get(a[0]), OPS[mn], v))
                    cmpv = (st.get(a[0]), '0', 'res') if mn != 'or' or a[0] != a[1] else (st.get(a[0]), '0', 'res')
                    if mn == 'or' and a[0] == a[1]:
                        st.set(a[0], st.get(a[0])[1:-1].split(' | ')[0])
                        cmpv = (st.get(a[0]), '0', 'res')
                continue
            if mn in ('inc', 'dec', 'neg', 'not'):
                if 'ptr' in a[0]:
                    emit('%s%s;' % (mem(st, a[0]), {'inc': '++', 'dec': '--', 'neg': ' = -it', 'not': ' = ~it'}[mn]), off)
                    cmpv = (mem(st, a[0]), '0', 'res')
                else:
                    x = st.get(a[0])
                    st.set(a[0], {'inc': '(%s + 1)', 'dec': '(%s - 1)', 'neg': '-%s', 'not': '~%s'}[mn] % x)
                    cmpv = (st.get(a[0]), '0', 'res')
                continue
            if mn in ('cdq', 'cwde', 'cwd', 'nop', 'cld', 'sti', 'cli', 'cbw'):
                if mn in ('cdq', 'cwd'):
                    st.set('dx', 'sx(%s)' % st.get('ax'))
                continue
            if mn in ('imul', 'mul', 'idiv', 'div'):
                if len(a) == 1:
                    v = val(st, a[0])
                    if mn in ('imul', 'mul'):
                        st.set('ax', '(%s * %s)' % (st.get('ax'), v))
                        st.set('dx', 'hi32')
                    else:
                        q = st.get('ax')
                        st.set('ax', '(%s / %s)' % (q, v))
                        st.set('dx', '(%s %% %s)' % (q, v))
                else:
                    st.set(a[0], '(%s * %s)' % (st.get(a[0]), val(st, a[-1])))
                continue
            if mn in ('cmp', 'test'):
                cmpv = (val(st, a[0]), val(st, a[1]), mn)
                continue
            if mn in JCC or mn == 'jcxz':
                tgt = int(a[0], 16)
                if mn == 'jcxz':
                    emit('if (cx == 0) goto L%04X;' % tgt, off)
                    continue
                if cmpv and cmpv[2] == 'test':
                    x, y, _t = cmpv
                    c = '(%s & %s)' % (x, y) if x != y else x
                    emit('if (%s %s 0) goto L%04X;' % (c, JCC[mn], tgt), off)
                elif cmpv:
                    emit('if (%s %s %s) goto L%04X;' % (cmpv[0], JCC[mn], cmpv[1], tgt), off)
                else:
                    emit('if (?? %s) goto L%04X;' % (mn, tgt), off)
                continue
            if mn == 'jmp':
                if note and note.startswith('jt:'):
                    emit('switch (%s) { %s }' % (st.get('bx'), note), off)
                elif ops.startswith('0x'):
                    emit('goto L%04X;' % int(ops, 16), off)
                else:
                    emit('jmp %s' % ops, off)
                st = St()
                cmpv = None
                continue
            if mn in ('lcall', 'call'):
                if mn == 'lcall' and note and note.startswith('-> '):
                    t = note[3:]
                elif mn == 'call' and ops.startswith('0x'):
                    t = '%s:%04X' % (seg, int(ops, 16))
                else:
                    t = ops
                t = N.get(t, t)
                args = list(reversed(st.stack))
                st.stack = []
                if args and args[0] == 'cs':
                    args = args[1:]
                # merge far pointer pairs (ds, off) or (lo, hi) left as-is
                emit('%s(%s);' % (t, ', '.join(args)), off)
                st.set('ax', 'R' + off)
                st.set('dx', 'RH' + off)
                continue
            if mn in ('ret', 'retf'):
                emit('return %s;' % st.get('ax'), off)
                continue
            if mn == 'int':
                emit('int %s (ax=%s)' % (ops, st.get('ax')), off)
                continue
            if mn == 'xchg':
                x, y = st.get(a[0]), st.get(a[1])
                st.set(a[0], y)
                st.set(a[1], x)
                continue
            if mn.startswith('loop'):
                emit('if (--cx) goto L%04X;' % int(a[0], 16), off)
                continue
            emit('/* %s %s */' % (mn, ops), off)
        except Exception as e:
            emit('/* ERR %s %s: %s */' % (mn, ops, e), off)
    for l in out:
        print(l)


def find(a):
    if a in funcs:
        return a
    seg, off = a.split(':')
    o = int(off, 16)
    best = None
    for k in keys:
        if k[:4] == seg and int(k[5:], 16) <= o:
            best = k
    return best


for a in sys.argv[2:]:
    lift(find(a))
