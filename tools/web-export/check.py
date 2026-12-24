#!/usr/bin/env python3
"""docs/daily/*.json の検査。使い方: check.py docs 400"""
import json, re, sys

docs, count = sys.argv[1], int(sys.argv[2])
errors = []
hidden_days = multi = 0
for n in range(1, count + 1):
    d = json.load(open(f"{docs}/daily/{n}.json", encoding="utf-8"))
    items = {i["id"]: i for i in d["items"]}
    liar = d["liar"]
    persons = [p["id"] for p in d["persons"]]

    def bad(msg):
        errors.append(f"#{n}: {msg}")

    if d["n"] != n: bad("n")
    if liar not in persons: bad("liar")
    if not d["conflicts"]: bad("conflicts が空")
    costs = []
    for a, b in d["conflicts"]:
        if a not in items or b not in items: bad("未知の id"); continue
        who = [items[a]["by"], items[b]["by"]]
        if liar not in who: bad(f"嘘つきを含まない矛盾 {a}-{b}")
        costs.append(items[a]["hidden"] + items[b]["hidden"])
    if costs and min(costs) != d["minAsks"]: bad(f"minAsks {d['minAsks']} != {min(costs)}")
    if not 0 <= d["minAsks"] <= 3: bad("minAsks 範囲")
    for lang in ("ja", "en"):
        t = d[lang]
        text = json.dumps(t, ensure_ascii=False)
        # JSON 自体の波括弧ではなく、文字列の中の {…} を調べる
        def strings(v):
            if isinstance(v, str): yield v
            elif isinstance(v, dict):
                for x in v.values(): yield from strings(x)
        for s in strings(t):
            if re.search(r"\{[^{}]*\}|%[@ld]", s): bad(f"{lang} 未置換: {s}")
        want = {f"{x}|{y}" for a, b in d["conflicts"] for x, y in ((a, b), (b, a)) if items[x]["by"] == liar}
        if set(t["whys"]) != want or not all(t["whys"].values()): bad(f"{lang} whys")
        if set(t["items"]) != set(items): bad(f"{lang} items")
        if set(t["names"]) != set(persons): bad(f"{lang} names")
        if not (t["title"] and t["intro"] and t["why"] and all(i["text"] for i in t["items"].values())): bad(f"{lang} 空の文")
    hidden_days += any(i["hidden"] for i in items.values())
    multi += len(persons) == 4

if errors:
    print("\n".join(errors[:40])); print(f"FAIL: {len(errors)} 件"); sys.exit(1)
print(f"check OK: {count} 日分（4人 {multi} 日、伏せ証言あり {hidden_days} 日）")
