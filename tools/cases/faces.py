"""本編の登場人物の顔（髪, 小物, 肌, 服）。番号の意味は FaceSpec.swift。
使い方: python3 faces.py（chapter1〜5.json の persons に face を書く。build.py のあとに実行）
犯人かどうかは考えに入れず、年齢・仕事と、同じ事件の中での見分けやすさだけで決める。"""
import json, os, re, collections
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../ClaudeBestGame/Resources/Cases')
FACES = {k: tuple(map(int, v)) for k, v in (x.split(':') for x in '''
ハルト:2001 ミオ:3004 片桐:0120 大森:1211 柴田:4335 宮下:0004 根岸:5123 加納:1235 ユイ:0105 ソウタ:2011 リコ:3424
黒田:4011 アヤネ:3024 戸川:5315 早瀬:0033 岩城:5211 瀬名:1100 大河:2332 白石:0023
ユウト:2411 サキ:3014 トメ:4115 水野:0000 堀:5313 千葉:3034 五十嵐:1125 神崎:2024 南:1410 小田:5332 真田:0125
雪村:4025 倉持:2012 野口:5031 相沢:0103 一条:1101 杉本:4024 土屋:5302 早川:0030 榊:4125 黒木:1011 浅野:0113 冬木:2334 藤堂:5020
ミチル:0303 ナナ:3100 カイ:2004 タケル:5005 アオイ:2424 レン:0001 ミサキ:3115 ダイチ:1332 リョウ:2312 ゲン:5125 ハナ:0304 ジュン:1031
星野:4111 カナメ:3003 月岡:1425 遠山:5030 菊池:1105 白川:5011 ツバサ:3324 志乃:0010 ノゾミ:0024 大谷:2303 三浦:1131 ヒカリ:3020
古賀:4103 沢木:5021 ミドリ:3415 秋葉:0130 ヨネ:4000 ケント:5311 モモ:3104 塚本:1435 長谷:1010 ヒロミ:3005 福田:4121 矢島:2132
潮見:2211 岬:0002 コハル:3023 海老原:5335 車谷:5201 旅川:4114 鈴村:1020 鉄本:2133 森:0014 北見:5001 灰田:1133 日下:2022
糸井:4004 水谷:3030 風間:2002 マコト:2213 郷田:5312 小柳:0324 カズエ:4215 江口:1111 針生:1021 緑川:0100 ソラ:3313 リツ:1121 千景:0314 帆高:3013
'''.split())}

def main():
    bad, seen = [], set()
    for n in range(1, 6):
        path = os.path.join(OUT, f'chapter{n}.json')
        raw = open(path).read()
        d = json.loads(raw)
        for c in d['cases']:
            fs = []
            for p in c['persons']:
                f = FACES.get(p['name'])
                if not f: bad.append(f"{c['id']} {p['name']} がない"); continue
                seen.add(p['name']); fs.append(f)
                p['face'] = dict(zip(('hair', 'accessory', 'skin', 'top'), f))
            if len({f[0] for f in fs}) != len(fs) or len({f[3] for f in fs}) != len(fs): bad.append(f"{c['id']} 髪か服が重なる {fs}")
        indent = 1 if '\n "' in raw else (2 if '\n  "' in raw else None)
        if not bad: open(path, 'w').write(json.dumps(d, ensure_ascii=False, indent=indent) + ('\n' if raw.endswith('\n') else ''))
    dup = [k for k, v in collections.Counter(FACES.values()).items() if v > 1]
    if dup: bad.append(f'別人が同じ顔: {[(k, [n for n, v in FACES.items() if v == k]) for k in dup]}')
    for n, f in FACES.items():
        if not (f[0] < 6 and f[1] < 5 and f[2] < 4 and f[3] < 6): bad.append(f'{n} 範囲外 {f}')
    if set(FACES) - seen: bad.append(f'使われない名前 {set(FACES) - seen}')
    print('OK' if not bad else '\n'.join(bad)); raise SystemExit(bool(bad))
main()
