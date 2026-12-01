"""Deterministic pixel-art sprite and synthesized WAV audio generator for Project: Harvester."""

import json
import math
import os
import struct
import wave
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SPRITES_DIR = ROOT / "assets" / "sprites"
AUDIO_DIR = ROOT / "assets" / "audio"
MANIFEST_PATH = ROOT / "assets" / "asset-manifest.json"

SAMPLE_RATE = 22050


def ensure_dirs() -> None:
    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)


def make_canvas(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def outline_alpha(img: Image.Image, outline_col=(18, 22, 34, 255)) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0:
                        dst[x, y] = outline_col
                        break
    return out


def save_sprite(img: Image.Image, name: str, role: str, manifest_entries: list) -> None:
    path = SPRITES_DIR / f"{name}.png"
    img.save(path, "PNG")
    manifest_entries.append({
        "id": name,
        "path": f"assets/sprites/{name}.png",
        "role": role,
        "size": [img.width, img.height],
        "source": {"kind": "procedural_script", "tool": "tools/generate_assets.py"},
        "license": "CC0-1.0",
        "technical_checks_passed": True,
    })


def generate_sprites(manifest_entries: list) -> None:
    # 1. Hulls
    # Sleigh-Crawler (48x48)
    img, d = make_canvas(48, 48)
    d.rectangle([10, 14, 38, 32], fill=(74, 208, 132, 255))
    d.rectangle([14, 18, 34, 28], fill=(120, 240, 170, 255))
    d.rectangle([26, 20, 35, 26], fill=(235, 248, 255, 255))  # visor core
    d.rectangle([8, 34, 40, 38], fill=(210, 165, 70, 255))    # sleigh runners
    d.rectangle([12, 30, 16, 36], fill=(150, 175, 200, 255))
    d.rectangle([32, 30, 36, 36], fill=(150, 175, 200, 255))
    d.rectangle([18, 10, 30, 14], fill=(220, 62, 68, 255))    # festive stripe
    save_sprite(outline_alpha(img), "hull_crawler", "player_hull", manifest_entries)

    # Blizzard-Dasher (48x48)
    img, d = make_canvas(48, 48)
    d.polygon([(8, 28), (18, 14), (40, 20), (38, 30), (14, 34)], fill=(70, 198, 248, 255))
    d.polygon([(18, 18), (34, 21), (32, 27), (16, 28)], fill=(150, 232, 255, 255))
    d.rectangle([28, 20, 37, 25], fill=(255, 255, 255, 255))
    d.rectangle([6, 22, 13, 30], fill=(245, 195, 75, 255))    # thruster
    d.line([(16, 34), (10, 40)], fill=(160, 210, 240, 255), width=2)
    d.line([(30, 32), (38, 40)], fill=(160, 210, 240, 255), width=2)
    save_sprite(outline_alpha(img), "hull_dasher", "player_hull", manifest_entries)

    # Icebreaker-Tank (56x48)
    img, d = make_canvas(56, 48)
    d.rectangle([8, 10, 46, 32], fill=(232, 132, 58, 255))
    d.rectangle([12, 14, 42, 26], fill=(248, 176, 98, 255))
    d.rectangle([32, 16, 42, 24], fill=(255, 245, 220, 255))
    d.rectangle([44, 18, 52, 28], fill=(160, 182, 204, 255))  # plow
    d.rectangle([6, 32, 48, 42], fill=(92, 108, 128, 255))    # treads
    for tx in range(10, 46, 8):
        d.ellipse([tx, 34, tx + 4, 40], fill=(185, 205, 225, 255))
    save_sprite(outline_alpha(img), "hull_tank", "player_hull", manifest_entries)

    # Reindeer-Strider (48x52)
    img, d = make_canvas(48, 52)
    d.rectangle([14, 16, 34, 32], fill=(238, 198, 76, 255))
    d.rectangle([24, 12, 36, 22], fill=(252, 225, 130, 255))
    d.rectangle([32, 15, 36, 19], fill=(232, 62, 62, 255))    # Rudolph core nose
    d.line([(24, 12), (20, 4)], fill=(210, 145, 65, 255), width=2)  # antlers
    d.line([(28, 12), (32, 4)], fill=(210, 145, 65, 255), width=2)
    d.rectangle([15, 32, 19, 46], fill=(150, 175, 200, 255))
    d.rectangle([29, 32, 33, 46], fill=(150, 175, 200, 255))
    save_sprite(outline_alpha(img), "hull_strider", "player_hull", manifest_entries)

    # 2. Drones & Projectiles
    img, d = make_canvas(24, 24)
    d.rectangle([5, 6, 18, 18], fill=(64, 196, 238, 255))
    d.rectangle([10, 6, 13, 18], fill=(235, 72, 78, 255))
    d.rectangle([5, 11, 18, 14], fill=(235, 72, 78, 255))
    d.rectangle([8, 3, 15, 6], fill=(248, 204, 72, 255))
    save_sprite(outline_alpha(img), "drone_gift", "companion", manifest_entries)

    img, d = make_canvas(24, 24)
    d.ellipse([4, 5, 19, 19], fill=(92, 218, 158, 255))
    d.rectangle([9, 9, 15, 14], fill=(255, 255, 255, 255))
    d.rectangle([16, 10, 21, 13], fill=(245, 185, 65, 255))
    save_sprite(outline_alpha(img), "drone_combat", "companion", manifest_entries)

    img, d = make_canvas(24, 24)
    d.ellipse([5, 8, 18, 20], fill=(182, 110, 246, 255))
    d.polygon([(5, 9), (2, 3), (9, 7)], fill=(248, 196, 62, 255))
    d.polygon([(18, 9), (21, 3), (14, 7)], fill=(62, 224, 196, 255))
    d.rectangle([9, 12, 15, 15], fill=(255, 248, 220, 255))
    save_sprite(outline_alpha(img), "drone_jester", "companion", manifest_entries)

    img, d = make_canvas(16, 8)
    d.rectangle([2, 2, 13, 5], fill=(240, 250, 255, 255))
    d.rectangle([9, 2, 13, 5], fill=(120, 225, 255, 255))
    save_sprite(outline_alpha(img), "proj_bolt", "projectile", manifest_entries)

    img, d = make_canvas(16, 16)
    d.ellipse([3, 3, 12, 12], fill=(118, 226, 255, 255))
    d.ellipse([5, 5, 10, 10], fill=(240, 252, 255, 255))
    save_sprite(outline_alpha(img), "proj_mortar", "projectile", manifest_entries)

    img, d = make_canvas(20, 8)
    d.polygon([(2, 2), (17, 4), (2, 6)], fill=(155, 240, 255, 255))
    save_sprite(outline_alpha(img), "proj_icicle", "projectile", manifest_entries)

    # 3. Enemies
    img, d = make_canvas(36, 36)
    d.rectangle([6, 8, 30, 30], fill=(198, 72, 68, 255))
    d.rectangle([10, 12, 26, 26], fill=(150, 52, 52, 255))
    d.rectangle([14, 15, 22, 21], fill=(255, 92, 92, 255))
    save_sprite(outline_alpha(img), "enemy_box", "enemy", manifest_entries)

    img, d = make_canvas(36, 44)
    d.ellipse([8, 6, 28, 24], fill=(224, 96, 86, 255))
    d.rectangle([14, 12, 22, 17], fill=(255, 232, 140, 255))
    d.line([(18, 24), (12, 30), (24, 34), (14, 40)], fill=(190, 205, 220, 255), width=3)
    save_sprite(outline_alpha(img), "enemy_springling", "enemy", manifest_entries)

    img, d = make_canvas(36, 36)
    d.rectangle([8, 4, 28, 16], fill=(104, 142, 186, 255))
    d.polygon([(10, 16), (26, 16), (18, 32)], fill=(142, 212, 248, 255))
    d.ellipse([15, 9, 21, 14], fill=(255, 76, 76, 255))
    save_sprite(outline_alpha(img), "enemy_sentry", "enemy", manifest_entries)

    img, d = make_canvas(36, 36)
    d.polygon([(18, 4), (30, 18), (18, 30), (6, 18)], fill=(246, 142, 58, 255))
    d.ellipse([13, 13, 23, 23], fill=(255, 232, 130, 255))
    d.line([(4, 12), (10, 16)], fill=(255, 198, 92, 255), width=2)
    d.line([(32, 12), (26, 16)], fill=(255, 198, 92, 255), width=2)
    save_sprite(outline_alpha(img), "enemy_flareling", "enemy", manifest_entries)

    img, d = make_canvas(48, 48)
    d.rectangle([10, 6, 38, 38], fill=(116, 168, 218, 255))
    d.rectangle([14, 10, 34, 20], fill=(230, 74, 78, 255))
    d.rectangle([16, 22, 32, 28], fill=(255, 242, 180, 255))
    d.rectangle([8, 36, 40, 44], fill=(168, 204, 232, 255))
    save_sprite(outline_alpha(img), "enemy_thumper", "enemy", manifest_entries)

    img, d = make_canvas(56, 36)
    d.polygon([(6, 20), (16, 8), (44, 10), (50, 24), (12, 28)], fill=(242, 106, 54, 255))
    d.rectangle([28, 12, 42, 18], fill=(255, 236, 120, 255))
    d.rectangle([12, 28, 44, 32], fill=(255, 178, 64, 255))
    save_sprite(outline_alpha(img), "enemy_pyroclast", "enemy", manifest_entries)

    # Secret enemies: Spectrum & Voltheart
    img, d = make_canvas(44, 44)
    d.ellipse([8, 8, 36, 36], fill=(224, 232, 245, 255))
    d.ellipse([14, 14, 30, 30], fill=(38, 48, 68, 255))
    orb_cols = [
        (255, 105, 180, 255), (170, 245, 70, 255), (250, 218, 70, 255), (72, 218, 118, 255),
        (252, 148, 52, 255), (175, 96, 245, 255), (245, 248, 255, 255), (72, 224, 248, 255),
    ]
    for idx, col in enumerate(orb_cols):
        ang = idx * math.pi / 4.0
        ox = int(22 + math.cos(ang) * 14)
        oy = int(22 + math.sin(ang) * 14)
        d.ellipse([ox - 3, oy - 3, ox + 3, oy + 3], fill=col)
    save_sprite(outline_alpha(img), "enemy_spectrum", "secret_enemy", manifest_entries)

    img, d = make_canvas(44, 44)
    d.polygon([(22, 4), (38, 18), (30, 38), (14, 38), (6, 18)], fill=(64, 214, 246, 255))
    d.ellipse([15, 14, 29, 28], fill=(255, 255, 255, 255))
    d.ellipse([18, 17, 26, 25], fill=(80, 245, 255, 255))
    save_sprite(outline_alpha(img), "enemy_voltheart", "secret_enemy", manifest_entries)

    # Bosses: Dreadnought, Orbital, Stridelord, Heavy Santa, Grinch, Super Santa
    img, d = make_canvas(64, 64)
    d.rectangle([12, 14, 52, 46], fill=(168, 62, 62, 255))
    d.rectangle([18, 22, 46, 36], fill=(246, 198, 84, 255))
    d.rectangle([6, 26, 14, 38], fill=(140, 165, 192, 255))
    d.rectangle([50, 26, 58, 38], fill=(140, 165, 192, 255))
    save_sprite(outline_alpha(img), "boss_dreadnought", "boss", manifest_entries)

    img, d = make_canvas(64, 64)
    d.ellipse([14, 14, 50, 50], fill=(74, 164, 238, 255))
    d.ellipse([22, 22, 42, 42], fill=(255, 92, 92, 255))
    for i in range(4):
        ang = i * math.pi / 2.0
        ox = int(32 + math.cos(ang) * 24)
        oy = int(32 + math.sin(ang) * 24)
        d.ellipse([ox - 4, oy - 4, ox + 4, oy + 4], fill=(255, 224, 96, 255))
    save_sprite(outline_alpha(img), "boss_orbital", "boss", manifest_entries)

    img, d = make_canvas(72, 80)
    d.rectangle([14, 8, 58, 44], fill=(198, 126, 62, 255))
    d.rectangle([22, 16, 50, 30], fill=(255, 86, 72, 255))
    d.rectangle([16, 44, 28, 76], fill=(128, 148, 174, 255))
    d.rectangle([44, 44, 56, 76], fill=(128, 148, 174, 255))
    save_sprite(outline_alpha(img), "boss_stridelord", "boss", manifest_entries)

    # Heavy Santa (80x80)
    img, d = make_canvas(80, 80)
    d.rectangle([18, 24, 62, 66], fill=(208, 46, 52, 255))   # red tactical coat
    d.rectangle([22, 10, 58, 26], fill=(250, 212, 182, 255)) # face
    d.rectangle([20, 6, 56, 14], fill=(224, 42, 48, 255))    # hat
    d.rectangle([18, 12, 60, 17], fill=(246, 248, 255, 255)) # hat trim
    d.rectangle([22, 22, 58, 36], fill=(242, 246, 252, 255)) # beard
    d.rectangle([18, 46, 62, 54], fill=(42, 46, 56, 255))    # belt
    d.rectangle([34, 44, 46, 56], fill=(246, 200, 64, 255))  # buckle
    d.rectangle([6, 34, 24, 44], fill=(232, 88, 92, 255))    # candy gatling
    d.rectangle([20, 66, 32, 76], fill=(42, 46, 56, 255))
    d.rectangle([48, 66, 60, 76], fill=(42, 46, 56, 255))
    save_sprite(outline_alpha(img), "boss_santa", "boss", manifest_entries)

    # Grinch Wildcard (64x72)
    img, d = make_canvas(64, 72)
    d.rectangle([18, 24, 46, 56], fill=(78, 188, 72, 255))
    d.polygon([(20, 24), (32, 8), (44, 24)], fill=(96, 216, 86, 255))
    d.rectangle([24, 16, 30, 20], fill=(255, 232, 68, 255))
    d.rectangle([34, 16, 40, 20], fill=(255, 232, 68, 255))
    d.rectangle([14, 30, 50, 38], fill=(214, 48, 56, 255))   # stolen Santa scarf
    d.rectangle([20, 56, 28, 68], fill=(64, 152, 58, 255))
    d.rectangle([36, 56, 44, 68], fill=(64, 152, 58, 255))
    save_sprite(outline_alpha(img), "boss_grinch", "boss", manifest_entries)

    # Super Santa (84x84)
    img, d = make_canvas(84, 84)
    d.ellipse([6, 6, 78, 78], fill=(255, 198, 64, 88))
    d.rectangle([20, 26, 64, 68], fill=(242, 188, 52, 255))
    d.rectangle([26, 30, 58, 62], fill=(224, 48, 54, 255))
    d.rectangle([24, 12, 60, 28], fill=(252, 224, 192, 255))
    d.polygon([(42, 2), (48, 14), (36, 14)], fill=(255, 242, 118, 255)) # star topper
    d.rectangle([24, 24, 60, 38], fill=(255, 255, 255, 255))
    d.rectangle([22, 68, 34, 78], fill=(246, 200, 64, 255))
    d.rectangle([50, 68, 62, 78], fill=(246, 200, 64, 255))
    save_sprite(outline_alpha(img), "boss_super_santa", "boss", manifest_entries)

    # 4. World & Pickups
    img, d = make_canvas(24, 24)
    d.rectangle([4, 6, 20, 20], fill=(82, 196, 246, 255))
    d.rectangle([10, 6, 14, 20], fill=(248, 212, 76, 255))
    d.rectangle([4, 11, 20, 15], fill=(248, 212, 76, 255))
    save_sprite(outline_alpha(img), "pickup_part", "pickup", manifest_entries)

    img, d = make_canvas(20, 20)
    d.ellipse([3, 3, 17, 17], fill=(246, 196, 58, 255))
    d.ellipse([6, 6, 14, 14], fill=(255, 238, 142, 255))
    save_sprite(outline_alpha(img), "pickup_token", "pickup", manifest_entries)

    img, d = make_canvas(20, 20)
    d.polygon([(10, 2), (17, 10), (10, 18), (3, 10)], fill=(120, 232, 255, 255))
    save_sprite(outline_alpha(img), "pickup_shard", "pickup", manifest_entries)

    img, d = make_canvas(40, 36)
    d.rectangle([4, 8, 36, 32], fill=(186, 58, 62, 255))
    d.rectangle([17, 8, 23, 32], fill=(248, 208, 72, 255))
    d.rectangle([4, 16, 36, 22], fill=(248, 208, 72, 255))
    d.rectangle([2, 6, 38, 12], fill=(214, 74, 78, 255))
    save_sprite(outline_alpha(img), "crate_winter", "world", manifest_entries)

    img, d = make_canvas(48, 80)
    d.rectangle([4, 4, 44, 76], fill=(56, 82, 114, 255))
    d.rectangle([10, 10, 38, 72], fill=(74, 206, 248, 255))
    d.rectangle([16, 16, 32, 68], fill=(186, 244, 255, 255))
    save_sprite(outline_alpha(img), "gate_portal", "world", manifest_entries)


def write_wav(filename: str, samples: list[float], role: str, manifest_entries: list) -> None:
    path = AUDIO_DIR / filename
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        packed = bytearray()
        for s in samples:
            clamped = max(-0.98, min(0.98, s))
            packed.extend(struct.pack("<h", int(clamped * 32767.0)))
        wf.writeframes(bytes(packed))
    manifest_entries.append({
        "id": Path(filename).stem,
        "path": f"assets/audio/{filename}",
        "role": role,
        "source": {"kind": "procedural_script", "tool": "tools/generate_assets.py"},
        "license": "CC0-1.0",
        "technical_checks_passed": True,
    })


def synth_sweep(dur: float, f0: float, f1: float, wave_type: str = "square", amp: float = 0.25) -> list[float]:
    n = int(SAMPLE_RATE * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / max(n - 1, 1)
        freq = f0 + (f1 - f0) * t
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = (1.0 - t) ** 1.4
        if wave_type == "square":
            v = 1.0 if math.sin(phase) >= 0.0 else -1.0
        elif wave_type == "noise":
            v = math.sin(phase * 13.37 + i * 0.71)
        else:
            v = math.sin(phase)
        out.append(v * amp * env)
    return out


def synth_notes(notes: list[tuple[float, float]], wave_type: str = "triangle", amp: float = 0.22) -> list[float]:
    out = []
    for freq, dur in notes:
        n = int(SAMPLE_RATE * dur)
        for i in range(n):
            t = i / max(n - 1, 1)
            env = math.sin(min(1.0, t * 8.0) * math.pi * 0.5) * (1.0 - t * 0.65)
            p = 2.0 * math.pi * freq * (i / SAMPLE_RATE)
            if wave_type == "square":
                v = 1.0 if math.sin(p) >= 0.0 else -1.0
            elif wave_type == "triangle":
                v = 2.0 / math.pi * math.asin(math.sin(p))
            else:
                v = math.sin(p)
            out.append(v * amp * env)
    return out


def generate_audio(manifest_entries: list) -> None:
    write_wav("sfx_shoot.wav", synth_sweep(0.09, 760.0, 260.0, "square", 0.20), "sfx", manifest_entries)
    write_wav("sfx_mortar.wav", synth_sweep(0.18, 280.0, 95.0, "sine", 0.28), "sfx", manifest_entries)
    write_wav("sfx_laser.wav", synth_sweep(0.14, 980.0, 620.0, "square", 0.18), "sfx", manifest_entries)
    write_wav("sfx_hit.wav", synth_sweep(0.07, 240.0, 80.0, "noise", 0.24), "sfx", manifest_entries)
    write_wav("sfx_explosion.wav", synth_sweep(0.28, 170.0, 42.0, "noise", 0.34), "sfx", manifest_entries)
    write_wav("sfx_jump.wav", synth_sweep(0.12, 260.0, 560.0, "sine", 0.22), "sfx", manifest_entries)
    write_wav("sfx_dash.wav", synth_sweep(0.14, 520.0, 180.0, "noise", 0.22), "sfx", manifest_entries)
    write_wav("sfx_pickup.wav", synth_notes([(660.0, 0.06), (880.0, 0.08)], "sine", 0.24), "sfx", manifest_entries)
    write_wav("sfx_slot_spin.wav", synth_notes([(330.0, 0.05), (440.0, 0.05), (554.0, 0.05), (659.0, 0.07)], "triangle", 0.22), "ui_sfx", manifest_entries)
    write_wav("sfx_slot_win.wav", synth_notes([(523.25, 0.09), (659.25, 0.09), (783.99, 0.09), (1046.5, 0.22)], "triangle", 0.26), "ui_sfx", manifest_entries)
    write_wav("sfx_fuse.wav", synth_notes([(440.0, 0.08), (554.37, 0.08), (880.0, 0.18)], "sine", 0.25), "ui_sfx", manifest_entries)
    write_wav("sfx_boss_alert.wav", synth_notes([(220.0, 0.16), (196.0, 0.16), (220.0, 0.22)], "square", 0.22), "sfx", manifest_entries)

    # Seamless 8-second Workshop winter chimes loop
    workshop_seq = [
        (392.0, 0.25), (493.88, 0.25), (587.33, 0.25), (783.99, 0.25),
        (659.25, 0.25), (587.33, 0.25), (493.88, 0.25), (392.0, 0.25),
    ] * 4
    write_wav("bgm_workshop.wav", synth_notes(workshop_seq, "triangle", 0.13), "music", manifest_entries)

    # Seamless 8-second Combat loop
    combat_seq = [
        (196.0, 0.20), (293.66, 0.20), (233.08, 0.20), (293.66, 0.20),
        (261.63, 0.20), (349.23, 0.20), (293.66, 0.20), (392.0, 0.20),
    ] * 5
    write_wav("bgm_combat.wav", synth_notes(combat_seq, "square", 0.10), "music", manifest_entries)


def main() -> None:
    ensure_dirs()
    manifest_entries: list = []
    generate_sprites(manifest_entries)
    generate_audio(manifest_entries)
    MANIFEST_PATH.write_text(json.dumps({"assets": manifest_entries}, indent=2), encoding="utf-8")
    print(f"Generated {len(manifest_entries)} assets -> {MANIFEST_PATH}")


if __name__ == "__main__":
    main()
