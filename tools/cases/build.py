"""章データを検査して JSON（日本語の正本と英語の上書き表）を書き出す。使い方: python3 build.py [--check]"""
import json, os, re, sys
from logic import Logic, parse
from chapters23 import CASES as A
try: from chapters45 import CASES as B
except ImportError: B = []
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../ClaudeBestGame/Resources/Cases')
TITLES = {2: ('共犯', 'Accomplices'), 3: ('白い嘘', 'White Lies'), 4: ('記憶違い', 'False Memories'), 5: ('黒幕', 'The Mastermind')}
JP = re.compile('[\u3040-\u30ff\u4e00-\u9fff]')
bad = 0
ja, en = {}, {}
for c in A + B:
    P = list(c['persons']); L = ['P%d' % i for i in range(len(c['places']))]
    scene = ('P0', c['scene']) if 'scene' in c else None
    its = [dict(id=i[0], by=i[1] if isinstance(i[1], str) else None, hidden=bool(i[2]), claims=i[3].split()) for i in c['items']]
    g = Logic(dict(persons=P, places=L, nslots=len(c['slots']), rule=c['rule'], liars=list(c['liars']), culprit=c['culprit'], scene=scene, items=its))
    pr = g.problems()
    for i in c['items']:                       # 文章に出る人名と claims の人名が一致するか
        cl = [parse(x) for x in i[3].split()]
        used = {x for k in cl for x in (k.get('person'), k.get('other')) if x} - {i[1] if isinstance(i[1], str) else None}
        for lang, col in ((4, 0), (5, 2)):
            named = {p for p, v in c['persons'].items() if v[col] in i[lang]}
            if named != used: pr.append(f'{i[0]} names {named} != claims {used} ({"ja" if lang == 4 else "en"})')
        if JP.search(i[5]): pr.append(f'{i[0]} japanese in english')
    print(c['id'], c['title'][0], 'asks', g.min_asks()[0], 'OK' if not pr else pr)
    bad += len(pr)
    n, k = map(int, c['id'].split('-'))
    ja.setdefault(n, []).append(dict(id=c['id'], index=k, title=c['title'][0], intro=c['intro'][0], coach=c['coach'][0], slots=[s[0] for s in c['slots']],
        places=[dict(id=a, name=b[0]) for a, b in zip(L, c['places'])], persons=[dict(id=p, name=v[0], role=v[1]) for p, v in c['persons'].items()],
        items=[dict(dict(id=i[0], kind='statement', speaker=i[1]) if isinstance(i[1], str) else dict(id=i[0], kind='clue', label=i[1][0]),
                    hidden=bool(i[2]), text=i[4], claims=[parse(x) for x in i[3].split()]) for i in c['items']],
        culprit=c['culprit'], rule=c['rule'], liars=list(c['liars']), **({'scene': dict(place='P0', slot=c['scene'])} if scene else {}), explanation=c['why'][0]))
    en.setdefault(n, {})[c['id']] = dict(title=c['title'][1], intro=c['intro'][1], coach=c['coach'][1], slots=[s[1] for s in c['slots']],
        places={a: b[1] for a, b in zip(L, c['places'])}, persons={p: dict(name=v[2], role=v[3]) for p, v in c['persons'].items()},
        items={i[0]: dict(text=i[5], **({} if isinstance(i[1], str) else {'label': i[1][1]})) for i in c['items']}, explanation=c['why'][1])
if bad: sys.exit(f'{bad} problems')
if '--check' not in sys.argv:
    for n in ja:
        for name, d in ((f'chapter{n}.json', dict(chapter=n, title=TITLES[n][0], cases=ja[n])), (f'chapter{n}.en.json', dict(chapter=n, title=TITLES[n][1], cases=en[n]))):
            json.dump(d, open(os.path.join(OUT, name), 'w'), ensure_ascii=False, indent=1)
