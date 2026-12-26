extends Node
## 알림 목록. 자동 로드 이름은 Bus.
## 웹 판의 GD.emit('이름', ...) 하나가 여기의 signal 하나임. 이름은 웹 판의 것을 밑줄 소문자로 바꿈.
## 보내기: Bus.land.emit("field", keys, false)   받기: Bus.land.connect(_on_land)
##
## 함께 쓰는 파일임. 새 알림이 필요하면 이 파일을 고치지 말고 바라는 줄을 보고에 적음(통합 차례에서 더함).
## 알림을 받는 쪽은 자기가 사라질 때 끊지 않아도 됨(노드가 지워지면 고도가 끊음). RefCounted가 받으면 직접 끊음.

# 땅과 물건, 이웃 (규칙이 보냄, 그리는 쪽이 받음)

## 칸이 바뀜. all이 참이면 판 전체를 다시 그림. 웹 판 GD.emit('land', {zone, keys | all})
signal land(zone_id: String, keys: PackedStringArray, all: bool)
## 놓인 것(흔적, 폐비닐, 물건)이 바뀜
signal objects
## 와 있는 이웃이 바뀜
signal actors
## 이웃 모형을 다 불러옴
signal actors_ready
## 구역을 만듦(그리기가 끝남)
signal built(zone_id: String)

# 시간

## 하루의 때가 바뀜(아침, 낮, 해 질 녘, 밤). phase_id는 웹 판 SIM.phase().id
signal phase(phase_id: String)
## 밤이 깊음(결산을 열 때)
signal night_end
## 새 아침
signal morning
## 한 해가 끝남. summary는 웹 판 yearEnd의 요약
signal year_end(summary: Dictionary)
## 고른 구역이 바뀜
signal zone(zone_id: String)

# 기록

## 바라보기가 끝나 오늘 지켜봄으로 적힘
signal watched(species_id: String)
## 도감에 적힘. info는 웹 판 SIM.record의 결과(sp, stage 등)
signal record(info: Dictionary)
## 흔적을 주움
signal trace(info: Dictionary)
## 흔적 조사 기록을 냄. info는 GuideSteps.earn의 답(got 얻은 발자국, n 가진 수, full 가득 참)
signal footprint(info: Dictionary)
## 너무 가까이 가서 이웃이 놀람
signal spooked(species_id: String)
## 관찰 사진을 찍음. info는 웹 판 photo의 결과(종, 별, 장면)
signal photo(info: Dictionary)

# 걷는 화면과 방

## 걷는 자리의 상태가 바뀜(길 위, 탐조대 안, 문 앞)
signal walk_state
## 바라보는 이웃이 바뀜
signal obs
## 둘러보기 방식이 바뀜
signal look
## 앉기를 켜고 끔
signal sit(on: bool)
## 쌍안경을 켜고 끔
signal binoc(on: bool)
## 사진기를 켜고 끔
signal cam(on: bool)
## 사진기 렌즈를 바꿈
signal lens(lens_id: String)
## 방에 들어가고 나옴
signal room(on: bool)
## 방에서 쉬기를 켜고 끔
signal rest(on: bool)

# 화면

## 화면을 다시 그릴 것(웹 판 UI.dirty)
signal ui
## 잠깐 뜨는 알림. ms가 0이면 기본 시간
signal toast(msg: String, sub: String, ms: int)
## AI 패널에서 종을 고름
signal ai_pick(species_id: String)
## 도구 칸의 갈래를 바꿈(tile, care)
signal pal_tab(tab: String)
## 지도를 엶
signal map_open

# 고도 판에서 새로 생긴 것

## 가꾸는 화면과 걷는 화면을 오감. mode_id는 Game.MODE_TEND 또는 Game.MODE_WALK
signal mode(mode_id: String)
## 마지막으로 들어온 입력의 갈래가 바뀜. kind는 Game.INPUT_TOUCH(손가락) 또는 Game.INPUT_PC(마우스, 키보드)
## 화면은 이것을 받아 손가락이면 큰 단추를, PC면 키 안내를 보임(설계 5장)
signal input_kind(kind: String)
## 기기 설정 하나가 바뀜. key는 Settings의 열쇠 이름(controls/walk_mode 등)
signal settings_changed(key: String, value: Variant)
