"""「事件を作って送る」の部品 custom.json を書き出す（アプリと Web で同じファイルを使う）。
人物は L=嘘つき X,Y=正直者。文章の {L}{X}{Y}=名前、{1}{2}{3}=場所（英語は前置詞つき）、{t}=時間帯。
"""
import itertools, json, os
from logic import Logic, parse
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')
SCENES = [
 (('消えたプリン', 'The Missing Pudding'), ('夜8時ごろ、台所の冷蔵庫からプリンが消えた。家にいたのは3人だけ。', 'Around 8 p.m., a pudding vanished from the kitchen fridge. Only three people were home.'), ('夜8時ごろ', 'Around 8 p.m.'), [('台所', 'in the kitchen'), ('リビング', 'in the living room'), ('ベランダ', 'on the balcony'), ('2階', 'upstairs')]),
 (('最後の唐揚げ', 'The Last Piece of Chicken'), ('宴会の終わりごろ、座敷に残っていた最後の唐揚げが消えた。店にいたのは3人だけ。', 'Near the end of the party, the last piece of fried chicken vanished from the back room. Only three people were there.'), ('宴会の終わりごろ', 'Near the end'), [('座敷', 'in the back room'), ('入口', 'at the entrance'), ('カウンター席', 'at the counter'), ('カラオケ部屋', 'in the karaoke room')]),
 (('消えたアイス', 'The Vanishing Ice Cream'), ('昼休み、部室の冷凍庫からアイスが消えた。学校にいたのは3人だけ。', 'At lunch break, an ice cream bar vanished from the clubroom freezer. Only three people were around.'), ('昼休み', 'At lunch break'), [('部室', 'in the clubroom'), ('屋上', 'on the rooftop'), ('図書室', 'in the library'), ('体育館', 'in the gym')]),
 (('会議のドーナツ', 'The Meeting Donut'), ('15時ごろ、会議室のドーナツが1つ消えた。オフィスにいたのは3人だけ。', 'Around 3 p.m., a donut vanished from the meeting room. Only three people were in the office.'), ('15時ごろ', 'Around 3 p.m.'), [('会議室', 'in the meeting room'), ('休憩室', 'in the break room'), ('受付', 'at the front desk'), ('コピー室', 'in the copy room')]),
 (('ケーキのいちご', 'The Strawberry on the Cake'), ('パーティーの直前、台所のケーキからいちごが消えた。家にいたのは3人だけ。', 'Just before the party, the strawberry vanished from the cake in the kitchen. Only three people were home.'), ('パーティーの直前', 'Just before the party'), [('台所', 'in the kitchen'), ('玄関', 'in the front hall'), ('庭', 'in the yard'), ('リビング', 'in the living room')]),
 (('合宿のカップ麺', 'The Midnight Noodles'), ('夜11時ごろ、合宿所の食堂からカップ麺が消えた。泊まっていたのは3人だけ。', 'Around 11 p.m., a cup of instant noodles vanished from the camp canteen. Only three people were staying there.'), ('夜11時ごろ', 'Around 11 p.m.'), [('食堂', 'in the canteen'), ('大部屋', 'in the bunk room'), ('談話室', 'in the lounge'), ('大浴場', 'in the bathhouse')]),
]
CAM = ('見守りカメラ', 'Camera')
def at(p, l): return ([f'{p}@P{l}'], '{%d}にいたよ。' % l, 'I was {%d}.' % l)
def alone(p): return ([f'{p}.'], '誰にも会ってないよ。', "I didn't see anyone.")
def wit(p, q): return ([f'{p}+{q}'], '{%s}も一緒だったよ。' % q, '{%s} was with me.' % q)
def never(q, l): return ([f'{q}!P{l}'], '{%s}は、{%d}にはいなかったよ。' % (q, l), "{%s} wasn't {%d}." % (q, l))
def cnt(l, n): return ([f'P{l}={n}'], '{t}、{%d}%s' % (l, 'には誰もいなかった。' if n == 0 else 'にいたのは%d人。' % n), ('Nobody was {%d}. ({t})' % l) if n == 0 else ('%s {%d}. ({t})' % ('One person was' if n == 1 else f'{n} people were', l)))
def camno(q, l): return ([f'{q}!P{l}'], '{t}、{%s}は{%d}に映っていない。' % (q, l), "{%s} wasn't {%d}. ({t})" % (q, l))
def say(i, by, *ps, hidden=False): return dict(id=i, by=by, hidden=hidden, claims=sum((p[0] for p in ps), []), ja=''.join(p[1] for p in ps), en=' '.join(p[2] for p in ps))
def clue(i, p): return dict(id=i, by=None, hidden=False, claims=p[0], ja=p[1], en=p[2])
PATTERNS = [
 [say('l1', 'L', at('L', 1), wit('L', 'X')), say('x1', 'X', at('X', 2), alone('X')), say('y1', 'Y', at('Y', 3)), clue('k1', cnt(1, 0))],
 [say('l1', 'L', at('L', 1), alone('L')), say('x1', 'X', at('X', 2), wit('X', 'Y')), say('y1', 'Y', at('Y', 2), wit('Y', 'X')), clue('k1', cnt(1, 0))],
 [say('l1', 'L', at('L', 2), wit('L', 'X')), say('x1', 'X', at('X', 2), wit('X', 'Y')), say('y1', 'Y', at('Y', 2)), clue('k1', camno('L', 2))],
 [say('l1', 'L', at('L', 2)), say('x1', 'X', at('X', 2), wit('X', 'Y')), say('y1', 'Y', at('Y', 2)), say('y2', 'Y', never('L', 2), hidden=True), say('l2', 'L', never('Y', 2), hidden=True), clue('k1', cnt(0, 1))],
 [say('l1', 'L', at('L', 3), wit('L', 'Y')), say('x1', 'X', at('X', 1)), say('y1', 'Y', at('Y', 1), wit('Y', 'X')), clue('k1', cnt(1, 2))],
 [say('l1', 'L', at('L', 1), alone('L')), say('x1', 'X', at('X', 1), wit('X', 'Y')), say('y1', 'Y', at('Y', 1)), clue('k1', cnt(0, 1))],
]
out = []
for n, its in enumerate(PATTERNS):
    g = Logic(dict(persons=list('LXY'), places=['P0', 'P1', 'P2', 'P3'], nslots=1, rule='single', liars=['L'], culprit='L', scene=None, items=its))
    p = g.problems(); print('pattern', n, 'asks', g.min_asks()[0], p or 'OK')
    # 正直者どうし・証拠との矛盾が無いこと（矛盾の組には必ず嘘つきがいる）
    conf = [[a['id'], b['id']] for a, b in itertools.combinations(g.items, 2) if g.conflict(a, b)]
    assert not p and all(any(i[0] == 'l' for i in c) for c in conf), conf
    out.append(dict(minAsks=g.min_asks()[0], conflicts=conf, items=[dict(id=i['id'], by=i['by'], hidden=i['hidden'], text=dict(ja=i['ja'], en=i['en']), claims=[parse(c) for c in i['claims']]) for i in its]))
L = lambda t: dict(ja=t[0], en=t[1])
d = dict(version=1, clueLabel=L(CAM), scenes=[dict(title=L(a), intro=L(b), slot=L(c), places=[L(x) for x in p]) for a, b, c, p in SCENES], patterns=out)
json.dump(d, open(os.path.join(ROOT, 'ClaudeBestGame/Resources/Cases/custom.json'), 'w'), ensure_ascii=False, indent=1)
