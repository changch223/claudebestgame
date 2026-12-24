"""章データ用の独立ソルバー（Swift 版とは別の書き方。割り当ての集合をビット列で持つ）。

claim の略記:  A@bar=居た  A!bar=居ない  A+B=一緒  A.=誰にも会っていない  bar=2 は人数。末尾 :1 で時間帯（既定 0）
"""
import itertools, re


def parse(c):
    slot = 0
    m = re.match(r'(.*):(\d)$', c)
    if m: c, slot = m[1], int(m[2])
    if '=' in c: pl, n = c.split('='); return dict(type='count', place=pl, slot=slot, n=int(n))
    if '@' in c: p, pl = c.split('@'); return dict(type='at', person=p, place=pl, slot=slot)
    if '!' in c: p, pl = c.split('!'); return dict(type='notAt', person=p, place=pl, slot=slot)
    if '+' in c: p, q = c.split('+'); return dict(type='together', person=p, other=q, slot=slot)
    assert c.endswith('.'), c
    return dict(type='alone', person=c[:-1], slot=slot)


class Logic:
    """case: persons, places, nslots, rule, liars, culprit, scene(place,slot)|None, items[{id,by|None,hidden,claims}]"""

    def __init__(s, c):
        s.c = c
        s.worlds = list(itertools.product(range(len(c['places'])), repeat=len(c['persons'])))
        s.all = (1 << len(s.worlds)) - 1
        s.pi = {p: i for i, p in enumerate(c['persons'])}
        s.li = {p: i for i, p in enumerate(c['places'])}
        s.memo = {}
        s.items = [dict(i, cl=[parse(x) for x in i['claims']]) for i in c['items']]

    def bits(s, c):
        k = tuple(sorted((a, b) for a, b in c.items() if a != 'slot'))
        if k in s.memo: return s.memo[k]
        t, p, q, pl = c['type'], s.pi.get(c.get('person')), s.pi.get(c.get('other')), s.li.get(c.get('place'))
        assert t == 'count' or p is not None, c
        assert t not in ('at', 'notAt', 'count') or pl is not None, c
        f = {'at': lambda w: w[p] == pl, 'notAt': lambda w: w[p] != pl, 'together': lambda w: w[p] == w[q],
             'alone': lambda w: w.count(w[p]) == 1, 'count': lambda w: w.count(pl) == c['n']}[t]
        r = sum(1 << i for i, w in enumerate(s.worlds) if f(w))
        s.memo[k] = r
        return r

    def conj(s, item, slot):
        r = s.all
        for c in item['cl']:
            if c['slot'] == slot: r &= s.bits(c)
        return r

    def conflict(s, a, b):
        return any(not s.conj(a, k) & s.conj(b, k) for k in range(s.c['nslots']))

    def hyps(s):
        n = len(s.c['liars'])
        for S in itertools.combinations(s.c['persons'], n):
            if s.c['rule'] in ('whiteLie', 'mistake'):
                for c in S: yield (S, c)
            else: yield (S, None)

    def ok(s, h, shown):
        S, cul = h
        ids = {i['id'] for i in shown}
        free = {i['by'] for i in s.items if i['by'] and i['id'] not in ids}
        base, falses = [], {p: [] for p in S if p not in free}
        for k in range(s.c['nslots']):
            r = s.all
            if cul and s.c['scene'][1] == k:
                pl = s.li[s.c['scene'][0]]
                r &= sum(1 << i for i, w in enumerate(s.worlds) if [j for j, x in enumerate(w) if x == pl] == [s.pi[cul]])
            for i in shown:
                if i['by'] in S:
                    if s.c['rule'] == 'mistake' and i['by'] != cul:
                        for c in i['cl']:
                            if c['slot'] == k and c['type'] == 'at' and c['person'] == i['by']: r &= s.bits(c)
                else: r &= s.conj(i, k)
            if not r: return False
            base.append(r)
            for i in shown:
                if i['by'] in falses: falses[i['by']].append((k, s.all & ~s.conj(i, k)))
        # 各人が「どの時間帯の・どの証言で」偽になるかを総当たりで選ぶ
        for pick in itertools.product(*falses.values()):
            cur = list(base)
            for k, f in pick: cur[k] &= f
            if all(cur): return True
        return False

    def answers(s, shown=None):
        return [h for h in s.hyps() if s.ok(h, s.items if shown is None else shown)]

    @property
    def truth(s):
        c = s.c
        return (tuple(p for p in c['persons'] if p in c['liars']), c['culprit'] if c['rule'] in ('whiteLie', 'mistake') else None)

    def proofs(s, p, shown):
        L = s.c['liars']
        return [(a['id'], b['id']) for a, b in itertools.combinations(shown, 2)
                if p in (a['by'], b['by']) and not any(x['by'] in L and x['by'] != p for x in (a, b)) and s.conflict(a, b)]

    def min_asks(s):
        vis, hid = [i for i in s.items if not i['hidden']], [i for i in s.items if i['hidden']]
        for k in range(len(hid) + 1):
            sets = [vis + list(e) for e in itertools.combinations(hid, k)]
            good = [x for x in sets if all(s.proofs(p, x) for p in s.c['liars'])]
            if good: return k, any(s.answers(x) == [s.truth] for x in good)
        return None, False

    def problems(s):
        out = []
        a = s.answers()
        if a != [s.truth]: out.append(f'answers={a} truth={s.truth}')
        for p in s.c['liars']:
            if not s.proofs(p, s.items): out.append(f'no proof for {p}')
        k, fair = s.min_asks()
        if k is None or k > 3 or not fair: out.append(f'unfair minAsks={k} fair={fair}')
        return out
