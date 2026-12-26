"""Tanlangan logodan (6-variant) barcha platforma ikonkalarini yasaydi.

    python design/logos/icons.py      # Pillow va Chrome kerak
"""
import json, re, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
APP = HERE.parents[1] / 'app'
CHROME = sys.argv[1] if len(sys.argv) > 1 else r'C:\Program Files\Google\Chrome\Application\chrome.exe'
PINE = '#0f3a2b'
MARK = '''<g transform="translate(181 424) scale(1.52)" fill="#f6efdd"><circle cy="-160" r="42"/><rect x="-44" y="-124" width="88" height="19" rx="9.5"/><path d="M-23-108C-23-70-38-52-58-30H58C38-52 23-70 23-108Z"/><rect x="-74" y="-36" width="148" height="36" rx="12"/></g>
<g transform="translate(41 -2)" fill="#f2b632"><path d="M298 104Q296 90 312 90H384Q400 90 398 104L376 282Q374 296 360 296H336Q322 296 320 282Z"/><circle cx="348" cy="372" r="54"/></g>'''


def svg(body, box='0 0 512 512'):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">{body}</svg>'


def render(source, size=1024):
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        page, out = Path(tmp) / 'p.html', Path(tmp) / 'o.png'
        page.write_text(f'<body style="margin:0"><div style="width:{size}px;height:{size}px">{source}</div>', encoding='utf-8')
        subprocess.run([CHROME, '--headless', '--disable-gpu', '--hide-scrollbars', f'--user-data-dir={tmp}/c',
                        '--default-background-color=00000000', f'--window-size={size},{size}',
                        f'--screenshot={out}', page.as_uri()], check=True, capture_output=True)
        return Image.open(out).convert('RGBA').copy()


full = svg(f'<rect width="512" height="512" fill="{PINE}"/>{MARK}')
(HERE.parent / 'logo.svg').write_text(full, encoding='utf-8')
(HERE.parent / 'logo-belgi.svg').write_text(svg(MARK), encoding='utf-8')
icon, mark = render(full), render(svg(MARK))
# Android ikonkani turli shaklda kesadi: belgi o'rtadagi xavfsiz doirada turadi.
adaptive = render(svg(f'<g transform="translate(256 256) scale(.58) translate(-256 -256)">{MARK}</g>'))


def sized(image, px):
    return image.resize((px, px), Image.LANCZOS)


def rounded(image, radius=.22):
    mask = Image.new('L', image.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, image.width - 1, image.height - 1), image.width * radius, fill=255)
    out = image.copy()
    out.putalpha(mask)
    return out


sized(mark, 512).save(APP / 'assets/mark.png', optimize=True)
round_icon = rounded(icon)
round_icon.save(APP / 'windows/runner/resources/app_icon.ico', sizes=[(s, s) for s in (16, 20, 24, 32, 40, 48, 64, 128, 256)])
for name, scale in dict(mdpi=1, hdpi=1.5, xhdpi=2, xxhdpi=3, xxxhdpi=4).items():
    folder = APP / f'android/app/src/main/res/mipmap-{name}'
    sized(round_icon, int(48 * scale)).save(folder / 'ic_launcher.png', optimize=True)
    sized(adaptive, int(108 * scale)).save(folder / 'ic_launcher_foreground.png', optimize=True)
ios = APP / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for image in json.loads((ios / 'Contents.json').read_text())['images']:
    px = round(float(image['size'].split('x')[0]) * int(image['scale'][0]))
    sized(icon, px).convert('RGB').save(ios / image['filename'], optimize=True)
