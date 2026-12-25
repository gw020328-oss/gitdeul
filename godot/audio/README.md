# audio

소리. 웹 판 `game/demo/js/audio.js`(50줄)를 옮김. 주인은 G6. 효과음은 소리 파일을 쓰지 않고 시작할 때 한 번 합성해 두었다가 틀기만 함(`SoundBank`). 내려받은 것은 배경 음악 곡 넷(아래 "배경 음악" 절)과 이웃의 울음 녹음(아래 "이웃의 울음소리" 절).

## 무엇이 언제 나는가

| 소리 | 언제 | 크기 | 웹 판 |
|---|---|---|---|
| 바람 | 늘. 4초짜리 분홍 잡음을 돌려 틀고 저역 필터(300~720Hz)를 돌풍에 따라 여닫음 | 걸을 때 0.1~0.21, 가꿀 때 0.04~0.084(돌풍에 따라 천천히 오르내림, 시간 상수 0.6초) | `AU.frame`의 wind |
| 발소리 | 걷는 화면에서 걸을 때 걸음마다(`WalkMode.bob`가 π를 넘을 때). 뛰면 더 잦음 | 1 | `AU.footstep` |
| 발소리의 종류 | 얕은 물(땅이 물낯보다 낮음)이면 낮고 길게, 눈(`snow_at` 0.5 넘음)이면 바삭하게, 아니면 짧게 | | 같음 |
| 두루미 울음 | 두루미가 경계를 시작할 때, 그 두루미의 자리에서(3D). 5초 안에 또 울지 않음 | 0.5 | `craneCall(x, z, .5)` |
| 이웃의 울음(가끔) | 걷는 화면에서 14초 뒤부터 28~58초마다, 와 있고 놀라지 않은 이웃 하나가 그 자리에서(3D). 두루미는 합성음, 다른 종은 녹음 | 두루미 0.28, 나머지는 `data/calls.json` | `AU.nextCall`(웹 판은 두루미만) |
| 소쩍새 | 걷는 화면에서 밤에 소쩍새가 와 있는 칸에서 6~13초마다(들녘에는 소쩍새가 없음) | 0.22 | `AU.hoot` |
| 톡 | 가꾸는 화면에서 칸을 바꿨을 때(`Bus.land`, 판 전체를 새로 그릴 때는 아님) | 1 | `AU.tick` |
| 찰칵 | 사진을 찍을 때(`Bus.photo`) | 1 | `AU.shutter` |
| 끄기 | 설정의 소리 끄기(`Game.state.settings.sound`)와 N 키. 끄면 아무것도 틀지 않고 전체 버스를 소거 | | `setMute` |

전체 크기는 0.9. 밤과 낮의 차이는 웹 판에 소쩍새뿐이라 그것만 있음(바람이나 발소리는 때를 안 탐). 웹 판에 없는 것은 더하지 않았음.

## main.tscn에 넣을 것 (통합 차례에서)

`main.tscn`은 함께 쓰는 파일이라 여기서 고치지 않았음. Actors 다음에 한 노드를 더하면 됨. 이웃의 울음을 받으려면 이웃 뿌리(`Actors`)가 먼저 있어야 하고, 없어도 늦게 생기면 저절로 이음.

```text
[ext_resource type="PackedScene" path="res://audio/audio.tscn" id="7_audio"]

[node name="Audio" parent="." instance=ExtResource("7_audio")]
```

`project.godot`은 고치지 않았음. 버스(`Gd`, `GdWind`, `GdSfx`)는 `AudioRoot`가 실행 중에 만듦. `core/bus.gd`에 새로 바라는 줄은 없음(받는 것 `land`, `photo`).

## 파일

| 파일 | 클래스 | 하는 일 |
|---|---|---|
| `audio.gd`, `audio.tscn` | `AudioRoot` | 버스와 플레이어를 만들고, 장면마다 바람과 발소리와 울음을 정함(`update`), 설정을 따름 |
| `sound_bank.gd` | `SoundBank` | 소리 열네 개를 한 번 만들어 `AudioStreamWAV`로 쥠. 시작할 때 이 컴퓨터에서 45ms |
| `calls.gd` | `CallBook` | 이웃의 울음 녹음 표(`data/calls.json`)를 읽고, 지금 울 이웃을 고르고, 출처 화면의 줄을 만듦 |
| `synth.gd` | `Synth` | 합성 부품: 분홍 잡음, 웹 오디오와 같은 쌍이차 필터, 잡음 한 토막, 두루미 울음, 소쩍새 |
| `dev/export_wavs.gd` | | 만든 소리를 wav로 내놓음(사람이 들어 보려는 것). 화면도 소리도 없이 돎 |

```bash
godot --headless --path godot --script res://audio/dev/export_wavs.gd -- --out=/절대/자리/폴더
```

## 다른 세션이 알아 둘 것

- 다른 세션이 소리를 낼 때: `get_tree().get_first_node_in_group("audio_root")`의 `tick()`, `shutter()`, `footstep(wet, snow)`, `crane_call(pos, vol)`, `hoot(pos, vol)`
- 이웃(`actors/`)이 `ActorsRoot.alerted(sp_id, pos)` 신호를 새로 보냄(걷는 새가 경계를 시작할 때). 두루미만 울음을 틀음
- N 키(`toggle_sound`)를 이 노드가 받아 소리를 켜고 끄고 알림("소리를 켰어요", "소리를 껐어요")을 띄움. 다른 세션이 같은 키를 받으면 두 번 뒤집히니 하나만 두기
- 설정 창(`ui/dialogs/settings/`)은 값을 바로 바꾸고 알림을 안 보냄. 그래서 이 노드가 장면마다 `Game.state.settings.sound`를 읽음. 설정 쪽에 바라는 것 없음
- 소리 크기는 웹 판과 같게 만들어서 작음(발소리와 톡은 가장 큰 값이 0.03~0.1). 웹 판도 그랬음. 너무 작으면 `AudioRoot.MASTER_VOLUME`이나 소리별 크기를 올림

## 아이폰과 웹에서 봐야 아는 것

- 무음 스위치: 고도의 iOS 오디오 세션 설정은 `project.godot`의 `audio/general/ios/session_category`(와 `mix_with_others`)임. 고도 문서의 기본은 Ambient로 알고 있고 이때는 무음 스위치를 따라 소리가 안 남. 폰에서 스위치를 켜고 꺼 보고, 게임이 무음 스위치와 상관없이 나야 하면 규원이 정함(G9의 내보내기 설정)
- 소리가 실제로 나는지, 크기가 알맞은지, 발소리와 바람이 거슬리지 않는지는 사람이 폰에서 들어야 앎. 세션은 들을 수 없고 화면 없는 시험은 소리를 틀지 않음(어느 소리를 틀려 했는지 기록만 봄)
- 웹 내보내기(뒷받침)는 소리를 브라우저 오디오로 틀어서 버스 효과(바람의 저역 필터)가 빠짐(고도 문서). 웹에서는 바람이 더 밝게 들릴 수 있음. 필요하면 `audio/general/default_playback_type.web`을 Stream으로
- 3D 울음은 현재 카메라를 듣는 자리로 씀. 걷는 화면의 눈높이 카메라 기준임

## 시험

`tests/test_audio_*.gd`, 화면 없이 돎
- `bank`: 소리 열네 개가 만들어지고, 길이가 웹 판의 값(발소리 0.1~0.34초, 울음 1.5초, 소쩍새 0.7초 등)과 같고, 가장 큰 값이 1 이하이면서 무음이 아니고(NaN 없음), 늘 같은 소리가 나고, 바람 이음매가 튀지 않음
- `play`: 설정에서 끄면 틀려는 소리가 하나도 없음(전체 버스 소거), 이웃이 없으면 울음이 안 남, 두루미가 경계하면 이웃의 자리에서 한 번 울고 5초 안에는 안 움, 황새는 두루미 울음을 안 냄, 걸을 때만 발소리가 나고 걸음 수가 맞음(걷기 3초에 6걸음쯤), 땅에 따라 발소리가 다름, 바람이 걸을 때 더 큼, 가꿀 때만 톡, 밤에 소쩍새가 있을 때만 욺

- `calls`: 표의 꼴과 쓸 수 있는 조건, 파일이 없거나 끄면 조용함, 가끔 하나씩, 같은 종의 사이, 나오는 때, 놀란 이웃은 안 욺, 창이 떠 있거나 소리를 끄면 안 욺, 출처 줄

## 이웃의 울음소리(GD-46)

실제 녹음을 잘라 씀(1.1.0은 여덟 종). 표 `data/calls.json`만 고치면 됨(코드는 그대로).

| 하고 싶은 것 | 고칠 것 |
|---|---|
| 한 종을 끔 | 그 종의 `on`을 거짓으로. 낼 판에서는 줄과 wav도 뺌(파일을 두면 앱에 들어가는데 출처 화면은 켜진 것만 적음. `calls` 시험이 봄). 두루미와 소쩍새는 합성음으로 돌아감 |
| 뺀 종을 다시 넣음 | 두루미, 수달, 하늘다람쥐, 소쩍새, 노루, 다람쥐, 청설모, 점박이물범은 1.1.0에서 뺌. 표의 줄과 wav, `sources.json`의 `use`는 커밋 `2477803`에 있음 |
| 크기 | `volume`(0~1). 다듬은 파일은 가장 큰 값이 모두 0.7. 처음 값은 두루미 합성음이 가끔 울 때(0.28)와 비슷하게 들리도록 셈한 것 |
| 같은 종이 다시 울기까지 | `gap`(초). 이웃 전체의 사이는 28~58초로 따로 있음 |
| 다른 녹음으로 바꿈 | `tools/calls/sources.json`의 `use`를 옮기고, 표의 `by`, `license`, `source`를 그 파일의 것으로 고친 뒤 `trim.py`와 `--import`를 돌림 |

- 언제: 그 종의 나오는 때(`dayPart`)에만. 종을 먼저 고르고 그 가운데 하나를 고름. 쌍안경으로 보는 종은 세 배로 잘 뽑힘. 한 울음이 끝나고 2초 안에는 다른 울음이 안 남(소쩍새도 기다림). 창이 떠 있으면(`Game.sim.paused`) 안 욺. 놀랄 때 우는 것은 두루미뿐
- 출처 화면의 줄은 켜져 있고 파일이 있는 종마다 저절로 나옴. 녹음한 이의 이름에 새 글자가 있으면 글꼴을 다시 줄여야 함(`tools/fonts/README.md`. `ui_fonts` 시험이 알려 줌). 한글 글꼴에 러시아 글자가 없어 그런 이름은 그 사람의 사이트 아이디로 적음
- 못 쓰는 조건: 변경금지(ND), 비상업(NC), 조건이 안 적힌 것
- 다듬기: `tools/calls/README.md`

## 배경 음악(GD-46, 나영)

12월 19일 규원이 정함: 나영이 배경 음악을 먼저 맡음. 12월 22일 나영이 곡을 다시 정함(1.1, GD-69). 여름 숲의 처음 후보(Birds Wind and Synth V2)는 새소리 앰비언트라 노래가 아니어서 뺌.

| 구역 | 파일 | 곡, 만든 사람 | 이용 허락 | 출처 |
|---|---|---|---|---|
| 겨울 들녘 `field` | `field_freezing_cold.ogg` (1.2MB, 1분 12초) | It's Getting Freezing Cold (묶음 "Snowy Cozyness"), MouthlessGames | CC BY 3.0 | https://opengameart.org/content/snowy-cozyness-calm-pianoguitar |
| 봄 냇가 `stream` | `stream_bluebonnet.ogg` (2.7MB, 1분 49초, 반복판) | Bluebonnet (B장조, looped), Kistol | CC0 | https://opengameart.org/content/bluebonnet |
| 여름 숲 `forest` | `forest_village.ogg` (0.9MB, 1분 28초) | lvl 2 - the village, Yanni Ziangos (YannZ) | CC BY 4.0 | https://opengameart.org/content/indie-meditations-free-music-pack |
| 가을 바닷가 `coast` | `coast_forget_me_not.ogg` (3.2MB, 2분 4초, 반복판) | Forget Me Not (F장조, looped), Kistol | CC0 | https://opengameart.org/content/forget-me-not |

- 봄과 가을은 같은 만든 사람(Kistol)의 장조 반복판
- 받은 파일을 바꾼 것: 넷 모두 원래 ogg라 다시 누르지 않고 소리만 꺼냄(여름 곡에 붙어 있던 표지 그림을 뺌). 봄과 가을 곡은 이음매 없이 돌게 만든 반복판이라 가져오기 설정에서 반복(loop)을 켬(`stream_bluebonnet.ogg.import`, `coast_forget_me_not.ogg.import`)
- CC BY 곡 둘은 게임 안 출처 화면에 문구가 있어야 함
  - 겨울: "It's Getting Freezing Cold" by MouthlessGames, CC BY 3.0, https://opengameart.org/content/snowy-cozyness-calm-pianoguitar (쪽에 정해진 문구가 없어 곡 이름, 만든 사람, 허락, 주소를 적음)
  - 여름: "Music by Yanni Ziangos a.k.a. YannZ CC BY 4.0"

위의 소리(바람, 발소리, 울음, 톡, 찰칵)는 그대로임.

| 파일 | 하는 일 |
|---|---|
| `audio/music.gd` | `MusicPlayer`. 구역마다 곡 하나를 틀고, 구역이 바뀌면 1.5초(`FADE`) 겹쳐 넘김. 설정의 소리 끄기를 따름. 버스 `GdMusic`(`Gd` 아래). `AudioRoot._ready`의 한 줄이 붙임 |
| `data/music.json` | 구역 id(`field`, `stream`, `forest`, `coast`)마다 `file`(곡 자리), `volume`(크기 0~1), `title`(곡 이름), `artist`(만든 사람), `license`(이용 허락), `source`(출처 주소) |
| `assets/audio/music/` | 곡 파일(ogg). 이름 규칙은 그 폴더의 `README.md` |
| `tests/test_audio_music.gd` | 시험. 곡 파일 대신 짧은 소리를 코드로 만들어 씀 |

곡 파일이 없거나 경로가 비었으면 그 구역은 조용하고 오류도 안 남.

### 곡을 ogg로 바꾸기

ffmpeg가 있어야 함(맥은 `brew install ffmpeg`. 처음 설치는 규원에게 먼저 물음). 받은 곡이 `~/Downloads/long_winter.mp3`라면 저장소 맨 위에서:

```bash
ffmpeg -i ~/Downloads/long_winter.mp3 -vn -c:a libvorbis -q:a 4 godot/assets/audio/music/field_long_winter.ogg
```

그다음 `godot --headless --path godot --import`를 한 번 돌림.

### music.json 채우기

구역 줄의 빈 칸을 채움. `file`은 `res://`로 시작하는 자리.

```json
"field": {"file": "res://assets/audio/music/field_long_winter.ogg", "volume": 0.3, "title": "Long Winter", "artist": "(만든 사람)", "license": "(예: CC BY 4.0)", "source": "(받은 곳 주소)"}
```

### 들어 보기

- 곡만: 파인더에서 ogg를 열면 됨(크기와 이음매 보기는 게임 안에서)
- 게임 안에서: `godot --path godot`(창이 뜸). 처음 구역은 겨울 들녘이라 `field`의 곡이 남. 다른 구역의 곡을 들을 때는 잠시 그 파일을 `field` 줄에 적어 듣고 되돌림
- 소리 크기는 바람(가꿀 때 0.04~0.08, 걸을 때 0.1~0.2)보다 조금 큰 데서 시작해 맞춤. 설정에서 소리를 끄면 곡도 멈춰야 함

### 채울 차례

1. 곡 넣기: 넷을 ogg로 바꿔 `assets/audio/music/`에 넣고 `music.json`의 `file`과 곡 이름, 만든 사람, 이용 허락, 출처를 채움
2. 크기 맞추기: `volume`을 곡마다 맞춤(바람과 울음이 묻히지 않게)
3. 넘김 다듬기: `music.gd`의 `FADE`와 `# 나영: 넘김 다듬기` 자리(걷기와 가꾸기, 밤과 낮, 방 안에서 크기를 달리할 때)
4. 출처 화면: `ui/dialogs/credits/credits.json`에 곡마다 줄을 더하는 것은 PR에 적어 총괄에 넘김(직접 고치지 않음)

시험(1분쯤. 마지막 줄이 `확인 통과`면 됨):

```bash
godot/tools/check.sh --only=audio_music
```

### 자주 나는 오류

1. 곡을 넣었는데 안 들림: `--import`를 안 돌렸거나, `file`의 경로가 틀림(`res://assets/audio/music/` 아래인지, 이름의 철자). 경로가 틀려도 오류 없이 조용하니 철자를 먼저 봄. 설정에서 소리가 꺼져 있지 않은지도 봄
2. 곡이 끝에서 툭 끊겼다 다시 시작함: 곡의 앞뒤에 빈 소리가 있음. 고도의 가져오기 설정에서 반복(loop)을 켜거나 ffmpeg로 앞뒤를 자름. 반복 설정을 바꾸면 생긴 `.import`도 저장소에 넣음
3. `music.json`을 고친 뒤 모든 구역이 조용해짐: 쉼표나 따옴표가 깨짐. 깨진 자료는 조용히 건너뜀. `python3 -m json.tool godot/data/music.json`으로 읽히는지 봄
