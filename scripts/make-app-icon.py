# 產生 App 圖示佔位圖：teal 底、白色存摺、存摺上有遊戲手把和帳目線
# 用法：python scripts/make-app-icon.py GamePassbook/Resources/Assets.xcassets/AppIcon.appiconset（需要 Pillow）
import sys, pathlib
from PIL import Image, ImageDraw

S = 4            # 先畫 4 倍大再縮小，邊緣比較平滑
N = 1024 * S

def gradient(top, bottom):
    img = Image.new('RGB', (N, N))
    d = ImageDraw.Draw(img)
    for y in range(N):
        t = y / (N - 1)
        d.line([(0, y), (N, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return img

def r(v):  # 1024 座標換成放大後的座標
    return v * S

def draw_icon(bg_top, bg_bottom, book, spine, accent, line):
    img = gradient(bg_top, bg_bottom)
    d = ImageDraw.Draw(img)
    # 存摺本體與書背
    d.rounded_rectangle([r(222), r(176), r(802), r(848)], radius=r(64), fill=book)
    d.rounded_rectangle([r(222), r(176), r(318), r(848)], radius=r(64), fill=spine)
    d.rectangle([r(282), r(176), r(318), r(848)], fill=spine)
    # 遊戲手把
    cx, cy = 560, 410
    d.rounded_rectangle([r(cx - 170), r(cy - 80), r(cx + 170), r(cy + 80)], radius=r(80), fill=accent)
    d.ellipse([r(cx - 200), r(cy - 40), r(cx - 80), r(cy + 130)], fill=accent)
    d.ellipse([r(cx + 80), r(cy - 40), r(cx + 200), r(cy + 130)], fill=accent)
    # 十字鍵
    px, py = cx - 95, cy + 5
    d.rounded_rectangle([r(px - 50), r(py - 15), r(px + 50), r(py + 15)], radius=r(8), fill=book)
    d.rounded_rectangle([r(px - 15), r(py - 50), r(px + 15), r(py + 50)], radius=r(8), fill=book)
    # 按鈕
    for bx, by in [(cx + 75, cy - 22), (cx + 120, cy + 22)]:
        d.ellipse([r(bx - 22), r(by - 22), r(bx + 22), r(by + 22)], fill=book)
    # 帳目線，最後一行接一枚硬幣
    for y, x2 in [(620, 720), (690, 720), (760, 600)]:
        d.rounded_rectangle([r(380), r(y - 14), r(x2), r(y + 14)], radius=r(14), fill=line)
    d.ellipse([r(632), r(722), r(708), r(798)], fill=accent)
    d.rounded_rectangle([r(662), r(738), r(678), r(782)], radius=r(6), fill=book)
    return img.resize((1024, 1024), Image.LANCZOS)

out = pathlib.Path(sys.argv[1])
teal, teal_dark, light_teal = (31, 122, 128), (20, 84, 89), (79, 179, 184)
draw_icon((44, 152, 158), (20, 92, 98), (255, 255, 255), (214, 236, 237), teal, (190, 220, 222)).save(out / 'AppIcon.png')
draw_icon((22, 36, 38), (8, 15, 16), (36, 54, 56), (28, 44, 46), light_teal, (66, 92, 95)).save(out / 'AppIcon-Dark.png')
# 單色調：系統會依亮度上色，所以用黑底、白色和灰階
draw_icon((0, 0, 0), (0, 0, 0), (235, 235, 235), (190, 190, 190), (90, 90, 90), (150, 150, 150)).save(out / 'AppIcon-Tinted.png')
print('ok')
