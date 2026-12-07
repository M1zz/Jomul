#!/usr/bin/env python3
"""앱스토어 제출용 스크린샷: 원본 캡처에 헤드라인을 얹어 규격 크기로 만든다 (HTML → 헤드리스 Chrome).

  python3 scripts/make_marketing_screenshots.py            # 모든 언어 · 아이폰과 아이패드
  python3 scripts/make_marketing_screenshots.py ko         # 한 언어만

원본:  docs/screenshots/raw/<언어>/NN-이름.png          (아이폰 1320×2868)
       docs/screenshots/raw/<언어>-ipad/NN-이름.png     (아이패드 2064×2752)
제출본: docs/screenshots/marketing/<언어>/NN-이름.png    (아이폰 1242×2688)
        docs/screenshots/marketing/<언어>/ipad-NN-이름.png (아이패드 2064×2752)

헤드라인은 그 장의 화면에 실제로 보이는 것만 말한다.
"""
import pathlib, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW = ROOT / "docs" / "screenshots" / "raw"
OUT = ROOT / "docs" / "screenshots" / "marketing"
FONT = ROOT / "Jomul" / "Jua-Regular.ttf"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

# (원본 이름, 바탕색, 글이 아래로 가는가, {언어: (헤드라인, 서브카피)})
SHOTS = [
    ("01-village", "#FBE7B5", False, {
        "ko": ("만지면 대답하는<br>장난감 마을", "광고 없이, 인터넷 없이 놀아요"),
        "en": ("A toy village that<br>answers every touch", "No ads. No internet needed."),
    }),
    ("03-doctor", "#CFE8DA", False, {
        "ko": ("아픈 토끼를<br>돌봐 줘요", "청진기, 체온계, 반창고"),
        "en": ("Help a sick bunny<br>feel better", "Stethoscope, thermometer, bandage"),
    }),
    ("04-pizza", "#F9D2BC", True, {
        "ko": ("토핑을 올려<br>피자를 구워요", "친구가 먹고 싶은 걸 골라요"),
        "en": ("Top a pizza<br>and bake it", "Pick what your friends are craving"),
    }),
    ("05-home", "#CDE6EE", False, {
        "ko": ("아기 곰과<br>치카치카", "하루의 습관이 놀이가 돼요"),
        "en": ("Brush teeth<br>with a baby bear", "Everyday routines become play"),
    }),
    ("02-toyroom", "#F6D9A6", True, {
        "ko": ("옆으로 쓸면<br>이웃 마을이 나와요", "마을마다 다른 놀이"),
        "en": ("Swipe to visit<br>the neighbors", "A different kind of play in every village"),
    }),
    ("06-castle", "#F4D6D0", False, {
        "ko": ("성 안을<br>들여다봐요", "방마다 식구들의 하루"),
        "en": ("Peek inside<br>the castle", "A family's day in every room"),
    }),
    ("08-farm", "#D7EBC3", True, {
        "ko": ("토끼에게<br>당근을 줘요", "쓰다듬고 먹이 주는 목장"),
        "en": ("Feed the rabbit<br>a carrot", "A farm to pet and feed"),
    }),
    ("07-fishing", "#C9E2F4", False, {
        "ko": ("곰과 함께<br>낚시해요", "바닷속 친구들을 만나요"),
        "en": ("Go fishing<br>with a bear", "Meet friends under the sea"),
    }),
]

# 기기별 치수: 캔버스, 기기 폭, 테두리, 모서리, 글자 크기, 글과 기기의 자리
DEVICES = {
    "iphone": dict(W=1242, H=2688, dev=880, pad=20, r=112, ri=94, h=122, s=60,
                   top_text=150, top_dev=650, bottom_dev=90, bottom_text=2130, prefix=""),
    "ipad": dict(W=2064, H=2752, dev=1400, pad=30, r=86, ri=58, h=150, s=70,
                 top_text=140, top_dev=700, bottom_dev=110, bottom_text=2150, prefix="ipad-"),
}

HTML = """<!doctype html><html><head><meta charset="utf-8"><style>
@font-face {{ font-family: Jua; src: url("{font}"); }}
* {{ margin:0; padding:0; box-sizing:border-box; }}
html,body {{ width:{W}px; height:{H}px; overflow:hidden; }}
body {{ background:{bg}; font-family: Jua, "Apple SD Gothic Neo", sans-serif; position:relative; }}
.text {{ position:absolute; left:0; right:0; top:{text_y}px; text-align:center; padding:0 60px; }}
.headline {{ font-size:{h}px; color:#3A2E22; line-height:1.22; }}
.sub {{ font-size:{s}px; color:#8A6F52; margin-top:{gap}px; }}
.device {{ position:absolute; left:50%; top:{dev_y}px; width:{dev}px; margin-left:-{half}px;
  background:#F7EBD3; border-radius:{r}px; padding:{pad}px;
  box-shadow: 0 0 0 6px #E2CDA4, 0 50px 90px rgba(90,60,20,.22), 0 16px 30px rgba(90,60,20,.14); }}
.device img {{ width:100%; display:block; border-radius:{ri}px; }}
</style></head><body>{body}</body></html>"""


def render(html, out, W, H):
    with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as f:
        f.write(html)
    subprocess.run([CHROME, "--headless=new", f"--screenshot={out}", f"--window-size={W},{H}",
                    "--force-device-scale-factor=1", "--hide-scrollbars", "--disable-gpu",
                    pathlib.Path(f.name).as_uri()], check=True, capture_output=True)
    pathlib.Path(f.name).unlink()


def main(langs):
    missing = []
    for lang in langs:
        for kind, d in DEVICES.items():
            src_dir = RAW / (lang if kind == "iphone" else f"{lang}-ipad")
            out_dir = OUT / lang
            out_dir.mkdir(parents=True, exist_ok=True)
            for n, (name, bg, text_bottom, copy) in enumerate(SHOTS, 1):
                src = src_dir / f"{name}.png"
                if not src.exists():
                    missing.append(str(src.relative_to(ROOT)))
                    continue
                headline, sub = copy[lang]
                text = f'<div class="text"><div class="headline">{headline}</div><div class="sub">{sub}</div></div>'
                device = f'<div class="device"><img src="{src.as_uri()}"></div>'
                html = HTML.format(font=FONT.as_uri(), bg=bg, body=device + text,
                                   text_y=d["bottom_text"] if text_bottom else d["top_text"],
                                   dev_y=d["bottom_dev"] if text_bottom else d["top_dev"],
                                   half=d["dev"] // 2, gap=d["s"] // 2,
                                   **{k: d[k] for k in ("W", "H", "dev", "pad", "r", "ri", "h", "s")})
                out = out_dir / f"{d['prefix']}{n:02d}-{name[3:]}.png"
                render(html, out, d["W"], d["H"])
                print(f"rendered {out.relative_to(ROOT)}")
    if missing:
        print("❌ 원본이 없어 만들지 못함:\n  " + "\n  ".join(missing))
        sys.exit(1)


if __name__ == "__main__":
    main(sys.argv[1:] or ["ko", "en"])
