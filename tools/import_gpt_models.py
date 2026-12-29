"""Import the supplied generated character sheets into Godot-sized sprite strips."""

from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MODEL_ROOT = Path(r"E:\computerProgram2\JuanGouMustDie\gpt模型图")
NPC_ROOT = MODEL_ROOT / "人类npc模型"
MONSTER_ROOT = MODEL_ROOT / "怪物模型"
PYRAMID_ROOT = MODEL_ROOT / "三角头"
PLAYER_ROOT = MODEL_ROOT / "主角"
ITEM_ROOT = MODEL_ROOT / "道具"
NPC_OUT = ROOT / "art" / "sprites" / "npc"
MONSTER_OUT = ROOT / "art" / "sprites" / "monsters"
PYRAMID_OUT = ROOT / "art" / "sprites" / "pyramid_head"
PORTRAIT_OUT = ROOT / "art" / "portraits"
ICON_OUT = ROOT / "art" / "ui" / "icons"

NPC_SOURCES = {
    "student": "害羞书呆子学生四向走路精灵图-1.png",
    "juan": "圆眼镜书呆子学生精灵 手机看片-6.png",
    "teacher": "像素教师NPC四向行走精灵表-3.png",
    "guard": "夜校保安巡逻像素精灵表-6.png",
}

MONSTER_SOURCES = {
    "skeleton": "红褐骸骨怪物四向行走图.png",
    "zombie": "zombie_walk.png",
    "puppet": "诡异木偶四向行走图.png",
    "minotaur": "重甲牛头人锤战像素精灵表-1.png",
    "grotesque_01": "多眼暗影怪像素图集.png",
    "grotesque_02": "多眼暗影怪物精灵表.png",
    "grotesque_03": "柱状怪物四方向图.png",
    "grotesque_04": "盆骨骨怪物四向行走图.png",
    "grotesque_05": "粉红小怪物四向行走图-1.png",
    "grotesque_06": "紫色多眼触手怪像素精灵-1.png",
    "grotesque_07": "红棘暗影兽四向行走精灵图.png",
    "grotesque_08": "肋骨怪兽四向爬行图.png",
    "grotesque_09": "脑形生物四向运动图.png",
    "grotesque_10": "红黑多眼像素怪-2.png",
    "grotesque_11": "青绿色触手怪物四向行走精灵图-2.png",
}

SLIME_SOURCES = [
    "slime_blue_walk.png",
    "slime_dark_walk.png",
    "slime_green_walk.png",
    "slime_purple_walk.png",
    "slime_red_walk.png",
]
PSEUDO_SOURCE = "伪人.png"
MIMIC_SOURCE = "紫红宝箱怪四向行走图-2.png"
PYRAMID_SOURCE = "三角头四方向图.png"
PLAYER_PORTRAIT_SOURCE = "回望教室的少年-2.png"
MUTATION_STABILIZER_SOURCE = "胸挂式突变稳定器三视图.png"
JUDGE_HAMMER_SOURCES = {
    "short": "断罪钉锤 短 道具素材.png",
    "mid": "断罪钉锤 中 道具素材.png",
    "long": "断罪钉锤 长 道具素材.png",
}


def erase_connected_background(image: Image.Image) -> Image.Image:
    """Remove flat/transparent sheet backgrounds without punching holes in sprites."""
    image = image.convert("RGBA")
    px = image.load()
    w, h = image.size
    seeds = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    backgrounds = [(p[0], p[1], p[2]) for p in seeds if p[3] > 8]
    visited = bytearray(w * h)
    queue: deque[tuple[int, int]] = deque()
    for x in range(w):
        queue.append((x, 0))
        queue.append((x, h - 1))
    for y in range(h):
        queue.append((0, y))
        queue.append((w - 1, y))
    while queue:
        x, y = queue.popleft()
        i = y * w + x
        if visited[i]:
            continue
        visited[i] = 1
        r, g, b, a = px[x, y]
        near_bg = any(
            (r - br) ** 2 + (g - bg) ** 2 + (b - bb) ** 2 <= 24**2
            for br, bg, bb in backgrounds
        )
        if a > 110 and not near_bg:
            continue
        px[x, y] = (0, 0, 0, 0)
        if x:
            queue.append((x - 1, y))
        if x + 1 < w:
            queue.append((x + 1, y))
        if y:
            queue.append((x, y - 1))
        if y + 1 < h:
            queue.append((x, y + 1))
    return image


def clean_cell(image: Image.Image, x: int, y: int, cols: int, rows: int) -> Image.Image:
    w, h = image.size
    x0, x1 = round(x * w / cols), round((x + 1) * w / cols)
    y0, y1 = round(y * h / rows), round((y + 1) * h / rows)
    # Ignore the grid separators and leave a small safety margin around adjacent cells.
    mx, my = max(2, (x1 - x0) // 50), max(2, (y1 - y0) // 50)
    cell = image.crop((x0 + mx, y0 + my, x1 - mx, y1 - my))
    cell = erase_connected_background(cell)
    bbox = cell.getbbox()
    if bbox is None:
        raise ValueError(f"empty cell {x},{y} in {image.size}")
    return cell.crop(bbox)


def frame_to_canvas(frame: Image.Image, size: int = 64, fill: float = 0.92) -> Image.Image:
    max_w, max_h = int(size * 0.86), int(size * fill)
    scale = min(max_w / frame.width, max_h / frame.height)
    w, h = max(1, round(frame.width * scale)), max(1, round(frame.height * scale))
    frame = frame.resize((w, h), Image.Resampling.NEAREST)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.alpha_composite(frame, ((size - w) // 2, size - h - 2))
    return out


def source_strip(
    source: Path,
    output_dir: Path,
    basename: str,
    *,
    grid: tuple[int, int] = (4, 4),
    origin: tuple[int, int] = (0, 0),
    directions: tuple[int, int, int, int] = (0, 1, 2, 3),
    size: int = 64,
) -> None:
    image = Image.open(source).convert("RGBA")
    cols, rows = grid
    strips: list[Image.Image] = []
    for row in directions:
        strip = Image.new("RGBA", (size * 4, size), (0, 0, 0, 0))
        for frame_i in range(4):
            cell = clean_cell(image, origin[0] + frame_i, origin[1] + row, cols, rows)
            strip.alpha_composite(frame_to_canvas(cell, size), (frame_i * size, 0))
        strips.append(strip)
    output_dir.mkdir(parents=True, exist_ok=True)
    for direction, strip in zip(("front", "back", "left", "right"), strips):
        strip.save(output_dir / f"{basename}_walk_{direction}.png")


def make_portraits() -> None:
    # Portraits now live only in this directory; the protagonist image is the first
    # supplied story illustration, cropped to a square around the face and shoulders.
    for path in PORTRAIT_OUT.glob("*.png"):
        path.unlink()
    PORTRAIT_OUT.mkdir(parents=True, exist_ok=True)
    player = Image.open(PLAYER_ROOT / PLAYER_PORTRAIT_SOURCE).convert("RGBA")
    player.crop((220, 30, 820, 630)).resize((512, 512), Image.Resampling.LANCZOS).save(
        PORTRAIT_OUT / "player_gpt_v3.png"
    )
    for role, source_name in NPC_SOURCES.items():
        source = Image.open(NPC_ROOT / source_name).convert("RGBA")
        frame = clean_cell(source, 0, 0, 4, 4)
        frame_to_canvas(frame, 128, 0.95).resize((256, 256), Image.Resampling.NEAREST).save(
            PORTRAIT_OUT / f"{role}_gpt.png"
        )
    pyramid = Image.open(PYRAMID_ROOT / "类三角头怪物立绘.png").convert("RGBA")
    pyramid.thumbnail((640, 800), Image.Resampling.LANCZOS)
    pyramid.save(PORTRAIT_OUT / "pyramid_head.png")
    tyrant = Image.open(ROOT / "art" / "sprites" / "tyrant" / "gpt_v2" / "tyrant_front.png").convert("RGBA")
    tyrant.resize((256, 256), Image.Resampling.NEAREST).save(PORTRAIT_OUT / "tyrant_gpt.png")


def make_mutation_stabilizer_icon() -> None:
    source = Image.open(ITEM_ROOT / MUTATION_STABILIZER_SOURCE).convert("RGBA")
    # The supplied sheet is front / side / three-quarter views in equal columns.
    front = source.crop((0, 0, source.width // 3, source.height))
    bbox = front.getchannel("A").getbbox()
    if bbox is None:
        raise ValueError("mutation stabilizer front view is empty")
    ICON_OUT.mkdir(parents=True, exist_ok=True)
    frame_to_canvas(front.crop(bbox), 64, 0.90).save(ICON_OUT / "mutation_stabilizer.png")


def make_judge_hammer_icons() -> None:
    """Extract the front view from each supplied three-view hammer sheet."""
    ICON_OUT.mkdir(parents=True, exist_ok=True)
    for stage, filename in JUDGE_HAMMER_SOURCES.items():
        source = Image.open(ITEM_ROOT / filename).convert("RGBA")
        front = source.crop((0, 0, source.width // 3, source.height))
        front = erase_connected_background(front)
        bbox = front.getchannel("A").getbbox()
        if bbox is None:
            raise ValueError(f"judge hammer {stage} front view is empty")
        icon = frame_to_canvas(front.crop(bbox), 64, 0.90)
        icon.save(ICON_OUT / f"judge_hammer_{stage}.png")
        if stage == "short":
            icon.save(ICON_OUT / "judge_hammer.png")


def main() -> None:
    if not NPC_ROOT.is_dir() or not MONSTER_ROOT.is_dir():
        raise SystemExit("supplied model folders are missing")
    for path in NPC_OUT.glob("*.png"):
        path.unlink()
    NPC_OUT.mkdir(parents=True, exist_ok=True)
    for role, filename in NPC_SOURCES.items():
        source_strip(NPC_ROOT / filename, NPC_OUT, role)

    # This directory is explicitly being replaced in full; regenerate only supplied art.
    for path in MONSTER_OUT.glob("*.png"):
        path.unlink()
    MONSTER_OUT.mkdir(parents=True, exist_ok=True)
    for role, filename in MONSTER_SOURCES.items():
        source_strip(MONSTER_ROOT / filename, MONSTER_OUT, role)
    for i, filename in enumerate(SLIME_SOURCES, 1):
        # The colored slime sheets are 4 frames by 3 poses: front, back, and side.
        source_strip(
            MONSTER_ROOT / filename,
            MONSTER_OUT,
            f"slime_{i:02d}",
            grid=(4, 3),
            directions=(0, 1, 2, 2),
        )
    source_strip(MONSTER_ROOT / MIMIC_SOURCE, MONSTER_OUT, "mimic_01")
    # The provided impostor atlas is a 2×2 set of 4×4 directional mini-sheets.
    for variant in range(4):
        source_strip(
            MONSTER_ROOT / PSEUDO_SOURCE,
            MONSTER_OUT,
            f"impostor_{variant + 1:02d}",
            grid=(8, 8),
            origin=((variant % 2) * 4, (variant // 2) * 4),
        )

    PYRAMID_OUT.mkdir(parents=True, exist_ok=True)
    source_strip(PYRAMID_ROOT / PYRAMID_SOURCE, PYRAMID_OUT, "pyramid_head", size=96)
    make_portraits()
    make_mutation_stabilizer_icon()
    make_judge_hammer_icons()
    # Remove import sidecars whose source PNGs were intentionally retired above.
    for output_dir in (NPC_OUT, MONSTER_OUT, PYRAMID_OUT, PORTRAIT_OUT):
        for sidecar in output_dir.glob("*.png.import"):
            source_png = Path(str(sidecar)[:-7])
            if not source_png.exists():
                sidecar.unlink()
    print(f"imported NPCs, {len(MONSTER_SOURCES)} monsters, {len(SLIME_SOURCES)} slime colors, 4 impostors and Pyramid Head")


if __name__ == "__main__":
    main()
