import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
PREVIEWS_DIR = os.path.join(OUT_DIR, "previews")
ARTIFACT_DIR = r"C:\Users\LiJinyang\.gemini\antigravity\brain\b30b5482-28d3-4d9e-bdb2-373964568ce7"
os.makedirs(PREVIEWS_DIR, exist_ok=True)

W, H = 360, 700
SCALE = 3  # 3x supersampling for ultra-crisp edges & typography


def ease_out_cubic(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1.0 - pow(1.0 - t, 3)


def ease_in_out_cubic(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 4 * t * t * t if t < 0.5 else 1 - pow(-2 * t + 2, 3) / 2


def blend(c1, c2, alpha: float):
    a = max(0.0, min(1.0, alpha))
    return tuple(int(c1[i] * (1 - a) + c2[i] * a) for i in range(3))


def load_latin_font(size: int, weight: str = "semibold"):
    candidates = {
        "semibold": [r"C:\Windows\Fonts\seguisb.ttf", r"C:\Windows\Fonts\segoeuib.ttf", r"C:\Windows\Fonts\arialbd.ttf"],
        "regular": [r"C:\Windows\Fonts\segoeui.ttf", r"C:\Windows\Fonts\arial.ttf"],
        "serif": [r"C:\Windows\Fonts\georgia.ttf", r"C:\Windows\Fonts\seguisb.ttf"],
    }[weight]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size * SCALE)
            except Exception:
                pass
    return ImageFont.load_default()


def load_cjk_font(size: int, bold: bool = False):
    candidates = [
        r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\seguisb.ttf" if bold else r"C:\Windows\Fonts\segoeui.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size * SCALE)
            except Exception:
                pass
    return ImageFont.load_default()


FONT_BRAND = load_latin_font(26, "semibold")
FONT_TOP_BRAND = load_latin_font(14, "semibold")
FONT_CHAT_H1 = load_cjk_font(19, bold=True)
FONT_CHAT_SUB = load_cjk_font(12, bold=False)
FONT_CHAT_INPUT = load_cjk_font(13, bold=False)
FONT_CHIP = load_latin_font(11, "regular")
FONT_NOTE = load_cjk_font(12, bold=False)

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
    inset = 4
    cropped = raw.crop((min_x + inset, min_y + inset, max_x - inset, max_y - inset))
    side = min(cropped.size)
    # Supersampled smooth mask
    hi = side * 2
    cropped_hi = cropped.resize((hi, hi), Image.Resampling.LANCZOS)
    mask = Image.new("L", (hi, hi), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rounded_rectangle([0, 0, hi - 1, hi - 1], radius=int(hi * 0.23), fill=255)
    cropped_hi.putalpha(mask)
    final_icon = cropped_hi.resize((512, 512), Image.Resampling.LANCZOS)
    final_icon.save(ICON_PNG_OUT)
    return final_icon


APP_ICON_SRC = _extract_squircle_icon(ICON_SRC_JPG)


def draw_tracked_text(draw: ImageDraw.ImageDraw, cx: float, cy: float, text: str, font, fill, tracking: float = 0.0):
    if tracking <= 0.01:
        draw.text((cx, cy), text, fill=fill, font=font, anchor="mm")
        return
    widths = [draw.textlength(ch, font=font) for ch in text]
    total_w = sum(widths) + tracking * (len(text) - 1)
    x = cx - total_w / 2
    for idx, ch in enumerate(text):
        draw.text((x + widths[idx] / 2, cy), ch, fill=fill, font=font, anchor="mm")
        x += widths[idx] + tracking


def draw_radial_sunburst(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float, color, angle_deg: float = 0.0):
    """Draws the clean 11-ray Claude/Caelum sunburst without the outer box for the chat welcome hero."""
    rays = 11
    rot = math.radians(angle_deg)
    # Subtle organic ray length ratios matching the user's icon
    ratios = [1.0, 0.78, 0.94, 0.74, 0.96, 0.80, 0.98, 0.72, 0.95, 0.82, 0.92]
    for i in range(rays):
        a = rot + (2 * math.pi * i / rays)
        length = r * ratios[i]
        width = max(1.5, r * 0.16)
        x2 = cx + math.cos(a) * length
        y2 = cy + math.sin(a) * length
        draw.line([(cx, cy), (x2, y2)], fill=color, width=int(round(width)))
    core_r = r * 0.34
    draw.ellipse([cx - core_r, cy - core_r, cx + core_r, cy + core_r], fill=color)


def paste_app_icon_with_shadow(canvas: Image.Image, cx: float, cy: float, size: float, alpha: float = 1.0, dark: bool = False):
    if alpha <= 0.01 or size < 2:
        return
    s = max(2, int(round(size)))
    # Soft ambient shadow
    pad = int(s * 0.35)
    sh_canvas = Image.new("RGBA", (s + pad * 2, s + pad * 2), (0, 0, 0, 0))
    sh_draw = ImageDraw.Draw(sh_canvas)
    sh_col = (217, 107, 75, int(68 * alpha)) if dark else (180, 75, 45, int(44 * alpha))
    sh_draw.rounded_rectangle(
        [pad, pad + int(s * 0.06), pad + s, pad + s + int(s * 0.06)],
        radius=int(s * 0.23),
        fill=sh_col,
    )
    sh_canvas = sh_canvas.filter(ImageFilter.GaussianBlur(radius=max(2, int(s * 0.14))))
    canvas.paste(sh_canvas, (int(round(cx - s / 2 - pad)), int(round(cy - s / 2 - pad))), sh_canvas)

    icon = APP_ICON_SRC.resize((s, s), Image.Resampling.LANCZOS)
    if alpha < 0.999:
        r, g, b, a = icon.split()
        a = a.point(lambda p: int(p * alpha))
        icon = Image.merge("RGBA", (r, g, b, a))
    canvas.paste(icon, (int(round(cx - s / 2)), int(round(cy - s / 2))), icon)


def draw_chat_chrome(draw: ImageDraw.ImageDraw, bg, dark: bool, reveal_t: float):
    if reveal_t <= 0.01:
        return
    surface = (30, 31, 35) if dark else (246, 247, 249)
    border = (46, 47, 52) if dark else (228, 231, 236)
    ink = (238, 239, 242) if dark else (17, 18, 20)
    ink2 = (156, 160, 168) if dark else (112, 118, 128)
    accent = (230, 126, 94) if dark else (217, 107, 75)

    w, h = W * SCALE, H * SCALE
    slide_y = int((1.0 - ease_out_cubic(reveal_t)) * 14 * SCALE)

    # Top bar
    top_y = 26 * SCALE
    for i in range(3):
        ly = top_y + i * 5.5 * SCALE
        draw.rounded_rectangle(
            [20 * SCALE, ly, 36 * SCALE, ly + 1.8 * SCALE],
            radius=1 * SCALE,
            fill=blend(bg, ink2, reveal_t),
        )
    draw_tracked_text(draw, w // 2, top_y + 5.5 * SCALE, "Caelum", FONT_TOP_BRAND, blend(bg, ink, reveal_t), tracking=0.6 * SCALE)

    # Welcome sunburst + greeting
    hero_y = int(h * 0.41) + slide_y
    draw_radial_sunburst(draw, w // 2, hero_y - 38 * SCALE, 19 * SCALE, blend(bg, accent, reveal_t))
    draw.text((w // 2, hero_y), "有什么可以帮你的？", fill=blend(bg, ink, reveal_t), font=FONT_CHAT_H1, anchor="mm")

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
    draw.text((30 * SCALE, comp_y1 + 22 * SCALE), "向 Caelum 提问", fill=blend(bg, ink2, reveal_t), font=FONT_CHAT_INPUT, anchor="lm")
    plus_x, plus_y = 34 * SCALE, comp_y2 - 22 * SCALE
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
    Refined Claude-inspired Launch Experience:
      0.00 - 0.28: App Icon gently scales up (0.86 -> 1.0) with soft terracotta ambient shadow
      0.16 - 0.45: Tracked 'Caelum' wordmark softly rises below with generous breathing room
      0.52 - 0.72: Splash layer (Icon + Wordmark) gently scales slightly & fades out cleanly
      0.66 - 0.92: Chat UI (with terracotta sunburst) smoothly rises & fades in
    """
    bg = (20, 21, 24) if dark else (255, 255, 255)
    ink = (238, 239, 242) if dark else (22, 24, 28)

    img = Image.new("RGBA", (W * SCALE, H * SCALE), bg + (255,))
    draw = ImageDraw.Draw(img)
    w, h = W * SCALE, H * SCALE
    cx, cy = w // 2, int(h * 0.43)

    if t < 0.52:
        splash_out = 0.0
        reveal_t = 0.0
    else:
        splash_out = ease_in_out_cubic(min(1.0, (t - 0.52) / 0.20))
        reveal_t = ease_out_cubic(max(0.0, min(1.0, (t - 0.64) / 0.26)))

    # Chat layer underneath
    if reveal_t > 0.01:
        draw_chat_chrome(draw, bg, dark, reveal_t)

    # Splash layer
    splash_alpha = 1.0 - splash_out
    if splash_alpha > 0.01:
        in_p = ease_out_cubic(min(1.0, t / 0.28))
        icon_alpha = min(1.0, t / 0.16) * splash_alpha
        icon_size = (60 + 10 * in_p + 6 * splash_out) * SCALE
        icon_y = cy - int(splash_out * 8 * SCALE)
        paste_app_icon_with_shadow(img, cx, icon_y, icon_size, alpha=icon_alpha, dark=dark)

        if t >= 0.14:
            wt = ease_out_cubic(min(1.0, (t - 0.14) / 0.24))
            word_a = wt * splash_alpha
            word_y = cy + 62 * SCALE + int((1.0 - wt) * 8 * SCALE) - int(splash_out * 6 * SCALE)
            draw_tracked_text(draw, cx, word_y, "Caelum", FONT_BRAND, blend(bg, ink, word_a), tracking=1.4 * SCALE)

    return img.convert("RGB").resize((W, H), Image.Resampling.LANCZOS)


def render_loading_state(dark: bool = False) -> Image.Image:
    bg = (20, 21, 24) if dark else (255, 255, 255)
    ink = (238, 239, 242) if dark else (22, 24, 28)
    ink2 = (156, 160, 168) if dark else (130, 136, 146)
    accent = (230, 126, 94) if dark else (217, 107, 75)
    track = (42, 43, 48) if dark else (234, 236, 240)

    img = Image.new("RGBA", (W * SCALE, H * SCALE), bg + (255,))
    draw = ImageDraw.Draw(img)
    w, h = W * SCALE, H * SCALE
    cx, cy = w // 2, int(h * 0.43)

    paste_app_icon_with_shadow(img, cx, cy, 70 * SCALE, alpha=1.0, dark=dark)
    draw_tracked_text(draw, cx, cy + 62 * SCALE, "Caelum", FONT_BRAND, ink, tracking=1.4 * SCALE)

    bar_w = 96 * SCALE
    bar_y = h - 72 * SCALE
    draw.rounded_rectangle([cx - bar_w // 2, bar_y, cx + bar_w // 2, bar_y + 2.5 * SCALE], radius=2 * SCALE, fill=track)
    draw.rounded_rectangle([cx - bar_w // 2, bar_y, cx + 8 * SCALE, bar_y + 2.5 * SCALE], radius=2 * SCALE, fill=accent)
    draw.text((cx, bar_y + 18 * SCALE), "正在准备个人工作区…", fill=ink2, font=FONT_NOTE, anchor="mm")
    return img.convert("RGB").resize((W, H), Image.Resampling.LANCZOS)


def render_onboarding_state() -> Image.Image:
    bg = (255, 255, 255)
    surface = (246, 247, 249)
    ink = (22, 24, 28)
    ink2 = (96, 102, 112)
    accent = (217, 107, 75)

    img = Image.new("RGBA", (W * SCALE, H * SCALE), bg + (255,))
    draw = ImageDraw.Draw(img)
    w, h = W * SCALE, H * SCALE
    cx = w // 2

    paste_app_icon_with_shadow(img, cx, int(h * 0.21), 58 * SCALE, alpha=1.0, dark=False)
    draw.text((cx, int(h * 0.30)), "欢迎使用 Caelum", fill=ink, font=FONT_CHAT_H1, anchor="mm")
    draw.text((cx, int(h * 0.35)), "选择你的首个 AI 模型或接入本地节点", fill=ink2, font=FONT_NOTE, anchor="mm")

    cards = [
        ("快速开始", "连接 DeepSeek / OpenAI / Gemini 密钥"),
        ("局域网协同", "配对桌面或云端计算节点"),
    ]
    y = int(h * 0.43)
    for title, sub in cards:
        draw.rounded_rectangle([24 * SCALE, y, w - 24 * SCALE, y + 66 * SCALE], radius=16 * SCALE, fill=surface)
        draw.text((40 * SCALE, y + 22 * SCALE), title, fill=ink, font=FONT_CHAT_INPUT, anchor="lm")
        draw.text((40 * SCALE, y + 44 * SCALE), sub, fill=ink2, font=FONT_NOTE, anchor="lm")
        y += 78 * SCALE

    btn_y = h - 78 * SCALE
    draw.rounded_rectangle([24 * SCALE, btn_y, w - 24 * SCALE, btn_y + 44 * SCALE], radius=22 * SCALE, fill=accent)
    draw.text((cx, btn_y + 22 * SCALE), "继续", fill=(255, 255, 255), font=FONT_CHAT_INPUT, anchor="mm")
    return img.convert("RGB").resize((W, H), Image.Resampling.LANCZOS)


def build_gif(filename: str, dark: bool):
    total_frames = 44
    frames = []
    durations = []
    for i in range(total_frames):
        t = i / (total_frames - 1)
        frames.append(render_cold_start_frame(t, dark).convert("P", palette=Image.Palette.ADAPTIVE, colors=128))
        durations.append(850 if i == total_frames - 1 else (100 if i == 0 else 30))

    out_path = os.path.join(PREVIEWS_DIR, filename)
    frames[0].save(out_path, save_all=True, append_images=frames[1:], duration=durations, loop=0, optimize=True)
    with open(out_path, "rb") as src, open(os.path.join(ARTIFACT_DIR, filename), "wb") as dst:
        dst.write(src.read())
    print(f"GENERATED: {filename} ({os.path.getsize(out_path)} bytes)")


def build_keyframes(filename: str):
    ts = [0.18, 0.44, 0.66, 0.94]
    labels = ["0.18s 图标浮现", "0.45s Caelum 字标", "0.70s 柔和淡出", "0.95s 对话就绪"]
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
    build_gif("splash-v6-light.gif", dark=False)
    build_gif("splash-v6-dark.gif", dark=True)
    build_keyframes("splash-v6-keyframes.png")
    save_static(render_loading_state(dark=False), "splash-v6-loading.png")
    save_static(render_onboarding_state(), "splash-v6-onboarding.png")
