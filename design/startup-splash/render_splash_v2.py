import math
import os
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
PREVIEWS_DIR = os.path.join(OUT_DIR, "previews")
ARTIFACT_DIR = r"C:\Users\LiJinyang\.gemini\antigravity\brain\b30b5482-28d3-4d9e-bdb2-373964568ce7"
os.makedirs(PREVIEWS_DIR, exist_ok=True)

W, H = 360, 700
SCALE = 2


def ease_out_cubic(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1.0 - pow(1.0 - t, 3)


def ease_in_out_cubic(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 4 * t * t * t if t < 0.5 else 1 - pow(-2 * t + 2, 3) / 2


def blend(c1, c2, alpha: float):
    a = max(0.0, min(1.0, alpha))
    return tuple(int(c1[i] * (1 - a) + c2[i] * a) for i in range(3))


def load_font(size: int, bold: bool = False):
    candidates = [
        r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\seguisb.ttf" if bold else r"C:\Windows\Fonts\segoeui.ttf",
        r"C:\Windows\Fonts\arialbd.ttf" if bold else r"C:\Windows\Fonts\arial.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size * SCALE)
            except Exception:
                pass
    return ImageFont.load_default()


FONT_BRAND = load_font(22, bold=True)
FONT_CHAT_H1 = load_font(18, bold=True)
FONT_CHAT_INPUT = load_font(13, bold=False)
FONT_CHIP = load_font(11, bold=False)
FONT_NOTE = load_font(12, bold=False)

ICON_SRC_JPG = r"C:\Users\LiJinyang\.gemini\antigravity\brain\b30b5482-28d3-4d9e-bdb2-373964568ce7\.user_uploaded\media_1797478135721_17cb6132.jpg"
ICON_PNG_OUT = os.path.join(OUT_DIR, "operit-brand-icon.png")

def _extract_squircle_icon(jpg_path: str) -> Image.Image:
    raw = Image.open(jpg_path).convert("RGBA")
    rw, rh = raw.size
    px = raw.load()
    min_x, min_y, max_x, max_y = rw, rh, 0, 0
    for y in range(rh):
        for x in range(rw):
            r, g, b, _ = px[x, y]
            if (r - b) > 35:
                if x < min_x: min_x = x
                if y < min_y: min_y = y
                if x > max_x: max_x = x
                if y > max_y: max_y = y
    inset = 3
    cropped = raw.crop((min_x + inset, min_y + inset, max_x - inset, max_y - inset))
    cw, ch = cropped.size
    side = min(cw, ch)
    cropped = cropped.resize((side, side), Image.Resampling.LANCZOS)
    mask = Image.new("L", (side, side), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rounded_rectangle([0, 0, side - 1, side - 1], radius=int(side * 0.225), fill=255)
    cropped.putalpha(mask)
    cropped.resize((512, 512), Image.Resampling.LANCZOS).save(ICON_PNG_OUT)
    return cropped

APP_ICON_SRC = _extract_squircle_icon(ICON_SRC_JPG)


def paste_app_icon(canvas: Image.Image, cx: float, cy: float, size: float, alpha: float = 1.0, angle_deg: float = 0.0):
    if alpha <= 0.01 or size < 2:
        return
    s = max(2, int(round(size)))
    icon = APP_ICON_SRC.resize((s, s), Image.Resampling.LANCZOS)
    if abs(angle_deg) > 0.2:
        icon = icon.rotate(-angle_deg, resample=Image.Resampling.BICUBIC, expand=False)
    if alpha < 0.999:
        r, g, b, a = icon.split()
        a = a.point(lambda p: int(p * alpha))
        icon = Image.merge("RGBA", (r, g, b, a))
    canvas.paste(icon, (int(round(cx - s / 2)), int(round(cy - s / 2))), icon)


def draw_soft_halo(draw: ImageDraw.ImageDraw, cx: float, cy: float, max_r: float, bg, glow_col, intensity: float):
    if intensity <= 0.01:
        return
    steps = 10
    for i in range(steps, 0, -1):
        frac = i / steps
        r = max_r * frac
        a = intensity * (1.0 - frac) * 0.24
        col = blend(bg, glow_col, a)
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)


def draw_chat_chrome(draw: ImageDraw.ImageDraw, bg, dark: bool, reveal_t: float):
    if reveal_t <= 0.01:
        return
    surface = (32, 32, 35) if dark else (246, 247, 249)
    border = (46, 47, 52) if dark else (229, 231, 235)
    ink = (236, 236, 236) if dark else (17, 18, 20)
    ink2 = (160, 161, 167) if dark else (110, 115, 125)
    w, h = W * SCALE, H * SCALE
    slide_y = int((1.0 - ease_out_cubic(reveal_t)) * 16 * SCALE)

    # Top bar
    top_y = 26 * SCALE
    for i in range(3):
        ly = top_y + i * 6 * SCALE
        draw.rounded_rectangle(
            [20 * SCALE, ly, 38 * SCALE, ly + 2 * SCALE],
            radius=1 * SCALE,
            fill=blend(bg, ink2, reveal_t),
        )
    draw.text((w // 2, top_y + 6 * SCALE), "Caelum", fill=blend(bg, ink, reveal_t), font=FONT_NOTE, anchor="mm")

    # Welcome headline (positioned below the Hero sparkle destination)
    hero_dest_y = int(h * 0.43) - 36 * SCALE
    draw.text(
        (w // 2, hero_dest_y + 38 * SCALE + slide_y),
        "有什么可以帮你的？",
        fill=blend(bg, ink, reveal_t),
        font=FONT_CHAT_H1,
        anchor="mm",
    )

    # Bottom composer
    comp_h = 84 * SCALE
    comp_y1 = h - 22 * SCALE - comp_h + slide_y
    comp_y2 = comp_y1 + comp_h
    draw.rounded_rectangle(
        [16 * SCALE, comp_y1, w - 16 * SCALE, comp_y2],
        radius=20 * SCALE,
        fill=blend(bg, surface, reveal_t),
        outline=blend(bg, border, reveal_t),
        width=1 * SCALE,
    )
    draw.text(
        (30 * SCALE, comp_y1 + 22 * SCALE),
        "向 Caelum 提问",
        fill=blend(bg, ink2, reveal_t),
        font=FONT_CHAT_INPUT,
        anchor="lm",
    )
    plus_x = 34 * SCALE
    plus_y = comp_y2 - 22 * SCALE
    draw.line([plus_x - 5 * SCALE, plus_y, plus_x + 5 * SCALE, plus_y], fill=blend(bg, ink2, reveal_t), width=2 * SCALE)
    draw.line([plus_x, plus_y - 5 * SCALE, plus_x, plus_y + 5 * SCALE], fill=blend(bg, ink2, reveal_t), width=2 * SCALE)

    pill_x1, pill_x2 = 52 * SCALE, 138 * SCALE
    draw.rounded_rectangle(
        [pill_x1, plus_y - 11 * SCALE, pill_x2, plus_y + 11 * SCALE],
        radius=11 * SCALE,
        fill=blend(bg, (44, 45, 50) if dark else (235, 238, 242), reveal_t),
    )
    draw.text(((pill_x1 + pill_x2) // 2, plus_y), "deepseek-v4", fill=blend(bg, ink2, reveal_t), font=FONT_CHIP, anchor="mm")
    send_x = w - 36 * SCALE
    draw.ellipse([send_x - 13 * SCALE, plus_y - 13 * SCALE, send_x + 13 * SCALE, plus_y + 13 * SCALE], fill=blend(bg, ink, reveal_t))


def render_cold_start_frame(t: float, dark: bool) -> Image.Image:
    """
    Shared-element transition (no redundant box or subtitle):
      0.00 - 0.30: Sparkle blooms from center with soft radial halo
      0.20 - 0.48: 'Operit' wordmark fades in softly below
      0.48 - 0.84: Shared-element Hero morph:
                   - Wordmark fades out quickly
                   - Sparkle smoothly scales (26 -> 18) & glides upward to welcome anchor
                   - Chat chrome fades & slides in beneath
      0.84 - 1.00: Settled in Main Chat Screen
    """
    bg = (22, 22, 22) if dark else (255, 255, 255)
    ink = (236, 236, 236) if dark else (17, 18, 20)
    glow_col = (217, 107, 75) if dark else (245, 175, 152)

    img = Image.new("RGB", (W * SCALE, H * SCALE), bg)
    draw = ImageDraw.Draw(img)
    w, h = W * SCALE, H * SCALE

    start_cx, start_cy = w // 2, int(h * 0.46)
    dest_cy = int(h * 0.43) - 36 * SCALE

    # Transition progress
    morph_t = ease_in_out_cubic(max(0.0, min(1.0, (t - 0.48) / 0.30)))
    reveal_t = ease_out_cubic(max(0.0, min(1.0, (t - 0.68) / 0.22)))

    # 1. Soft halo behind sparkle (dissipates cleanly before chat text reveals)
    halo_intensity = min(1.0, t / 0.22) * max(0.0, 1.0 - max(0.0, (t - 0.42) / 0.16))
    draw_soft_halo(draw, start_cx, start_cy, 68 * SCALE, bg, glow_col, halo_intensity)

    # 2. Background chat UI
    draw_chat_chrome(draw, bg, dark, reveal_t)

    # 3. Shared-element Hero App Icon
    bloom = ease_out_cubic(min(1.0, t / 0.28))
    cur_size = ((42 + 28 * bloom) * (1.0 - morph_t) + 46 * morph_t) * SCALE
    cur_cy = start_cy * (1.0 - morph_t) + dest_cy * morph_t
    rot = -12.0 * (1.0 - ease_out_cubic(min(1.0, t / 0.36)))
    star_alpha = min(1.0, t / 0.14)
    paste_app_icon(img, start_cx, cur_cy, cur_size, alpha=star_alpha, angle_deg=rot)

    # 4. Minimal 'Operit' wordmark (no subtitle bloat), fades out cleanly before chat text appears
    if 0.18 <= t <= 0.66:
        in_a = ease_out_cubic(min(1.0, (t - 0.18) / 0.20))
        out_a = 1.0 - ease_in_out_cubic(max(0.0, (t - 0.48) / 0.16))
        word_a = in_a * out_a
        word_y = start_cy + 46 * SCALE + int((1.0 - in_a) * 8 * SCALE) - int((1.0 - out_a) * 6 * SCALE)
        draw.text((start_cx, word_y), "Caelum", fill=blend(bg, ink, word_a), font=FONT_BRAND, anchor="mm")

    return img.resize((W, H), Image.Resampling.LANCZOS)


def render_loading_state(dark: bool = False) -> Image.Image:
    """Slow-init / runtime preparation fallback state."""
    bg = (22, 22, 22) if dark else (255, 255, 255)
    ink = (236, 236, 236) if dark else (17, 18, 20)
    ink2 = (160, 161, 167) if dark else (128, 134, 144)
    accent = (230, 126, 94) if dark else (217, 107, 75)
    track = (42, 43, 48) if dark else (232, 236, 242)

    img = Image.new("RGB", (W * SCALE, H * SCALE), bg)
    draw = ImageDraw.Draw(img)
    w, h = W * SCALE, H * SCALE
    cx, cy = w // 2, int(h * 0.46)

    draw_soft_halo(draw, cx, cy, 68 * SCALE, bg, accent, 0.7)
    paste_app_icon(img, cx, cy, 70 * SCALE, alpha=1.0)
    draw.text((cx, cy + 54 * SCALE), "Caelum", fill=ink, font=FONT_BRAND, anchor="mm")

    # Subtle bottom progress pill
    bar_w = 110 * SCALE
    bar_y = h - 76 * SCALE
    draw.rounded_rectangle([cx - bar_w // 2, bar_y, cx + bar_w // 2, bar_y + 3 * SCALE], radius=2 * SCALE, fill=track)
    draw.rounded_rectangle([cx - bar_w // 2, bar_y, cx + 10 * SCALE, bar_y + 3 * SCALE], radius=2 * SCALE, fill=accent)
    draw.text((cx, bar_y + 18 * SCALE), "正在准备个人工作区…", fill=ink2, font=FONT_NOTE, anchor="mm")

    return img.resize((W, H), Image.Resampling.LANCZOS)


def render_onboarding_state() -> Image.Image:
    """First-run onboarding transition target."""
    bg = (255, 255, 255)
    surface = (246, 247, 249)
    ink = (17, 18, 20)
    ink2 = (92, 98, 108)
    accent = (37, 99, 235)

    img = Image.new("RGB", (W * SCALE, H * SCALE), bg)
    draw = ImageDraw.Draw(img)
    w, h = W * SCALE, H * SCALE
    cx = w // 2

    paste_app_icon(img, cx, int(h * 0.23), 58 * SCALE, alpha=1.0)
    draw.text((cx, int(h * 0.31)), "欢迎使用 Caelum", fill=ink, font=FONT_BRAND, anchor="mm")
    draw.text((cx, int(h * 0.36)), "选择你的首个 AI 模型或接入本地节点", fill=ink2, font=FONT_NOTE, anchor="mm")

    cards = [
        ("快速开始", "连接 DeepSeek / OpenAI / Gemini 密钥"),
        ("局域网协同", "配对桌面或云端计算节点"),
    ]
    y = int(h * 0.44)
    for idx, (title, sub) in enumerate(cards):
        draw.rounded_rectangle([24 * SCALE, y, w - 24 * SCALE, y + 66 * SCALE], radius=16 * SCALE, fill=surface)
        draw.text((40 * SCALE, y + 22 * SCALE), title, fill=ink, font=FONT_CHAT_INPUT, anchor="lm")
        draw.text((40 * SCALE, y + 44 * SCALE), sub, fill=ink2, font=FONT_CHIP, anchor="lm")
        y += 78 * SCALE

    btn_y = h - 78 * SCALE
    draw.rounded_rectangle([24 * SCALE, btn_y, w - 24 * SCALE, btn_y + 44 * SCALE], radius=22 * SCALE, fill=accent)
    draw.text((cx, btn_y + 22 * SCALE), "继续", fill=(255, 255, 255), font=FONT_CHAT_INPUT, anchor="mm")

    return img.resize((W, H), Image.Resampling.LANCZOS)


def build_gif(filename: str, dark: bool):
    total_frames = 44
    frames = []
    durations = []
    for i in range(total_frames):
        t = i / (total_frames - 1)
        frames.append(render_cold_start_frame(t, dark).convert("P", palette=Image.Palette.ADAPTIVE, colors=128))
        if i == total_frames - 1:
            durations.append(850)
        elif i == 0:
            durations.append(100)
        else:
            durations.append(30)

    out_path = os.path.join(PREVIEWS_DIR, filename)
    frames[0].save(out_path, save_all=True, append_images=frames[1:], duration=durations, loop=0, optimize=True)
    with open(out_path, "rb") as src, open(os.path.join(ARTIFACT_DIR, filename), "wb") as dst:
        dst.write(src.read())
    print(f"GENERATED: {filename} ({os.path.getsize(out_path)} bytes)")


def build_keyframes(filename: str):
    ts = [0.15, 0.40, 0.68, 0.94]
    labels = ["0.15s 星芒凝聚", "0.40s 品牌聚焦", "0.68s 共享元素上移", "0.95s 对话就绪"]
    gap = 14
    cw, ch = 200, 388
    sheet = Image.new("RGB", (len(ts) * cw + (len(ts) + 1) * gap, ch + 48), (244, 246, 250))
    draw = ImageDraw.Draw(sheet)
    lbl_font = ImageFont.truetype(r"C:\Windows\Fonts\msyh.ttc", 13) if os.path.exists(r"C:\Windows\Fonts\msyh.ttc") else ImageFont.load_default()
    for idx, t in enumerate(ts):
        fr = render_cold_start_frame(t, False).resize((cw, ch), Image.Resampling.LANCZOS)
        x = gap + idx * (cw + gap)
        sheet.paste(fr, (x, 12))
        draw.rectangle([x, 12, x + cw, 12 + ch], outline=(218, 222, 230), width=1)
        draw.text((x + cw // 2, 12 + ch + 18), labels[idx], fill=(35, 38, 46), font=lbl_font, anchor="mm")
    for p in [os.path.join(PREVIEWS_DIR, filename), os.path.join(ARTIFACT_DIR, filename)]:
        sheet.save(p)
    print(f"GENERATED: {filename}")


def save_static(img: Image.Image, filename: str):
    for p in [os.path.join(PREVIEWS_DIR, filename), os.path.join(ARTIFACT_DIR, filename)]:
        img.save(p)
    print(f"GENERATED: {filename}")


if __name__ == "__main__":
    build_gif("splash-v5-light.gif", dark=False)
    build_gif("splash-v5-dark.gif", dark=True)
    build_keyframes("splash-v5-keyframes.png")
    save_static(render_loading_state(dark=False), "splash-v5-loading.png")
    save_static(render_onboarding_state(), "splash-v5-onboarding.png")
