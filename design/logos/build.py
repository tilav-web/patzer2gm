"""Logo variantlarini (SVG) va ularni taqqoslash varag'ini yaratadi."""
from pathlib import Path
HERE = Path(__file__).parent
G, D, C, Y = '#1f6b4f', '#0f3a2b', '#f6efdd', '#f2b632'

def pawn(x, y, s, c, extra=''):
    return f'''<g transform="translate({x} {y}) scale({s}) {extra}" fill="{c}"><circle cy="-160" r="42"/><rect x="-44" y="-124" width="88" height="19" rx="9.5"/><path d="M-23-108C-23-70-38-52-58-30H58C38-52 23-70 23-108Z"/><rect x="-74" y="-36" width="148" height="36" rx="12"/></g>'''

def king(x, y, s, c):
    return f'''<g transform="translate({x} {y}) scale({s})" fill="{c}"><rect x="-10" y="-364" width="20" height="76" rx="4"/><rect x="-31" y="-343" width="62" height="20" rx="4"/><path d="M-50-196L-78-272Q-84-292-62-298Q0-314 62-298Q84-292 78-272L50-196Z"/><rect x="-66" y="-206" width="132" height="24" rx="12"/><path d="M-42-186C-42-120-62-76-92-40H92C62-76 42-120 42-186Z"/><rect x="-112" y="-46" width="224" height="46" rx="14"/></g>'''

def crown(x, y, s, c):
    return f'''<g transform="translate({x} {y}) scale({s})" fill="{c}" stroke="{c}" stroke-width="10" stroke-linejoin="round"><path d="M-64 0L-82-66L-38-34L0-88L38-34L82-66L64 0Z"/><circle cx="-84" cy="-74" r="7"/><circle cy="-98" r="7"/><circle cx="84" cy="-74" r="7"/></g>'''

fat_king = f'''<g fill="{C}"><rect x="243" y="44" width="26" height="86" rx="5"/><rect x="216" y="67" width="80" height="26" rx="5"/><path d="M150 214L122 152Q114 130 138 124Q256 100 374 124Q398 130 390 152L362 214C362 300 392 350 418 404H94C120 350 150 300 150 214Z"/><rect x="76" y="396" width="360" height="66" rx="20"/></g>'''

LOGOS = [
 ('toj-kiygan-piyoda', 'Toj kiygan piyoda', "Oddiy piyoda, boshida oltin toj. Nomning ma'nosi darrov o'qiladi.", G,
  pawn(256, 466, 1.6, C) + crown(256, 142, 1.02, Y)),
 ('ichdagi-shoh', 'Shoh ichidagi piyoda', "Shohning ichida piyoda yashiringan: har bir grossmeyster havaskor bo'lgan.", G,
  fat_king + pawn(256, 397, 1.12, G)),
 ('shoh-soyasi', 'Shoh soyasi', "Kichik piyoda ortida shohning katta soyasi: hozir va kelajak.", Y,
  king(318, 450, 1.09, '#d8951a') + pawn(176, 450, 1.12, D)),
 ('zinapoya', 'Zinapoya', "Piyoda taxta kataklaridan tojga ko'tariladi. O'rganish g'oyasi.", D,
  f'<g fill="{C}"><rect x="52" y="352" width="136" height="108" rx="12"/><rect x="188" y="260" width="136" height="200" rx="12" fill="#4b9b78"/><rect x="324" y="168" width="136" height="292" rx="12"/></g>'
  + pawn(120, 340, .86, C) + crown(392, 146, .66, Y)),
 ('p-harfi', 'P harfi', "Patzer'ning P harfi, ichidagi bo'shliq piyoda shaklida.", C,
  f'<path fill="{G}" d="M104 80Q104 52 132 52H270C366 52 424 116 424 196S366 340 270 340H212V432Q212 460 184 460H132Q104 460 104 432Z"/>' + pawn(262, 292, .98, C)),
 ('piyoda-undov', 'Piyoda va undov', "Piyoda yonida oltin «!»: tahlildagi kuchli yurish belgisi. Xatodan yaxshi yurishgacha.", D,
  pawn(168, 426, 1.52, C) + f'<g transform="translate(28 0)" fill="{Y}"><path d="M298 104Q296 90 312 90H384Q400 90 398 104L376 282Q374 296 360 296H336Q322 296 320 282Z"/><circle cx="348" cy="372" r="54"/></g>'),
]
cards = ''
for i, (slug, name, why, bg, art) in enumerate(LOGOS, 1):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" fill="{bg}"/>{art}</svg>'
    (HERE / f'{i}-{slug}.svg').write_text(svg, encoding='utf-8')
    im = lambda px: f'<img src="{i}-{slug}.svg" style="width:{px}px;height:{px}px">'
    cards += f'''<section><div class="top">{im(250)}<div class="small">{im(96)}{im(48)}{im(24)}</div></div>
<h2>{i}. {name}</h2><p>{why}</p><div class="word">{im(52)}<b>Patzer<i>2</i>GM</b></div></section>'''
(HERE / 'variantlar.html').write_text(f'''<!DOCTYPE html><html lang="uz"><meta charset="utf-8"><title>Patzer2GM logo variantlari</title><style>
body{{margin:0;padding:40px;background:#fff;color:#12241c;font:18px/1.4 "Segoe UI",sans-serif}}
main{{display:grid;grid-template-columns:repeat(3,1fr);gap:48px 40px;max-width:1320px;margin:auto}}
img{{border-radius:22%;display:block}}.top{{display:flex;gap:24px}}.small{{display:flex;flex-direction:column;gap:18px;justify-content:flex-end}}
h2{{font-size:25px;margin:18px 0 2px}}p{{margin:0 0 16px;min-height:52px}}.word{{display:flex;gap:14px;align-items:center;font-size:36px}}.word b{{font-weight:800;letter-spacing:-.02em}}.word i{{font-style:normal;color:#c98a10}}
</style><main>{cards}</main></html>''', encoding='utf-8')
