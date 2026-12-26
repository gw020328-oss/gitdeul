# actors

이웃의 움직임. 웹 판 `game/demo/js/actors.js`를 옮김. 주인은 G6. 물고기 갈래의 물빛과 냇가 모형은 `actors/fish/`(G12).

누가 와 있는지는 규칙(`Game.sim`, `Game.state`)이 정하고, 이 폴더는 그 이웃을 판 위에 세워 움직임. 첫 판은 겨울 들녘 일곱 종(두루미, 황새, 큰고니, 황조롱이, 큰기러기, 쇠기러기, 청둥오리)과 구경꾼. 다른 구역의 갈래는 틀만 맞춰 두었고 시험은 들녘만 함.

- 모형은 `assets/animals/`(G5)에서 읽기만 함. 몸짓 토막 이름은 G5의 약속(idle, feed, alert, move, rest, fly)
- 시험: `tests/test_actors_*.gd`(cfg, aware, day, sync, anim, throttle). 모두 화면 없이 돎

## main.tscn에 넣을 것 (통합 차례에서)

`main.tscn`은 함께 쓰는 파일이라 여기서 고치지 않았음. World 바로 아래에 한 노드를 더하면 됨. 이웃이 서고 움직이는 것은 이 노드가 `Bus`를 받아 저절로 함.

```text
[ext_resource type="PackedScene" path="res://actors/actors.tscn" id="6_actors"]

[node name="Actors" parent="." instance=ExtResource("6_actors")]
```

`Bus`에 새로 바라는 줄은 없음. 쓰는 것: 받는 것 `actors`, `phase`, `morning`, `zone`, `built`, `mode`. 보내는 것 `spooked`(편안함을 깎는 규칙 `Game.sim.spooked`를 부른 뒤, 오늘 처음이면), `actors_ready`(다 세웠을 때).

## 파일

| 파일 | 클래스 | 하는 일 |
|---|---|---|
| `actors.gd`, `actors.tscn` | `ActorsRoot` | 뿌리. 이웃을 세우고(`sync`), 날마다 움직이고(`update`, `_process`), 가까운 것만 자주 셈하고, 위에서 볼 때 숨김 |
| `actor.gd` | `Actor` | 이웃 한 마리. 그룹 `"actors"`. 자리와 상태, 모형, 몸놓기(`place`), 날아오를 때 모형 바꿔 끼우기 |
| `actor_cfg.gd` | `ActorCfg` | 숫자와 표: 움직임 표(`MOVE`, `KIND_MOVE`), 단계별 수(`COUNT`), 알아채는 거리, 몸짓이 열리는 단계(`gate_of`) |
| `actor_move.gd` | `ActorMove` | 갈래가 함께 쓰는 것: 사람이 눈에 드는가(`sight`), 걷기(`step`), 놀람(`spook`), 날아오르기와 내려앉기 |
| `gait_walker.gd` | `GaitWalker` | 걷는 새(두루미, 황새) |
| `gait_floater.gd` | `GaitFloater` | 떠 있는 새(큰고니, 청둥오리, 원앙) |
| `gait_ground.gd` | `GaitGround` | 땅의 이웃(기러기, 짐승, 게) |
| `gait_hover.gd` | `GaitHover` | 떠서 사냥하는 새(황조롱이) |
| `gait_swim.gd` | `GaitSwim` | 물고기(틀만. 물빛은 G12) |
| `actor_intruder_fish.gd` | `ActorIntruderFish` | 불청객 물고기(배스, 블루길)만의 몸빛(`intruder_fish.gdshader`)과 물살(`fish_wake.gdshader`) |
| `gait_still.gd` | `GaitStill` | 앉는 이웃, 누워 쉬는 이웃, 풀, 구경꾼 |
| `actor_anim.gd` | `ActorAnim` | 모형의 AnimationPlayer 위에 AnimationTree 하나. 몸짓 이름을 받아 0.25초에 걸쳐 섞고, 걷는 빠르기에 맞춰 TimeScale |
| `actor_models.gd` | `ActorModels` | 모형 한 번만 불러 두기, 키와 길이, fly 토막이 있는지 |
| `actor_land.gd` | `ActorLand` | 땅 묻기(물인가, 마른땅인가). `WorldRoot`를 감쌈 |
| `dev/actors_fake_world.gd` | `ActorsFakeWorld` | 시험용 대역 땅(평평한 땅과 못 하나) |
| `dev/actor_strip.gd` | | 움직임을 여러 장 이어 붙인 띠를 찍는 도구(아래) |

## 다른 세션이 부르는 것

걷는 화면(G4)이 읽는 꼴. `modes/walk/README.md`의 "이웃에게 바라는 꼴"과 같음.

| 속성 | 뜻 |
|---|---|
| `global_position` | 자리(미터) |
| `sp` | 종 id |
| `move` | `walker`, `floater`, `hover`, `swim`, `plant`, `ground`, `perch`, `lounger`, `stand` |
| `state` | 움직임마다의 상태. `away`, `fly`, `land`면 바라보지 못함 |
| `gone`, `intruder`, `guest` | 참이면 바라보지 않음 |

```gdscript
var root: ActorsRoot = get_tree().get_first_node_in_group("actors_root")
root.of_species("crane")          # Array[Actor]
root.present("crane")             # 달아나지 않은 한 마리라도 있는가(웹 판 A.present)
root.list                         # 모두
root.sync()                       # 다시 세움. 보통은 Bus가 부름
root.update(dt, observer)         # 모두 한 번 셈(시험, 찍기). observer 는 WalkMode.observer() 의 꼴
```

사람의 상태는 `WalkMode.observer()`를 읽음(`{x, z, on, still, fast, hide, k}`, 미터). 걷는 화면이 아니면(`on` 거짓) 이웃은 아무도 알아채지 않음. 시험이나 도구는 `root.observer_fn`에 함수를 꽂아 바꿈.

## 숫자와 단위

- 자리와 거리는 미터. 웹 판의 땅 단위 숫자에 2.7(`Terrain.U`)을 곱함. 숫자는 `Game.cfg`(웹 판 `config.js`)에서 읽고 `tests/test_actors_cfg.gd`가 웹 판 파일을 직접 읽어 견줌
- 알아채기 1.35, 뛰면 2.3, 달아나기 0.85, 뛰면 1.5 땅 단위. 단계마다 곱하는 값 `wary`(들름 1.45, 머묾 1.0, 깃듦 0.7). 길 위(`observer().k` 0.6)는 거리를 0.6배로, 탐조대 안(`hide`)은 알아채지 않음, 4초 넘게 서 있으면(`still`) 걷는 새는 알아채는 거리 0과 달아나는 거리 0.4 땅 단위, 땅의 이웃은 둘 다 0.3 땅 단위
- 놀라면 `Game.sim.spooked(종)`을 부름. 오늘 처음이면 편안함이 깎이고(규칙의 일) `Bus.spooked`가 감(알림 글은 UI의 일)

## 움직임 갈래와 상태

| 갈래 | 종 | 상태 |
|---|---|---|
| `walker` | 두루미, 황새 | feed, look, scan, stroll, dance(두루미, 깃듦), alert, away, fly, land |
| `floater` | 큰고니, 청둥오리, 원앙 | float, dip(머묾부터), scan, rest(청둥오리는 깃듦부터), alert, fly, land |
| `ground` | 큰기러기, 쇠기러기, 짐승, 게 | feed, idle, scan, stroll, rest(머묾부터), alert, away, fly(새), land |
| `hover` | 황조롱이 | 들름은 앉음, 머묾은 둥글게 돌며 떠 있음, 깃듦은 14초마다 내리꽂음. 사람을 알아채지 않음(웹 판도 그러함) |
| `swim` | 물고기 | 틀만 |
| `perch`, `lounger`, `plant`, `stand` | 올빼미, 물범, 풀, 구경꾼 | 가만히 있음(`GaitStill`). 구경꾼은 가끔 고개를 듦 |

- 몸짓 이름은 상태가 정함: 걷는 중 `move`, 경계 `alert`, 먹기 `feed`, 쉼 `rest`, 날기 `fly`, 그 밖에 `idle`. 두루미의 춤은 `alert`와 `idle`을 오가며 위아래로 뜀. Meshy 모형은 `rest`가 `idle`과 같음
- 몸짓이 열리는 단계는 웹 판 장면표(`photo.scenes`)를 따름: 황새는 머묾부터 걷고, 큰고니는 머묾부터 고개를 묻고, 청둥오리는 깃듦부터 물에서 쉼
- 두루미, 황새, 큰고니(그림에서 만든 모형)는 놀라서 날아오를 때 받은 몸 그대로 날개를 펴고 날음(`heavyFly`, `actor_big_wings.gd`). 날개를 못 붙이면 예전처럼 간단한 모형으로 바꿔 끼움. 어느 쪽이든 날아간 새는 다음 아침까지 돌아오지 않음(웹 판과 같음). 간단한 모형의 새가 놀라 날아가면 14초 뒤 조용할 때 돌아와 내려앉음
- 어려운 발길 여섯 종(`ActorCfg.MESHY_RIG`)은 받은 모형 파일이 있으면 그것을 세움. 뼈대와 몸짓이 간단한 모형과 같아 `meshy`는 거짓이고, 크기와 자리와 움직임은 간단한 모형의 길을 그대로 씀. 도요만 날 때 간단한 모형으로 바꾸고 내려앉으면 되돌림(`Actor.wear_rig`)
- 때가 바뀌거나 아침이 오면(`sync("arrive")`) 새로 온 간단한 모형의 새는 날아와 내려앉고, 나올 때가 지난 새는 날아서 떠남. 그림에서 만든 새는 올 때 날아와 내려앉지 않고 바로 서고(웹 판과 같음), 떠날 때는 간단한 모형으로 바꿔 날아서 떠남. 올 때도 날게 하려면 간단한 모형으로 내려앉은 끝에 그림에서 만든 모형으로 바꿔 끼우면 됨(바꿀 때 모습이 달라 눈에 띄므로 하지 않았음)

## 웹 판과 다른 점

- 몸짓 섞기: 웹 판은 Meshy 모형의 모양 키 무게를 코드가 섞었고, 여기서는 G5가 굽은 몸짓 토막(idle, feed, alert, move)을 AnimationTree가 섞음. 먹기 높이를 몇 단계로 섞던 것(feedHalf 등)은 토막 하나(`feed`)로 대신함
- 황조롱이가 앉아 있는 들름에서 웹 판은 위아래로 흔들렸음. 앉은 새가 떠다니면 어색해서 높이 0으로 둠
- 난수: 웹 판은 `Math.random()`이었고, 여기서는 이웃마다 씨를 고정(종, 칸, 몇째, 날짜)해서 같은 장면이면 같은 움직임이 나옴(찍기 도구가 같은 그림을 내려면 필요)
- 두루미 울음(`craneCall`): 걷는 새가 경계를 시작할 때 `ActorsRoot.alerted(sp_id, pos)` 신호를 보냄. 소리(`audio/`)가 받아 두루미만 그 자리에서 울음
- 위에서 볼 때(가꾸는 화면) 걷는 화면이 있는 구역의 이웃은 보이지 않음(웹 판과 같음). `show_in_tend`를 켜면 보임

## 가볍게 (폰)

- 셈 자체는 가벼움: 이웃 30마리를 한 장면 셈하는 데 0.06ms(이 컴퓨터). 무거운 것은 모형임
- `_process`가 이웃마다 셈하는 빈도를 정함: 사람 16m 안이면 매 장면, 카메라에서 18m 안은 매 장면, 18~45m는 두 장면에 한 번, 45m 넘으면 네 장면에 한 번, 화면 밖이거나 이웃 뿌리가 숨은 동안은 여섯 장면에 한 번. 쌓아 둔 시간을 한꺼번에 흘려서 빠르기는 같음. 화면 밖의 이웃은 `AnimationTree`도 멈춤(`Actor.set_far`). 나무를 껐다 켜면 상태 기계가 `Start`로 돌아가 굳으므로, 다시 켤 때 `ActorAnim.set_active`가 지금 몸짓을 이어 돌림
- `phone_low` 단계는 그림에서 만든 무거운 모형(세모 1만 4천~2만)을 쓰지 않고 간단한 모형만 씀(`meshy_on`). 두루미 셋과 황새 셋, 큰고니 셋(깃듦)이 다 보이면 세모가 15만 넘게 듦. 폰 보통의 예산(30만) 안이지만 땅이 13만이라 빠듯함. 폰에서 재서(G16) 모자라면 먼 이웃만 간단한 모형으로 두는 것을 `ActorsRoot._model`에서 더하면 됨
- Meshy의 무늬는 `ActorCfg.MESHY_LOOK`: `"color"`(빛깔 덩이, 지금)와 `"tex"`(무늬 그림). 규원이 고르면 한 줄로 바꿈

## 그림 띠 찍기

종 하나의 움직임을 줄거리대로(사람이 다가오고 서 있음) 정한 때마다 한 장씩 잘라 가로로 붙임. 창이 뜨니 `tools/run_window.sh`를 거침(사람이 5분 넘게 손을 안 댔을 때만 뜸. 아니면 종료 코드 75)

```bash
godot/tools/run_window.sh --timeout=150 --wait=1500 -- --path godot --resolution 1920x1080 --fixed-fps 30 --script res://actors/dev/actor_strip.gd -- --sp=crane,swan,kestrel --out=/절대/자리/폴더
```

`--sp=crane@2`처럼 `@번호`를 붙이면 카메라 후보(`actor_strip.gd`의 `CAMS`)로 찍고 파일 이름에 `_2`를 붙임. 소나무나 볏짚 더미가 가릴 때 후보를 여럿 찍어 눈으로 고르는 데 씀(종마다의 기본은 `STORIES`의 `cam`). 띠를 찍을 때는 UI를 숨김

화면 없이 줄거리(때마다의 상태)만 보려면(그림 없음). 찍을 때를 정할 때 씀

```bash
godot --headless --path godot --script res://actors/dev/actor_strip.gd -- --sp=crane --dry
```

## 걷는 화면 그림

진짜 화면 틀과 이웃이 함께 보이는 그림. 장면 묶음 `actors`(`tools/shots/sets.json`)가 `actors/dev/walk_shots.gd`로 장면을 차림. 걷는 화면(`WalkMode`)이 내놓은 것(`pos`, `yaw`, `set_binoc`, `step`)만 쓰고 `modes/walk/`는 고치지 않음. 시작 땅에는 못이 없어 큰고니가 설 물을 칸 몇 개에 두고, 이웃은 규칙이 정한 것처럼 칸에 직접 세움

```bash
python3 godot/tools/shots/run.py --set=actors --out=/절대/자리/폴더
```

인자는 `walk_shots.gd` 머리말: `sp`(종), `dist`(이웃까지 m), `ang`(사람을 찾기 시작하는 방향, 도), `binoc`, `layout`, `input`, `notch`. 사람은 막힌 것(나무, 바위, 집)에서 1.8m 넘게 떨어진 자리에 세움(카메라가 소나무 가지에 파묻히지 않게)

## 냇가, 숲, 바닷가 (12월 6일)

웹 판에는 구역마다의 움직임이 `MOVE`, `KIND_MOVE` 표 말고 없어서, 아래는 게임 쪽으로 새로 만든 것임(웹 판 표는 그대로 두고 `ActorCfg.ZONE_MOVE`와 `TRAITS`가 덮음). 시험은 대역 땅(`actors/dev/actors_fake_world.gd`: 냇가 띠, 못, 나무 위 앉는 자리, 갯벌과 바다)에서 `test_actors_stream`, `forest`, `coast`, `zones`.

| 구역 | 종 | 갈래 | 한 것 |
|---|---|---|---|
| 냇가 | 피라미, 참갈겨니, 버들치, 은어(무리), 어름치, 감돌고기, 쏘가리 | `swim` | 무리는 첫째를 따라 돌고 우두머리가 튀면 함께 튐. 걸어서 달아나는 거리(0.85)의 0.8배 안으로 가면 튐(알림 없음), 뛰어서 1.1 땅 단위 안이면 튀고 놀람 알림(웹 판). 바닥에 사는 종(깊이 0.7 넘음)은 가끔 바닥을 훑음(feed) |
| 냇가 | 수달 | `amphibian` | 물에서 헤엄과 먹이 잡기, 가끔 물가로 올라와 쉼(머묾부터)이나 걸음. 놀라면 물로 달려가 잠수해 사라지고 조용하면 8~14초 뒤 그 물가에서 나옴 |
| 냇가 | 원앙 | `floater` | 웹 판 그대로 |
| 숲 | 소쩍새, 솔부엉이 | `perch` | 나무 위(앉는 자리 `scatter.perches`)에 앉아 고개를 돌리고 쉼. 가까이 가면 바라보고, 더 가면 날아가며 조용하면 돌아옴. 깃듦에서는 다른 나무로 날아 옮겨 앉음 |
| 숲 | 하늘다람쥐 | `glider` | 놀라면 사람에게서 가장 먼 나무로 활공(move 몸짓, 몸이 기욺). 깃듦에서는 가끔 옮겨 앉음 |
| 숲 | 노루, 오소리, 멧토끼, 다람쥐, 청설모, 산양 | `ground` + `TRAITS` | 노루는 2초 얼어붙었다가 빠르게 달아남, 멧토끼는 2.5초 얼어붙고 지그재그, 다람쥐와 청설모는 달리다 멈추기, 오소리는 느리게, 산양은 1.5초 얼어붙음 |
| 바닷가 | 달랑게, 농게, 엽낭게, 칠게 | `burrower` | 구멍(처음 선 자리) 가까이에서 먹고 옆으로 걸음. 사람이 오면 구멍으로 달려가 숨고(안 보임) 조용하면 8~10초 뒤 나옴. 농게는 가끔 집게를 흔듦(alert 몸짓) |
| 바닷가 | 점박이물범 | `lounger` | 누워 쉬다 가끔 고개를 듦. 사람이 오면 바라보고, 달아나는 거리 안이면 가까운 물로 기어가 사라지고 14초의 1.5배 뒤 물에서 나와 누웠던 자리로 돌아가 다시 누움 |
| 바닷가 | 저어새, 왜가리, 넓적부리도요 | `shore` | 20초마다 물때에 맞는 자리로 먹는 구역을 옮김(썰물 물가 1m, 밀물 9m). 저어새는 걸으며 부리를 젓고, 왜가리는 오래 서서 노리다 찌르고, 도요는 달리다 멈춤. 다가가면 날아오름 |

몸짓 토막은 모두 G5가 구운 이름(idle, feed, alert, move, rest, fly)만 씀. 모형에 더 바라는 토막은 없음.

### 냇가 세션(G12)에 바라는 것: 물에서 읽는 것

지금 물고기와 수달은 `ActorLand`가 `world.height_at(x, z)`와 고정된 물낯(`Content.vis_wl`)에서 물의 깊이를 셈함(깊이 = 물낯 - 땅 높이). 냇가 땅이 아래를 내놓아 주면 한 줄씩 바꿈.

- 물낯의 높이(반영됨): `ActorLand.water_y`가 땅 뿌리의 `water_level()`을 읽음(바닷가는 물때로 오르내림). 밀물에 구멍이나 바위가 잠기면 게는 구멍에 숨고 물범은 물로 들어가 물이 빠질 때까지 안 나옴. 냇가는 물때로 오르내리고 냇가는 흐르는 물이라, 자리마다 물낯을 묻는 함수(`water_level(x, z)` 같은 것)가 있으면 `ActorLand.water_y`를 그것으로 바꿈. 지금은 상수 하나
- 물고기가 서는 깊이: 종마다 물낯에서 `FISH_LEVEL`(피라미 0.25, 은어 0.5, 버들치 0.85, 감돌고기 0.9, 어름치 0.95)만큼 바닥 쪽으로 가라앉되 보이는 깊이(`FISH_MAX_SINK` 0.45m)까지만 가라앉음. 그래서 물 셰이더는 깊이 0.45m 안에서는 바닥과 물고기가 비쳐 보여야 함. 더 탁하게 하려면 그 깊이를 알려 주면 `FISH_MAX_SINK`를 줄임
- 불청객 물고기는 위의 깊이를 따르지 않고 등이 물낯에 닿게 섬. 크기, 물살, 뒤척임, 물빛의 양은 `ActorCfg.INTRUDER_*`. 물보다 나중에 그려 물빛 막에 덮이지 않음(냇물의 `render_priority` 1보다 큼). 그리기는 마리마다 한 번 늚
- 물고기가 들어가는 가장 얕은 물은 0.04m(`FISH_MIN_DEPTH`). 웹 판은 0.135m 였는데 여울이 얕아서 낮춤. 여울이 이보다 얕으면 알려 줄 것
- 물빛 재질(웹 판 `material(...)`의 투명)은 모형이 아니라 재질에서 입히는 G12의 일로 G5가 적어 둠. 이웃 쪽은 모형 노드의 위치만 정하고 재질은 건드리지 않음
- 물때: 바닷가 땅 쪽이 서면 `world.get("zone").tide_level()` 같은 값을 `ActorLand.tide_fn`에 꽂으면 갯벌의 새가 그 값을 따름(지금은 바닷가 계획의 어림: 2/3일에 한 번 드나들고 첫날 한낮에 썰물)
- 구멍 자리와 물범 바위(12월 6일 반영): 게는 `zone.crab_holes[칸]`(Vector3 x, 높이, z)을 구멍으로 쓰고, 물범은 `zone.seal_spots`를 `Vector3(x, z, 방향)`으로 읽음. 지금 `zone.gd`는 `Vector3(x, 높이, 방향)`으로 z를 안 담고 있어 물범이 엉뚱한 자리에 서니 `Vector3(p.x * U, p.y * U, yaw)`로 고쳐 줄 것(바닷가 세션)

### 아직 안 한 것

- 구역 땅이 아직 없어 그림은 못 찍음(`actor_strip.gd`는 들녘 땅만 알고, 대역 땅은 눈에 보이는 장면이 없음). 땅이 나오면 `STORIES`에 줄거리를 더해 찍을 것
- 사람이 직접 봐야 아는 것: 물고기 무리의 모양과 튀는 빠르기, 수달이 물에서 몸이 얼마나 보이는지, 게가 옆으로 걷는 것이 자연스러운지, 올빼미가 옮겨 앉는 것이 어색하지 않은지

## 사람이 직접 봐야 아는 것

- 걸음과 물러남이 자연스러운지(걸음 한 바퀴와 걷는 빠르기가 맞는지, 물러날 때 너무 빨라 보이지 않는지)
- 두루미 춤이 우스꽝스럽지 않은지(Meshy에는 춤 몸짓이 없어 경계와 서기를 오가며 뜀)
- 날아오를 때 Meshy에서 간단한 모형으로 바뀌는 순간이 눈에 띄는지
- 큰고니가 떠서 미끄러지는 빠르기와 고개 숙이는 것
- 폰에서 이웃 열 마리 안팎이 보일 때 빠르기(G16)
