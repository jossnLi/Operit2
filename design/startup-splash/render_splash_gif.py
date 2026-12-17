import math
import os
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
PREVIEWS_DIR = os.path.join(OUT_DIR, "previews")
ARTIFACT_DIR = r"C:\Users\LiJinyang\.gemini\antigravity\brain\b30b5482-28d3-4d9e-bdb2-373964568ce7"
os.makedirs(PREVIEWS_DIR, exist_ok=True)

W, H = 360, 700
SCALE = 2  # 2x supersampling for crisp anti-aliasing


def ease_out_cubic(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1.0 - pow(1.0 - t, 3)


def ease_out_back(t: float) -> float:
    t = max(0.0, min(1.0, t))
    c1 = 1.70158
    c3 = c1 + 1.0
    return 1.0 + c3 * pow(t - 1.0, 3) + c1 * pow(t - 1.0, 2)


def ease_in_out(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 3 * t * t - 2 * t * t * t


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


FONT_TITLE = load_font(23, bold=True)
FONT_SUB = load_font(12, bold=False)
FONT_CHAT_H1 = load_font(18, bold=True)
FONT_CHAT_INPUT = load_font(13, bold=False)
FONT_CHAT_CHIP = load_font(11, bold=False)


def draw_sparkle(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float, color, angle_deg: float = 0.0):
    """Draw a smooth 4-point AI star (Operit / Gemini style) using polygon + quadratic curves."""
    pts = []
    steps = 48
    rad_rot = math.radians(angle_deg)
    for i in range(steps):
        theta = 2 * math.pi * i / steps
        # Superellipse / astroid-like smooth 4-point star
        c = abs(math.cos(theta))
        s = abs(math.sin(theta))
        # exponent 0.62 gives a plump, modern rounded 4-point star
        denom = pow(c, 0.62) + pow(s, 0.62)
        rad = r / max(denom, 1e-4)
        # Normalize so tips reach r
        x0 = rad * math.cos(theta)
        y0 = rad * math.sin(theta)
        xr = x0 * math.cos(rad_rot) - y0 * math.sin(rad_rot)
        yr = x0 * math.sin(rad_rot) + y0 * math.cos(rad_rot)
        pts.append((cx + xr, cy + yr))
    draw.polygon(pts, fill=color)


def draw_main_chat_ui(img: Image.Image, dark: bool, reveal_t: float):
    """Draws the simplified Operit2 main chat screen behind/during reveal."""
    draw = ImageDraw.Draw(img)
    bg = (22, 22, 22) if dark else (255, 255, 255)
    surface = (32, 32, 35) if dark else (246, 247, 249)
    border = (46, 47, 52) if dark else (229, 231, 235)
    ink = (236, 236, 236) if dark else (17, 18, 20)
    ink2 = (160, 161, 167) if dark else (110, 115, 125)
    accent = (96, 165, 250) if dark else (37, 99, 235)

    w, h = W * SCALE, H * SCALE
    slide_y = int((1.0 - ease_out_cubic(reveal_t)) * 18 * SCALE)

    # Top bar
    top_y = 26 * SCALE
    for i in range(3):
        ly = top_y + i * 6 * SCALE
        draw.rounded_rectangle(
            [20 * SCALE, ly, 38 * SCALE, ly + 2 * SCALE],
            radius=1 * SCALE,
            fill=blend(bg, ink2, reveal_t),
        )
    draw.text((w // 2, top_y + 6 * SCALE), "Operit", fill=blend(bg, ink, reveal_t), font=FONT_SUB, anchor="mm")

    # Center welcome greeting
    cy = int(h * 0.43) + slide_y
    draw_sparkle(draw, w // 2, cy - 36 * SCALE, 18 * SCALE, blend(bg, accent, reveal_t))
    draw.text((w // 2, cy), "有什么可以帮你的？", fill=blend(bg, ink, reveal_t), font=FONT_CHAT_H1, anchor="mm")

    # Bottom composer box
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
        "向 Operit 提问",
        fill=blend(bg, ink2, reveal_t),
        font=FONT_CHAT_INPUT,
        anchor="lm",
    )
    # '+' button and model pill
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
    draw.text(
        ((pill_x1 + pill_x2) // 2, plus_y),
        "deepseek-v4",
        fill=blend(bg, ink2, reveal_t),
        font=FONT_CHAT_CHIP,
        anchor="mm",
    )
    # Send circle
    send_x = w - 36 * SCALE
    draw.ellipse(
        [send_x - 13 * SCALE, plus_y - 13 * SCALE, send_x + 13 * SCALE, plus_y + 13 * SCALE],
        fill=blend(bg, ink, reveal_t),
    )


def render_frame(t: float, dark: bool) -> Image.Image:
    """
    t in [0.0, 1.0] across 1.8s cycle:
      0.00 - 0.28: Icon scale-in & subtle glow ring
      0.22 - 0.50: 'Operit' wordmark & subtitle rise-fade
      0.50 - 0.68: Calm hold / subtle pulse
      0.68 - 0.92: Seamless crossfade & scale dissolve into Main Chat UI
      0.92 - 1.00: Hold Main Chat UI
    """
    bg = (22, 22, 22) if dark else (255, 255, 255)
    ink = (236, 236, 236) if dark else (17, 18, 20)
    ink2 = (145, 150, 158) if dark else (120, 126, 136)
    accent = (96, 165, 250) if dark else (37, 99, 235)
    glow = (36, 56, 88) if dark else (225, 235, 254)

    img = Image.new("RGB", (W * SCALE, H * SCALE), bg)
    draw = ImageDraw.Draw(img)
    w, h = W * SCALE, H * SCALE
    cx, cy = w // 2, int(h * 0.44)

    if t < 0.62:
        splash_alpha = 1.0
        reveal_t = 0.0
    elif t < 0.78:
        splash_alpha = 1.0 - ease_in_out((t - 0.62) / 0.16)
        reveal_t = ease_out_cubic(max(0.0, (t - 0.72) / 0.22))
    else:
        splash_alpha = 0.0
        reveal_t = ease_out_cubic(min(1.0, (t - 0.72) / 0.22))

    if reveal_t > 0.01:
        draw_main_chat_ui(img, dark, reveal_t)

    if splash_alpha > 0.02:
        # Stage 1: Icon pop & ring pulse
        p_icon = ease_out_back(min(1.0, t / 0.28))
        icon_alpha = min(1.0, t / 0.14) * splash_alpha
        dissolve_scale = 1.0 + (1.0 - splash_alpha) * 0.12
        icon_r = 32 * SCALE * (0.68 + 0.32 * p_icon) * dissolve_scale
        rot = -10.0 * (1.0 - ease_out_cubic(min(1.0, t / 0.32)))

        # Expanding halo ring during 0.08 - 0.45
        if 0.06 <= t <= 0.55:
            ring_p = ease_out_cubic((t - 0.06) / 0.49)
            ring_r = (30 + 36 * ring_p) * SCALE
            ring_a = (1.0 - ring_p) * 0.75 * splash_alpha
            ring_col = blend(bg, glow, ring_a)
            draw.ellipse(
                [cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r],
                outline=ring_col,
                width=max(1, int(2.5 * SCALE * (1 - ring_p * 0.6))),
            )

        # Rounded squircle badge behind star
        badge_r = 34 * SCALE * (0.75 + 0.25 * p_icon) * dissolve_scale
        badge_col = blend(bg, (30, 38, 54) if dark else (239, 244, 255), icon_alpha)
        draw.rounded_rectangle(
            [cx - badge_r, cy - badge_r, cx + badge_r, cy + badge_r],
            radius=int(20 * SCALE * dissolve_scale),
            fill=badge_col,
        )

        # Star icon
        star_col = blend(bg, accent, icon_alpha)
        draw_sparkle(draw, cx, cy, icon_r * 0.62, star_col, angle_deg=rot)

        # Stage 2: Wordmark & tagline
        if t >= 0.20:
            wt = ease_out_cubic((t - 0.20) / 0.24)
            w_alpha = wt * splash_alpha
            w_y = cy + 56 * SCALE + int((1.0 - wt) * 10 * SCALE)
            draw.text((cx, w_y), "Operit", fill=blend(bg, ink, w_alpha), font=FONT_TITLE, anchor="mm")

            st = ease_out_cubic(max(0.0, (t - 0.28) / 0.24))
            s_alpha = st * splash_alpha
            s_y = w_y + 24 * SCALE + int((1.0 - st) * 6 * SCALE)
            draw.text((cx, s_y), "跨平台个人 AI 助手", fill=blend(bg, ink2, s_alpha), font=FONT_SUB, anchor="mm")

    return img.resize((W, H), Image.Resampling.LANCZOS)


def build_gif(filename: str, dark: bool):
    total_frames = 48
    frames = []
    durations = []
    for i in range(total_frames):
        t = i / (total_frames - 1)
        frames.append(render_frame(t, dark).convert("P", palette=Image.Palette.ADAPTIVE, colors=128))
        # Pause slightly longer at start and end of loop
        if i == total_frames - 1:
            durations.append(750)
        elif i == 0:
            durations.append(120)
        else:
            durations.append(36)

    out_path = os.path.join(PREVIEWS_DIR, filename)
    frames[0].save(
        out_path,
        save_all=True,
        append_images=frames[1:],
        duration=durations,
        loop=0,
        optimize=True,
    )
    art_path = os.path.join(ARTIFACT_DIR, filename)
    with open(out_path, "rb") as src, open(art_path, "wb") as dst:
        dst.write(src.read())
    print(f"GENERATED: {filename} ({os.path.getsize(out_path)} bytes)")


def build_keyframes_strip(filename: str, dark: bool = False):
    ts = [0.12, 0.42, 0.78, 0.96]
    labels = ["0.2s 光晕汇聚", "0.7s 品牌呈现", "1.3s 无缝揭示", "1.5s 进入对话"]
    gap = 14
    card_w, card_h = 200, 388
    canvas_w = len(ts) * card_w + (len(ts) + 1) * gap
    canvas_h = card_h + 48
    bg = (22, 22, 22) if dark else (244, 246, 250)
    txt = (230, 230, 230) if dark else (40, 44, 52)
    sheet = Image.new("RGB", (canvas_w, canvas_h), bg)
    draw = ImageDraw.Draw(sheet)
    lbl_font = load_font(12, bold=True)
    # load_font scales by SCALE, let's load unscaled 13px
    for path in [r"C:\Windows\Fonts\msyh.ttc", r"C:\Windows\Fonts\segoeui.ttf"]:
        if os.path.exists(path):
            lbl_font = ImageFont.truetype(path, 13)
            break

    for idx, t in enumerate(ts):
        fr = render_frame(t, dark).resize((card_w, card_h), Image.Resampling.LANCZOS)
        x = gap + idx * (card_w + gap)
        sheet.paste(fr, (x, 12))
        draw.rectangle([x, 12, x + card_w, 12 + card_h], outline=(215, 220, 228), width=1)
        draw.text((x + card_w // 2, 12 + card_h + 18), labels[idx], fill=txt, font=lbl_font, anchor="mm")

    out_path = os.path.join(PREVIEWS_DIR, filename)
    sheet.save(out_path)
    art_path = os.path.join(ARTIFACT_DIR, filename)
    sheet.save(art_path)
    print(f"GENERATED: {filename}")


if __name__ == "__main__":
    build_gif("splash-light.gif", dark=False)
    build_gif("splash-dark.gif", dark=True)
    build_keyframes_strip("splash-keyframes.png", dark=False)
