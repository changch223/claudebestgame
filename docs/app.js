'use strict';
// 「ウソつきは誰だ？」Web 版。推理の処理は持たない：矛盾の組と嘘つきは書き出し済みのデータを読むだけ。
const WIL = (() => {
  const MAX_DAY = 400, MAX_TRUST = 3, MAX_ASKS = 3, IDS = ['A', 'B', 'C', 'D'];
  const STORE_KEY = 'wil.web.v1';

  // ---------- 文言 ----------
  const T = {
    ja: {
      brand: 'ウソつきは誰だ？', title: 'ウソつきは誰だ？ | 毎日1件の推理パズル', soundOn: '音を出す', soundOff: '音を止める', other: 'English',
      daily: '今日の事件 #{n}', past: '事件 #{n}', custom: '友達が作った事件', level: '難度',
      rule: '嘘をつくのは犯人だけ。証拠はいつも真実。', ruleWords: '「一緒だった」は、ほかに人がいなかったという意味ではありません。「誰にも会っていない」は、その場所に自分だけだったという意味です。', trust: '信用', trustLeft: '信用 残り{n}',
      start: '矛盾する2つを選んで結んでください。', pick: 'もう1つ、これと矛盾するものを選んでください。',
      which: 'この2人の話は両立しません。嘘をついているのは？',
      missNo: 'この2つは矛盾していません。', missLiar: '{name}は本当のことを話しています。', missLeft: '信用が1つ減りました。残り{n}です。',
      more: 'もっと聞く（残り{n}）', heard: '{name}の証言。{text}', solvedShort: '事件解決。下に結果があります。',
      solved: '事件解決。嘘つきは{name}。', failed: '迷宮入り', failedText: '信用を失い、犯人は逃げ切りました。嘘つきは{name}。',
      lie: '虚偽', proof: '決め手', truth: '真実', time: 'タイム {t}', asks: '聞き込み {n}/3',
      record: 'この事件の記録：{r}。もう一度の挑戦は記録されません。', recSolved: '解決 {s} {t}', recFailed: '迷宮入り',
      share: '結果を共有', copied: 'コピーしました。', copyThis: '下の文章をコピーしてください。', again: 'もう一度',
      store: 'App Store で続きを遊ぶ', open: 'アプリで開く', openHint: '「アプリで開く」には、アプリ バージョン3.0以降が必要です。', make: '自分の事件を作る',
      shareSolved: '解決 {t}　聞き込み {a}/3', shareFailed: '迷宮入り', shareHead: 'ウソつきは誰だ？ #{n}', shareCustom: 'ウソつきは誰だ？「{title}」',
      clamp: 'その番号の事件は開けないので、今日の事件を表示しています。', ended: 'Web版の毎日の事件は #400 で終わりました。最後の事件を表示しています。',
      early: '毎日の事件は2026年12月1日からです。最初の事件を表示しています。', newDay: '日付が変わりました。解き終わったら新しい事件へどうぞ。', latestLink: '最後の事件', firstLink: '最初の事件', newLink: '今日の事件へ',
      loading: '読み込み中…', loadFail: '事件を読み込めませんでした。通信を確認して、もう一度試してください。', retry: '再試行',
      broken: 'このリンクは開けませんでした', brokenText: 'リンクが途中で切れているか、形式が違うようです。送ってくれた人にもう一度送ってもらうか、今日の事件を遊んでください。', toToday: '今日の事件へ',
      makeTitle: '事件を作る', makeLead: '名前を3つ入れて、嘘つきを決めるだけ。リンクを送ると、相手はインストールなしで解けます。',
      scene: '消えたもの', suspects: '容疑者（各8文字まで）', suspect: '容疑者{n}の名前', liar: '嘘つきはだれ？', reroll: '別の証言にする', rerolled: '証言を変えました。',
      tryIt: '試しに解く', copyLink: 'リンクをコピー', shareLink: 'リンクを共有',
      makeHint: 'リンクには入力した名前が入ります。送った相手には名前が見えます。', link: '送るリンク',
      needNames: '3人の名前を入れてください。', errLong: '名前は8文字までです。', errDup: '同じ名前は使えません。', errChar: '名前に : / . < > @ は使えません。', errInvisible: '見えない文字だけの名前は使えません。', errTooLong: '名前が長すぎてリンクにできません。短くしてください。',
      shareMake: 'ウソつきは誰だ？「{title}」を作りました。嘘つきを見抜けますか？',
      about: '毎日1件の推理パズル。アプリ版には本編の事件簿と連続記録があります。バージョン3.0以降では過去の事件も遊べます。',
      footStore: 'App Store', privacy: 'プライバシー', todayLink: '今日の事件'
    },
    en: {
      brand: "Who's Lying?", title: "Who's Lying? | A daily deduction puzzle", soundOn: 'Sound on', soundOff: 'Sound off', other: '日本語',
      daily: 'Today’s case #{n}', past: 'Case #{n}', custom: 'A case from a friend', level: 'Difficulty',
      rule: 'Only the culprit lies. Evidence is always true.', ruleWords: '“I was with someone” doesn’t mean nobody else was there. “I didn’t see anyone” means they were the only one in that place.', trust: 'Trust', trustLeft: 'Trust left: {n}',
      start: 'Pick two things that contradict each other.', pick: 'Now pick something that contradicts it.',
      which: 'These two accounts can’t both be true. Who is lying?',
      missNo: 'Those two don’t contradict each other.', missLiar: '{name} is telling the truth.', missLeft: 'You lost 1 trust. {n} left.',
      more: 'Ask more ({n} left)', heard: '{name} says: {text}', solvedShort: 'Case solved. See the result below.',
      solved: 'Case solved. {name} was lying.', failed: 'Unsolved', failedText: 'You lost all trust and the culprit got away. {name} was lying.',
      lie: 'LIE', proof: 'PROOF', truth: 'TRUE', time: 'Time {t}', asks: 'Questions {n}/3',
      record: 'Your record for this case: {r}. Replays are not recorded.', recSolved: 'solved {s} {t}', recFailed: 'unsolved',
      share: 'Share result', copied: 'Copied.', copyThis: 'Copy the text below.', again: 'Play again',
      store: 'Keep playing on the App Store', open: 'Open in app', openHint: '“Open in app” requires app version 3.0 or later.', make: 'Make your own case',
      shareSolved: 'Solved in {t} · Questions {a}/3', shareFailed: 'Unsolved', shareHead: "Who's Lying? #{n}", shareCustom: "Who's Lying? “{title}”",
      clamp: 'That case isn’t available, so here is today’s.', ended: 'Daily cases on the web ended at #400. This is the last one.',
      early: 'Daily cases start on December 1, 2026. This is the first one.', newDay: 'It’s a new day. Move on when you’re done.', latestLink: 'Last case', firstLink: 'First case', newLink: 'Play today’s case',
      loading: 'Loading…', loadFail: 'Couldn’t load the case. Check your connection and try again.', retry: 'Retry',
      broken: 'This link couldn’t be opened', brokenText: 'It may have been cut off or be in the wrong format. Ask the sender to send it again, or play today’s case.', toToday: 'Play today’s case',
      makeTitle: 'Make a case', makeLead: 'Enter three names and choose the liar. Send the link and your friend can solve it with nothing to install.',
      scene: 'What went missing', suspects: 'Suspects (up to 8 characters each)', suspect: 'Name of suspect {n}', liar: 'Who is lying?', reroll: 'Use different statements', rerolled: 'Statements changed.',
      tryIt: 'Try it', copyLink: 'Copy link', shareLink: 'Share link',
      makeHint: 'The link contains the names you typed. Whoever receives it can see them.', link: 'Link to send',
      needNames: 'Enter all three names.', errLong: 'Names can be up to 8 characters.', errDup: 'Each name must be different.', errChar: 'Names can’t contain : / . < > @', errInvisible: 'A name can’t be made of invisible characters only.', errTooLong: 'These names are too long for a link. Please shorten them.',
      shareMake: 'I made a case: “{title}”. Can you spot the liar?',
      about: 'A daily deduction puzzle. The app adds a story casebook and streaks, and version 3.0 or later adds past cases.',
      footStore: 'App Store', privacy: 'Privacy', todayLink: 'Today’s case'
    }
  };

  // ---------- 端末への保存（使えなくても動く） ----------
  const store = { lang: null, sound: false, results: {} };
  const plain = x => (x && typeof x === 'object' && !Array.isArray(x) ? x : {});
  // ほかのタブの保存を取り込む。読めない環境では手元の値をそのまま使う
  function sync() {
    let v;
    try { v = localStorage.getItem(STORE_KEY); } catch (e) { return; }
    let data = {};
    try { data = plain(JSON.parse(v)); } catch (e) { /* 壊れた値は捨てる */ }
    if (data.lang === 'ja' || data.lang === 'en') store.lang = data.lang;
    if (typeof data.sound === 'boolean') store.sound = data.sound;
    store.results = { ...plain(data.results) };
  }
  // 保存の直前に読み直して、変える項目だけを重ねる
  function save(change) {
    sync();
    change();
    try { localStorage.setItem(STORE_KEY, JSON.stringify(store)); } catch (e) { /* 保存できない環境 */ }
  }
  sync();

  let lang = store.lang || ((navigator.language || 'en').toLowerCase().startsWith('ja') ? 'ja' : 'en');
  const tr = (key, vars = {}) => T[lang][key].replace(/\{(\w+)\}/g, (m, k) => (k in vars ? String(vars[k]) : m));

  // ---------- 顔（FaceSpec.swift と同じ計算） ----------
  function hashName(s) {
    let h = 2166136261;
    for (const b of new TextEncoder().encode(s)) h = Math.imul(h ^ b, 16777619) >>> 0;
    h = (h ^ (h >>> 16)) >>> 0;
    h = Math.imul(h, 0x45d9f3b) >>> 0;
    return (h ^ (h >>> 16)) >>> 0;
  }
  function faceSpec(name, role = '') {
    let h = hashName(name + '|' + role);
    const take = n => { const r = h % n; h = Math.floor(h / n); return r; };
    const hair = take(6), accessory = take(5), skin = take(4), top = take(6);
    return { hair, accessory, skin, top };
  }
  function cast(people) {
    const used = new Set(), tops = new Set();
    return people.map(p => {
      const f = faceSpec(p.name, p.role || '');
      for (let i = 0; i < 6 && used.has(f.hair); i++) f.hair = (f.hair + 1) % 6;
      for (let i = 0; i < 6 && tops.has(f.top); i++) f.top = (f.top + 1) % 6;
      used.add(f.hair); tops.add(f.top);
      return f;
    });
  }

  // 形と色はアプリの UI/Theme/FaceView.swift（FacePainter）と同じ
  const SKIN = ['#f3c9a5', '#e5ae82', '#f7d3b5', '#c68a62'];
  const TOP = ['#3c7f86', '#2f4d8f', '#d98a2b', '#e3b02e', '#d9698a', '#5b6b52'];
  const HAIR_COLOR = ['#5a2f2a', '#2b2b33', '#3a2a22', '#8a4a2c', '#8b8f99', '#3b3340'];
  const PARTING = 'M29 58Q28 18 60 18Q92 18 91 58Q82 42 60 38Q38 42 29 58Z';
  const HAIR_BACK = [
    'M24 62Q18 12 60 12Q102 12 96 62L98 92L22 92Z', '', '',
    'M9 36a15 15 0 1 0 30 0a15 15 0 1 0-30 0ZM81 36a15 15 0 1 0 30 0a15 15 0 1 0-30 0Z',
    'M22 128L24 56Q24 12 60 12Q96 12 96 56L98 128Z', ''
  ];
  const HAIR_FRONT = [
    'M30 56Q30 22 60 22Q90 22 90 56Q74 50 66 34Q54 52 30 56Z',
    'M29 60L29 44Q29 14 60 14Q91 14 91 44L91 60L86 50L34 50Z',
    'M28 58L22 38L34 38L32 18L46 26L54 8L64 24L80 12L82 28L98 30L90 58L80 42L64 46L48 40L36 48Z',
    PARTING, PARTING,
    'M29 58Q26 14 60 14Q94 14 91 58L85 42L36 42Z'
  ];
  const ACC = [
    '',
    '<g fill="none" stroke="#18202f" stroke-width="2.5"><circle cx="47" cy="64" r="10"/><circle cx="73" cy="64" r="10"/><path d="M57 63L63 63"/></g>',
    '<path d="M26 40Q26 14 60 12Q94 14 94 40Z" fill="#2f4d8f"/><path d="M24 39L96 39Q98 48 88 48L32 48Q22 48 24 39Z" fill="#18202f"/><path d="M60 19L66 23L65 32L60 36L55 32L54 23Z" fill="#f2c744"/>',
    '<path d="M26 44Q30 12 60 12Q90 12 94 44Q60 28 26 44ZM92 38L106 34L101 44L107 52L92 46Z" fill="#f7f3ea"/><g fill="#cf2a1f"><circle cx="46" cy="27" r="3"/><circle cx="62" cy="21" r="3"/><circle cx="78" cy="28" r="3"/></g>',
    '<path d="M25 62C22 2 98 2 95 62" fill="none" stroke="#cf2a1f" stroke-width="5" stroke-linecap="round"/><g fill="#cf2a1f"><rect x="17" y="56" width="14" height="24" rx="6"/><rect x="89" y="56" width="14" height="24" rx="6"/></g>'
  ];
  // mood: calm | sel | caught | ok（どの人にも同じ規則で使う）
  function faceSVG(f, mood = 'calm') {
    const style = f.hair % 6, acc = f.accessory % 5, hair = HAIR_COLOR[style], sk = SKIN[f.skin % 4];
    const wide = mood === 'caught', r = wide ? 5 : 3.6, dx = mood === 'sel' ? 2 : 0;
    const brow = wide ? 'M38 47L52 43M82 47L68 43' : 'M39 50L53 50M67 50L81 50';
    const mouth = wide ? 'M50 87Q54 81 58 87Q62 93 66 87L71 87' : mood === 'ok' ? 'M49 82Q60 93 71 82' : mood === 'sel' ? 'M56 85L65 85' : 'M52 85Q60 88 68 85';
    const fringe = `<path d="${HAIR_FRONT[style]}" fill="${hair}"/>`;
    // 帽子・バンダナの上にはみ出さないように、前髪は y=34 より下だけ描く
    const front = acc === 2 || acc === 3 ? `<svg x="0" y="34" width="120" height="116" viewBox="0 34 120 116" overflow="hidden">${fringe}</svg>` : fringe;
    const beard = style === 5 ? `<path d="M31 74Q34 104 60 104Q86 104 89 74Q80 82 72 79L48 79Q40 82 31 74Z" fill="${hair}"/><path d="M47 82h26v10h-26Z" fill="${sk}"/>` : '';
    return `<svg class="face" viewBox="0 0 120 150" preserveAspectRatio="xMidYMax meet" aria-hidden="true" focusable="false">` +
      `<path d="M60-10L118 150H2Z" fill="#fff" opacity=".09"/>` + (HAIR_BACK[style] ? `<path d="${HAIR_BACK[style]}" fill="${hair}"/>` : '') +
      `<path d="M8 150Q10 112 44 108L76 108Q110 112 112 150Z" fill="${TOP[f.top % 6]}"/><path d="M48 92L72 92L72 110Q60 122 48 110Z" fill="${sk}"/>` +
      `<path d="M76 108Q110 112 112 150L86 150Z" opacity=".2"/><path d="M48 98Q60 108 72 98L72 106Q60 114 48 106Z" opacity=".16"/>` +
      `<circle cx="29" cy="67" r="7" fill="${sk}"/><circle cx="91" cy="67" r="7" fill="${sk}"/>` +
      `<path d="M30 52Q30 24 60 24Q90 24 90 52L90 70Q88 102 60 102Q32 102 30 70Z" fill="${sk}"/>` + front + beard +
      (wide ? '<circle cx="47" cy="64" r="8" fill="#fff"/><circle cx="73" cy="64" r="8" fill="#fff"/>' : '') +
      `<g fill="#18202f"><circle cx="${47 + dx}" cy="64" r="${r}"/><circle cx="${73 + dx}" cy="64" r="${r}"/></g>` +
      `<path d="${brow}M60 68L57 76L62 76" fill="none" stroke="#18202f" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>` +
      `<path d="${mouth}" fill="none" stroke="#18202f" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>${ACC[acc]}` +
      (wide ? '<path d="M97 44Q88 57 97 58Q106 57 97 44ZM21 58Q12 71 21 72Q30 71 21 58Z" fill="#7fd0ee"/>' : '') + '</svg>';
  }

  // ---------- 作った事件のリンク ----------
  const segmenter = typeof Intl !== 'undefined' && Intl.Segmenter ? new Intl.Segmenter() : null;
  // Intl.Segmenter がないときの近似（国旗、肌の色、タグ、ZWJ の並びを 1 文字にする）
  const CLUSTER = /\p{RI}\p{RI}|\P{M}[\p{M}\p{Emoji_Modifier}\u{e0020}-\u{e007f}]*(?:\u200d\P{M}[\p{M}\p{Emoji_Modifier}]*)*/gu;
  const graphemes = s => (segmenter ? Array.from(segmenter.segment(s)).length : (s.match(CLUSTER) || []).length);
  // NFC → 制御文字・改行・文字方向の制御を除く → 前後の空白と U+200B を除く（CustomName.clean と同じ結果）
  const cleanName = s => String(s).normalize('NFC').replace(/[\p{Cc}\u2028\u2029\u202a-\u202e\u2066-\u2069]/gu, '')
    .replace(/^[\p{Zs}\t\u200b]+|[\p{Zs}\t\u200b]+$/gu, '');
  // 見えない文字だけの名前。作る画面でだけ使う（受け取り側はアプリと同じ判定にする）
  const invisible = s => !s.replace(/[\p{Default_Ignorable_Code_Point}\p{Cf}\p{M}\p{Zs}\t\u2800]/gu, '');
  function nameError(names, receiving = false) {
    if (names.some(n => !n)) return 'needNames';
    if (names.some(n => /[:/.<>@]|\p{Cs}/u.test(n))) return 'errChar';
    // 数え方が近似になる環境では、届いたリンクを長さで拒まない（全体の 2KB 制限はある）
    if ((segmenter || !receiving) && names.some(n => graphemes(n) > 8)) return 'errLong';
    if (new Set(names).size !== names.length) return 'errDup';
    return null;
  }
  const b64url = s => btoa(String.fromCharCode(...new TextEncoder().encode(s))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  const encodeCustom = (s, p, l, names) => b64url(JSON.stringify({ v: 1, s, p, l, n: names }));
  /** 壊れている・大きすぎる入力は null */
  function decodeCustom(payload, custom) {
    try {
      if (typeof payload !== 'string' || payload.length > 2048 || !/^[A-Za-z0-9_-]+$/.test(payload)) return null;
      const bin = atob(payload.replace(/-/g, '+').replace(/_/g, '/'));
      const v = JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(Uint8Array.from(bin, c => c.charCodeAt(0))));
      const idx = (x, n) => Number.isInteger(x) && x >= 0 && x < n;
      if (!v || v.v !== 1 || !idx(v.s, custom.scenes.length) || !idx(v.p, custom.patterns.length) || !idx(v.l, 3)) return null;
      if (!Array.isArray(v.n) || v.n.length !== 3 || !v.n.every(x => typeof x === 'string')) return null;
      const names = v.n.map(cleanName);
      if (nameError(names, true)) return null;
      return { s: v.s, p: v.p, l: v.l, names };
    } catch (e) { return null; }
  }

  function buildCustom(payload, link, custom) {
    const scene = custom.scenes[link.s], pattern = custom.patterns[link.p];
    const rest = [0, 1, 2].filter(i => i !== link.l);
    const roleOf = i => (i === link.l ? 'L' : i === rest[0] ? 'X' : 'Y');
    // 表示順は名前の順。id も人物の順で付け直す（型の id から嘘つきがわからないように）
    const ordered = [], rename = {};
    for (let i = 0; i < 3; i++) {
      pattern.items.filter(it => it.by === roleOf(i)).sort((a, b) => a.hidden - b.hidden).forEach((it, k) => {
        rename[it.id] = IDS[i].toLowerCase() + (k + 1);
        ordered.push({ src: it, id: rename[it.id], by: IDS[i] });
      });
    }
    pattern.items.filter(it => !it.by).forEach((it, k) => {
      rename[it.id] = 'k' + (k + 1);
      ordered.push({ src: it, id: rename[it.id], by: null });
    });
    const textFor = lg => {
      const vars = { L: link.names[link.l], X: link.names[rest[0]], Y: link.names[rest[1]], t: scene.slot[lg] };
      scene.places.forEach((p, i) => { vars[i] = p[lg]; });
      const fill = s => s.replace(/\{([LXY0-3t])\}/g, (m, k) => vars[k]);
      const items = {};
      ordered.forEach(o => { items[o.id] = { label: o.by ? undefined : custom.clueLabel[lg], text: fill(o.src.text[lg]) }; });
      return { title: scene.title[lg], intro: scene.intro[lg], names: { A: link.names[0], B: link.names[1], C: link.names[2] }, roles: {}, items };
    };
    return {
      key: 'c' + payload, kind: 'custom', payload, liar: IDS[link.l], minAsks: pattern.minAsks, stars: 0,
      persons: cast(link.names.map(name => ({ name }))).map((face, i) => ({ id: IDS[i], face })),
      items: ordered.map(o => ({ id: o.id, by: o.by, hidden: o.src.hidden, claims: o.src.claims })),
      conflicts: pattern.conflicts.map(p => p.map(id => rename[id])),
      ja: textFor('ja'), en: textFor('en')
    };
  }

  // 毎日の事件の解説は、結んだ組の文（書き出し済み）を選ぶ。迷宮入りは決め手の組の文
  function dailyWhy(c, pair, lg) {
    if (!pair) return c[lg].why;
    const [a, b] = pair, mine = c.items.find(i => i.id === a).by === c.liar;
    return (c[lg].whys && c[lg].whys[mine ? `${a}|${b}` : `${b}|${a}`]) || c[lg].why;
  }

  const conflicting = (c, a, b) => c.conflicts.some(p => (p[0] === a && p[1] === b) || (p[0] === b && p[1] === a));

  // custom.json に解説文はないので、解いた組（迷宮入りなら決め手の組）から作る
  function customWhy(c, pair, lg) {
    const items = c.items, get = id => items.find(i => i.id === id);
    if (!pair) {
      const count = i => i.claims.some(x => x.type === 'count' || x.type === 'alone');
      const scored = [];
      items.forEach((a, i) => items.slice(i + 1).forEach(b => {
        if ((a.by === c.liar || b.by === c.liar) && conflicting(c, a.id, b.id)) {
          scored.push({ ids: [a.id, b.id], k: a.hidden + b.hidden, l: (count(a) || count(b) ? 2 : 0) + (!a.by || !b.by ? 0 : 1) });
        }
      }));
      pair = scored.sort((a, b) => a.k - b.k || a.l - b.l)[0].ids;
    }
    let [lie, other] = pair.map(get);
    if (lie.by !== c.liar) [lie, other] = [other, lie];
    const t = c[lg], name = t.names[c.liar], said = t.items[lie.id].text, counter = t.items[other.id].text, label = t.items[other.id].label;
    if (other.by === c.liar) {
      return lg === 'ja' ? `${name}は『${said}』と言ったが、一方で『${counter}』とも言っている。嘘をついたのは${name}。`
        : `${name} said, "${said}" but also said, "${counter}" ${name} was lying.`;
    }
    if (!other.by) {
      return lg === 'ja' ? `${name}は『${said}』と証言したが、「${label}」に『${counter}』とあった。嘘をついたのは${name}。`
        : `${name} said, "${said}" But the evidence shows: ${label} — ${counter} ${name} was lying.`;
    }
    const usable = items.filter(i => i.id !== lie.id && i.id !== other.id && !conflicting(c, i.id, other.id));
    const third = e => !!e.by && e.by !== c.liar && e.by !== other.by;
    const who = x => [x.person, x.other].filter(Boolean);
    const related = e => e.claims.some(x => other.claims.some(o => x.slot === o.slot &&
      (who(x).some(p => who(o).includes(p)) || (!!x.place && x.place === o.place))));
    const tiers = [
      e => !e.by && conflicting(c, e.id, lie.id), e => third(e) && conflicting(c, e.id, lie.id),
      e => !e.by && related(e), e => third(e) && related(e)
    ];
    let found = null;
    for (const tier of tiers) if ((found = usable.find(tier))) break;
    const w = t.names[other.by];
    let support = null;
    if (found) {
      support = !found.by ? (lg === 'ja' ? `「${t.items[found.id].label}」` : `The "${t.items[found.id].label}" clue`)
        : (lg === 'ja' ? `${t.names[found.by]}の証言` : `${t.names[found.by]}'s statement`);
    }
    if (lg === 'ja') {
      const reason = support ? `${support}と合うのは${w}の方だ。` : `ほかの証言や証拠と合うのは${w}の方だ。`;
      return `${name}は『${said}』と証言したが、${w}が『${counter}』と証言している。2人の話は両立しない。${reason}嘘をついたのは${name}。`;
    }
    const reason = "The two accounts can't both be true. " + (support ? `${support} fits ${w}'s version.` : `${w}'s story is the one that fits the rest of the evidence.`);
    return `${name} said, "${said}" But ${w} said, "${counter}" ${reason} ${name} was lying.`;
  }

  // ---------- 日付 ----------
  const EPOCH = Date.UTC(2026, 11, 1);
  const numberOf = (y, m, d) => Math.round((Date.UTC(y, m, d) - EPOCH) / 864e5) + 1;
  const todayNumber = () => { const d = new Date(); return numberOf(d.getFullYear(), d.getMonth(), d.getDate()); };
  // 世界でいちばん早い時差（UTC+14）での今日まで開ける
  const latestNumber = () => { const d = new Date(Date.now() + 14 * 3600e3); return numberOf(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()); };
  const clampDay = n => Math.min(MAX_DAY, Math.max(1, n));
  const dateLabel = n => new Intl.DateTimeFormat(lang === 'ja' ? 'ja-JP' : 'en-US', { month: 'short', day: 'numeric', weekday: 'short', timeZone: 'UTC' })
    .format(new Date(EPOCH + (n - 1) * 864e5));

  const stars = (miss, asks, minAsks) => Math.max(1, 3 - miss - (asks > minAsks ? 1 : 0));
  const starText = n => '★'.repeat(n) + '☆'.repeat(3 - n);
  const timeText = s => Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0');

  // ---------- DOM ----------
  const $ = id => document.getElementById(id);
  function el(tag, attrs = {}, ...kids) {
    const e = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs)) {
      if (v === undefined || v === null || v === false) continue;
      if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
      else if (k === 'class') e.className = v;
      else e.setAttribute(k, v === true ? '' : v);
    }
    for (const kid of kids.flat()) if (kid !== null && kid !== undefined && kid !== false) e.append(kid);
    return e;
  }
  // 顔とアイコンはこのファイル内の固定の部品だけから作る SVG
  function svg(markup) {
    const t = document.createElement('template');
    t.innerHTML = markup;
    return t.content.firstChild;
  }
  const ICON = {
    clue: '<svg viewBox="0 0 48 48" aria-hidden="true" focusable="false" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round"><circle cx="21" cy="21" r="13"/><path d="M31 31l11 11M15 21h12M21 15v12" /></svg>'
  };

  // ---------- 音 ----------
  let audio = null;
  function unlockAudio() {
    if (!store.sound) return;
    try { audio = audio || new AudioContext(); audio.resume(); } catch (e) { audio = null; }
  }
  function beep(freq, dur, type = 'sine', vol = 0.18, at = 0) {
    if (!store.sound || !audio) return;
    const o = audio.createOscillator(), g = audio.createGain(), t = audio.currentTime + at;
    o.type = type;
    o.frequency.setValueAtTime(freq, t);
    o.frequency.exponentialRampToValueAtTime(Math.max(40, freq * 0.6), t + dur);
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    o.connect(g).connect(audio.destination);
    o.start(t);
    o.stop(t + dur);
  }

  // ---------- 状態 ----------
  const sessions = new Map(), days = new Map();
  let customData = null, view = null, renderToken = 0;
  let homeDay = null; // # なしの画面で表示している番号。利用者が移動するまで保つ
  const maker = { s: 0, l: 0, p: Math.floor(Math.random() * 6), names: ['', '', ''] };

  async function getJSON(url) {
    const r = await fetch(url);
    if (!r.ok) throw new Error(r.status);
    return r.json();
  }
  const loadCustom = async () => (customData = customData || await getJSON('custom.json'));
  async function loadDay(n) {
    if (!days.has(n)) {
      const d = await getJSON(`daily/${n}.json`);
      Object.assign(d, { key: 'd' + n, kind: 'daily' });
      days.set(n, d);
    }
    return days.get(n);
  }

  function newSession(c) {
    return {
      trust: MAX_TRUST, miss: 0, asks: 0, sel: null, choice: null, phase: 'play', pair: null, msg: null, line: null,
      shake: [], fresh: null, start: Date.now(), secs: 0, previous: c.kind === 'daily' ? (sync(), store.results[c.n] || null) : null
    };
  }
  const inProgress = s => s.phase === 'play' && !!(s.miss || s.asks || s.sel || s.choice);
  const outOfRange = () => { const n = todayNumber(); return n > MAX_DAY ? 'ended' : n < 1 ? 'early' : null; };
  const homeLabel = () => tr({ ended: 'latestLink', early: 'firstLink' }[outOfRange()] || 'todayLink');
  const headingText = c => (c.kind === 'custom' ? tr('custom') : tr(c.n === todayNumber() ? 'daily' : 'past', { n: c.n }));
  function sessionFor(c) {
    if (!sessions.has(c.key)) sessions.set(c.key, newSession(c));
    return sessions.get(c.key);
  }

  const baseURL = () => location.origin + location.pathname.replace(/index\.html$/, '');
  const linkHash = c => (c.kind === 'daily' ? `#d=${c.n}` : `#c=${c.payload}`);
  const storeURL = () => (lang === 'ja' ? 'https://apps.apple.com/jp/app/id6767556822' : 'https://apps.apple.com/app/id6767556822');

  // ---------- 画面の切り替え ----------
  function parseRoute() {
    const h = location.hash.slice(1);
    if (h === 'make') return { page: 'make' };
    if (h.startsWith('c=')) return { page: 'custom', payload: h.slice(2) };
    const m = /^d=(\d{1,6})$/.exec(h);
    const today = clampDay(todayNumber());
    const latest = Math.max(today, clampDay(latestNumber()));
    // 日をまたいで描き直すときは、表示中の番号（homeDay）を優先して盤面を保つ
    if (homeDay === null && m && +m[1] >= 1 && +m[1] <= latest) return { page: 'day', n: +m[1], follow: false, notice: null };
    const oob = outOfRange();
    const n = homeDay === null ? today : homeDay;
    return { page: 'day', n, follow: true, notice: oob || (n !== today ? 'newDay' : h.startsWith('d=') ? 'clamp' : null) };
  }

  function soundLabel() {
    $('sound').textContent = tr(store.sound ? 'soundOff' : 'soundOn');
    $('sound').classList.toggle('on', store.sound);
  }
  function chrome() {
    document.documentElement.lang = lang;
    document.title = tr('title');
    $('brand').textContent = tr('brand');
    $('lang').textContent = tr('other');
    $('lang').setAttribute('lang', lang === 'ja' ? 'en' : 'ja');
    soundLabel();
    $('foot').replaceChildren(
      el('p', {}, tr('about')),
      el('nav', {},
        el('a', { href: '#' }, homeLabel()),
        el('a', { href: '#make' }, tr('make')),
        el('a', { href: storeURL(), rel: 'noopener' }, tr('footStore')),
        el('a', { href: lang === 'en' ? 'privacy.html#en' : 'privacy.html' }, tr('privacy'))));
  }

  const setTitle = name => { document.title = name ? `${name} | ${tr('brand')}` : tr('title'); };
  // 画面を移ったときは見出しにフォーカスする
  function arrive(focus) {
    const h = $('app').querySelector('h1');
    if (focus && h) h.focus({ preventScroll: true });
  }

  async function render(focus = false) {
    const token = ++renderToken, route = parseRoute(), app = $('app');
    chrome();
    view = null;
    try {
      if (route.page === 'make') {
        const custom = await loadCustom();
        if (token !== renderToken) return;
        renderMaker(custom);
        setTitle(tr('makeTitle'));
        arrive(focus);
        return;
      }
      if (route.page === 'custom') {
        const custom = await loadCustom();
        if (token !== renderToken) return;
        const link = decodeCustom(route.payload, custom);
        if (!link) {
          app.replaceChildren(el('section', { class: 'panel' },
            el('h1', { tabindex: '-1' }, tr('broken')), el('p', {}, tr('brokenText')),
            el('div', { class: 'row' }, el('a', { class: 'btn main', href: '#' }, outOfRange() ? homeLabel() : tr('toToday')), el('a', { class: 'btn', href: '#make' }, tr('make')))));
          setTitle(tr('broken'));
          arrive(focus);
          return;
        }
        renderCase(buildCustom(route.payload, link, custom), route);
        arrive(focus);
        return;
      }
      if (!days.has(route.n)) app.replaceChildren(el('p', { class: 'notice' }, tr('loading')));
      const c = await loadDay(route.n);
      if (token !== renderToken) return;
      if (route.follow) homeDay = route.n;
      renderCase(c, route);
      arrive(focus);
    } catch (e) {
      console.warn(e);
      if (token !== renderToken) return;
      app.replaceChildren(el('section', { class: 'panel' }, el('p', {}, tr('loadFail')),
        el('button', { type: 'button', class: 'btn main', onclick: () => render(true) }, tr('retry'))));
    }
  }

  // ---------- 事件 ----------
  function renderCase(c, route) {
    const s = sessionFor(c), t = c[lang], v = { c, s, t, items: {}, persons: {}, follow: !!route.follow, today: todayNumber() };
    const heading = headingText(c);
    const notice = route.notice;
    v.trust = el('span', { class: 'trust', role: 'img' });
    const itemButton = (it, extra, ...kids) => {
      const b = el('button', { type: 'button', class: 'item' + extra, 'data-id': it.id, 'aria-pressed': 'false' }, kids);
      v.items[it.id] = b;
      return b;
    };
    const people = el('div', { class: 'people n' + c.persons.length }, c.persons.map(p => {
      const name = t.names[p.id], role = t.roles[p.id];
      const box = el('div', { class: 'facebox' });
      const own = c.items.filter(i => i.by === p.id);
      const statements = own.map(i => itemButton(i, '', t.items[i.id].text));
      statements.forEach(b => b.setAttribute('aria-label', `${name}: ${b.textContent}`));
      const ask = own.some(i => i.hidden) ? el('button', { type: 'button', class: 'ask', 'data-ask': p.id }) : null;
      v.persons[p.id] = { box, ask, mood: null };
      return el('div', { class: 'person' }, box, el('div', { class: 'who' }, el('b', {}, name), role || null), statements, ask);
    }));
    const clues = el('div', { class: 'clues' }, c.items.filter(i => !i.by).map(i =>
      itemButton(i, ' clue', svg(ICON.clue), el('span', {}, el('small', {}, t.items[i.id].label || ''), t.items[i.id].text))));
    v.path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    v.link = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    v.link.setAttribute('class', 'link');
    v.link.setAttribute('aria-hidden', 'true');
    v.link.append(v.path);
    v.stage = el('div', { class: 'stage' }, people, clues, v.link);
    v.msg = el('div', { class: 'msg', 'aria-live': 'polite' });
    v.result = el('section', { class: 'panel', hidden: true });
    const record = s.previous && el('p', { class: 'notice' }, tr('record', {
      r: s.previous.solved ? tr('recSolved', { s: starText(Math.min(3, Math.max(1, s.previous.stars | 0))), t: timeText(s.previous.secs | 0) }) : tr('recFailed')
    }));
    const board = el('section', { class: 'board' },
      el('div', { class: 'bar' }, el('h1', { tabindex: '-1' }, t.title), v.trust),
      el('p', { class: 'sub' }, c.kind === 'daily' ? `${heading}・${dateLabel(c.n)}・${tr('level')} ${'★'.repeat(c.stars)}` : heading),
      el('p', { class: 'intro' }, t.intro),
      el('p', { class: 'rule' }, tr('rule')),
      el('p', { class: 'words' }, tr('ruleWords')),
      v.stage, v.msg);
    $('app').replaceChildren(...[notice && el('p', { class: 'notice' }, tr(notice), notice === 'newDay' && [' ', el('a', { class: 'btn', href: '#' }, tr('newLink'))]), record, board, v.result].filter(Boolean));
    view = v;
    setTitle(t.title);
    bindStage(v);
    update();
    drawLine(false);
    new ResizeObserver(() => {
      if (view === v && v.size !== v.stage.offsetWidth + 'x' + v.stage.offsetHeight) drawLine(false);
    }).observe(v.stage);
  }

  const revealed = (s, it) => !it.hidden || (s.opened && s.opened.has(it.id)) || s.phase !== 'play';

  function update() {
    const { c, s, t, items, persons } = view;
    view.trust.replaceChildren(tr('trust'), ...[0, 1, 2].map(i => el('i', { class: i < s.trust ? 'on' : '' })));
    view.trust.setAttribute('aria-label', tr('trustLeft', { n: s.trust }));
    const active = [s.sel, ...(s.choice || [])];
    const won = s.phase === 'won', over = s.phase !== 'play';
    for (const it of c.items) {
      const b = items[it.id];
      b.hidden = !revealed(s, it);
      b.setAttribute('aria-pressed', String(active.includes(it.id)));
      b.classList.toggle('done', !!(s.pair && s.pair.includes(it.id)));
      b.classList.toggle('new', s.fresh === it.id);
      b.querySelector('.stamp')?.remove();
    }
    for (const p of c.persons) {
      const ui = persons[p.id];
      const selected = active.some(id => c.items.some(i => i.id === id && i.by === p.id));
      const mood = over ? (p.id === c.liar ? 'caught' : 'ok') : selected ? 'sel' : 'calm';
      if (ui.mood !== mood) { ui.box.replaceChildren(svg(faceSVG(p.face, mood))); ui.mood = mood; }
      ui.box.querySelector('.stamp')?.remove();
      if (ui.ask) {
        const left = c.items.some(i => i.by === p.id && i.hidden && !revealed(s, i));
        ui.ask.hidden = !left || over;
        ui.ask.disabled = s.asks >= MAX_ASKS || !!s.choice;
        ui.ask.textContent = tr('more', { n: MAX_ASKS - s.asks });
        ui.ask.setAttribute('aria-label', `${t.names[p.id]}: ${ui.ask.textContent}`);
      }
    }
    // スタンプは顔かアイコンの上に置き、文字は隠さない
    if (won && s.pair) {
      const stamp = text => el('span', { class: 'stamp' }, text);
      persons[c.liar].box.append(stamp(tr('lie')));
      const other = c.items.find(i => s.pair.includes(i.id) && i.by !== c.liar);
      if (other && other.by) persons[other.by].box.append(stamp(tr('truth')));
      else if (other) items[other.id].append(stamp(tr('proof')));
    }
    renderMessage();
    if (over) renderResult();
  }

  function renderMessage() {
    const { c, s, t } = view, box = view.msg;
    const key = JSON.stringify([s.phase, s.sel, s.choice, s.msg, lang]);
    if (view.msgKey === key) return;
    view.msgKey = key;
    if (s.phase !== 'play') {
      box.replaceChildren(el('p', {}, el('strong', {}, s.phase === 'won' ? tr('solvedShort') : tr('failed'))));
      return;
    }
    if (s.choice) {
      const people = c.persons.filter(p => s.choice.some(id => c.items.find(i => i.id === id).by === p.id));
      box.replaceChildren(el('p', {}, el('strong', {}, tr('which'))), el('div', { class: 'row' }, people.map(p =>
        el('button', { type: 'button', class: 'btn choice', 'data-choose': p.id }, svg(faceSVG(p.face)), t.names[p.id]))));
      return;
    }
    const lines = [];
    const m = s.msg;
    if (m && m.type === 'miss') {
      lines.push(el('p', {}, el('strong', {}, m.who ? tr('missLiar', { name: t.names[m.who] }) : tr('missNo'))), el('p', {}, tr('missLeft', { n: s.trust })));
    } else if (m && m.type === 'heard') {
      const it = c.items.find(i => i.id === m.id);
      lines.push(el('p', {}, tr('heard', { name: t.names[it.by], text: t.items[m.id].text })));
    }
    if (s.sel) lines.push(el('p', {}, tr('pick')));
    else if (!m) lines.push(el('p', {}, tr('start')));
    box.replaceChildren(...lines);
  }

  function renderResult() {
    const { c, s, t, result } = view, shown = view;
    const key = lang + s.phase;
    if (view.resultKey === key) return;
    view.resultKey = key;
    const won = s.phase === 'won', name = t.names[c.liar], count = won ? stars(s.miss, s.asks, c.minAsks) : 0;
    const feedback = el('p', { class: 'hint', 'aria-live': 'polite' });
    const fallback = el('textarea', { readonly: true, hidden: true, 'aria-label': tr('share') });
    const url = baseURL() + linkHash(c);
    const head = c.kind === 'daily' ? tr('shareHead', { n: c.n }) : tr('shareCustom', { title: t.title });
    // 共有文には嘘つきの名前を入れない
    const text = [head, won ? tr('shareSolved', { t: timeText(s.secs), a: s.asks }) : tr('shareFailed'), won ? starText(count) : ''].filter(Boolean).join('\n');
    const app = c.kind === 'daily' ? `wholies://d/${c.n}` : `wholies://c/${c.payload}`;
    result.hidden = false;
    result.replaceChildren(
      el('h2', { tabindex: '-1' }, won ? tr('solved', { name }) : tr('failed')),
      won ? el('p', { class: 'stars', role: 'img', 'aria-label': `${count}/3` }, starText(count)) : el('p', {}, tr('failedText', { name })),
      won ? el('p', {}, `${tr('time', { t: timeText(s.secs) })}　${tr('asks', { n: s.asks })}`) : '',
      el('p', { class: 'why' }, c.kind === 'custom' ? customWhy(c, s.pair, lang) : dailyWhy(c, s.pair, lang)),
      el('div', { class: 'row' },
        el('button', { type: 'button', class: 'btn main', 'data-act': 'share', onclick: () => shareText(text, url, feedback, fallback) }, tr('share')),
        el('button', { type: 'button', class: 'btn', onclick: () => { if (view === shown) replay(); } }, tr('again'))),
      feedback, fallback,
      el('div', { class: 'row' },
        el('a', { class: 'btn main', href: storeURL(), rel: 'noopener' }, tr('store')),
        el('a', { class: 'btn', href: app }, tr('open')),
        el('a', { class: 'btn', href: '#make' }, tr('make'))),
      el('p', { class: 'hint' }, tr('openHint')));
  }

  async function shareText(text, url, feedback, fallback) {
    if (navigator.share) {
      try { await navigator.share({ text, url }); return; } catch (e) { if (e && e.name === 'AbortError') return; }
    }
    await copyText(`${text}\n${url}`, feedback, fallback);
  }
  async function copyText(text, feedback, fallback) {
    try {
      await navigator.clipboard.writeText(text);
      fallback.hidden = true;
      feedback.textContent = tr('copied');
    } catch (e) {
      feedback.textContent = tr('copyThis');
      fallback.value = text;
      fallback.hidden = false;
      fallback.focus();
      fallback.select();
    }
  }

  function replay() {
    const c = view.c;
    sessions.set(c.key, newSession(c));
    renderCase(c, { follow: view.follow });
    const first = view.stage.querySelector('.item');
    first.focus({ preventScroll: true });
    window.scrollTo(0, 0);
  }

  // ---------- 操作 ----------
  function miss(a, b, who) {
    const { c, s } = view;
    s.miss += 1;
    s.trust -= 1;
    s.shake = [a, b];
    s.line = [a, b];
    s.msg = { type: 'miss', who };
    beep(150, 0.25, 'sawtooth', 0.1);
    for (const id of [a, b]) {
      const e = view.items[id];
      e.classList.remove('shake');
      void e.offsetWidth;
      e.classList.add('shake');
    }
    if (s.trust <= 0) { s.line = null; finish('lost'); return; }
    update();
    drawLine(false);
    const line = s.line, key = c.key;
    setTimeout(() => { if (s.line === line) { s.line = null; if (view && view.c.key === key) drawLine(false); } }, 900);
  }

  function finish(phase) {
    const { c, s } = view;
    s.phase = phase;
    s.sel = s.choice = s.msg = null;
    s.secs = Math.max(1, Math.round((Date.now() - s.start) / 1000));
    // 毎日の事件の最初の 1 回だけ記録する
    if (c.kind === 'daily') {
      save(() => {
        if (!store.results[c.n]) store.results[c.n] = { solved: phase === 'won', stars: phase === 'won' ? stars(s.miss, s.asks, c.minAsks) : 0, secs: s.secs };
      });
    }
    update();
    drawLine(phase === 'won');
    if (phase === 'won') { beep(110, 0.3, 'triangle', 0.4, 0.1); beep(660, 0.25, 'sine', 0.14, 0.35); beep(990, 0.4, 'sine', 0.14, 0.5); }
    const heading = view.result.querySelector('h2');
    heading.focus({ preventScroll: true });
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const v = view;
    setTimeout(() => { if (view === v) heading.scrollIntoView({ block: 'center', behavior: still ? 'auto' : 'smooth' }); }, still ? 0 : 1100);
  }

  function solve(a, b) {
    const s = view.s;
    s.pair = [a, b];
    s.line = [a, b];
    finish('won');
  }

  function judge(a, b) {
    const { c, s } = view;
    s.sel = null;
    s.fresh = null;
    if (!conflicting(c, a, b)) return miss(a, b, null);
    const ia = c.items.find(i => i.id === a), ib = c.items.find(i => i.id === b);
    const la = ia.by === c.liar, lb = ib.by === c.liar;
    if ((la && lb) || (la && !ib.by) || (lb && !ia.by)) return solve(a, b);
    if (la !== lb && ia.by && ib.by) {
      s.choice = [a, b];
      s.line = [a, b];
      s.msg = null;
      update();
      drawLine(true);
      view.msg.querySelector('button').focus({ preventScroll: true });
      return;
    }
    miss(a, b, null);
  }

  function choose(person) {
    const { c, s } = view;
    if (!s.choice) return;
    const [a, b] = s.choice;
    s.choice = null;
    if (person === c.liar) return solve(a, b);
    s.line = null;
    miss(a, b, person);
    if (s.phase === 'play') view.items[a].focus({ preventScroll: true });
  }

  function tap(id) {
    const s = view.s;
    if (s.phase !== 'play' || s.choice) return;
    unlockAudio();
    s.line = null;
    s.fresh = null;
    if (!s.sel) { s.sel = id; s.msg = null; beep(520, 0.08); }
    else if (s.sel === id) { s.sel = null; s.msg = null; }
    else return judge(s.sel, id);
    update();
    drawLine(false);
  }

  function ask(person) {
    const { c, s } = view;
    if (s.phase !== 'play' || s.choice || s.asks >= MAX_ASKS) return;
    const it = c.items.find(i => i.by === person && i.hidden && !revealed(s, i));
    if (!it) return;
    unlockAudio();
    (s.opened = s.opened || new Set()).add(it.id);
    s.asks += 1;
    s.fresh = it.id;
    s.line = null;
    s.msg = { type: 'heard', id: it.id };
    beep(380, 0.1, 'triangle');
    update();
    drawLine(false);
    view.items[it.id].focus({ preventScroll: true });
  }

  // ---------- 線（カードの縁どうしを結び、カードの下の層に描く） ----------
  function rectOf(e) {
    const a = e.getBoundingClientRect(), b = view.stage.getBoundingClientRect();
    return { l: a.left - b.left, r: a.right - b.left, t: a.top - b.top, b: a.bottom - b.top, x: a.left - b.left + a.width / 2, y: a.top - b.top + a.height / 2 };
  }
  function curve(p, q) {
    if (Math.abs(p.t - q.t) < 4) {                   // 横並び：名前の脇を通って顔の側へ回す
      const [a, b] = p.x < q.x ? [p, q] : [q, p];
      const x1 = a.r - 7, x2 = b.l + 7, y = a.t - 84;
      return `M${x1} ${a.t}C${x1 + 4} ${y} ${x2 - 4} ${y} ${x2} ${b.t}`;
    }
    const [a, b] = p.y < q.y ? [p, q] : [q, p];
    if (Math.abs(a.x - b.x) < 8) {                   // 同じ列：左の余白を回る
      return `M${a.l} ${a.y}C${a.l - 18} ${a.y} ${b.l - 18} ${b.y} ${b.l} ${b.y}`;
    }
    if (a.r <= b.l || b.r <= a.l) {                  // 別の列：向かい合う辺どうし
      const x1 = a.x < b.x ? a.r : a.l, x2 = a.x < b.x ? b.l : b.r, mid = (x1 + x2) / 2;
      return `M${x1} ${a.y}C${mid} ${a.y} ${mid} ${b.y} ${x2} ${b.y}`;
    }
    return `M${a.x} ${a.b}C${a.x} ${a.b + 40} ${b.x} ${b.t - 40} ${b.x} ${b.t}`;
  }
  function drawLine(animate) {
    const s = view.s, path = view.path;
    path.classList.remove('draw');
    view.size = view.stage.offsetWidth + 'x' + view.stage.offsetHeight;
    if (!s.line) { path.removeAttribute('d'); return; }
    path.setAttribute('d', curve(rectOf(view.items[s.line[0]]), rectOf(view.items[s.line[1]])));
    path.style.removeProperty('stroke-dasharray');
    if (animate) {
      const len = path.getTotalLength();
      path.style.setProperty('--l', len);
      path.style.setProperty('stroke-dasharray', len);
      void path.getBoundingClientRect();
      path.classList.add('draw');
    }
  }

  function bindStage(v) {
    v.stage.addEventListener('click', e => {
      if (view !== v) return;
      const item = e.target.closest('.item'), a = e.target.closest('[data-ask]');
      if (item) tap(item.dataset.id);
      else if (a) ask(a.dataset.ask);
    });
    v.msg.addEventListener('click', e => {
      if (view !== v) return;
      const b = e.target.closest('[data-choose]');
      if (b) choose(b.dataset.choose);
    });
    v.stage.addEventListener('dragstart', e => e.preventDefault());
    v.stage.addEventListener('pointerdown', e => {
      const item = e.target.closest('.item');
      drag = view === v && item && e.pointerType === 'mouse' && e.button === 0 && v.s.phase === 'play' && !v.s.choice ? item : null;
    });
  }

  // マウスのドラッグで結ぶ（タッチは 2 回タップ）
  let drag = null;
  const itemAt = e => document.elementFromPoint(e.clientX, e.clientY)?.closest('.item');
  function onMove(e) {
    if (!drag || !view || !drag.isConnected) return;
    const target = itemAt(e);
    if (target === drag) return;
    const b = view.stage.getBoundingClientRect(), a = rectOf(drag), x = e.clientX - b.left, y = e.clientY - b.top;
    view.path.classList.remove('draw');
    view.path.style.removeProperty('stroke-dasharray');
    view.path.setAttribute('d', `M${a.x} ${y < a.y ? a.t : a.b}L${x} ${y}`);
  }
  function onUp(e) {
    const from = drag;
    drag = null;
    if (!from || !view || !from.isConnected) return;
    const target = itemAt(e);
    if (target === from) return;
    if (target && view.stage.contains(target)) { unlockAudio(); judge(from.dataset.id, target.dataset.id); }
    else drawLine(false);
  }

  // ---------- 作る画面 ----------
  function renderMaker(custom) {
    const names = () => maker.names.map(cleanName);
    const error = el('p', { class: 'error', 'aria-live': 'polite' });
    const feedback = el('p', { class: 'hint', 'aria-live': 'polite' });
    const linkBox = el('input', { type: 'text', readonly: true, id: 'mk-link', onfocus: e => e.target.select() });
    const linkWrap = el('div', {}, el('label', { class: 'field', for: 'mk-link' }, tr('link')), linkBox);
    const fallback = el('textarea', { readonly: true, hidden: true, 'aria-label': tr('link') });
    const tryButton = el('button', { type: 'button', class: 'btn main', 'data-act': 'try' }, tr('tryIt'));
    const copyButton = el('button', { type: 'button', class: 'btn', 'data-act': 'copy' }, tr('copyLink'));
    const shareButton = el('button', { type: 'button', class: 'btn', 'data-act': 'share' }, tr('shareLink'));
    const faces = [0, 1, 2].map(() => el('div', {}));
    const liarLabels = [0, 1, 2].map(() => el('span', {}));
    let payload = '';
    const refresh = () => {
      const n = names();
      let err = n.some(x => x && invisible(x)) ? 'errInvisible' : nameError(n.map((x, i) => x || `\u0000${i}`)) || (n.some(x => !x) ? 'needNames' : null);
      payload = err ? '' : encodeCustom(maker.s, maker.p, maker.l, n);
      if (payload.length > 2048) { err = 'errTooLong'; payload = ''; }
      error.textContent = err ? tr(err) : '';
      [tryButton, copyButton, shareButton].forEach(b => { b.disabled = !!err; });
      linkWrap.hidden = !!err;
      linkBox.value = err ? '' : `${baseURL()}#c=${payload}`;
      fallback.hidden = true;
      cast(n.map(name => ({ name }))).forEach((f, i) => faces[i].replaceChildren(svg(faceSVG(f))));
      n.forEach((x, i) => { liarLabels[i].textContent = x || String(i + 1); });
    };
    const scene = el('select', { id: 'mk-scene', onchange: e => { maker.s = +e.target.value; feedback.textContent = ''; refresh(); } },
      custom.scenes.map((s, i) => el('option', { value: i, selected: i === maker.s }, s.title[lang])));
    const inputs = [0, 1, 2].map(i => {
      const input = el('input', {
        type: 'text', id: 'mk-n' + i, autocomplete: 'off', 'aria-label': tr('suspect', { n: i + 1 }), placeholder: tr('suspect', { n: i + 1 }),
        oninput: e => { maker.names[i] = e.target.value; feedback.textContent = ''; refresh(); }
      });
      input.value = maker.names[i];
      return el('div', { class: 'suspect' }, faces[i], input);
    });
    const radios = [0, 1, 2].map(i => el('label', {},
      el('input', { type: 'radio', name: 'liar', value: i, checked: maker.l === i, onchange: () => { maker.l = i; refresh(); } }), liarLabels[i]));
    tryButton.addEventListener('click', () => {
      sessions.delete('c' + payload);
      location.hash = 'c=' + payload;
    });
    copyButton.addEventListener('click', () => copyText(linkBox.value, feedback, fallback));
    shareButton.addEventListener('click', () => shareText(tr('shareMake', { title: custom.scenes[maker.s].title[lang] }), linkBox.value, feedback, fallback));
    $('app').replaceChildren(el('section', { class: 'panel' },
      el('h1', { tabindex: '-1' }, tr('makeTitle')), el('p', {}, tr('makeLead')),
      el('label', { class: 'field', for: 'mk-scene' }, tr('scene')), scene,
      el('fieldset', {}, el('legend', {}, tr('suspects')), el('div', { class: 'names' }, inputs)),
      el('fieldset', {}, el('legend', {}, tr('liar')), el('div', { class: 'liars' }, radios)),
      el('div', { class: 'row' }, el('button', {
        type: 'button', class: 'btn', 'data-act': 'reroll', onclick: () => {
          maker.p = (maker.p + 1) % custom.patterns.length;
          refresh();
          feedback.textContent = tr('rerolled');
        }
      }, tr('reroll'))),
      error, linkWrap,
      el('div', { class: 'row' }, tryButton, copyButton, shareButton),
      feedback, fallback,
      el('p', { class: 'hint' }, tr('makeHint'))));
    refresh();
  }

  function init() {
    $('lang').addEventListener('click', () => {
      lang = lang === 'ja' ? 'en' : 'ja';
      save(() => { store.lang = lang; });
      render();
    });
    $('sound').addEventListener('click', () => {
      const on = !store.sound;
      save(() => { store.sound = on; });
      unlockAudio();
      beep(660, 0.15);
      chrome();
    });
    addEventListener('pointermove', onMove);
    addEventListener('pointerup', onUp);
    addEventListener('pointercancel', () => { drag = null; if (view) drawLine(false); });
    addEventListener('keydown', e => {
      if (e.key === 'Escape' && view && view.s.sel) { view.s.sel = null; update(); }
    });
    addEventListener('hashchange', () => { homeDay = null; render(true); window.scrollTo(0, 0); });
    // サイト名や「今日の事件」は、同じ URL でも必ず最新にする
    document.addEventListener('click', e => {
      if (e.button || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || !e.target.closest('a[href="#"]')) return;
      e.preventDefault();
      homeDay = null;
      if (location.hash) location.hash = '';
      else { render(true); window.scrollTo(0, 0); }
    });
    // 日をまたいで戻ってきたとき。解いている途中の盤面は残して、見出しと案内だけ直す
    const wake = async () => {
      if (document.visibilityState === 'hidden' || !view || view.c.kind !== 'daily' || view.today === todayNumber()) return;
      if (view.follow && !inProgress(view.s)) homeDay = null;
      // 案内は上に足されるので、後ろから数えて同じ部品にフォーカスを戻す
      const parts = () => [...$('app').querySelectorAll('button, a, input, select, [tabindex]')], before = parts();
      const at = before.indexOf(document.activeElement), back = at < 0 ? 0 : before.length - at, n = view.c.n;
      await render();
      if (!back || !view) return;
      const target = view.c.n === n ? parts().at(-back) : $('app').querySelector('h1');
      if (target) target.focus({ preventScroll: true });
    };
    // 別のタブで音を切り替えたとき、ボタンの表示もそろえる
    addEventListener('storage', () => { sync(); soundLabel(); });
    document.addEventListener('visibilitychange', wake);
    addEventListener('pageshow', wake);
    addEventListener('focus', wake);
    render();
  }

  if (document.getElementById('app')) init();

  return { hashName, faceSpec, cast, faceSVG, cleanName, nameError, encodeCustom, decodeCustom, buildCustom, customWhy, dailyWhy, stars };
})();
