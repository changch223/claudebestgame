"""条件に合う事件の骨組みを探す（文章は人が書く）。使い方: skeleton.py 規則 人数 時間帯数 聞き込み数 乱数の種 [嘘つき数]"""
import random, sys, time
from logic import Logic

rule, n, ns, asks, seed = sys.argv[1], *map(int, sys.argv[2:6])
k = int(sys.argv[6]) if len(sys.argv) > 6 else 2
R = random.Random(seed)
P, L = list('ABCDE')[:n], ['P0', 'P1', 'P2', 'P3']   # P0 = 現場
t0 = time.time()


def sfx(s): return f':{s}' if ns > 1 else ''


def visible(p, w, s):
    here = w[s][p]; mates = [q for q in P if q != p and w[s][q] == here]
    c = [f'{p}@{here}{sfx(s)}']
    if R.random() < .55: c.append(f'{p}+{R.choice(mates)}{sfx(s)}' if mates else f'{p}.{sfx(s)}')
    return c


def other(p, w, s):
    here = w[s][p]; mates = [q for q in P if q != p and w[s][q] == here]; ab = [q for q in P if q != p and w[s][q] != here]
    o = [[f'{here}={len(mates)+1}{sfx(s)}']]
    if mates: o += [[f'{R.choice(mates)}@{here}{sfx(s)}']] * 2
    if ab: o += [[f'{R.choice(ab)}!{here}{sfx(s)}']] * 2
    return R.choice(o)


while time.time() - t0 < 25:
    liars = sorted(R.sample(P, k)); cul = R.choice(liars); cs = R.randrange(ns)
    w = [{p: R.choice(L) for p in P} for _ in range(ns)]
    for p in P:
        if p != cul and w[cs][p] == 'P0': w[cs][p] = R.choice(L[1:])
    w[cs][cul] = 'P0'
    if rule == 'accomplices':
        for p in liars: w[cs][p] = 'P0'
    items = []; bad = False
    for p in P:
        fake = [dict(x) for x in w]; s = cs if p in liars or R.random() < .6 else R.randrange(ns)
        if p in liars:
            if p == cul or rule == 'accomplices':
                fake[s][p] = R.choice(L[1:])
                if R.random() < .4: fake[s][R.choice([q for q in P if q != p])] = fake[s][p]
            elif rule == 'whiteLie':   # かばう：犯人が自分と一緒にいたことにする
                if R.random() < .5: fake[s][p] = R.choice(L[1:])
                fake[s][cul] = fake[s][p]
            else:                      # 勘違い：他人の居場所だけ
                q = R.choice([q for q in P if q != p]); fake[s][q] = R.choice([x for x in L if x != w[s][q]])
        if p in liars and p != cul and rule == 'whiteLie': c = [f'{p}@{fake[s][p]}{sfx(s)}', f'{p}+{cul}{sfx(s)}']
        elif p in liars and p != cul and rule == 'mistake': c = [f'{p}@{w[s][p]}{sfx(s)}', f'{q}@{fake[s][q]}{sfx(s)}']
        else: c = visible(p, fake, s)
        if ns > 1 and R.random() < .4: c.append(f'{p}@{fake[1-s][p]}:{1-s}')
        items.append(dict(id=p.lower() + '1', by=p, hidden=False, claims=c))
        if R.random() < .6: items.append(dict(id=p.lower() + '2', by=p, hidden=True, claims=other(p, fake, R.randrange(ns))))
    pool = [f'{l}={sum(v == l for v in w[s].values())}{sfx(s)}' for s in range(ns) for l in L] + [f'{p}@{w[s][p]}{sfx(s)}' for s in range(ns) for p in P if w[s][p] != 'P0'] \
         + [f'{p}!{l}{sfx(s)}' for s in range(ns) for p in P for l in L if w[s][p] != l]
    for i, c in enumerate(R.sample(pool, R.choice([1, 2, 2, 3]))): items.append(dict(id=f'k{i+1}', by=None, hidden=False, claims=[c]))
    case = dict(persons=P, places=L, nslots=ns, rule=rule, liars=liars, culprit=cul, scene=('P0', cs), items=items)
    g = Logic(case)
    if g.answers() != [g.truth]: continue
    if g.problems() or g.min_asks()[0] != asks: continue
    # なくても解ける証拠は外れるので、すべての証拠が必要なものだけ採用
    if any(Logic(dict(case, items=[i for i in items if i['id'] != x['id']])).problems() == [] for x in items if not x['by']): continue
    print(f'### {rule} n={n} slots={ns} asks={asks} seed={seed} liars={liars} culprit={cul} scene=P0:{cs} truth={w}')
    for i in items: print('  ', i['id'], '*' if i['hidden'] else ' ', ' '.join(i['claims']))
    print('   proofs', {p: g.proofs(p, g.items) for p in liars})
    sys.exit()
print('none', sys.argv)
