"""DOA Takip uygulama ikonu.

Marka: harita iğnesi (yakındaki nokta) + içine oyulmuş şişe (depozito iadesi).
Tüm çizim 4x süper örneklemeyle yapılıp küçültülüyor (yumuşak kenarlar).
"""
import math
import os
from PIL import Image, ImageDraw

S = 4                      # süper örnekleme katsayısı
SIZE = 1024
OUT = os.path.dirname(os.path.abspath(__file__)) + '/icons'
os.makedirs(OUT, exist_ok=True)

# Uygulamanın yeşil paleti (app_colors.dart)
GRAD_TOP = (0x00, 0xC9, 0x8A)
GRAD_BOTTOM = (0x00, 0x79, 0x4D)


def pin_mask(size, cx, cy, r, apex_y, bottle=True, bottle_scale=1.0):
    """Şişe oyuklu harita iğnesinin alfa maskesi."""
    m = Image.new('L', (size * S, size * S), 0)
    d = ImageDraw.Draw(m)

    cx, cy, r, apex_y = cx * S, cy * S, r * S, apex_y * S

    # İğnenin yuvarlak başı
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)

    # Kuyruk: baştan uca çizilen iki teğet
    dist = apex_y - cy
    theta = math.acos(r / dist)
    tx, ty = r * math.sin(theta), r * math.cos(theta)
    d.polygon(
        [(cx - tx, cy + ty), (cx + tx, cy + ty), (cx, apex_y)], fill=255
    )

    if not bottle:
        return m.resize((size, size), Image.LANCZOS)

    # PET şişe oyuğu (0 = delik). Ölçüler baş yarıçapına oranlı.
    k = r * bottle_scale
    cap_w = 0.175 * k       # kapak yarı genişliği
    neck_w = 0.110 * k      # boyun yarı genişliği
    body_w = 0.330 * k      # gövde yarı genişliği
    corner = 0.150 * k

    top = cy - 0.75 * k
    cap_bottom = cy - 0.62 * k
    neck_bottom = cy - 0.42 * k
    shoulder_bottom = cy - 0.20 * k
    bottom = cy + 0.68 * k

    # Gövde. Üst köşe yuvarlaklığı omuzun altında kalsın diye rect yukarı
    # taşırılıyor; aksi hâlde omuzla gövde arasında çentik oluşuyor.
    d.rounded_rectangle(
        [cx - body_w, shoulder_bottom - corner, cx + body_w, bottom],
        radius=corner, fill=0,
    )
    # Omuz: boyundan gövdeye konik geçiş
    d.polygon(
        [
            (cx - neck_w, neck_bottom),
            (cx + neck_w, neck_bottom),
            (cx + body_w, shoulder_bottom),
            (cx - body_w, shoulder_bottom),
        ],
        fill=0,
    )
    # Boyun
    d.rectangle([cx - neck_w, cap_bottom, cx + neck_w, neck_bottom + 1], fill=0)
    # Kapak (boyundan geniş, üstü hafif yuvarlatılmış)
    d.rounded_rectangle(
        [cx - cap_w, top, cx + cap_w, cap_bottom],
        radius=0.05 * k, fill=0,
    )

    return m.resize((size, size), Image.LANCZOS)


def gradient(size, radius_ratio=None):
    """Köşegen yeşil gradyan; radius_ratio verilirse köşeleri yuvarlatır."""
    g = Image.new('RGB', (size, size))
    px = g.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = tuple(
                round(GRAD_TOP[i] + (GRAD_BOTTOM[i] - GRAD_TOP[i]) * t)
                for i in range(3)
            )

    if radius_ratio is None:
        return g.convert('RGBA')

    mask = Image.new('L', (size * S, size * S), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, size * S - 1, size * S - 1],
        radius=radius_ratio * size * S, fill=255,
    )
    out = g.convert('RGBA')
    out.putalpha(mask.resize((size, size), Image.LANCZOS))
    return out


def white_mark(size, mask):
    """Maskeyi beyaz siluete çevirir (şeffaf zemin)."""
    img = Image.new('RGBA', (size, size), (255, 255, 255, 0))
    img.putalpha(mask)
    img.paste((255, 255, 255), (0, 0), mask)
    img.putalpha(mask)
    return img


# --- Marka yerleşimi (1024 tuval) ------------------------------------------
# İğne optik olarak ortalanır: kuyruk uzun olduğu için merkez biraz yukarıda.
CX, CY, R, APEX = 512, 425, 218, 800


def build(size, cx, cy, r, apex, bottle_scale=1.0):
    return pin_mask(size, cx, cy, r, apex, bottle_scale=bottle_scale)


def fit_mark(mask, canvas, height_fraction):
    """Markayı sınırlayıcı kutusuna kırpıp tuvale ortalayarak ölçekler.

    Böylece boşluk tasarımın kendisinden değil, buradan kontrol edilir.
    """
    box = mask.getbbox()
    cropped = mask.crop(box)
    w, h = cropped.size

    target_h = round(canvas * height_fraction)
    target_w = max(1, round(w * target_h / h))
    if target_w > canvas * height_fraction:
        target_w = round(canvas * height_fraction)
        target_h = max(1, round(h * target_w / w))

    out = Image.new('L', (canvas, canvas), 0)
    out.paste(
        cropped.resize((target_w, target_h), Image.LANCZOS),
        ((canvas - target_w) // 2, (canvas - target_h) // 2),
    )
    return out


def main():
    # 1) iOS / mağaza: kare, şeffaflık yok
    mark = build(SIZE, CX, CY, R, APEX)
    ios = gradient(SIZE)
    ios.paste((255, 255, 255), (0, 0), mark)
    ios.convert('RGB').save(f'{OUT}/icon_ios.png')

    # 2) Android legacy mipmap: yuvarlatılmış kare
    android = gradient(SIZE, radius_ratio=0.22)
    android.paste((255, 255, 255), (0, 0), mark)
    android.save(f'{OUT}/icon_android.png')

    # 3) Adaptive foreground: marka 108dp tuvalin güvenli alanına sığmalı
    #    (66/108 ≈ %61). Kenarlardan kırpılmaması için %58'de tutuluyor.
    white_mark(SIZE, fit_mark(mark, SIZE, 0.58)).save(
        f'{OUT}/icon_foreground.png'
    )

    # 4) Adaptive background: düz marka yeşili
    Image.new('RGBA', (SIZE, SIZE), (0x00, 0xA8, 0x6B, 255)).save(
        f'{OUT}/icon_background.png'
    )

    # 5) Bildirim siluetti: beyaz maske, şeffaf zemin.
    #    Android küçük ikonu tek renge indirger; yalnızca alfa kanalı kullanılır.
    #    Durum çubuğunda küçük göründüğü için tuvali neredeyse tamamen doldurur.
    notif = white_mark(SIZE, fit_mark(mark, SIZE, 0.92))
    for name, px in [
        ('mdpi', 24), ('hdpi', 36), ('xhdpi', 48),
        ('xxhdpi', 72), ('xxxhdpi', 96),
    ]:
        notif.resize((px, px), Image.LANCZOS).save(f'{OUT}/notif_{name}.png')

    print('üretildi:', sorted(os.listdir(OUT)))


if __name__ == '__main__':
    main()
