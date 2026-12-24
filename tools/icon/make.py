"""アプリアイコンと Game Center 実績画像の元 SVG を HTML にして書き出す。撮影は headless Chrome（make.sh）。"""
import sys, os
out = sys.argv[1]
def face(x, skin, top, hair, extra, mood):
    wide = mood == 'liar'
    eyes = ('<circle cx="-17" cy="0" r="13" fill="#fff"/><circle cx="17" cy="0" r="13" fill="#fff"/><circle cx="-13" cy="2" r="6.5"/><circle cx="21" cy="2" r="6.5"/>' if wide
            else '<circle cx="-17" cy="0" r="6.5"/><circle cx="17" cy="0" r="6.5"/>')
    mouth = 'M-15 33q7.5-12 15 0t15 0' if wide else 'M-13 31q13 5 26 0'
    brow = 'M-31-22l20-8M31-22l-20-8' if wide else 'M-28-20h20M28-20h-20'
    sweat = '<path d="M62-30q-15 24 0 27t0-27Z" fill="#8fdcf5"/>' if wide else ''
    return f'''<g transform="translate({x[0]} {x[1]}) scale({x[2]})"><path d="M-92 190Q-88 78-26 70H26Q88 78 92 190Z" fill="{top}"/><path d="M26 70Q88 78 92 190H40Z" opacity=".18"/>
<path d="M-20 44h40v30q-20 20-40 0Z" fill="{skin}"/><path d="M-20 52q20 16 40 0v14q-20 14-40 0Z" opacity=".16"/>
<circle cx="-52" cy="4" r="12" fill="{skin}"/><circle cx="52" cy="4" r="12" fill="{skin}"/><path d="M-50-22Q-50-68 0-68T50-22V10Q47 62 0 62T-50 10Z" fill="{skin}"/>
{hair}<g fill="#18202f">{eyes}</g><path d="{brow}" stroke="#18202f" stroke-width="6" stroke-linecap="round"/><path d="{mouth}" fill="none" stroke="#18202f" stroke-width="6" stroke-linecap="round"/>{extra}{sweat}</g>'''
hairL = '<path d="M-54 2Q-62-78 0-78T54 2Q36-22 16-46Q-10-16-54 2Z" fill="#5a2f2a"/>'
capC = '<path d="M-56-30Q-56-86 0-88T56-30Z" fill="#2f4d8f"/><path d="M-60-34H60Q63-16 46-16H-46Q-63-16-60-34Z" fill="#101728"/><path d="M0-74l12 8-2 18-10 8-10-8-2-18Z" fill="#f2c744"/>'
hairR = '<path d="M-54-2L-66-40L-44-38L-46-78L-18-62L-4-94L14-66L44-86L46-54L70-48L54-2L36-34L8-26L-22-38Z" fill="#2b2b33"/>'
L = lambda m='': face((268, 560, 2.5), '#f3c9a5', '#3c7f86', hairL, '', m)
R = lambda m='': face((756, 560, 2.5), '#f0bd95', '#e3b02e', hairR, '', m)
C = lambda m='liar': face((512, 610, 3.55), '#e5ae82', '#2f4d8f', '', capC, m)
beam = '<path d="M512-60L980 1024H44Z" fill="#fff" opacity=".12"/>'
line = '<path d="M-20 850Q430 640 1044 900" fill="none" stroke="#fff" stroke-width="58" stroke-linecap="round"/><path d="M-20 850Q430 640 1044 900" fill="none" stroke="#cf2a1f" stroke-width="34" stroke-linecap="round"/>'
def page(name, bg, body): open(f'{out}/{name}.html', 'w').write(f'<body style="margin:0"><svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024" style="display:block"><rect width="1024" height="1024" fill="{bg}"/>{body}</svg>')
page('icon-light', '#c9281d', beam + L() + R() + C() + '')
page('icon-dark', '#141b2a', beam + L() + R() + C())
num = lambda t, s=300: f'<text x="512" y="{512+s*0.36}" text-anchor="middle" font-family="Hiragino Sans" font-weight="900" font-size="{s}" fill="#fff">{t}</text>'
ring = '<circle cx="512" cy="512" r="400" fill="none" stroke="#fff" stroke-width="26"/><circle cx="512" cy="512" r="362" fill="none" stroke="#fff" stroke-width="8"/>'
page('gc-first_solve', '#c9281d', beam + C())
page('gc-streak_7', '#2f4d8f', ring + num('7', 440)); page('gc-streak_30', '#8a2a6a', ring + num('30', 380))
page('gc-casebook_complete', '#18202f', ''.join([beam, L(), R(), C(), line]))
