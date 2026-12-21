# 촘촘한 질감 시안(GD-0 rich)의 재질 그림

촘촘한 질감(GD-0 rich 시안, GD-46)의 재질 그림. 물건(`world/prop.gdshader`), 땅(`world/terrain_body.gdshaderinc`), 냇물(`world/zones/stream/brook_water.gdshader`)이 함께 씀.

- `rich_alb.png`, `rich_nrm.png`: 512x512 열아홉 층을 세로로 이은 묶음(Texture2DArray). 굽는 법과 층의 차례는 `godot/tools/bake_tex/rich_tex.py`의 맨 위 설명
- 0~10은 겨울 들녘, 11~13(냇돌 자갈, 잔물결, 잎 덩이)은 봄 냇가, 14~16(모래, 갯벌 펄, 갯바위)은 가을 바닷가, 17~18(낙엽, 이끼 방석)은 여름 숲(GD-46 세 구역, 12월 20일). 새 층은 모두 코드로 구웠고 뒤에 붙였으므로 앞 층은 화소까지 같음
- 들인 크기(VRAM 압축, 밉맵 포함): 한 장에 6,641,828바이트, 둘이 약 13.3MB(열한 층 3,845,284바이트씩 약 7.7MB, 열네 층 4,893,988바이트씩 약 9.8MB, 열일곱 층 5,942,692바이트씩 약 11.9MB). 한 층에 두 장을 합쳐 약 0.7MB
- `rich_cloud.png`: 지평선의 뭉게구름 띠. 코드로 구움

## 사진 재질

여덟 층 가운데 셋은 사진 재질로 채웠고, 나머지는 코드로 구운 그림임.

| 층 | 재질 이름 | 출처 | 이용 조건 |
|---|---|---|---|
| 1 나뭇결 판자 | weathered_brown_planks | Poly Haven (polyhaven.com) | CC0 |
| 2 회벽 | white_rough_plaster | Poly Haven (polyhaven.com) | CC0 |
| 7 언 흙 | brown_mud_dry | Poly Haven (polyhaven.com) | CC0 |

- 12월 20일에 규원의 허락으로 총괄이 1K JPEG(바탕색 diff, 법선 nor_gl, 거칠기 rough)로 받음. 저장소에는 쓰는 셋만 512로 줄여 `godot/tools/bake_tex/photo_src/`에 둠(고도가 들이지 않게 `.gdignore`, 내보내기에서도 빠짐)
- 사진을 그대로 붙이지 않음. 밝기 평균을 1로 맞춘 빛깔 곱으로 바꾸고 사진 빛깔은 조금만 남김(물건과 땅의 빛깔은 꼭짓점 빛깔이 정함). 판자는 결이 세로가 되게 돌렸고, 회벽은 벗겨진 얼룩을 옅게(밝기 무늬 0.3배), 흙은 빛깔을 덜 남김
- 법선은 OpenGL 방향을 우리 쪽으로 바꿈. 높이(B)는 사진에 없어 코드로 구운 층의 것을 씀
- CC0이라 출처 표시가 꼭 있어야 하는 것은 아님. 앱에 넣게 되면 출처 파일에도 적음

다시 굽기(저장소 맨 위에서):

```
python3 godot/tools/bake_tex/rich_tex.py --ext godot/tools/bake_tex/photo_src --no-cloud
godot --headless --path godot --import
```
