"""받은 Meshy 모형을 들일 때 종마다 고르는 값은 모두 이 표에 있음. 다른 파일은 고치지 않아도 됨.

tris   줄인 뒤의 세모 수
fit    크기를 맞추는 축. z 몸길이, y 키, x 폭. 세 축이 다 맞게 stretch 만큼까지는 다른 축도 늘이거나 줄임
stretch  맞추는 축과 견준 다른 축의 늘임 한도(0.15 = 15%). 0 이면 비율을 그대로 둠
soft   관절에서 두 뼈의 무게를 섞는 너비(몸의 가장 긴 쪽에 견준 비율). 크면 부드럽고, 작으면 다리가 또렷함
yaw    받은 모형의 앞을 +Z 로 돌리는 각(도). None 이면 간단한 모형과 견줘 저절로 찾음
smooth 빛깔 덩이의 잔무늬를 지우는 횟수. 점무늬를 남길 종은 작게
blobs  (이름, 게임에 나올 빛깔, [받은 그림에서 이 덩이로 볼 빛깔들], 작아도 지우지 않는가)
       꼭짓점마다 가장 가까운 빛깔의 덩이로 감. 받은 그림의 빛깔은 meshy_in.sh 가 "받은 그림의 빛깔" 줄로 알려 주니 그것을 보고 셋째 칸을 고침
       나올 빛깔은 간단한 모형(<id>.glb)의 빛깔에서 가져왔음
"""

DEFAULT = {"fit": "z", "stretch": 0.15, "soft": 0.03, "yaw": None, "smooth": 3}

TABLE = {
    "otter": {"tris": 5000, "blobs": [
        ("짙은 갈색 몸", "#5a4330", ["#5a4330", "#3f2f22", "#7a5c42"], False),
        ("옅은 목과 배", "#c3a888", ["#c3a888", "#a98d6c", "#dccbb0"], False),
        ("먹빛(눈, 코)", "#1d1a18", ["#141110"], True)]},
    "goral": {"tris": 5500, "blobs": [
        ("회갈색 몸", "#76624c", ["#76624c", "#5a4a39", "#99835f"], False),
        ("옅은 목과 배", "#e8e1d3", ["#e8e1d3", "#cfc3ad"], False),
        ("먹빛(뿔, 발굽, 코)", "#252220", ["#1c1a18"], True)]},
    "flyingsquirrel": {"tris": 4000, "blobs": [
        ("잿빛 등", "#9a8f80", ["#9a8f80", "#7d7264", "#5f564b"], False),
        ("흰 배와 볼", "#ece6da", ["#ece6da", "#cfc6b6"], False),
        ("먹빛(눈)", "#1d1a18", ["#141110"], True)]},
    "ghostcrab": {"tris": 2500, "fit": "x", "soft": 0.02, "blobs": [
        ("모랫빛 등", "#d9caa3", ["#d9caa3", "#b7a57c", "#8f7d5b"], False),
        ("옅은 다리와 집게", "#eadccb", ["#eadccb", "#f3e9d8"], False),
        ("먹빛(눈)", "#15130f", ["#15130f"], True)]},
    "spoonbillsandpiper": {"tris": 3000, "blobs": [
        ("갈색 등과 날개", "#8b7d69", ["#8b7d69", "#6b6254", "#a8937a"], False),
        ("흰 배와 얼굴", "#f0ede4", ["#f0ede4", "#d2cabc"], False),
        ("먹빛(부리, 다리, 눈)", "#2a2a2a", ["#1f1f20", "#3a3734"], True)]},
    "seal": {"tris": 5000, "smooth": 1, "blobs": [
        ("잿빛 몸", "#9a9b99", ["#9a9b99", "#7e7f7e", "#b4b4b0"], False),
        ("옅은 배와 주둥이", "#d0cdc5", ["#d0cdc5", "#e8e4da"], False),
        ("짙은 점(눈, 코도)", "#3d3e3f", ["#3d3e3f", "#262626"], True)]},
    # 시험에만 씀. 이미 있는 두루미 그물을 받은 파일로 삼아 도구를 견줌(게임의 두루미는 meshy_to_glb.py 가 구움)
    "crane": {"tris": 6000, "fit": "y", "trial": True, "blobs": [
        ("흰 몸", "#F0EBE2", ["#f0ebe2", "#c8c0b4"], False),
        ("먹빛(목, 날개 끝, 다리)", "#2F2C33", ["#1c1a1e", "#38343a"], False),
        ("회갈색(부리)", "#8E877C", ["#7d766c"], False),
        ("붉은 정수리", "#C2453A", ["#b0483c"], True)]},
}


def get(sp):
    if sp not in TABLE:
        raise SystemExit("표에 없는 종: %s (있는 것: %s)" % (sp, ", ".join(TABLE)))
    return {**DEFAULT, **TABLE[sp]}
