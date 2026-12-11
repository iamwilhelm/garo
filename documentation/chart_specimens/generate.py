"""Generate the Garo visual-table specimen gallery as one static HTML page.

Every drawing is computed from its sample data here, so the pictures match
the numbers. Output: index.html beside this script. The design it draws is
spec §10A, in ../spec.md.
"""
import math, html, os, json

# ---------- Hangul composition and romanization ----------
I = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ'
V = 'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ'
F = [''] + list('ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ')
RI = { 'ㄲ': 'kk', 'ㄸ': 'tt', 'ㅃ': 'pp', 'ㅆ': 'ss', 'ㅉ': 'jj', 'ㅋ': 'k', 'ㅍ': 'p' }
RV = { 'ㅏ': 'a', 'ㅐ': 'ae', 'ㅓ': 'eo', 'ㅔ': 'e', 'ㅗ': 'o', 'ㅜ': 'u', 'ㅡ': 'eu', 'ㅢ': 'ui', 'ㅣ': 'i' }
# Finals are romanized as pronounced. At the end of a syllable ㄷ ㅅ ㅈ ㅊ ㅌ ㅎ ㅆ all
# sound like t, so different finals can share a spelling: the channel family's cost.
RF = { '': '', 'ㄷ': 't', 'ㅈ': 't', 'ㅇ': 'ng', 'ㄹ': 'l', 'ㅍ': 'p', 'ㅅ': 't',
      'ㅊ': 't', 'ㅋ': 'k', 'ㅌ': 't', 'ㅎ': 't', 'ㅆ': 't', 'ㅂ': 'p' }
# Six marks. The arc mark is retired: an arc is a rect drawn under Polar.
MARK = { 'ㅆ': 'point', 'ㅋ': 'text', 'ㄲ': 'line', 'ㅍ': 'rule', 'ㄸ': 'rect', 'ㅃ': 'area' }
CHANNEL = 'ㅉ'
ARR = { 'ㅣ': 'one mark per element', 'ㅡ': 'everything as one series', 'ㅏ': 'one series per row',
       'ㅓ': 'one series per column', 'ㅗ': 'row × column grid', 'ㅜ': 'matched items of two arrays: x and y, or two ends',
       'ㅐ': 'key → category position', 'ㅔ': 'one series per group, on one chart' }
# The ㅉ channel family: the final says which channel, and the vowel lines the values up with
# the marks the way a list parameter's vowel does in the computing table (D106). A single
# value means the same under ㅣ ㅏ ㅓ ㅡ: every mark gets it.
CHV = { 'ㅣ': 'one value for every mark', 'ㅡ': 'one value per mark, shaped like the data',
       'ㅏ': 'one row’s worth, repeated down every row', 'ㅓ': 'one column’s worth, repeated across every column',
       'ㅐ': 'a value per key', 'ㅔ': 'a value per group' }
CH_READ = { 'ㅣ': 'The parameter is a single value, and every mark gets it: a fixed style. A list is refused, because under ㅣ a list adds an axis to each element (긷 [10, 20] [1, 2] is a 2 × 2), and a mark takes one value.',
           'ㅡ': 'The parameter has the data’s shape, and pairs with the marks element by element, as 귿 pairs a parameter with the whole array.',
           'ㅏ': 'The parameter is one row’s worth of values. Entry j goes to every mark in column j, just as 갇 [10, 20] m adds the list along each row.',
           'ㅓ': 'The parameter is one column’s worth of values. Entry i goes to every mark in row i, just as 걷 [10, 20] m adds the list down each column.',
           'ㅐ': 'The parameter is a key → value table. Keys it does not name keep the default.',
           'ㅔ': 'The parameter has one value per group.' }
CHF = { 'ㅊ': 'color', 'ㅋ': 'size', 'ㅌ': 'opacity', 'ㅎ': 'shape', 'ㅆ': 'texture', 'ㅂ': 'angle' }
CHF_AID = { 'ㅊ': '칠 (chil, “paint”)', 'ㅋ': '크기 (keugi, “size”)', 'ㅌ': '투명 (tumyeong, “transparent”)',
           'ㅎ': '형태 (hyeongtae, “form”)', 'ㅆ': '씨줄 (ssijul, “weft”)', 'ㅂ': '방향 (banghyang, “direction”)' }
ADJ = { '': 'drawn as is', 'ㄷ': 'stacked', 'ㅇ': 'stacked to 100%', 'ㅈ': 'siblings side by side',
       'ㅍ': 'connected across absent values' }


def syl(i, v, f = ''):
    return chr(0xAC00 + (I.index(i) * 21 + V.index(v)) * 28 + F.index(f))


def rom(i, v, f = ''):
    return RI[i] + RV[v] + RF[f]


def gloss(i, v, f = ''):
    if i == CHANNEL:
        parts = [f'<b>{i}</b> channel', f'<b>{v}</b> {CHV[v]}', f'<b>{f}</b> {CHF[f]}']
        return '<span>' + '</span><span>'.join(parts) + '</span>'
    parts = [f'<b>{i}</b> {MARK[i]}', f'<b>{v}</b> {ARR[v]}']
    parts.append(f'<b>{f}</b> {ADJ[f]}' if f else 'no final: drawn as is')
    return '<span>' + '</span><span>'.join(parts) + '</span>'


# ---------- SVG helpers ----------
W, H = 360, 220
esc = html.escape


def lin(d0, d1, r0, r1):
    return lambda v: r0 + (v - d0) * (r1 - r0) / (d1 - d0)


def band(keys, r0, r1, pad = 0.25):
    n = len(keys)
    step = (r1 - r0) / n
    bw = step * (1 - pad)
    pos = { k: r0 + i * step + (step - bw) / 2 for i, k in enumerate(keys) }
    return pos, bw, step


def t(x, y, s, cls = 'lb', anchor = 'middle', extra = ''):
    return f'<text x="{x:.1f}" y="{y:.1f}" class="{cls}" text-anchor="{anchor}" {extra}>{esc(str(s))}</text>'


def rect(x, y, w, h, cls, extra = ''):
    return f'<rect x="{x:.1f}" y="{y:.1f}" width="{max(w, 0):.1f}" height="{max(h, 0):.1f}" class="{cls}" {extra}/>'


def line(x1, y1, x2, y2, cls = 'ax', extra = ''):
    return f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" class="{cls}" {extra}/>'


def poly(pts, cls, closed = False):
    d = 'M' + ' L'.join(f'{x:.1f},{y:.1f}' for x, y in pts) + (' Z' if closed else '')
    return f'<path d="{d}" class="{cls}"/>'


def circ(x, y, r, cls):
    return f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" class="{cls}"/>'


def yaxis(sc, ticks, x0, x1, fmt = str, grid = True):
    out = []
    for v in ticks:
        y = sc(v)
        if grid:
            out.append(line(x0, y, x1, y, 'gr'))
        out.append(t(x0 - 5, y + 4, fmt(v), 'tk', 'end'))
    return ''.join(out)


def svg(inner, label, w = W, h = H):
    return f'<svg viewBox="0 0 {w} {h}" role="img" aria-label="{esc(label)}">{inner}</svg>'


def seeded(seed):
    s = [seed]
    def r():
        s[0] = s[0] * 16807 % 2147483647
        return s[0] / 2147483647
    return r


L, R, T, B = 36, 12, 14, 28  # default plot margins

# ---------- typical ----------

def bar():
    k = ['north', 'south', 'east', 'west']; v = [42, 31, 55, 24]
    pos, bw, _ = band(k, L, W - R); y = lin(0, 60, H - B, T)
    o = [yaxis(y, [0, 20, 40, 60], L, W - R)]
    for kk, vv in zip(k, v):
        o.append(rect(pos[kk], y(vv), bw, y(0) - y(vv), 'c1'))
        o.append(t(pos[kk] + bw / 2, y(vv) - 5, vv, 'vl'))
        o.append(t(pos[kk] + bw / 2, H - B + 16, kk))
    return svg(''.join(o), 'Bar chart of totals by region; east is highest at 55')


def highlight():
    k = ['north', 'south', 'east', 'west']; v = [42, 31, 55, 24]
    pos, bw, _ = band(k, L, W - R); y = lin(0, 60, H - B, T)
    o = [yaxis(y, [0, 20, 40, 60], L, W - R)]
    for kk, vv in zip(k, v):
        o.append(rect(pos[kk], y(vv), bw, y(0) - y(vv), 'c2' if kk == 'south' else 'c1'))
        o.append(t(pos[kk] + bw / 2, y(vv) - 5, vv, 'vl'))
        o.append(t(pos[kk] + bw / 2, H - B + 16, kk))
    return svg(''.join(o), 'Bar chart of totals by region with south picked out in pink')


GROUP = (['north', 'south', 'east', 'west'], [[30, 42], [28, 31], [40, 55], [26, 24]])


def legend(items, x, y):
    o = []
    for i, (name, cls) in enumerate(items):
        o.append(rect(x + i * 62, y - 9, 10, 10, cls)); o.append(t(x + i * 62 + 14, y, name, 'tk', 'start'))
    return ''.join(o)


def siblings():
    k, v = GROUP
    pos, bw, _ = band(k, L, W - R, 0.2); y = lin(0, 60, H - B, T + 6)
    o = [yaxis(y, [0, 20, 40, 60], L, W - R)]
    for kk, pair in zip(k, v):
        for j, vv in enumerate(pair):
            o.append(rect(pos[kk] + j * bw / 2, y(vv), bw / 2 - 1, y(0) - y(vv), f'c{j + 1}'))
        o.append(t(pos[kk] + bw / 2, H - B + 16, kk))
    o.append(legend([('2025', 'c1'), ('2026', 'c2')], W - 140, T + 2))
    return svg(''.join(o), 'Grouped bars: 2025 and 2026 side by side for each region')


def stacked(norm = False):
    k, v = GROUP
    pos, bw, _ = band(k, L, W - R, 0.3)
    top = 100 if norm else 100
    y = lin(0, top, H - B, T + 6)
    o = [yaxis(y, [0, 25, 50, 75, 100] if norm else [0, 25, 50, 75, 100], L, W - R,
               (lambda a: f'{a}%') if norm else str)]
    for kk, pair in zip(k, v):
        tot = sum(pair); base = 0
        for j, vv in enumerate(pair):
            val = vv * 100 / tot if norm else vv
            o.append(rect(pos[kk], y(base + val), bw, y(base) - y(base + val), f'c{j + 1}'))
            base += val
        o.append(t(pos[kk] + bw / 2, H - B + 16, kk))
    o.append(legend([('2025', 'c1'), ('2026', 'c2')], W - 140, T + 2))
    return svg(''.join(o), ('100% stacked' if norm else 'Stacked') + ' bars of 2025 and 2026 by region')


MONTHS = 'JFMAMJJASOND'
PROD = { 'kimchi': [10, 11, 12, 13, 15, 16, 17, 18, 19, 20, 21, 23],
        'tea': [15, 14, 15, 16, 15, 14, 15, 16, 15, 14, 15, 16],
        'ice': [3, 4, 6, 9, 13, 18, 22, 21, 15, 9, 5, 3] }


def lines_per_col(cols = (1, 2, 3)):
    x = lin(0, 11, L, W - 54); y = lin(0, 25, H - B, T)
    o = [yaxis(y, [0, 10, 20], L, W - 54)]
    for i, (name, vals) in enumerate(PROD.items()):
        c = cols[i]
        o.append(poly([(x(j), y(v)) for j, v in enumerate(vals)], f's{c}'))
        o.append(t(x(11) + 6, y(vals[-1]) + 4, name, f'lb f{c}', 'start'))
    for j, m in enumerate(MONTHS):
        o.append(t(x(j), H - B + 16, m, 'tk'))
    return svg(''.join(o), 'Three lines, one per product column, across twelve months')


def stacked_area():
    x = lin(0, 11, L, W - 54); y = lin(0, 60, H - B, T)
    o = [yaxis(y, [0, 20, 40, 60], L, W - 54)]
    base = [0] * 12
    for i, (name, vals) in enumerate(PROD.items()):
        top = [b + v for b, v in zip(base, vals)]
        pts = [(x(j), y(top[j])) for j in range(12)] + [(x(j), y(base[j])) for j in reversed(range(12))]
        o.append(poly(pts, f'c{i + 1} ov', True))
        o.append(t(x(11) + 6, y((top[-1] + base[-1]) / 2) + 4, name, f'lb f{i + 1}', 'start'))
        base = top
    for j, m in enumerate(MONTHS):
        o.append(t(x(j), H - B + 16, m, 'tk'))
    return svg(''.join(o), 'Stacked areas of the three products across twelve months')


def scatter():
    r = seeded(7); pts = []
    for _ in range(26):
        w = 1.2 + r() * 2.4; pts.append((w, 48 - 9.5 * w + (r() - .5) * 8))
    x = lin(1, 4, L, W - R); y = lin(5, 45, H - B, T)
    o = [yaxis(y, [10, 20, 30, 40], L, W - R)]
    o += [circ(x(a), y(b), 4, 'c1 ov') for a, b in pts]
    o += [t(x(v), H - B + 16, f'{v} tonnes', 'tk') for v in [1, 2, 3, 4]]
    return svg(''.join(o), 'Scatter plot: heavier cars get fewer miles per gallon')


def overplot():
    r = seeded(11); pts = []
    for _ in range(240):
        w = 1.2 + r() * 2.4; pts.append((w, 48 - 9.5 * w + (r() + r() + r() - 1.5) * 7))
    x = lin(1, 4, L, W - R); y = lin(5, 45, H - B, T)
    o = [yaxis(y, [10, 20, 30, 40], L, W - R)]
    o += [circ(x(a), y(b), 4, 'c2 o3') for a, b in pts if 5 < b < 45]
    o += [t(x(v), H - B + 16, f'{v} tonnes', 'tk') for v in [1, 2, 3, 4]]
    return svg(''.join(o), 'Scatter plot of 240 cars, every point pink at 30% opacity; the crowded middle prints darker')


def bubble():
    d = [(8, 66, 140, 1), (12, 71, 60, 1), (25, 76, 30, 2), (38, 79, 9, 2), (45, 82, 5, 2), (5, 62, 90, 3),
         (3, 58, 200, 3), (18, 74, 45, 1), (30, 81, 120, 4), (42, 83, 25, 4), (15, 72, 210, 4), (50, 81, 33, 2)]
    x = lin(0, 55, L, W - R); y = lin(55, 86, H - B, T)
    o = [yaxis(y, [60, 70, 80], L, W - R)]
    for a, b, p, c in sorted(d, key = lambda e: -e[2]):
        o.append(circ(x(a), y(b), 3 + math.sqrt(p) * 1.1, f'c{c} ov'))
    o += [t(x(v), H - B + 16, f'${v}k', 'tk') for v in [0, 20, 40]]
    return svg(''.join(o), 'Bubble chart: income against life expectancy, bubble size is population')


def histogram():
    c = [5, 12, 20, 26, 22, 15, 9, 4]
    x = lin(0, 80, L, W - R); y = lin(0, 30, H - B, T)
    o = [yaxis(y, [0, 10, 20, 30], L, W - R)]
    for i, v in enumerate(c):
        o.append(rect(x(i * 10) + .5, y(v), x(10) - x(0) - 1, y(0) - y(v), 'c1'))
    o += [t(x(v), H - B + 16, v, 'tk') for v in range(0, 81, 20)]
    return svg(''.join(o), 'Histogram of ages in ten-year buckets; the bars touch')


def heatmap():
    days = 'MTWTFSS'; o = []
    cw = (W - L - R) / 24; ch = (H - T - B) / 7
    for d in range(7):
        for h in range(24):
            wk = d < 5
            v = (math.exp(-((h - 8.5) ** 2) / 3) + math.exp(-((h - 17.5) ** 2) / 4)) * (1 if wk else .25) \
                + (math.exp(-((h - 14) ** 2) / 10) * (.7 if not wk else .15))
            o.append(rect(L + h * cw, T + d * ch, cw - 1, ch - 1, 'c1', f'fill-opacity="{0.08 + min(v, 1) * 0.92:.2f}"'))
        o.append(t(L - 6, T + d * ch + ch / 2 + 4, days[d], 'tk', 'end'))
    o += [t(L + h * cw + cw / 2, H - B + 16, h, 'tk') for h in [0, 6, 12, 18]]
    return svg(''.join(o), 'Heatmap of traffic by weekday and hour; weekday rush hours are darkest')


def arcpath(cx, cy, r0, r1, a0, a1):
    def p(r, a):
        return cx + r * math.sin(a), cy - r * math.cos(a)
    large = 1 if a1 - a0 > math.pi else 0
    x0, y0 = p(r1, a0); x1, y1 = p(r1, a1)
    if r0 == 0:
        return f'M{cx:.1f},{cy:.1f} L{x0:.1f},{y0:.1f} A{r1},{r1} 0 {large} 1 {x1:.1f},{y1:.1f} Z'
    x2, y2 = p(r0, a1); x3, y3 = p(r0, a0)
    return (f'M{x0:.1f},{y0:.1f} A{r1},{r1} 0 {large} 1 {x1:.1f},{y1:.1f} '
            f'L{x2:.1f},{y2:.1f} A{r0},{r0} 0 {large} 0 {x3:.1f},{y3:.1f} Z')


def pie():
    d = [('android', 46), ('ios', 34), ('desktop', 15), ('other', 5)]
    cx, cy, r = 150, 110, 82; a = 0; o = []
    for i, (n, v) in enumerate(d):
        a1 = a + v / 100 * 2 * math.pi
        o.append(f'<path d="{arcpath(cx, cy, 0, r, a, a1)}" class="c{i + 1} sep"/>')
        m = (a + a1) / 2; lx, ly = cx + (r + 14) * math.sin(m), cy - (r + 14) * math.cos(m)
        o.append(t(lx, ly + 4, f'{n} {v}%', 'lb', 'start' if math.sin(m) > 0.1 else ('end' if math.sin(m) < -0.1 else 'middle')))
        a = a1
    return svg(''.join(o), 'Pie chart of device share; android 46%, ios 34%')


def combo():
    m = ['jan', 'feb', 'mar', 'apr', 'may', 'jun']; rev = [32, 38, 35, 44, 50, 57]; tg = [35, 37, 40, 43, 46, 49]
    pos, bw, _ = band(m, L, W - R, 0.35); y = lin(0, 60, H - B, T)
    o = [yaxis(y, [0, 20, 40, 60], L, W - R)]
    for k, v in zip(m, rev):
        o.append(rect(pos[k], y(v), bw, y(0) - y(v), 'c1'))
        o.append(t(pos[k] + bw / 2, H - B + 16, k, 'tk'))
    pts = [(pos[k] + bw / 2, y(v)) for k, v in zip(m, tg)]
    o.append(poly(pts, 's2 thick')); o += [circ(a, b, 3.5, 'c2') for a, b in pts]
    o.append(t(pts[-1][0] - 4, pts[-1][1] - 9, 'target', 'lb f2', 'end'))
    return svg(''.join(o), 'Revenue bars with a target line layered on top; revenue passes target from April')


def small_multiples():
    o = []; r = seeded(11)
    names = ['north', 'south', 'east', 'west']
    pw, ph = (W - 20) / 2, (H - 10) / 2
    for i, n in enumerate(names):
        ox, oy = 10 + (i % 2) * pw, 4 + (i // 2) * ph
        vals = []; v = 10 + r() * 6
        for j in range(12):
            v += (r() - .42) * 3 + (0.6 if i == 2 else 0); vals.append(v)
        x = lin(0, 11, ox + 8, ox + pw - 14); y = lin(min(vals) - 1, max(vals) + 1, oy + ph - 14, oy + 24)
        o.append(line(ox + 8, oy + ph - 14, ox + pw - 14, oy + ph - 14, 'ax'))
        o.append(t(ox + 8, oy + 15, n, 'lb', 'start'))
        o.append(poly([(x(j), y(v)) for j, v in enumerate(vals)], 's1' if i != 2 else 's2 thick'))
    return svg(''.join(o), 'Four small line charts, one per region; east climbs fastest')


def gantt():
    tasks = [('design', 0, 3), ('build api', 2, 7), ('build ui', 3, 8), ('test', 7, 10), ('launch', 10, 11)]
    LL = 72
    x = lin(0, 12, LL, W - R); pos, bh, _ = band([a for a, _, _ in tasks], T, H - B, 0.35)
    o = [line(x(w), T, x(w), H - B, 'gr') for w in range(0, 13, 2)]
    for n, s, e in tasks:
        o.append(rect(x(s), pos[n], x(e) - x(s), bh, 'c1' if n != 'launch' else 'c2'))
        o.append(t(LL - 6, pos[n] + bh / 2 + 4, n, 'lb', 'end'))
    o += [t(x(w), H - B + 16, f'w{w}', 'tk') for w in range(0, 13, 2)]
    return svg(''.join(o), 'Gantt chart of five tasks across twelve weeks')


ARROW = '<defs><marker id="ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 Z" class="ink"/></marker></defs>'


def node(cx, cy, label, kind):
    w, h = 84, 26
    if kind == 'diamond':
        o = f'<path d="M{cx},{cy - 20} L{cx + 46},{cy} L{cx},{cy + 20} L{cx - 46},{cy} Z" class="nd"/>'
    elif kind == 'round':
        o = rect(cx - w / 2, cy - h / 2, w, h, 'nd', 'rx="13"')
    else:
        o = rect(cx - w / 2, cy - h / 2, w, h, 'nd', 'rx="3"')
    return o + t(cx, cy + 4, label, 'lb')


def flowchart():
    N = { 'start': (180, 18, 'start', 'round'), 'read': (180, 62, 'read input', 'box'),
         'ok': (180, 112, 'valid?', 'diamond'), 'save': (90, 162, 'save', 'box'),
         'err': (270, 162, 'show error', 'box'), 'done': (90, 204, 'done', 'round') }
    E = [('start', 'read', ''), ('read', 'ok', ''), ('ok', 'save', 'yes'), ('ok', 'err', 'no'), ('save', 'done', '')]
    o = [ARROW]
    for a, b, lab in E:
        ax, ay = N[a][0], N[a][1]; bx, by = N[b][0], N[b][1]
        if ax == bx:
            o.append(line(ax, ay + (20 if N[a][3] == 'diamond' else 13), bx, by - 13, 'lk', 'marker-end="url(#ah)"'))
        else:
            sx = ax + (46 if bx > ax else -46)
            o.append(f'<path d="M{sx},{ay} L{bx},{ay} L{bx},{by - 13}" class="lk" marker-end="url(#ah)"/>')
            o.append(t((sx + bx) / 2, ay - 6, lab, 'tk'))
    o.append(f'<path d="M{N["err"][0]},{N["err"][1] - 13} L{N["err"][0]},{62} L{222},{62}" class="lk dash" marker-end="url(#ah)"/>')
    o.append(t(276, 100, 'retry', 'tk', 'start'))
    for k, (x, y, lab, kind) in N.items():
        o.append(node(x, y, lab, kind))
    return svg(''.join(o), 'Flowchart: read input, check it, then save or show an error and retry')


# ---------- atypical ----------

def waterfall():
    items = ['start', 'sales', 'costs', 'grants', 'tax', 'end']; d = [100, 30, -20, 15, -10]
    after = []; s = 0
    for v in d:
        s += v; after.append(s)
    before = [0] + after[:-1]
    bars = list(zip(items[:-1], before, after)) + [('end', 0, after[-1])]
    pos, bw, _ = band(items, L, W - R, 0.3); y = lin(0, 140, H - B, T)
    o = [yaxis(y, [0, 50, 100], L, W - R)]
    for i, (n, a, b) in enumerate(bars):
        cls = 'c3' if n in ('start', 'end') else ('c1' if b > a else 'c2')
        lo, hi = min(a, b), max(a, b)
        o.append(rect(pos[n], y(hi), bw, y(lo) - y(hi), cls))
        if i < len(bars) - 1 and n != 'end':
            o.append(line(pos[n] + bw, y(b), pos[items[i + 1]], y(b), 'gr'))
        lab = str(b) if n in ('start', 'end') else (f'+{b - a}' if b > a else str(b - a))
        o.append(t(pos[n] + bw / 2, y(hi) - 5, lab, 'vl'))
        o.append(t(pos[n] + bw / 2, H - B + 16, n, 'tk'))
    return svg(''.join(o), 'Waterfall from 100 to 115: sales and grants add, costs and tax subtract')


def lollipop():
    k = ['lean', 'bqn', 'k', 'apl', 'j', 'uiua']; v = [52, 18, 9, 31, 14, 40]
    pos, bw, _ = band(k, L, W - R); y = lin(0, 60, H - B, T)
    o = [yaxis(y, [0, 20, 40, 60], L, W - R)]
    for kk, vv in zip(k, v):
        cx = pos[kk] + bw / 2
        o.append(line(cx, y(0), cx, y(vv), 's1 thick')); o.append(circ(cx, y(vv), 6, 'c1'))
        o.append(t(cx, H - B + 16, kk, 'tk'))
    return svg(''.join(o), 'Lollipop chart: a rule from zero to each value, capped by a point')


def dumbbell():
    c = [('seoul', 61, 78), ('busan', 55, 66), ('incheon', 48, 70), ('daegu', 52, 57), ('gwangju', 44, 63)]
    LL = 62
    x = lin(40, 80, LL, W - R); pos, bh, step = band([a for a, _, _ in c], T + 16, H - B, 0)
    o = [line(x(v), T + 16, x(v), H - B, 'gr') for v in [40, 50, 60, 70, 80]]
    for n, a, b in c:
        cy = pos[n] + bh / 2
        o.append(line(x(a), cy, x(b), cy, 'mid thick')); o.append(circ(x(a), cy, 6, 'c1')); o.append(circ(x(b), cy, 6, 'c2'))
        o.append(t(LL - 6, cy + 4, n, 'lb', 'end'))
    o += [t(x(v), H - B + 16, v, 'tk') for v in [40, 60, 80]]
    o.append(legend([('2016', 'c1'), ('2026', 'c2')], W - 140, T + 4))
    return svg(''.join(o), 'Dumbbells: each city moved from its 2016 value to its 2026 value')


def slope():
    d = [('rice', 62, 41), ('bread', 20, 31), ('noodles', 12, 19), ('other', 6, 9)]
    x0, x1 = 110, 250; y = lin(0, 70, H - B, T + 10)
    o = [line(x0, T + 4, x0, H - B, 'ax'), line(x1, T + 4, x1, H - B, 'ax'),
         t(x0, H - B + 16, '2006', 'tk'), t(x1, H - B + 16, '2026', 'tk')]
    for i, (n, a, b) in enumerate(d):
        cls = 's2 thick' if i == 0 else 's1'
        o.append(line(x0, y(a), x1, y(b), cls)); o.append(circ(x0, y(a), 3.5, 'c2' if i == 0 else 'c1'))
        o.append(circ(x1, y(b), 3.5, 'c2' if i == 0 else 'c1'))
        o.append(t(x0 - 8, y(a) + 4, f'{n} {a}', 'lb', 'end')); o.append(t(x1 + 8, y(b) + 4, b, 'lb', 'start'))
    return svg(''.join(o), 'Slope chart: rice fell from 62 to 41 while the others rose')


def bump():
    ranks = { 'tigers': [3, 2, 1, 1, 2, 1], 'bears': [1, 1, 2, 3, 3, 3], 'eagles': [4, 4, 3, 2, 1, 2], 'twins': [2, 3, 4, 4, 4, 4] }
    x = lin(0, 5, L + 10, W - 64); y = lin(1, 4, T + 10, H - B - 6)
    o = [t(L - 4, y(r) + 4, r, 'tk', 'end') for r in range(1, 5)]
    for i, (n, rs) in enumerate(ranks.items()):
        pts = [(x(j), y(r)) for j, r in enumerate(rs)]
        o.append(poly(pts, f's{i + 1} thick')); o += [circ(a, b, 4.5, f'c{i + 1}') for a, b in pts]
        o.append(t(x(5) + 10, y(rs[-1]) + 4, n, f'lb f{i + 1}', 'start'))
    o += [t(x(j), H - B + 16, f'wk {j + 1}', 'tk') for j in range(6)]
    return svg(''.join(o), 'Bump chart of league rank by week; the eagles climb from fourth to second')


def calendar():
    r = seeded(5); cw = (W - L - R) / 26; ch = cw; o = []
    for wk in range(26):
        for d in range(7):
            v = r() * (0.35 if d >= 5 else 1) * (0.5 + wk / 52)
            v = 0 if r() < 0.12 else v
            o.append(rect(L + wk * cw, T + 18 + d * ch, cw - 1.5, ch - 1.5, 'c4', f'fill-opacity="{0.08 + v * 0.92:.2f}"'))
    for d, lab in [(0, 'mon'), (2, 'wed'), (4, 'fri')]:
        o.append(t(L - 6, T + 18 + d * ch + ch / 2 + 4, lab, 'tk', 'end'))
    for wk, lab in [(0, 'jan'), (9, 'mar'), (17, 'may')]:
        o.append(t(L + wk * cw, T + 10, lab, 'tk', 'start'))
    return svg(''.join(o), 'Calendar heatmap of commits per day over half a year', h = int(T + 18 + 7 * ch + 6))


def waffle():
    cats = [('kept', 52, 'c1'), ('moved', 28, 'c2'), ('lost', 12, 'c3'), ('new', 8, 'c4')]
    cells = [c for n, k, c in cats for _ in range(k)]
    s = 16; ox = 30; oy = 22; o = []
    for i, c in enumerate(cells):
        rr, cc = divmod(i, 10)
        o.append(rect(ox + cc * (s + 3), oy + rr * (s + 3) - 8, s, s, c, 'rx="2"'))
    for j, (n, k, c) in enumerate(cats):
        o.append(rect(236, 40 + j * 28, 12, 12, c)); o.append(t(254, 50 + j * 28, f'{n} {k}', 'lb', 'start'))
    return svg(''.join(o), 'Waffle chart of 100 squares: 52 kept, 28 moved, 12 lost, 8 new')


def annotated():
    rows = ['north', 'south', 'east', 'west']; cols = ['q1', 'q2', 'q3', 'q4', 'q5']
    m = [[12, 15, 19, 22, 30], [8, 9, 9, 11, 10], [20, 26, 31, 38, 44], [5, 7, 6, 9, 12]]
    LL = 56; cw = (W - LL - R) / 5; ch = (H - T - B) / 4; o = []
    for i, rname in enumerate(rows):
        for j in range(5):
            v = m[i][j]
            o.append(rect(LL + j * cw, T + i * ch, cw - 2, ch - 2, 'c1', f'fill-opacity="{0.1 + v / 44 * 0.9:.2f}"'))
            o.append(t(LL + j * cw + cw / 2 - 1, T + i * ch + ch / 2 + 4, v, 'cell' if v > 24 else 'lb'))
        o.append(t(LL - 6, T + i * ch + ch / 2 + 4, rname, 'lb', 'end'))
    o += [t(LL + j * cw + cw / 2, H - B + 16, c, 'tk') for j, c in enumerate(cols)]
    return svg(''.join(o), 'Heatmap with a text mark in every cell giving its value')


def beeswarm():
    r = seeded(3); teams = { 'red': 62, 'blue': 71, 'gold': 55 }; LL = 48
    x = lin(30, 100, LL, W - R); pos, bh, step = band(list(teams), T, H - B, 0); o = []
    o += [line(x(v), T, x(v), H - B, 'gr') for v in [40, 60, 80, 100]]
    for i, (n, mu) in enumerate(teams.items()):
        cy = pos[n] + bh / 2; placed = []
        vals = sorted(mu + (r() + r() + r() - 1.5) * 22 for _ in range(16))
        for v in vals:
            px = x(v); k = 0
            while True:
                off = ((k + 1) // 2) * 9 * (1 if k % 2 else -1)
                if all((px - a) ** 2 + (cy + off - b) ** 2 >= 81 for a, b in placed):
                    break
                k += 1
            placed.append((px, cy + off)); o.append(circ(px, cy + off, 4.2, f'c{i + 1} ov'))
        o.append(t(LL - 8, cy + 4, n, 'lb', 'end'))
    o += [t(x(v), H - B + 16, v, 'tk') for v in [40, 60, 80, 100]]
    return svg(''.join(o), 'Beeswarm of scores per team; points dodge sideways instead of overlapping')


def sparklines():
    r = seeded(19); names = ['samsung', 'lg', 'naver', 'kakao', 'hyundai', 'sk']; o = []
    pw, ph = (W - 16) / 3, (H - 8) / 2
    for i, n in enumerate(names):
        ox, oy = 8 + (i % 3) * pw, 6 + (i // 3) * ph
        v = 50; vals = []
        for _ in range(30):
            v += (r() - .5) * 6 + (0.4 if i in (0, 4) else -0.2); vals.append(v)
        x = lin(0, 29, ox + 4, ox + pw - 10); y = lin(min(vals), max(vals), oy + ph - 18, oy + 28)
        up = vals[-1] >= vals[0]
        o.append(t(ox + 4, oy + 16, n, 'lb', 'start'))
        o.append(t(ox + pw - 10, oy + 16, f'{vals[-1] - vals[0]:+.0f}', 'lb ' + ('f1' if up else 'f2'), 'end'))
        o.append(poly([(x(j), y(v)) for j, v in enumerate(vals)], 's1' if up else 's2'))
    return svg(''.join(o), 'Six sparklines with no axes, one per stock, change shown at the top right')


def sequence():
    parts = ['client', 'api', 'db']; xs = { 'client': 60, 'api': 180, 'db': 300 }
    msgs = [('client', 'api', 'GET /orders'), ('api', 'db', 'select'), ('db', 'api', 'rows'), ('api', 'client', '200 ok')]
    o = [ARROW]
    for p in parts:
        o.append(rect(xs[p] - 36, 6, 72, 24, 'nd', 'rx="3"')); o.append(t(xs[p], 22, p, 'lb'))
        o.append(line(xs[p], 30, xs[p], H - 6, 'mid dash'))
    for i, (a, b, lab) in enumerate(msgs):
        yy = 62 + i * 40; d = 1 if xs[b] > xs[a] else -1
        o.append(line(xs[a], yy, xs[b] - d * 2, yy, 'lk' + (' dash' if lab in ('rows', '200 ok') else ''), 'marker-end="url(#ah)"'))
        o.append(t((xs[a] + xs[b]) / 2, yy - 7, lab, 'tk'))
    return svg(''.join(o), 'Sequence diagram: the client asks the api, the api asks the db, answers return')


def radar():
    axes = ['lean', 'sql', 'css', 'ml', 'ops']; ppl = { 'mina': [5, 4, 2, 4, 3], 'joon': [2, 5, 4, 2, 5] }
    cx, cy, R0 = 180, 116, 84; n = len(axes); o = []
    for lvl in range(1, 6):
        o.append(poly([(cx + R0 * lvl / 5 * math.sin(2 * math.pi * k / n), cy - R0 * lvl / 5 * math.cos(2 * math.pi * k / n)) for k in range(n)], 'gr', True))
    for k, a in enumerate(axes):
        ang = 2 * math.pi * k / n; ex, ey = cx + R0 * math.sin(ang), cy - R0 * math.cos(ang)
        o.append(line(cx, cy, ex, ey, 'gr'))
        o.append(t(cx + (R0 + 14) * math.sin(ang), cy - (R0 + 14) * math.cos(ang) + 4, a, 'tk'))
    for i, (pname, vals) in enumerate(ppl.items()):
        pts = [(cx + R0 * v / 5 * math.sin(2 * math.pi * k / n), cy - R0 * v / 5 * math.cos(2 * math.pi * k / n)) for k, v in enumerate(vals)]
        o.append(poly(pts, f's{i + 1} thick', True))
    o.append(legend([('mina', 'c1'), ('joon', 'c2')], 10, H - 8))
    return svg(''.join(o), 'Radar chart: two people rated on five skills')


def pyramid():
    ages = ['0', '10', '20', '30', '40', '50', '60', '70+']
    men = [22, 24, 30, 34, 38, 36, 28, 18]; women = [21, 23, 29, 33, 37, 37, 31, 26]
    cx = 196; x = lin(0, 40, 0, (W - R - cx)); pos, bh, _ = band(list(reversed(ages)), T, H - B, 0.18)
    o = [line(cx, T, cx, H - B, 'ax')]
    for a, m_, w_ in zip(ages, men, women):
        o.append(rect(cx - x(m_), pos[a], x(m_), bh, 'c1')); o.append(rect(cx, pos[a], x(w_), bh, 'c2'))
        o.append(t(26, pos[a] + bh / 2 + 4, a, 'tk', 'start'))
    o.append(t(cx - 8, H - B + 16, 'men', 'lb f1', 'end')); o.append(t(cx + 8, H - B + 16, 'women', 'lb f2', 'start'))
    return svg(''.join(o), 'Population pyramid: men to the left, women to the right, by age band')


def sankey():
    col = { 'search': (40, 20, 70), 'social': (40, 100, 40), 'direct': (40, 150, 50),
           'signup': (180, 30, 90), 'leave': (180, 140, 70), 'paid': (320, 30, 35), 'free': (320, 85, 55) }
    flows = [('search', 'signup', 50), ('search', 'leave', 20), ('social', 'signup', 15), ('social', 'leave', 25),
             ('direct', 'signup', 25), ('direct', 'leave', 25), ('signup', 'paid', 35), ('signup', 'free', 55)]
    k = 0.9; outoff = { n: 0 for n in col }; inoff = { n: 0 for n in col }; o = []
    for a, b, v in flows:
        xa, ya, _ = col[a]; xb, yb, _ = col[b]
        y1 = ya + (outoff[a] + v / 2) * k; y2 = yb + (inoff[b] + v / 2) * k
        outoff[a] += v; inoff[b] += v
        mx = (xa + xb) / 2
        o.append(f'<path d="M{xa + 6},{y1:.1f} C{mx},{y1:.1f} {mx},{y2:.1f} {xb - 6},{y2:.1f}" class="rib" stroke-width="{v * k:.1f}"/>')
    for n, (xx, yy, v) in col.items():
        o.append(rect(xx - 6, yy, 12, v * k, 'c3'))
        anchor = 'end' if xx > 300 else 'start'
        o.append(t(xx + (-10 if xx > 300 else 10), yy + v * k / 2 + 4, n, 'lb', anchor))
    return svg(''.join(o), 'Sankey: visitors flow from three sources to signup or leave, then to paid or free')


def connected():
    d = [(2016, 3.7, 1.0), (2017, 3.7, 1.9), (2018, 3.8, 1.5), (2019, 3.8, 0.4), (2020, 4.0, 0.5),
         (2021, 3.7, 2.5), (2022, 2.9, 5.1), (2023, 2.7, 3.6), (2024, 2.8, 2.3), (2025, 3.0, 2.1)]
    x = lin(2.5, 4.2, L, W - R); y = lin(0, 6, H - B, T)
    o = [yaxis(y, [0, 2, 4, 6], L, W - R, lambda v: f'{v}%')]
    pts = [(x(a), y(b)) for _, a, b in d]
    o.append(poly(pts, 's1')); o += [circ(a, b, 3.5, 'c1') for a, b in pts]
    for i in (0, 6, 9):
        o.append(t(pts[i][0] + 7, pts[i][1] - 6, d[i][0], 'lb', 'start'))
    o += [t(x(v), H - B + 16, f'{v}%', 'tk') for v in [3.0, 3.5, 4.0]]
    return svg(''.join(o), 'Connected scatter of unemployment against inflation, year by year')


def gaps():
    vals = [12, 13, 15, 14, None, None, None, 18, 19, 21, 20, None, 22, 24, 23, 25]
    o = []
    for row, (label, bridge) in enumerate([('끄 breaks at absent readings', False), ('끞 connects across them', True)]):
        oy = row * (H / 2)
        x = lin(0, 15, L, W - R); y = lin(10, 26, oy + H / 2 - 16, oy + 26)
        o.append(t(L, oy + 16, label, 'lb', 'start'))
        if bridge:
            pts = [(x(i), y(v)) for i, v in enumerate(vals) if v is not None]
            o.append(poly(pts, 's1 thick'))
        else:
            run = []
            for i, v in enumerate(vals + [None]):
                if v is None:
                    if len(run) > 1:
                        o.append(poly(run, 's1 thick'))
                    run = []
                else:
                    run.append((x(i), y(v)))
        for i, v in enumerate(vals):
            if v is None:
                o.append(rect(x(i) - 4, oy + 24, 8, H / 2 - 42, 'miss'))
            else:
                o.append(circ(x(i), y(v), 2.5, 'c1'))
    return svg(''.join(o), 'The same sensor series drawn twice: broken at missing readings, then bridged')


def logscale():
    countries = { 'a': 1.0, 'b': 0.62, 'c': 0.38 }
    x = lin(0, 30, L + 8, W - 30); y = lin(0, 4, H - B, T); o = []
    o.append(yaxis(y, [0, 1, 2, 3, 4], L + 8, W - 30, lambda v: f'{10 ** v:,}'))
    for i, (n, g) in enumerate(countries.items()):
        pts = [(x(d), y(min(4, g * d * 0.1 + 0.1 * (i == 2)))) for d in range(31)]
        o.append(poly(pts, f's{i + 1} thick')); o.append(t(pts[-1][0] + 6, pts[-1][1] + 4, n, f'lb f{i + 1}', 'start'))
    o += [t(x(d), H - B + 16, f'day {d}', 'tk') for d in [0, 10, 20, 30]]
    return svg(''.join(o), 'Three lines on a log scale; exponential growth draws as straight lines')


def terminal():
    k = ['north', 'south', 'east', 'west']; v = [42, 31, 55, 24]; rows = []
    for kk, vv in zip(k, v):
        full = vv * 30 // 55
        rows.append(f'{kk:>6} │' + '█' * full + f' {vv}')
    rows.append('       └' + '─' * 34)
    return '<pre class="term" aria-label="Terminal rendering of the bar chart">' + esc('\n'.join(rows)) + '</pre>'


# ---------- specimens ----------
# (title, kind, compute step or '', idiom, slots, note, drawing)

def S(title, idiom, slots, note, draw, step = ''):
    return dict(title = title, idiom = idiom, slots = slots, note = note, draw = draw, step = step)


typical = [
    S('Bar chart', '때 t.region t.total', ('ㄸ', 'ㅐ'), 'The key goes to x, the value to bar height, in 댇’s argument order.', bar),
    S('Highlighted bar', '쨏 highlight 때 t.region t.total', ('ㅉ', 'ㅐ', 'ㅊ'), 'ㅐ on a channel takes a key → value table. Keys the table does not name keep the default color.', highlight,
      'Step 1, in Garo today: highlight is a keyed table with one row, south → `pink.'),
    S('Sibling bars', '땢 t.region t.sales', ('ㄸ', 'ㅐ', 'ㅈ'), 't.sales holds one column per year; each column becomes a color.', siblings),
    S('Siblings from a long table', '뗒 long.region[p] long.sales[p]', ('ㄸ', 'ㅔ', 'ㅈ'), 'Each year’s group is one series of bars, keyed by region. ㅈ sets the series side by side: the same picture as 땢 on a wide table.', siblings,
      'Step 1, in Garo today: p := 첮 long.year long, a partition of the rows by year.'),
    S('Stacked bars', '땓 t.region t.sales', ('ㄸ', 'ㅐ', 'ㄷ'), 'Same data, final changed: ㄷ adds the columns on top of each other.', lambda: stacked(False)),
    S('100% stacked bars', '땡 t.region t.sales', ('ㄸ', 'ㅐ', 'ㅇ'), 'ㅇ normalizes each stack, as it normalizes in the computing table.', lambda: stacked(True)),
    S('Lines, one per column', '꺼 sales', ('ㄲ', 'ㅓ'), 'sales is 12 months × 3 products. Swap ㅓ for ㅏ and you get one line per month.', lines_per_col),
    S('Lines from a long table', '께 long.month[p] long.amount[p]', ('ㄲ', 'ㅔ'), 'The same picture as 꺼 on the wide matrix, with no pivot. Each group becomes one line, and its key names the line.', lines_per_col,
      'Step 1, in Garo today: p := 첮 long.product long, a partition of the rows by product.'),
    S('Chosen line colors', '짳 [`green, `orange, `blue] 꺼 sales', ('ㅉ', 'ㅏ', 'ㅊ'), 'Under ㅏ the list is one row’s worth: one color per column, repeated down every month. So each product’s line takes its entry, as 갇 adds a list along each row.', lambda: lines_per_col((4, 3, 1))),
    S('Stacked area', '뻗 sales', ('ㅃ', 'ㅓ', 'ㄷ'), 'The line chart’s data with the area mark and the stack final.', stacked_area),
    S('Scatter plot', '쑤 cars.weight cars.mpg', ('ㅆ', 'ㅜ'), 'Pairwise, as in zip-map (ㄱ with ㅜ): x from the first array, y from the second.', scatter),
    S('Bubble chart', '쯫 c.region 쯬 c.pop 쑤 c.income c.life', ('ㅆ', 'ㅜ'), 'Two channel syllables stand in front of the layer. Under ㅡ a column shaped like the data gives one value per point: 쯫 colors each point by region, and 쯬 sizes it by population.', bubble),
    S('Overplotted scatter', '찣 `pink 찥 0.3 쑤 cars.weight cars.mpg', ('ㅉ', 'ㅣ', 'ㅌ'), 'A single value means the same under ㅣ ㅏ ㅓ ㅡ: every mark gets it. Under ㅣ only a single value is allowed, so ㅣ reads as a fixed style. Crowded regions print darker.', overplot),
    S('Histogram', '때 ages.bucket ages.count', ('ㄸ', 'ㅐ'), 'Numeric keys get a continuous scale, so the bars touch.', histogram,
      'Step 1, in Garo today: group ages by ten-year bucket, then count each group.'),
    S('Heatmap', '또 traffic', ('ㄸ', 'ㅗ'), 'traffic is 7 days × 24 hours. Every (row, column) pair becomes a cell; value becomes shade.', heatmap),
    S('Pie', 'Polar 뜽 os.name os.share', ('ㄸ', 'ㅡ', 'ㅇ'), 'There is no arc mark. A pie is one bar stacked to 100% (뜽), and Polar turns each part’s height into a slice’s angle.', pie),
    S('Bar and line', '(때 m.month m.revenue) & 깨 m.month m.target', ('ㄸ', 'ㅐ'), '& layers two syllables on shared axes. 깨 is the line mark with the same key.', combo),
    S('Small multiples', 'Facet 께 byRegion', ('ㄲ', 'ㅔ'), 'byRegion is grouped data, from 첮 (partition by key). 께 alone draws one line per region on one chart. Facet gives each group its own panel.', small_multiples),
    S('Gantt chart', 'Flip 때 plan.task plan.start plan.end', ('ㄸ', 'ㅐ'), 'Two values per key make floating bars; Flip turns the whole view sideways.', gantt),
    S('Flowchart', 'Layered (쯯 steps.kind 씨 steps.id) & 푸 flow.from flow.to', ('ㅍ', 'ㅜ'), 'Nodes are points, and 쯯 gives each its outline shape from its kind. Edges are rules from one item to another. Layered computes positions.', flowchart),
]

atypical = [
    S('Waterfall', '때 items before after', ('ㄸ', 'ㅐ'), 'A running total computed in step 1, drawn as floating bars from before to after.', waterfall,
      'Step 1, in Garo today: after은 랃 deltas 이다 (a running sum), and before is after minus deltas.'),
    S('Lollipop', '(패 t.lang 0 t.stars) & 쌔 t.lang t.stars', ('ㅍ', 'ㅐ'), 'A rule from 0 to each value, with a point layered on its tip.', lollipop),
    S('Dumbbell', 'Flip (패 c.city c.y2016 c.y2026) & (쌔 c.city c.y2016) & 쌔 c.city c.y2026', ('ㅍ', 'ㅐ'), 'Rule between two values per key, a point at each end.', dumbbell),
    S('Slope chart', '까 shares', ('ㄲ', 'ㅏ'), 'shares is 4 foods × 2 years: one line per row, across its two columns.', slope),
    S('Bump chart', '까 ranks', ('ㄲ', 'ㅏ'), 'Ranks come from a grade, computed in step 1. Rank 1 sits on top, a reversed-scale parameter.', bump,
      'Step 1, in Garo today: rank the teams within each week with the order family’s position final.'),
    S('Calendar heatmap', '또 days', ('ㄸ', 'ㅗ'), 'Just a heatmap. The calendar shape is a reshape done before drawing.', calendar,
      'Step 1, in Garo today: reshape 182 daily counts into 7 rows × 26 weeks (shape family).'),
    S('Waffle chart', '또 squares', ('ㄸ', 'ㅗ'), 'A heatmap of category names. Their type picks a categorical color scale.', waffle,
      'Step 1, in Garo today: one category per square, reshaped to 10 × 10.'),
    S('Annotated heatmap', '(또 m) & 코 m', ('ㅋ', 'ㅗ'), 'The text mark on the same grid writes each value in its cell. 코 alone is a table.', annotated),
    S('Beeswarm', '쌪 t.team t.score', ('ㅆ', 'ㅐ', 'ㅈ'), 'Points per key, and ㅈ makes them dodge sideways instead of overlapping.', beeswarm),
    S('Sparklines', 'Bare Facet 께 byStock', ('ㄲ', 'ㅔ'), 'Small multiples with every guide removed: two view operators, then one line per group.', sparklines),
    S('Sequence diagram', '(피 actors) & (푸 msgs.from msgs.to) & 쿠 msgs.from msgs.to msgs.text', ('ㅍ', 'ㅜ'), 'No layout algorithm: actors are a category scale across, and each message’s row number sets its height. A text layer on the same pairs writes each message at its arrow’s middle.', sequence),
    S('Radar', 'Polar 까 skills', ('ㄲ', 'ㅏ'), 'One line per person, then Polar wraps x around a circle and closes each line.', radar),
    S('Population pyramid', 'Flip 땓 t.age sides', ('ㄸ', 'ㅐ', 'ㄷ'), 'Stacked bars where the men’s column is negative, so it stacks leftward.', pyramid,
      'Step 1, in Garo today: put minus men and women side by side as two columns.'),
    S('Sankey', 'Sankey 쯬 f.amount 푸 f.from f.to', ('ㅍ', 'ㅜ'), 'Rules from item to item. 쯬 sizes each rule by its amount, and a rule draws size as thickness. The Sankey layout places the nodes.', sankey),
    S('Connected scatter', '(꾸 t.jobless t.inflation) & 쑤 t.jobless t.inflation', ('ㄲ', 'ㅜ'), 'The line mark on pairs connects them in row order, here year by year.', connected),
    S('Gaps or bridges', '끄 sensor  versus  끞 sensor', ('ㄲ', 'ㅡ', 'ㅍ'), 'ㅍ means “over the present” in the computing table. Here it bridges absent readings.', gaps),
    S('Log scale', 'Log (꺼 cases)', ('ㄲ', 'ㅓ'), 'Log sets the value axis once for the whole chart, so no two layers can disagree about it. On a log axis, steady growth draws as a straight line.', logscale),
    S('Terminal target', '때 t.region t.total', ('ㄸ', 'ㅐ'), 'The first bar chart’s description, sent to a terminal renderer instead of SVG.', terminal),
]


def slug(title):
    return ''.join(c if c.isalnum() else '-' for c in title.lower()).strip('-').replace('--', '-')


def card(sp, kind):
    slots = sp['slots']
    i, v = slots[0], slots[1]
    f = slots[2] if len(slots) > 2 else ''
    s = syl(i, v, f)
    step = f'<p class="step">{esc(sp["step"])}</p>' if sp['step'] else ''
    return (f'<article class="card {kind}" id="{slug(sp["title"])}"><header><h3>{esc(sp["title"])}</h3>'
            f'<span class="syl" title="{rom(i, v, f)}">{s}<small>{rom(i, v, f)}</small></span></header>'
            f'{step}<code class="idiom">{esc(sp["idiom"])}</code>'
            f'<p class="slots">{gloss(i, v, f)}</p>'
            f'<div class="draw">{sp["draw"]()}</div><p class="note">{esc(sp["note"])}</p></article>')


KEY_MARKS = [('ㅆ', 'point'), ('ㅋ', 'text'), ('ㄲ', 'line'), ('ㅍ', 'rule'), ('ㄸ', 'rect'), ('ㅃ', 'area'), ('ㅉ', 'channel')]


def key_icon(name):
    if name == 'line':
        return '<path d="M4,32 L14,18 L24,24 L36,8" class="s1 thick"/>'
    if name == 'rect':
        return rect(5, 18, 8, 16, 'c1') + rect(16, 8, 8, 26, 'c1') + rect(27, 22, 8, 12, 'c1')
    if name == 'channel':
        return circ(8, 28, 3.5, 'c1') + circ(19, 22, 6, 'c2') + circ(32, 14, 8, 'c3 o6')
    if name == 'point':
        return circ(9, 26, 3.5, 'c1') + circ(18, 14, 3.5, 'c1') + circ(30, 20, 3.5, 'c1') + circ(27, 8, 3.5, 'c1')
    if name == 'rule':
        return line(6, 30, 34, 10, 's1 thick') + line(6, 34, 34, 34, 'ax')
    if name == 'area':
        return '<path d="M4,34 L4,24 L14,14 L24,20 L36,6 L36,34 Z" class="c1"/>'
    return '<text x="20" y="27" class="keytx" text-anchor="middle">Aa</text>'


def keyhtml():
    marks = ''.join(f'<li{" class=ch" if n == "channel" else ""}><span class="j">{j}</span><svg viewBox="0 0 40 40" aria-hidden="true">{key_icon(n)}</svg><span>{n}</span></li>' for j, n in KEY_MARKS)
    vow = ''.join(f'<li><span class="j">{v}</span><span>{esc(m)}</span></li>' for v, m in ARR.items())
    fin = ''.join(f'<li><span class="j">{f or "–"}</span><span>{esc(m)}</span></li>' for f, m in ADJ.items())
    chan = ''.join(f'<li><span class="j">{f}</span><span>{esc(m)} <i>{esc(CHF_AID[f])}</i></span></li>' for f, m in CHF.items())
    return marks, vow, fin, chan


# ---------- the visual table ----------
# Rows: marks grouped by how much of the plane one mark covers, then the channel family.
# Columns: the computing table's nine vowels, in the front page's order and with its words.
ROWS = [('ㅆ', 'point', 0), ('ㅋ', 'text', 0), ('ㄲ', 'line', 1), ('ㅍ', 'rule', 1),
        ('ㄸ', 'rect', 2), ('ㅃ', 'area', 2), ('ㅉ', 'channel', 3)]
COLS = [('ㅣ', 'each'), ('ㅡ', 'whole'), ('ㅏ', 'rows'), ('ㅓ', 'columns'), ('ㅗ', 'outer'),
        ('ㅜ', 'inner'), ('ㅐ', 'keyed'), ('ㅔ', 'grouped'), ('ㅢ', 'ranked')]
GROUPS = ['marks at a spot', 'marks along a path', 'marks that fill', 'channels']
# NOTE: which pairs are live, and which finals each takes, is a first guess, proposed in spec §10A.6.
# Stacking (ㄷ ㅇ) needs several series at one position; ㅈ needs room to set siblings
# apart; ㅍ needs a connected series. ㅔ draws one series per group on one chart, so it takes
# the same finals as ㅏ and ㅓ; small multiples are the view operator Facet.
CELLS = {
    ('ㅆ', 'ㅣ'): ('a dot per element, placed by its value or by a layout', ['', 'ㅈ']),
    ('ㅆ', 'ㅡ'): ('the whole array as one series of dots', ['']),
    ('ㅆ', 'ㅏ'): ('one series of dots per row', ['', 'ㄷ', 'ㅈ']),
    ('ㅆ', 'ㅓ'): ('one series of dots per column', ['', 'ㄷ', 'ㅈ']),
    ('ㅆ', 'ㅗ'): ('a dot in every cell of the row × column grid', ['']),
    ('ㅆ', 'ㅜ'): ('x from one array, y from the other: a scatter plot', ['']),
    ('ㅆ', 'ㅐ'): ('a dot per key, at its category', ['', 'ㄷ', 'ㅈ']),
    ('ㅆ', 'ㅔ'): ('one series of dots per group, on one chart', ['', 'ㄷ', 'ㅈ']),
    ('ㅋ', 'ㅣ'): ('a label per element, placed by a layout', ['', 'ㅈ']),
    ('ㅋ', 'ㅗ'): ('a value written in every grid cell; alone, a table', ['']),
    ('ㅋ', 'ㅜ'): ('a label at each matched pair of items', ['', 'ㅈ']),
    ('ㅋ', 'ㅐ'): ('a label per key, at its category', ['', 'ㅈ']),
    ('ㅋ', 'ㅔ'): ('one series of labels per group', ['', 'ㅈ']),
    ('ㄲ', 'ㅡ'): ('one line through the whole array', ['', 'ㅍ']),
    ('ㄲ', 'ㅏ'): ('one line per row', ['', 'ㄷ', 'ㅇ', 'ㅍ']),
    ('ㄲ', 'ㅓ'): ('one line per column', ['', 'ㄷ', 'ㅇ', 'ㅍ']),
    ('ㄲ', 'ㅜ'): ('a line through matched (x, y) pairs, in row order', ['', 'ㅍ']),
    ('ㄲ', 'ㅐ'): ('a line across the keys, in key order', ['', 'ㄷ', 'ㅇ', 'ㅍ']),
    ('ㄲ', 'ㅔ'): ('one line per group, on one chart', ['', 'ㄷ', 'ㅇ', 'ㅍ']),
    ('ㅍ', 'ㅣ'): ('a rule per element, across the whole plot', ['']),
    ('ㅍ', 'ㅜ'): ('a rule between matched items of two arrays: an edge', ['']),
    ('ㅍ', 'ㅐ'): ('a rule per key, between its values', ['', 'ㅈ']),
    ('ㅍ', 'ㅔ'): ('one series of rules per group', ['', 'ㅈ']),
    ('ㄸ', 'ㅣ'): ('a bar per element, in order', ['']),
    ('ㄸ', 'ㅡ'): ('the whole array as one bar', ['', 'ㄷ', 'ㅇ']),
    ('ㄸ', 'ㅏ'): ('one series of bars per row', ['', 'ㄷ', 'ㅇ', 'ㅈ']),
    ('ㄸ', 'ㅓ'): ('one series of bars per column', ['', 'ㄷ', 'ㅇ', 'ㅈ']),
    ('ㄸ', 'ㅗ'): ('a cell for every row × column pair: a heatmap', ['']),
    ('ㄸ', 'ㅐ'): ('a bar per key', ['', 'ㄷ', 'ㅇ', 'ㅈ']),
    ('ㄸ', 'ㅔ'): ('one series of bars per group, on one chart', ['', 'ㄷ', 'ㅇ', 'ㅈ']),
    ('ㅃ', 'ㅡ'): ('the area under the whole array', ['', 'ㅍ']),
    ('ㅃ', 'ㅏ'): ('one area per row', ['', 'ㄷ', 'ㅇ', 'ㅍ']),
    ('ㅃ', 'ㅓ'): ('one area per column', ['', 'ㄷ', 'ㅇ', 'ㅍ']),
    ('ㅃ', 'ㅜ'): ('the area under matched (x, y) pairs', ['', 'ㅍ']),
    ('ㅃ', 'ㅐ'): ('an area across the keys, in key order', ['', 'ㄷ', 'ㅇ', 'ㅍ']),
    ('ㅃ', 'ㅔ'): ('one area per group, on one chart', ['', 'ㄷ', 'ㅇ', 'ㅍ']),
}
for _v in CHV:
    CELLS[('ㅉ', _v)] = (CH_READ[_v], list(CHF))


def uses():
    """Syllable → the specimens whose spelling uses it."""
    out = {}
    for sp in typical + atypical:
        for ch in dict.fromkeys(sp['idiom']):
            out.setdefault(ch, []).append(sp['title'])
    return out


def op_gloss(i, v, f):
    if i == CHANNEL:
        return f'{CHF[f]}: {CHV[v]}'
    base = CELLS[(i, v)][0]
    return base + (f', {ADJ[f]}' if f else '')


def vtable():
    used = uses()
    head = '<thead><tr><th></th>' + ''.join(
        f'<th scope="col"><span class="k">{v}</span><small>{w}</small></th>' for v, w in COLS) + '</tr></thead>'
    body, panels, nsyl = [], {}, 0
    for i, name, g in ROWS:
        tds = []
        for v, _ in COLS:
            bare = syl(i, v)
            cell = CELLS.get((i, v))
            if not cell:
                tds.append(f'<td class="off">{bare}</td>')
                continue
            read, finals = cell
            what = 'channel' if i == CHANNEL else f'{name}: {GROUPS[g]}'
            vmean = CHV[v] if i == CHANNEL else ARR[v]
            ops = []
            for f in finals:
                s = syl(i, v, f); nsyl += 1
                links = ', '.join(f'<a href="#{slug(tt)}">{esc(tt)}</a>' for tt in used.get(s, []))
                ops.append(f'<li><span class="s">{s}</span><span class="g">{esc(op_gloss(i, v, f))} <i>{rom(i, v, f)}</i></span>'
                           f'<span class="u">{"In " + links if links else "No specimen yet"}</span></li>')
            more = (' It takes groups, as every ㅔ form does, such as long.amount[p] with p := 첮 long.product long. '
                    'The partition’s keys name the series. Facet gives each group its own panel instead.') if v == 'ㅔ' and i != CHANNEL else ''
            panels[i + v] = (f'<p class="p-head"><span class="k">{i}</span> {esc(what)} · <span class="k">{v}</span> {esc(vmean)}</p>'
                             f'<p class="read">{esc(read[0].upper() + read[1:] + ("" if read.endswith(".") else ".") + more)}</p>'
                             f'<ul class="ops">{"".join(ops)}</ul>')
            tds.append(f'<td class="g{g}" data-k="{i + v}" tabindex="0" role="button" aria-label="{name}, {esc(vmean)}">{bare}</td>')
        body.append(f'<tr><th scope="row"><span>{name}</span> <span class="k">{i}</span></th>{"".join(tds)}</tr>')
    table = head + '<tbody>' + ''.join(body) + '</tbody>'
    data = json.dumps(panels, ensure_ascii = False).replace('</', '<\\/')
    groups = ''.join(f'<li><i class="sw g{n}"></i>{esc(w)}</li>' for n, w in enumerate(GROUPS))
    return table, data, groups, nsyl


def build():
    marks, vow, fin, chan = keyhtml()
    vt, vdata, vgroups, nsyl = vtable()
    ty = ''.join(card(s, 'typ') for s in typical)
    at = ''.join(card(s, 'aty') for s in atypical)
    tpl = open(os.path.join(os.path.dirname(__file__), 'template.html'), encoding = 'utf-8').read()
    out = (tpl.replace('{{MARKS}}', marks).replace('{{VOWELS}}', vow).replace('{{FINALS}}', fin).replace('{{CHANNELS}}', chan)
           .replace('{{VTABLE}}', vt).replace('{{VDATA}}', vdata).replace('{{VGROUPS}}', vgroups).replace('{{NSYL}}', str(nsyl))
           .replace('{{TYPICAL}}', ty).replace('{{ATYPICAL}}', at)
           .replace('{{NTYP}}', str(len(typical))).replace('{{NATY}}', str(len(atypical))))
    open(os.path.join(os.path.dirname(__file__), 'index.html'), 'w', encoding = 'utf-8').write(out)
    print('ok', len(out))


build()
