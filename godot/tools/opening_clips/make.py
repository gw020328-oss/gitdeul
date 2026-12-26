#!/usr/bin/env python3
"""오프닝 넷째 컷의 영상 셋(ui/opening/clips/*.ogv)을 만듦(GD-46). 고도만 씀. 창은 숨겨서 뜸(run_window.py).

  python3 godot/tools/opening_clips/make.py look  stream [forest coast] [--dist=6 ...] --tmp=<폴더>   엿보기: 12프레임마다 한 장, <폴더>/<이름>.jpg
  python3 godot/tools/opening_clips/make.py shoot stream ... --tmp=<폴더>      프레임을 <폴더>/<이름>/ 에 png 로
  python3 godot/tools/opening_clips/make.py pack  stream ... --tmp=<폴더> [--quality=0.5]   그 png 를 ogv 로 묶어 ui/opening/clips 에 둠

ogv(Theora)는 고도가 폰에서도 스스로 트는 하나뿐인 형식이고, 고도의 영상 쓰기(--write-movie)가 바로 냄. 소리는 넣지 않음(빈 소리 줄이 들어감).
"""
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent))
import run_window  # noqa: E402

PROJECT = HERE.parents[1]
OUT = PROJECT / "ui/opening/clips"
W, H, FPS = 1280, 720, 30
# 고른 숫자(reel.gd 의 --이름)
CLIPS = {
    # 버들과 꽃나무와 하늘이 함께 드는 자리. 게임의 때는 수달이 나오는 때(0.66) 그대로 두고, 빛만 봄날 낮(0.45)으로
    "stream": {"ang": "45", "dist": "3.6", "eye": "0.6", "up": "0.9", "fov": "54", "light": "0.45", "wait": "1.8"},
    # 숲지붕까지 드는 넓은 화각, 여름 한낮의 빛(0.5). 활공을 1.7배 천천히(짧은 컷에서 몸이 보이게). 앞 장면이 다 걷힌 뒤에 뜀
    "forest": {"go": "0.55", "slow": "1.7", "rate": "1.6", "fov": "42", "up": "0.3", "push": "0.3", "light": "0.5", "shafts": "4"},
    # 물높이는 물이 바위 밑까지 든 때(0.4), 빛은 해 질 녘(0.74). 이어지는 새벽 들녘의 빛과 가까움
    # 바위 모형은 큰 돌 뒤에 작은 돌이 하나 더 있어 꼬리처럼 삐져나옴. 큰 돌에 가리는 각(17도)에서 찍음
    "coast": {"light": "0.74", "fov": "18", "sink": "0.4", "ang": "17"},
}
# 화질(0~1). 셋을 합쳐 8MB 아래. 잎과 풀이 많은 둘을 더 높게 둠(원본과 견준 값이 낮아서)
QUALITY = {"stream": "0.55", "forest": "0.55", "coast": "0.5"}


def godot(job, size, extra, before=(), timeout=240):
    code, out = run_window.run(["--path", str(PROJECT), "--audio-driver", "Dummy", "--resolution", "%dx%d" % size, "--fixed-fps", str(FPS), *before,
                                "--script", "res://tools/opening_clips/film.gd", "--", "--job=" + job] + extra, timeout)
    print("\n".join(l for l in out.splitlines() if l.strip() and not l.startswith(("Godot Engine", "Metal ", "Vulkan "))))
    return code


def fresh(d):
    shutil.rmtree(d, ignore_errors=True)
    d.mkdir(parents=True)
    return d


def shoot(name, tmp, opts, every=1):
    d = fresh(tmp / (name + ("_look" if every > 1 else "")))
    o = {**CLIPS[name], **opts}
    code = godot("shoot", (1920, 1080), ["--clip=" + name, "--dir=" + str(d), "--every=%d" % every] + ["--%s=%s" % kv for kv in o.items()])
    if every > 1:
        from PIL import Image
        ims = sorted(d.glob("*.png"))
        sheet = Image.new("RGB", (4 * 560, -(-len(ims) // 4) * 315 or 1))
        for i, p in enumerate(ims):
            sheet.paste(Image.open(p).resize((560, 315)), (i % 4 * 560, i // 4 * 315))
        sheet.save(tmp / (name + opts.get("tag", "") + ".jpg"), quality=88)
        shutil.rmtree(d)
    return code


def pack(name, tmp, quality):
    OUT.mkdir(exist_ok=True)
    # 화질은 프로젝트 설정으로만 정해져서, 이 실행에만 덮는 설정 파일을 잠깐 두었다가 지움
    over = PROJECT / "override.cfg"
    if over.exists():
        sys.exit("override.cfg 가 이미 있음")
    over.write_text('[editor]\nmovie_writer/video_quality=%s\nmovie_writer/ogv/encoding_speed=1\nmovie_writer/ogv/keyframe_interval=30\nmovie_writer/mix_rate=22050\n' % quality)
    try:
        out = OUT / (name + ".ogv")
        code = godot("pack", (W, H), ["--dir=" + str(tmp / name)], ("--write-movie", str(out)))
    finally:
        over.unlink()
    print(out, "%.2fMB" % (out.stat().st_size / 1e6))
    return code


if __name__ == "__main__":
    o = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--"))
    tmp = Path(o.pop("tmp")).expanduser().resolve()
    quality = o.pop("quality", "")
    rc = 0
    for n in [a for a in sys.argv[2:] if not a.startswith("--")]:
        rc |= {"look": lambda: shoot(n, tmp, o, 12), "shoot": lambda: shoot(n, tmp, o), "pack": lambda: pack(n, tmp, quality or QUALITY[n])}[sys.argv[1]]()
    sys.exit(rc)
